import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/core.dart';
import '../../../sensory_engine/sensory_engine.dart';
import 'sanctuary_commands.dart';
import 'sanctuary_models.dart';

/// 庇护所舞台瞬态交互视觉帧快照。
///
/// 【职责说明】集中保存不落盘的 120Hz 抚摸弹簧偏移、迸发粒子、声部音符发光强度与当前乐拍相位，供舞台高频渲染读取。
/// 【设计模式】不可变帧快照值对象（Transient Frame Snapshot）。
/// 【设计原则】单一职责原则（SRP），将高频物理动画状态与持久化存档聚合根彻底分离。
@immutable
class SanctuaryStageRuntimeFrame {
  /// 构造舞台瞬态交互帧快照。
  const SanctuaryStageRuntimeFrame({
    this.elapsedTimeSec = 0.0,
    this.beatPhase = 0.0,
    this.currentBpm = 88.0,
    this.lastBeatIndex = 0,
    this.petOffsets = const <KinSpecies, Offset>{},
    this.stemGlows = const <KinSpecies, double>{},
    this.particles = const <KinSpecies, List<PettingSparkParticle>>{},
  });

  /// 累计运行的连续动画时间（秒）。
  final double elapsedTimeSec;

  /// 当前音乐节拍归一化相位（0.0 到 1.0）。
  final double beatPhase;

  /// 当前合奏曲目的实时每分钟拍数（BPM）。
  final double currentBpm;

  /// 最近一次收到的全局乐拍计数索引。
  final int lastBeatIndex;

  /// 各灵宠台座当前的二维抚摸弹簧形变偏移（逻辑像素）。
  final Map<KinSpecies, Offset> petOffsets;

  /// 各灵宠声部最近触发音符后的瞬态光环亮度（0.0 到 1.0）。
  final Map<KinSpecies, double> stemGlows;

  /// 各灵宠台座上方漂浮的爱心与音符微粒列表。
  final Map<KinSpecies, List<PettingSparkParticle>> particles;

  /// 读取指定灵宠当前的抚摸弹簧偏移矢量。
  Offset petOffsetFor(KinSpecies species) =>
      petOffsets[species] ?? Offset.zero;

  /// 读取指定灵宠当前的声部发声光环强度。
  double stemGlowFor(KinSpecies species) => stemGlows[species] ?? 0.0;

  /// 读取指定灵宠当前的瞬态微粒只读列表。
  List<PettingSparkParticle> particlesFor(KinSpecies species) =>
      particles[species] ?? const <PettingSparkParticle>[];
}

/// 音律灵宠庇护所核心领域控制器。
///
/// 【职责说明】统筹 4 灵宠孵蛋、速度敏感抚摸弹簧物理（带防抖写盘）、6 料理烘焙与投喂、6 节点星图天赋、16 枚元素遗物锻造镶嵌、三阶进化仪式、局部可逆 Undo/Redo 历史栈、多声部 MIDI 混音及本地仓库持久化。
/// 【设计模式】中介者模式（Mediator）、命令模式接收者（Command Receiver）与观察者模式订阅端（Observer）。
/// 【设计原则】单一职责原则（SRP）、依赖倒置原则（DIP）与迪米特法则（LoD），仅依赖 `core` 与 `sensory_engine` 抽象契约，零战斗模块耦合。
class SanctuaryController extends StateNotifier<SanctuaryState>
    implements ISanctuaryCommandTarget {
  /// 构造庇护所核心控制器并自动同步初始声部通道与事件订阅。
  SanctuaryController({
    required ILocalVault vault,
    required IDomainEventBus eventBus,
    required CommandHistoryStack commandHistory,
    required MidiPlaybackController playbackController,
    required INativeSensoryBridge sensoryBridge,
    AudioLatencyProfile Function()? readLatencyProfile,
    SanctuaryState? initialState,
  })  : _vault = vault,
        _eventBus = eventBus,
        _commandHistory = commandHistory,
        _playbackController = playbackController,
        _sensoryBridge = sensoryBridge,
        _readLatencyProfile = readLatencyProfile,
        super(initialState ?? SanctuaryState.initial()) {
    _bindEventSubscriptions();
    _syncEnsembleChannels(state);
  }

  /// 庇护所默认加载的首曲多声部 SMF Type-1 曲目资源路径。
  static const String defaultEnsembleMidiAsset =
      'assets/midi/01_sunlit_glade.mid';

  /// 连续抚摸手势落盘防抖延迟窗口。
  static const Duration pettingPersistDebounceDuration =
      Duration(milliseconds: 180);

  /// 本地持久化仓库抽象依赖。
  final ILocalVault _vault;

  /// 领域事件广播总线依赖。
  final IDomainEventBus _eventBus;

  /// 可撤销命令历史栈依赖。
  final CommandHistoryStack _commandHistory;

  /// 多声部 MIDI 实时回放混音控制器依赖。
  final MidiPlaybackController _playbackController;

  /// 原生双端音频与触觉震动桥接依赖。
  final INativeSensoryBridge _sensoryBridge;

  /// 可选的实时声画与震动开关偏好读取回调。
  final AudioLatencyProfile Function()? _readLatencyProfile;

  /// 舞台高频物理与光环动画通知器（避免每帧抚摸回弹触发存档序列化）。
  final ValueNotifier<SanctuaryStageRuntimeFrame> runtimeFrame =
      ValueNotifier<SanctuaryStageRuntimeFrame>(
    const SanctuaryStageRuntimeFrame(),
  );

  /// 各灵宠弹簧偏移当前值映射。
  final Map<KinSpecies, Offset> _springOffsets = <KinSpecies, Offset>{};

  /// 各灵宠弹簧速度当前值映射。
  final Map<KinSpecies, Offset> _springVelocities = <KinSpecies, Offset>{};

  /// 各灵宠声部发光能量衰减映射。
  final Map<KinSpecies, double> _stemEnergies = <KinSpecies, double>{};

  /// 各灵宠台座活跃粒子列表映射。
  final Map<KinSpecies, List<PettingSparkParticle>> _activeParticles =
      <KinSpecies, List<PettingSparkParticle>>{};

  /// 乐拍事件订阅句柄。
  StreamSubscription<BeatTickEvent>? _beatSub;

  /// MIDI 声部音符事件订阅句柄。
  StreamSubscription<MidiStemNoteEvent>? _noteSub;

  /// 抚摸高频更新期间使用的延迟持久化防抖计时器。
  Timer? _persistDebounceTimer;

  /// 是否存在尚未刷入磁盘的防抖抚摸状态变更。
  bool _hasPendingDebouncedPersist = false;

  /// 单调递增逻辑事件时钟毫秒计数。
  int _logicalClockMs = 0;

  /// 累计粒子伪随机相位种子计数。
  int _particleSeed = 1;

  /// 控制器是否已被销毁。
  bool _disposed = false;

  /// 读取底层绑定的多声部 MIDI 回放控制器实例。
  MidiPlaybackController get playbackController => _playbackController;

  /// 读取底层绑定的命令撤销历史栈实例。
  CommandHistoryStack get commandHistory => _commandHistory;

  /// 当前是否已加载多声部合奏曲目（遵守迪米特法则供视图层直接查询）。
  bool get hasLoadedEnsembleSong => _playbackController.song != null;

  /// 当前合奏曲目的英文显示标题（遵守迪米特法则供顶栏直接展示）。
  String get currentSongTitle =>
      _playbackController.song?.title ?? 'Sunlit Glade';

  /// 当前是否存在可撤销的庇护所操作。
  bool get canUndo => _commandHistory.canUndo;

  /// 当前是否存在可重做的庇护所操作。
  bool get canRedo => _commandHistory.canRedo;

  /// 获取最近一条可撤销命令的英文描述标签。
  String? get lastUndoLabel => _commandHistory.undoLabels.isEmpty
      ? null
      : _commandHistory.undoLabels.last;

  /// 获取最近一条可重做命令的英文描述标签。
  String? get lastRedoLabel => _commandHistory.redoLabels.isEmpty
      ? null
      : _commandHistory.redoLabels.last;

  /// 当前合奏曲目是否正在实时播放推进。
  bool get isEnsemblePlaying => _playbackController.isPlaying;

  /// 当前是否存在尚未落盘的防抖抚摸写入任务。
  bool get hasPendingPersistence => _hasPendingDebouncedPersist;

  @override
  SanctuaryState get currentState => state;

  @override
  int nextEventTimestampMs() {
    _logicalClockMs += 16;
    return _logicalClockMs;
  }

  @override
  void emitDomainEvent(DomainEvent event) {
    _eventBus.publish(event);
  }

  @override
  void commitCommandState(SanctuaryState nextState) {
    if (_disposed) {
      return;
    }
    _cancelPersistDebounce();
    state = nextState;
    _syncEnsembleChannels(nextState);
    unawaited(persistToVault());
  }

  /// 从 `ILocalVault` 异步恢复持久化庇护所状态，若损坏或为空则安全回退至初始存档。
  Future<void> hydrateFromVault() async {
    _cancelPersistDebounce();
    final Map<String, Object?> fallbackJson = SanctuaryState.initial().toJson();
    final Map<String, Object?> stored = await _vault.readJson(
      SanctuaryState.vaultStorageKey,
      fallback: fallbackJson,
    );
    if (_disposed) {
      return;
    }
    final SanctuaryState hydrated = SanctuaryState.fromJson(stored);
    state = hydrated;
    _syncEnsembleChannels(hydrated);
  }

  /// 将当前庇护所聚合状态立即写入 `ILocalVault` 并清除挂起的防抖标记。
  Future<void> persistToVault() async {
    _cancelPersistDebounce();
    await _vault.writeJson(SanctuaryState.vaultStorageKey, state.toJson());
  }

  /// 在抚摸手势松手或测试断言前立即刷入所有挂起的防抖持久化状态。
  Future<void> flushPersistence() async {
    if (!_hasPendingDebouncedPersist && _persistDebounceTimer == null) {
      return;
    }
    await persistToVault();
  }

  /// 抚摸手势结束回调：立即取消防抖计时器并将最新亲密度/情绪状态写入磁盘。
  void commitPettingSession() {
    if (_disposed || !_hasPendingDebouncedPersist) {
      _cancelPersistDebounce();
      return;
    }
    unawaited(persistToVault());
  }

  /// 加载外部传入的 `MidiSongData` 作为庇护所活体多声部合奏曲目并同步静音/独奏矩阵。
  void loadEnsembleSong(
    MidiSongData song, {
    bool autoPlay = true,
  }) {
    _playbackController.loadSong(
      song,
      loop: true,
      autoPlay: autoPlay,
    );
    _syncEnsembleChannels(state);
    _publishRuntimeFrame(
      bpm: song.initialBpm,
      beatPhase: _playbackController.currentBeatSnapshot?.beatPhase ?? 0.0,
    );
  }

  /// 异步加载默认 `assets/midi/01_sunlit_glade.mid` 合奏曲目，资源不可用时自动降级内置四声部圣殿和弦曲谱。
  Future<MidiSongData> loadDefaultEnsembleSong({
    AssetBundle? bundle,
    bool autoPlay = true,
  }) async {
    MidiSongData resolvedSong;
    try {
      final AssetBundle effectiveBundle = bundle ?? rootBundle;
      final ByteData data =
          await effectiveBundle.load(defaultEnsembleMidiAsset);
      final Uint8List bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      resolvedSong = const SmfMidiParser().parse(bytes);
    } catch (_) {
      resolvedSong = buildFallbackEnsembleSong();
    }
    if (!_disposed) {
      loadEnsembleSong(resolvedSong, autoPlay: autoPlay);
    }
    return resolvedSong;
  }

  /// 构建内置四声部程序化庇护所曲目，用于离线无 AssetBundle 环境下的无损合奏降级。
  static MidiSongData buildFallbackEnsembleSong() {
    const int ppqn = 480;
    const List<int> harpPitches = <int>[60, 64, 67, 72, 67, 64, 62, 65];
    const List<int> flutePitches = <int>[72, 76, 79, 76];
    const List<int> chimePitches = <int>[84, 88, 91, 96];
    const List<int> drumPitches = <int>[36, 38, 36, 41];

    final List<MidiNote> notes = <MidiNote>[];
    for (int i = 0; i < harpPitches.length; i++) {
      notes.add(
        MidiNote(
          trackIndex: 1,
          channel: KinSpecies.lyra.midiChannel,
          pitch: harpPitches[i],
          velocity: 96,
          startTick: i * (ppqn ~/ 2),
          endTick: i * (ppqn ~/ 2) + (ppqn ~/ 3),
        ),
      );
    }
    for (int i = 0; i < flutePitches.length; i++) {
      notes.add(
        MidiNote(
          trackIndex: 2,
          channel: KinSpecies.vesper.midiChannel,
          pitch: flutePitches[i],
          velocity: 86,
          startTick: i * ppqn,
          endTick: i * ppqn + (ppqn * 3 ~/ 4),
        ),
      );
    }
    for (int i = 0; i < chimePitches.length; i++) {
      notes.add(
        MidiNote(
          trackIndex: 3,
          channel: KinSpecies.chime.midiChannel,
          pitch: chimePitches[i],
          velocity: 82,
          startTick: i * ppqn + (ppqn ~/ 2),
          endTick: i * ppqn + ppqn,
        ),
      );
    }
    for (int i = 0; i < drumPitches.length; i++) {
      notes.add(
        MidiNote(
          trackIndex: 4,
          channel: KinSpecies.taiko.midiChannel,
          pitch: drumPitches[i],
          velocity: 104,
          startTick: i * ppqn,
          endTick: i * ppqn + (ppqn ~/ 4),
        ),
      );
    }

    return MidiSongData(
      format: 1,
      ticksPerQuarterNote: ppqn,
      title: 'Sunlit Glade Ensemble',
      totalTicks: ppqn * 4,
      tracks: <MidiTrackData>[
        MidiTrackData(
          index: 0,
          name: 'Sunlit Glade Ensemble',
          notes: notes,
          programChanges: const <MidiProgramChangeEvent>[],
          endTick: ppqn * 4,
        ),
      ],
      notes: notes,
      tempoEvents: const <MidiTempoEvent>[
        MidiTempoEvent(tick: 0, microsecondsPerQuarter: 681818),
      ],
      timeSignatures: const <MidiTimeSignatureEvent>[
        MidiTimeSignatureEvent(tick: 0, numerator: 4, denominator: 4),
      ],
      markers: const <MidiMarkerEvent>[],
      programChanges: const <MidiProgramChangeEvent>[],
    );
  }

  /// 切换庇护所合奏播放与暂停状态。
  Future<void> toggleEnsemblePlayback() async {
    if (_playbackController.song == null) {
      loadEnsembleSong(buildFallbackEnsembleSong(), autoPlay: true);
      return;
    }
    if (_playbackController.isPlaying) {
      await _playbackController.pause();
    } else {
      await _playbackController.resume();
    }
    _publishRuntimeFrame();
  }

  /// 按帧推进 MIDI 合奏时间轴、抚摸胡克弹簧回弹与心形/音符粒子消散动画。
  void advanceFrame(double deltaMs) {
    if (_disposed || !deltaMs.isFinite || deltaMs <= 0.0) {
      return;
    }
    final double clampedMs = deltaMs.clamp(0.5, 100.0);
    _logicalClockMs += clampedMs.round();
    _playbackController.update(clampedMs);
    _stepSpringAndParticles(clampedMs / 1000.0);
  }

  /// 切换当前舞台聚焦查看与默认出战的音律灵宠。
  void selectSpecies(KinSpecies species) {
    if (state.selectedSpecies == species) {
      return;
    }
    _triggerUiHaptic(HapticPatternId.uiTap, intensity: 0.45);
    commitCommandState(state.copyWith(selectedSpecies: species));
  }

  /// 消耗共鸣碎片孵化唤醒尚未解锁的灵宠蛋体，并立即将其声部接入活体合奏。
  bool hatchCompanion(KinSpecies species) {
    final KinCompanionState target = state.companionOf(species);
    if (target.unlocked) {
      return false;
    }
    final int cost = SanctuaryCatalog.hatchCostFor(species);
    if (state.resonanceShards < cost) {
      return false;
    }

    final KinCompanionState hatched = target.copyWith(
      unlocked: true,
      affection: 30,
      happiness: 80,
      mood: KinMood.harmonious,
      mutedInEnsemble: false,
    );
    commitCommandState(
      state.withCompanion(hatched).copyWith(
            selectedSpecies: species,
            resonanceShards: state.resonanceShards - cost,
          ),
    );
    _stemEnergies[species] = 1.0;
    _spawnBurstParticles(species, count: 6);
    _publishRuntimeFrame();
    _triggerUiHaptic(HapticPatternId.evolutionChime, intensity: 0.9);
    return true;
  }

  /// 切换单只已解锁灵宠在活体合奏混音器中的静音（Mute）开关。
  bool toggleCompanionMute(KinSpecies species) {
    final KinCompanionState kin = state.companionOf(species);
    if (!kin.unlocked) {
      return false;
    }
    final bool nextMuted = !kin.mutedInEnsemble;
    final bool clearSolo = nextMuted && state.soloSpecies == species;
    commitCommandState(
      state.withCompanion(kin.copyWith(mutedInEnsemble: nextMuted)).copyWith(
            clearSoloSpecies: clearSolo,
          ),
    );
    _triggerUiHaptic(HapticPatternId.uiTap, intensity: 0.4);
    return true;
  }

  /// 切换单只已解锁灵宠在活体合奏混音器中的独奏（Solo）焦点。
  bool toggleCompanionSolo(KinSpecies species) {
    final KinCompanionState kin = state.companionOf(species);
    if (!kin.unlocked) {
      return false;
    }
    final bool disablingSolo = state.soloSpecies == species;
    final KinCompanionState unmutedKin =
        disablingSolo ? kin : kin.copyWith(mutedInEnsemble: false);
    commitCommandState(
      state.withCompanion(unmutedKin).copyWith(
            soloSpecies: disablingSolo ? null : species,
            clearSoloSpecies: disablingSolo,
          ),
    );
    _triggerUiHaptic(HapticPatternId.uiTap, intensity: 0.55);
    return true;
  }

  /// 判断指定灵宠的乐器声部在当前合奏混音状态下是否实际可听。
  bool isSpeciesAudible(KinSpecies species) {
    final KinCompanionState kin = state.companionOf(species);
    if (!kin.unlocked) {
      return false;
    }
    return _playbackController.isChannelAudible(species.midiChannel);
  }

  /// 处理在灵宠台座上的速度敏感抚摸手势（内存即时更新 + 防抖写盘；震动统一交由 `KinPettedEvent` 观察者分发避免双震）。
  bool petCompanion({
    required KinSpecies species,
    required Offset delta,
    double elapsedMs = 16.6,
  }) {
    if (_disposed) {
      return false;
    }
    final KinCompanionState kin = state.companionOf(species);
    if (!kin.unlocked || delta.distance <= 0.2) {
      return false;
    }

    final double safeSeconds = math.max(0.004, elapsedMs / 1000.0);
    final double strokeVelocity =
        (delta.distance / safeSeconds).clamp(20.0, 3200.0);

    final int affectionGain;
    final int happinessGain;
    if (strokeVelocity >= 140.0 && strokeVelocity <= 1600.0) {
      affectionGain = 4;
      happinessGain = 6;
    } else if (strokeVelocity < 140.0) {
      affectionGain = 2;
      happinessGain = 3;
    } else {
      affectionGain = 3;
      happinessGain = 4;
    }

    final KinMood nextMood = switch (kin.mood) {
      KinMood.restless => KinMood.playful,
      KinMood.focused => KinMood.playful,
      KinMood.playful => KinMood.harmonious,
      KinMood.harmonious => KinMood.harmonious,
    };

    final KinCompanionState updatedKin = kin.copyWith(
      affection: (kin.affection + affectionGain).clamp(0, 100),
      happiness: (kin.happiness + happinessGain).clamp(0, 100),
      mood: nextMood,
    );

    final Offset currentOffset = _springOffsets[species] ?? Offset.zero;
    final Offset targetImpulse = currentOffset + delta * 0.55;
    const double maxRadius = 28.0;
    final Offset clampedOffset = targetImpulse.distance > maxRadius
        ? Offset.fromDirection(targetImpulse.direction, maxRadius)
        : targetImpulse;
    _springOffsets[species] = clampedOffset;
    _springVelocities[species] = (_springVelocities[species] ?? Offset.zero) +
        (delta / safeSeconds) * 0.12;
    _stemEnergies[species] = 0.92;
    _spawnBurstParticles(species, count: 3, dragDirection: delta);
    _publishRuntimeFrame();

    state = state.withCompanion(updatedKin);
    _scheduleDebouncedPersist();

    _eventBus.publish(
      KinPettedEvent(
        timestampMs: nextEventTimestampMs(),
        species: species,
        strokeVelocity: double.parse(strokeVelocity.toStringAsFixed(2)),
        affectionGain: affectionGain,
      ),
    );
    return true;
  }

  /// 在料理厨房消耗配方食材烘焙 1 份指定料理。
  bool bakeTreat(String treatId) {
    final TreatDefinition? treat = SanctuaryCatalog.findTreat(treatId);
    if (treat == null || !state.canBakeTreat(treat)) {
      return false;
    }

    final Map<SanctuaryIngredient, int> nextIngredients =
        Map<SanctuaryIngredient, int>.from(state.ingredientInventory);
    for (final MapEntry<SanctuaryIngredient, int> req in treat.recipe.entries) {
      nextIngredients[req.key] =
          math.max(0, (nextIngredients[req.key] ?? 0) - req.value);
    }

    final Map<String, int> nextTreats =
        Map<String, int>.from(state.treatInventory);
    nextTreats[treat.id] = state.treatCount(treat.id) + 1;

    commitCommandState(
      state.copyWith(
        ingredientInventory: nextIngredients,
        treatInventory: nextTreats,
      ),
    );
    _triggerUiHaptic(HapticPatternId.uiTap, intensity: 0.65);
    return true;
  }

  /// 消耗少量共鸣碎片从温室花园采收全套四种基础烘焙食材各 2 份。
  bool harvestGardenIngredients({int shardCost = 20}) {
    if (shardCost < 0 || state.resonanceShards < shardCost) {
      return false;
    }
    final Map<SanctuaryIngredient, int> nextIngredients =
        Map<SanctuaryIngredient, int>.from(state.ingredientInventory);
    for (final SanctuaryIngredient ing in SanctuaryIngredient.values) {
      nextIngredients[ing] = (nextIngredients[ing] ?? 0) + 2;
    }
    commitCommandState(
      state.copyWith(
        resonanceShards: state.resonanceShards - shardCost,
        ingredientInventory: nextIngredients,
      ),
    );
    _triggerUiHaptic(HapticPatternId.uiTap, intensity: 0.5);
    return true;
  }

  /// 通过局部可逆的 `FeedKinCommand` 向目标灵宠投喂 1 份料理并压入历史栈（音震反馈由 `KinFedEvent` / `KinEvolvedEvent` 统一驱动）。
  bool feedCompanion({
    KinSpecies? species,
    required String treatId,
  }) {
    final KinSpecies targetSpecies = species ?? state.selectedSpecies;
    final TreatDefinition? treat = SanctuaryCatalog.findTreat(treatId);
    final KinCompanionState kin = state.companionOf(targetSpecies);
    if (treat == null || !kin.unlocked || state.treatCount(treatId) <= 0) {
      return false;
    }

    final FeedKinCommand command = FeedKinCommand(
      target: this,
      species: targetSpecies,
      treatId: treatId,
    );
    _commandHistory.executeAndPush(command);

    _spawnBurstParticles(targetSpecies, count: 4);
    _publishRuntimeFrame();
    return command.didApply;
  }

  /// 校验指定灵宠的天赋节点当前是否满足前置节点与碎片余额条件。
  bool canUnlockTrait({
    required KinSpecies species,
    required String traitId,
  }) {
    final TraitNodeDefinition? node = SanctuaryCatalog.findTrait(traitId);
    if (node == null || node.species != species) {
      return false;
    }
    final KinCompanionState kin = state.companionOf(species);
    if (!kin.unlocked || kin.unlockedTraitIds.contains(traitId)) {
      return false;
    }
    if (state.resonanceShards < node.shardCost) {
      return false;
    }
    for (final String req in node.prerequisiteIds) {
      if (!kin.unlockedTraitIds.contains(req)) {
        return false;
      }
    }
    return true;
  }

  /// 通过局部可逆的 `UnlockTraitCommand` 激活星图天赋节点并压入 `CommandHistoryStack`。
  bool unlockTrait({
    KinSpecies? species,
    required String traitId,
  }) {
    final KinSpecies targetSpecies = species ?? state.selectedSpecies;
    if (!canUnlockTrait(species: targetSpecies, traitId: traitId)) {
      return false;
    }
    final UnlockTraitCommand command = UnlockTraitCommand(
      target: this,
      species: targetSpecies,
      traitId: traitId,
    );
    _commandHistory.executeAndPush(command);
    _triggerUiHaptic(HapticPatternId.perfectHit, intensity: 0.75);
    return command.didApply;
  }

  /// 在遗物熔炉中消耗共鸣碎片锻造解锁一枚新元素遗物。
  bool forgeRelic(String relicId) {
    final RelicDefinition? relic = SanctuaryCatalog.findRelic(relicId);
    if (relic == null || state.forgedRelicIds.contains(relicId)) {
      return false;
    }
    if (state.resonanceShards < relic.forgeCostShards) {
      return false;
    }
    final Set<String> nextForged = Set<String>.from(state.forgedRelicIds)
      ..add(relicId);
    commitCommandState(
      state.copyWith(
        resonanceShards: state.resonanceShards - relic.forgeCostShards,
        forgedRelicIds: nextForged,
      ),
    );
    _triggerUiHaptic(HapticPatternId.evolutionChime, intensity: 0.85);
    return true;
  }

  /// 通过局部可逆的 `EquipRelicCommand` 为目标灵宠镶嵌已锻造遗物（预先过滤同槽位重复镶嵌空操作，绝不污染历史栈）。
  bool equipRelic({
    KinSpecies? species,
    required String relicId,
    int? slotIndex,
  }) {
    final KinSpecies targetSpecies = species ?? state.selectedSpecies;
    if (!state.forgedRelicIds.contains(relicId)) {
      return false;
    }
    if (!EquipRelicCommand.wouldMutateSlots(
      state,
      species: targetSpecies,
      relicId: relicId,
      slotIndex: slotIndex,
    )) {
      return false;
    }

    final EquipRelicCommand command = EquipRelicCommand(
      target: this,
      species: targetSpecies,
      relicId: relicId,
      slotIndex: slotIndex,
    );
    _commandHistory.executeAndPush(command);
    _triggerUiHaptic(HapticPatternId.uiTap, intensity: 0.6);
    return command.didApply;
  }

  /// 通过局部可逆的 `EquipRelicCommand` 卸下目标灵宠指定槽位上的遗物。
  bool unequipRelic({
    KinSpecies? species,
    required int slotIndex,
  }) {
    final KinSpecies targetSpecies = species ?? state.selectedSpecies;
    if (!EquipRelicCommand.wouldMutateSlots(
      state,
      species: targetSpecies,
      slotIndex: slotIndex,
    )) {
      return false;
    }
    final EquipRelicCommand command = EquipRelicCommand(
      target: this,
      species: targetSpecies,
      slotIndex: slotIndex,
    );
    _commandHistory.executeAndPush(command);
    _triggerUiHaptic(HapticPatternId.uiTap, intensity: 0.5);
    return command.didApply;
  }

  /// 通过局部可逆的 `RenameKinCommand` 更新已孵化目标灵宠的英文昵称并压入 `CommandHistoryStack`。
  bool renameCompanion({
    KinSpecies? species,
    required String newName,
  }) {
    final KinSpecies targetSpecies = species ?? state.selectedSpecies;
    final KinCompanionState kin = state.companionOf(targetSpecies);
    if (!kin.unlocked) {
      return false;
    }
    final RenameKinCommand command = RenameKinCommand(
      target: this,
      species: targetSpecies,
      newName: newName,
    );
    if (kin.customName == command.newName) {
      return false;
    }
    _commandHistory.executeAndPush(command);
    _triggerUiHaptic(HapticPatternId.uiTap, intensity: 0.45);
    return command.didApply;
  }

  /// 撤销最近一条庇护所可逆命令并同步更新界面与持久化存储。
  bool undoLastCommand() {
    final bool ok = _commandHistory.undo();
    if (ok) {
      state = state.copyWith();
      _triggerUiHaptic(HapticPatternId.uiTap, intensity: 0.5);
    }
    return ok;
  }

  /// 重做最近一条被撤销的庇护所命令并同步更新界面与持久化存储。
  bool redoLastCommand() {
    final bool ok = _commandHistory.redo();
    if (ok) {
      state = state.copyWith();
      _triggerUiHaptic(HapticPatternId.uiTap, intensity: 0.5);
    }
    return ok;
  }

  /// 关闭并确认当前挂起的三阶进化庆典仪式浮层。
  void dismissEvolutionCeremony() {
    if (state.pendingCeremony == null) {
      return;
    }
    commitCommandState(state.copyWith(clearPendingCeremony: true));
  }

  /// 发放指定数量的共鸣碎片（供战役结算、成就领奖或测试注入调用）。
  void grantShards(int amount) {
    if (amount <= 0) {
      return;
    }
    commitCommandState(
      state.copyWith(resonanceShards: state.resonanceShards + amount),
    );
  }

  /// 发放烘焙食材礼包（供章节掉落或测试注入调用）。
  void grantIngredients(Map<SanctuaryIngredient, int> bundle) {
    if (bundle.isEmpty) {
      return;
    }
    final Map<SanctuaryIngredient, int> next =
        Map<SanctuaryIngredient, int>.from(state.ingredientInventory);
    bundle.forEach((SanctuaryIngredient key, int count) {
      if (count > 0) {
        next[key] = (next[key] ?? 0) + count;
      }
    });
    commitCommandState(state.copyWith(ingredientInventory: next));
  }

  /// 导出当前选中（或指定）灵宠的纯值对象战斗增益快照。
  SanctuaryCombatBonus exportCombatBonus({KinSpecies? primarySpecies}) {
    return state.computeCombatBonus(primarySpecies: primarySpecies);
  }

  /// 按玩家无障碍与触觉偏好开关安全触发纯 UI 操作震动（`hapticsEnabled == false` 时严格零调用）。
  void _triggerUiHaptic(
    HapticPatternId pattern, {
    double intensity = 0.5,
  }) {
    final bool enabled = _readLatencyProfile?.call().hapticsEnabled ?? true;
    if (!enabled) {
      return;
    }
    unawaited(
      _sensoryBridge.triggerHaptic(
        pattern: pattern,
        intensity: intensity,
      ),
    );
  }

  /// 启动或重置连续抚摸期间的防抖磁盘写入计时器。
  void _scheduleDebouncedPersist() {
    _hasPendingDebouncedPersist = true;
    _persistDebounceTimer?.cancel();
    _persistDebounceTimer = Timer(pettingPersistDebounceDuration, () {
      _persistDebounceTimer = null;
      if (_disposed || !_hasPendingDebouncedPersist) {
        return;
      }
      _hasPendingDebouncedPersist = false;
      unawaited(
        _vault.writeJson(SanctuaryState.vaultStorageKey, state.toJson()),
      );
    });
  }

  /// 取消当前未到期的防抖写盘计时器并重置待刷盘标记。
  void _cancelPersistDebounce() {
    _persistDebounceTimer?.cancel();
    _persistDebounceTimer = null;
    _hasPendingDebouncedPersist = false;
  }

  /// 订阅领域事件总线的乐拍滴答与声部音符事件以驱动台座同步脉动。
  void _bindEventSubscriptions() {
    _beatSub = _eventBus.on<BeatTickEvent>().listen((BeatTickEvent event) {
      if (_disposed) {
        return;
      }
      _publishRuntimeFrame(
        bpm: event.bpm,
        beatIndex: event.beatIndex,
        beatPhase: 0.0,
      );
    });

    _noteSub =
        _eventBus.on<MidiStemNoteEvent>().listen((MidiStemNoteEvent event) {
      if (_disposed) {
        return;
      }
      for (final KinSpecies species in KinSpecies.values) {
        if (species.midiChannel == event.channel) {
          final double velocityRatio = (event.velocity / 127.0).clamp(0.3, 1.0);
          _stemEnergies[species] = velocityRatio;
          _publishRuntimeFrame();
          break;
        }
      }
    });
  }

  /// 将庇护所四灵宠的解锁状态、单声部静音与独奏焦点同步下发至 `MidiPlaybackController`。
  void _syncEnsembleChannels(SanctuaryState current) {
    for (final KinSpecies species in KinSpecies.values) {
      final KinCompanionState kin = current.companionOf(species);
      final bool shouldMute = !kin.unlocked || kin.mutedInEnsemble;
      _playbackController.setChannelMuted(species.midiChannel, shouldMute);
    }

    final KinSpecies? solo = current.soloSpecies;
    if (solo != null && current.companionOf(solo).unlocked) {
      _playbackController.setSoloChannel(solo.midiChannel);
    } else {
      _playbackController.setSoloChannel(null);
    }
  }

  /// 在目标灵宠台座生成一组向上飘散的羁绊心形与八分音符粒子。
  void _spawnBurstParticles(
    KinSpecies species, {
    required int count,
    Offset dragDirection = Offset.zero,
  }) {
    final List<PettingSparkParticle> list = List<PettingSparkParticle>.from(
      _activeParticles[species] ?? const <PettingSparkParticle>[],
    );
    for (int i = 0; i < count; i++) {
      _particleSeed += 1;
      final double angle =
          -math.pi * 0.5 + math.sin(_particleSeed * 1.93) * 0.85;
      final double speed = 34.0 + (_particleSeed % 5) * 11.0;
      final Offset baseVel = Offset(
        math.cos(angle) * speed + dragDirection.dx * 0.45,
        math.sin(angle) * speed - 18.0,
      );
      final Offset spawnOffset = Offset(
        math.cos(_particleSeed * 2.7) * 18.0,
        -12.0 + math.sin(_particleSeed * 1.4) * 10.0,
      );
      list.add(
        PettingSparkParticle(
          position: spawnOffset,
          velocity: baseVel,
          progress: 0.0,
          isHeart: (_particleSeed % 2) == 0,
        ),
      );
    }
    if (list.length > 18) {
      list.removeRange(0, list.length - 18);
    }
    _activeParticles[species] = list;
  }

  /// 推进欠阻尼弹簧收敛、声部光环衰减与粒子轨迹。
  void _stepSpringAndParticles(double dtSec) {
    const double stiffness = 145.0;
    const double damping = 14.5;

    for (final KinSpecies species in KinSpecies.values) {
      final Offset pos = _springOffsets[species] ?? Offset.zero;
      final Offset vel = _springVelocities[species] ?? Offset.zero;
      if (pos.distanceSquared > 0.01 || vel.distanceSquared > 0.01) {
        final Offset accel = -pos * stiffness - vel * damping;
        final Offset nextVel = vel + accel * dtSec;
        final Offset nextPos = pos + nextVel * dtSec;
        if (nextPos.distance < 0.15 && nextVel.distance < 0.6) {
          _springOffsets[species] = Offset.zero;
          _springVelocities[species] = Offset.zero;
        } else {
          _springOffsets[species] = nextPos;
          _springVelocities[species] = nextVel;
        }
      }

      final double energy = _stemEnergies[species] ?? 0.0;
      if (energy > 0.0) {
        final double nextEnergy = math.max(0.0, energy - dtSec * 1.85);
        _stemEnergies[species] = nextEnergy;
      }

      final List<PettingSparkParticle>? currentParticles =
          _activeParticles[species];
      if (currentParticles != null && currentParticles.isNotEmpty) {
        final List<PettingSparkParticle> alive = <PettingSparkParticle>[];
        for (final PettingSparkParticle p in currentParticles) {
          final double nextProgress = p.progress + dtSec * 1.25;
          if (nextProgress < 1.0) {
            alive.add(
              PettingSparkParticle(
                position: p.position + p.velocity * dtSec,
                velocity: Offset(
                  p.velocity.dx * 0.96,
                  p.velocity.dy - 8.0 * dtSec,
                ),
                progress: nextProgress,
                isHeart: p.isHeart,
              ),
            );
          }
        }
        _activeParticles[species] = alive;
      }
    }

    final SanctuaryStageRuntimeFrame prev = runtimeFrame.value;
    final BeatClockSnapshot? beatSnap = _playbackController.currentBeatSnapshot;
    final double nextTime = prev.elapsedTimeSec + dtSec;
    final double fallbackPhase =
        ((nextTime * (prev.currentBpm / 60.0)) % 1.0).clamp(0.0, 0.9999);
    _publishRuntimeFrame(
      elapsedTimeSec: nextTime,
      beatPhase: beatSnap?.beatPhase ?? fallbackPhase,
      bpm: beatSnap?.effectiveBpm ?? prev.currentBpm,
      beatIndex: beatSnap?.beatIndex ?? prev.lastBeatIndex,
    );
  }

  /// 组装并广播最新的舞台高频运行帧快照。
  void _publishRuntimeFrame({
    double? elapsedTimeSec,
    double? beatPhase,
    double? bpm,
    int? beatIndex,
  }) {
    if (_disposed) {
      return;
    }
    final SanctuaryStageRuntimeFrame prev = runtimeFrame.value;
    runtimeFrame.value = SanctuaryStageRuntimeFrame(
      elapsedTimeSec: elapsedTimeSec ?? prev.elapsedTimeSec,
      beatPhase: beatPhase ?? prev.beatPhase,
      currentBpm: bpm ?? prev.currentBpm,
      lastBeatIndex: beatIndex ?? prev.lastBeatIndex,
      petOffsets: Map<KinSpecies, Offset>.unmodifiable(_springOffsets),
      stemGlows: Map<KinSpecies, double>.unmodifiable(_stemEnergies),
      particles: <KinSpecies, List<PettingSparkParticle>>{
        for (final MapEntry<KinSpecies, List<PettingSparkParticle>> e
            in _activeParticles.entries)
          e.key: List<PettingSparkParticle>.unmodifiable(e.value),
      },
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelPersistDebounce();
    unawaited(_beatSub?.cancel());
    unawaited(_noteSub?.cancel());
    runtimeFrame.dispose();
    super.dispose();
  }
}

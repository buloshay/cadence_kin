import 'dart:async';
import 'dart:math' as math;

import '../../core/core.dart';
import '../channels/native_sensory_bridge.dart';
import '../midi/midi_engine.dart';
import '../strategies/sensory_material_strategy.dart';

/// 预计算的毫秒级待调度 MIDI 音符内部条目。
class _ScheduledMidiNote {
  /// 构造预计算好曲目起止毫秒位置的内部调度音符。
  const _ScheduledMidiNote({
    required this.note,
    required this.startMs,
    required this.durationMs,
  });

  /// 原始解析得到的不可变 MIDI 音符对象。
  final MidiNote note;

  /// 经 `TempoMap` 换算后的音符起始毫秒位置。
  final double startMs;

  /// 经 `TempoMap` 换算后的音符持续毫秒时长（不小于 1ms）。
  final double durationMs;
}

/// 支持实时单声部静音与独奏的多声部 MIDI 回放调度控制器。
///
/// 【职责说明】驱动 `MidiSongData` 与 `BeatClock` 按帧推进与无缝循环，实时过滤 Live Ensemble Mixer 静音/独奏通道，并向 `IDomainEventBus` 与 `INativeSensoryBridge` 同步派发节拍与音符。
/// 【设计模式】中介者模式（Mediator）结合时间轴游标调度器（Timeline Cursor Scheduler）。
/// 【设计原则】单一职责原则（SRP）与依赖倒置原则（DIP），统一协调庇护所活体乐团合奏与战斗关卡配乐回放。
class MidiPlaybackController {
  /// 构造多声部 MIDI 回放控制器并注入事件总线、感官桥接与材质策略表。
  MidiPlaybackController({
    required IDomainEventBus eventBus,
    required INativeSensoryBridge sensoryBridge,
    SensoryMaterialRegistry? materialRegistry,
    AudioLatencyProfile? latencyProfile,
    this.loop = true,
    MidiSongData? initialSong,
    BeatClock? initialBeatClock,
  })  : _eventBus = eventBus,
        _sensoryBridge = sensoryBridge,
        _materialRegistry = materialRegistry ?? SensoryMaterialRegistry(),
        _latencyProfile = latencyProfile ?? AudioLatencyProfile.defaults {
    if (initialSong != null) {
      loadSong(
        initialSong,
        loop: loop,
        beatClock: initialBeatClock,
      );
    }
  }

  /// 领域事件广播总线引用。
  final IDomainEventBus _eventBus;

  /// 原生双端音频与触觉桥接引用。
  final INativeSensoryBridge _sensoryBridge;

  /// 音色材质策略注册表引用。
  final SensoryMaterialRegistry _materialRegistry;

  /// 当前处于静音状态的 MIDI 通道集合。
  final Set<int> _mutedChannels = <int>{};

  /// 按起始时间升序排列的预计算曲目音符时间表。
  final List<_ScheduledMidiNote> _scheduledNotes = <_ScheduledMidiNote>[];

  /// 当前生效的声画延迟与变速配置。
  AudioLatencyProfile _latencyProfile;

  /// 当前加载的 SMF MIDI 乐曲数据模型。
  MidiSongData? _song;

  /// 当前曲目的曲速与拍号时序映射表。
  TempoMap? _tempoMap;

  /// 当前曲目绑定的节拍时钟实例。
  BeatClock? _beatClock;

  /// 当前独奏通道编号，为空表示未开启独奏过滤。
  int? _soloChannel;

  /// 是否在曲目播放至末尾时自动无缝循环回绕。
  bool loop;

  /// 当前回放调度器是否处于推进激活状态。
  bool _isPlaying = false;

  /// 当前曲目内部合成音频播放位置（毫秒）。
  double _currentSongMs = 0.0;

  /// 当前加载曲目的总持续毫秒长度。
  double _songDurationMs = 0.0;

  /// 单调递增的逻辑时钟毫秒累计值，用于生成领域事件时间戳。
  double _logicalClockMs = 0.0;

  /// 指向下一颗待触发音符的有序游标索引。
  int _nextNoteCursor = 0;

  /// 当前曲目已完成自动循环回绕的累计次数。
  int _loopCount = 0;

  /// 获取当前加载的乐曲模型，未加载时为空值。
  MidiSongData? get song => _song;

  /// 获取当前曲目的曲速与拍号时序映射表，未加载时为空值。
  TempoMap? get tempoMap => _tempoMap;

  /// 获取当前曲目关联的节拍时钟，未加载时为空值。
  BeatClock? get beatClock => _beatClock;

  /// 获取回放器当前是否正在推进播放。
  bool get isPlaying => _isPlaying;

  /// 获取当前曲目播放头所在的毫秒位置。
  double get currentSongMs => _currentSongMs;

  /// 获取当前加载曲目的总时长（毫秒）。
  double get songDurationMs => _songDurationMs;

  /// 获取当前已完成的循环回绕次数。
  int get loopCount => _loopCount;

  /// 获取当前所有被标记静音的 MIDI 通道只读集合。
  Set<int> get mutedChannels => Set<int>.unmodifiable(_mutedChannels);

  /// 获取当前处于独奏状态的 MIDI 通道编号，未独奏时为空值。
  int? get soloChannel => _soloChannel;

  /// 采样当前播放时刻经声画延迟偏移校准后的节拍时钟快照，未加载曲目时返回空值。
  BeatClockSnapshot? get currentBeatSnapshot {
    final BeatClock? clock = _beatClock;
    if (clock == null) {
      return null;
    }
    return clock.sample(_songMsToClockRawMs(_currentSongMs));
  }

  /// 切断残留音符后加载一首新的 `MidiSongData` 并预计算毫秒音符时间表。
  void loadSong(
    MidiSongData song, {
    bool? loop,
    BeatClock? beatClock,
    bool autoPlay = true,
  }) {
    unawaited(_sensoryBridge.stopAll());
    if (loop != null) {
      this.loop = loop;
    }
    _song = song;
    final TempoMap resolvedMap = beatClock?.tempoMap ?? TempoMap.fromSong(song);
    _tempoMap = resolvedMap;
    final BeatClock resolvedClock = beatClock ??
        BeatClock(
          tempoMap: resolvedMap,
          latencyProfile: _latencyProfile,
        );
    resolvedClock.applyProfile(_latencyProfile);
    resolvedClock.reset();
    _beatClock = resolvedClock;

    _scheduledNotes.clear();
    double maxNoteEndMs = 0.0;
    for (final MidiNote note in song.notes) {
      final double startMs = resolvedMap.tickToMs(note.startTick);
      final double endMs = resolvedMap.tickToMs(note.endTick);
      final double durationMs = math.max(1.0, endMs - startMs);
      if (endMs > maxNoteEndMs) {
        maxNoteEndMs = endMs;
      }
      _scheduledNotes.add(
        _ScheduledMidiNote(
          note: note,
          startMs: startMs,
          durationMs: durationMs,
        ),
      );
    }

    _scheduledNotes.sort((_ScheduledMidiNote a, _ScheduledMidiNote b) {
      final int byTime = a.startMs.compareTo(b.startMs);
      if (byTime != 0) {
        return byTime;
      }
      final int byChannel = a.note.channel.compareTo(b.note.channel);
      if (byChannel != 0) {
        return byChannel;
      }
      return a.note.pitch.compareTo(b.note.pitch);
    });

    _songDurationMs = math.max(resolvedMap.totalDurationMs, maxNoteEndMs);
    _currentSongMs = 0.0;
    _nextNoteCursor = 0;
    _loopCount = 0;
    _isPlaying = autoPlay;
    if (autoPlay) {
      unawaited(_sensoryBridge.resume());
    }
  }

  /// 启动或恢复曲目播放并唤醒原生音频会话，若非循环曲目已播完则自动回到起点重播。
  void play() {
    if (_song == null) {
      return;
    }
    if (!loop && _songDurationMs > 0.0 && _currentSongMs >= _songDurationMs) {
      seekToMs(0.0);
    }
    _isPlaying = true;
    unawaited(_sensoryBridge.resume());
  }

  /// 暂停时间轴推进并通知原生音频会话挂起。
  Future<void> pause() async {
    _isPlaying = false;
    await _sensoryBridge.pause();
  }

  /// 恢复时间轴推进并通知原生音频会话继续输出。
  Future<void> resume() async {
    if (_song != null) {
      _isPlaying = true;
    }
    await _sensoryBridge.resume();
  }

  /// 停止回放、重置游标至曲首并通知原生合成器切断所有残留发声。
  Future<void> stop() async {
    _isPlaying = false;
    seekToMs(0.0);
    await _sensoryBridge.stopAll();
  }

  /// 同步应用最新声画延迟与变速配置至内部节拍时钟。
  void applyLatencyProfile(AudioLatencyProfile profile) {
    _latencyProfile = profile;
    _beatClock?.applyProfile(profile);
  }

  /// 设置指定 MIDI 声部通道的静音开关状态。
  void setChannelMuted(int ch, bool muted) {
    final int clampedChannel = ch.clamp(0, 15);
    if (muted) {
      _mutedChannels.add(clampedChannel);
    } else {
      _mutedChannels.remove(clampedChannel);
    }
  }

  /// 设置独奏 MIDI 声部通道，传入空值解除独奏并恢复常规静音矩阵。
  void setSoloChannel(int? ch) {
    _soloChannel = ch?.clamp(0, 15);
  }

  /// 判定指定 MIDI 通道在当前 Live Ensemble Mixer 静音/独奏规则下是否可发声。
  bool isChannelAudible(int ch) {
    final int clampedChannel = ch.clamp(0, 15);
    final int? activeSolo = _soloChannel;
    if (activeSolo != null) {
      return clampedChannel == activeSolo;
    }
    return !_mutedChannels.contains(clampedChannel);
  }

  /// 将播放头精确跳转至目标曲目毫秒位置并对齐音符与拍点游标。
  void seekToMs(double songMs) {
    if (!songMs.isFinite) {
      return;
    }
    if (_song == null || _beatClock == null) {
      _currentSongMs = math.max(0.0, songMs);
      return;
    }
    final double clampedMs = songMs.clamp(0.0, _songDurationMs);
    _currentSongMs = clampedMs;
    _nextNoteCursor = _lowerBoundNoteIndex(clampedMs);

    _beatClock!.reset();
    if (clampedMs > 1e-4) {
      _beatClock!.advance(_songMsToClockRawMs(clampedMs - 1e-4));
    }
  }

  /// 按真实帧间隔毫秒数推进曲目时间轴，拦截非有限时间增量并触发跨过窗口的节拍与音符。
  void update(double deltaMs) {
    if (!deltaMs.isFinite || deltaMs <= 0.0) {
      return;
    }
    if (!_isPlaying || _song == null || _beatClock == null) {
      return;
    }

    _logicalClockMs += deltaMs;
    final double tempoScale = _beatClock!.tempoScale;
    double remainingSongDeltaMs = deltaMs * tempoScale;

    if (_songDurationMs <= 0.0) {
      _emitWindowUpTo(0.0);
      if (!loop) {
        _isPlaying = false;
      }
      return;
    }

    while (remainingSongDeltaMs > 0.0) {
      final double remainingInLoopMs = _songDurationMs - _currentSongMs;
      if (remainingSongDeltaMs < remainingInLoopMs) {
        _currentSongMs += remainingSongDeltaMs;
        remainingSongDeltaMs = 0.0;
        _emitWindowUpTo(_currentSongMs);
      } else {
        _currentSongMs = _songDurationMs;
        remainingSongDeltaMs -= remainingInLoopMs;
        _emitWindowUpTo(_songDurationMs);

        if (loop) {
          _loopCount += 1;
          _currentSongMs = 0.0;
          _nextNoteCursor = 0;
          _beatClock!.reset();
          if (remainingSongDeltaMs <= 1e-9) {
            break;
          }
        } else {
          _isPlaying = false;
          remainingSongDeltaMs = 0.0;
          break;
        }
      }
    }
  }

  /// 派发直至目标曲目毫秒位置前尚未发射的全部节拍事件（跳过循环接缝重复尾拍）与可听声部音符。
  void _emitWindowUpTo(double targetSongMs) {
    final BeatClock? clock = _beatClock;
    if (clock == null) {
      return;
    }

    final int eventTimestampMs = _logicalClockMs.round();
    final List<BeatPoint> crossedBeats = clock.advance(
      _songMsToClockRawMs(targetSongMs),
    );
    for (final BeatPoint beat in crossedBeats) {
      if (_songDurationMs > 0.0 && beat.timeMs >= _songDurationMs - 1e-6) {
        continue;
      }
      _eventBus.publish(
        BeatTickEvent(
          timestampMs: eventTimestampMs,
          beatIndex: beat.beatIndex,
          barIndex: beat.barIndex,
          beatInBar: beat.beatInBar,
          bpm: beat.bpm,
          songTimeMs: beat.timeMs,
        ),
      );
    }

    while (_nextNoteCursor < _scheduledNotes.length &&
        _scheduledNotes[_nextNoteCursor].startMs <= targetSongMs + 1e-6) {
      final _ScheduledMidiNote scheduled = _scheduledNotes[_nextNoteCursor];
      _nextNoteCursor += 1;

      final int channel = scheduled.note.channel;
      if (!isChannelAudible(channel)) {
        continue;
      }

      final ISensoryMaterialStrategy strategy =
          _materialRegistry.resolveForChannel(channel);
      final int clampedVelocity = scheduled.note.velocity.clamp(1, 127);
      final int scaledDurationMs = math.max(
        1,
        (scheduled.durationMs / clock.tempoScale).round(),
      );

      unawaited(
        _sensoryBridge.playMidiNote(
          channel: channel,
          timbre: strategy.timbreId,
          pitch: scheduled.note.pitch,
          velocity: clampedVelocity,
          durationMs: scaledDurationMs,
        ),
      );

      _eventBus.publish(
        MidiStemNoteEvent(
          timestampMs: eventTimestampMs,
          channel: channel,
          pitch: scheduled.note.pitch,
          velocity: clampedVelocity,
          durationMs: scheduled.durationMs,
          songTimeMs: scheduled.startMs,
        ),
      );
    }
  }

  /// 使用二分查找定位第一颗起始时间不早于 `targetSongMs` 的音符索引。
  int _lowerBoundNoteIndex(double targetSongMs) {
    if (targetSongMs <= 0.0 || _scheduledNotes.isEmpty) {
      return 0;
    }
    int low = 0;
    int high = _scheduledNotes.length;
    final double threshold = targetSongMs - 1e-6;
    while (low < high) {
      final int mid = (low + high) >> 1;
      if (_scheduledNotes[mid].startMs < threshold) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  /// 将合成音频毫秒位置按速度倍率换算为供 `BeatClock` 使用的原始流逝毫秒（保留 `offsetMs` 校准偏移）。
  double _songMsToClockRawMs(double songMs) {
    final BeatClock? clock = _beatClock;
    if (clock == null) {
      return songMs;
    }
    return songMs / clock.tempoScale;
  }
}

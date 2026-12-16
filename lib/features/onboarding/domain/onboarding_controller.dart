import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/core.dart';
import '../../../sensory_engine/sensory_engine.dart';
import 'onboarding_models.dart';
import 'onboarding_state_machine.dart';

/// 四层渐进新手引导与声画延迟校准核心领域控制器。
///
/// 【职责说明】协调 `OnboardingStateMachine`、孵蛋三次心跳唤醒、四段试炼推进、8 次踩拍截尾均值延迟校准、本地仓库持久化以及全局 `AudioLatencyProfile` 同步。
/// 【设计模式】状态模式宿主（State Context）、中介者模式（Mediator）与观察者事件发布者（Observer Publisher）。
/// 【设计原则】单一职责原则（SRP）、依赖倒置原则（DIP）与迪米特法则（LoD），仅依赖抽象仓库、事件总线与感官桥接接口。
class OnboardingController extends StateNotifier<OnboardingState>
    implements IOnboardingStateContext {
  /// 构造新手引导控制器并绑定持久化仓库、领域事件总线、MIDI 回放器与声画配置读写回调。
  OnboardingController({
    required ILocalVault vault,
    required IDomainEventBus eventBus,
    MidiPlaybackController? playbackController,
    INativeSensoryBridge? sensoryBridge,
    AudioLatencyProfile Function()? readLatencyProfile,
    void Function(AudioLatencyProfile nextProfile)? writeLatencyProfile,
    OnboardingState? initialState,
  })  : _vault = vault,
        _eventBus = eventBus,
        _sensoryBridge = sensoryBridge ?? FakeSensoryBridge(),
        _readLatencyProfile = readLatencyProfile,
        _writeLatencyProfile = writeLatencyProfile,
        super(initialState ?? OnboardingState.initial()) {
    _playbackController = playbackController ??
        MidiPlaybackController(
          eventBus: _eventBus,
          sensoryBridge: _sensoryBridge,
          latencyProfile:
              _readLatencyProfile?.call() ?? AudioLatencyProfile.defaults,
        );
    _stateMachine = OnboardingStateMachine(
      context: this,
      initialStage: state.stage,
    );
  }

  /// 本地持久化存储仓库抽象依赖。
  final ILocalVault _vault;

  /// 领域事件广播总线抽象依赖。
  final IDomainEventBus _eventBus;

  /// 原生音频与触觉震动桥接抽象依赖。
  final INativeSensoryBridge _sensoryBridge;

  /// 读取当前全局声画延迟与震动开关配置的回调。
  final AudioLatencyProfile Function()? _readLatencyProfile;

  /// 将更新后的声画延迟配置写回全局状态的回调。
  final void Function(AudioLatencyProfile nextProfile)? _writeLatencyProfile;

  /// 关联的 MIDI 多声部回放控制器实例。
  late final MidiPlaybackController _playbackController;

  /// 驱动七阶段有序流转的内部状态机实例。
  late final OnboardingStateMachine _stateMachine;

  /// 单调递增逻辑事件时钟毫秒计数器。
  int _logicalClockMs = 0;

  /// 控制器是否已销毁标记。
  bool _disposed = false;

  /// 获取底层新手引导有限状态机引用（供状态流转历史诊断与测试校验）。
  OnboardingStateMachine get stateMachine => _stateMachine;

  /// 获取绑定的多声部 MIDI 回放控制器引用。
  MidiPlaybackController get playbackController => _playbackController;

  /// 获取自初始化以来的状态迁移轨迹只读列表。
  List<String> get transitionHistory => _stateMachine.transitionHistory;

  /// 只读读取当前引导领域状态快照（避免外部组件直接读取受保护的 `state`）。
  OnboardingState get currentState => state;

  /// 计算一组延迟误差采样（毫秒）的截尾均值（样本数 >= 4 时剔除最高与最低极值）并钳位至 `-120..+120ms`。
  static int computeTrimmedMeanOffsetMs(List<int> samples) {
    if (samples.isEmpty) {
      return 0;
    }
    final List<int> sorted = List<int>.from(samples)..sort();
    final List<int> trimmed = sorted.length >= 4
        ? sorted.sublist(1, sorted.length - 1)
        : sorted;
    int sum = 0;
    for (final int value in trimmed) {
      sum += value;
    }
    final int average = (sum / trimmed.length).round();
    return average.clamp(
      AudioLatencyProfile.minOffsetMs,
      AudioLatencyProfile.maxOffsetMs,
    );
  }

  /// 从 `ILocalVault` 异步恢复引导进度与校准偏移，并同步至状态机与全局 `AudioLatencyProfile`。
  Future<void> hydrateFromVault() async {
    final Map<String, Object?> fallback = OnboardingState.initial().toJson();
    final Map<String, Object?> raw = await _vault.readJson(
      OnboardingState.vaultStorageKey,
      fallback: fallback,
    );
    if (_disposed) {
      return;
    }
    final OnboardingState hydrated = OnboardingState.fromJson(raw);
    state = hydrated;
    _stateMachine.transitionToStage(hydrated.stage, allowReentry: true);
    if (hydrated.hasFullCalibrationSamples ||
        hydrated.calibratedOffsetMs != 0) {
      _syncGlobalLatencyOffset(hydrated.calibratedOffsetMs);
    }
  }

  /// 将当前引导状态立即序列化并持久化写入 `ILocalVault`。
  Future<void> persistToVault() async {
    if (_disposed) {
      return;
    }
    await _vault.writeJson(OnboardingState.vaultStorageKey, state.toJson());
  }

  /// 状态机回调：将目标阶段写入控制器聚合状态，进入 `completed` 时自动记录完成时间戳。
  @override
  void applyStage(OnboardingStageId stage) {
    if (_disposed) {
      return;
    }
    if (state.stage == stage &&
        (stage != OnboardingStageId.completed || state.completedAtIso != null)) {
      return;
    }
    final String? nextCompletedIso = stage == OnboardingStageId.completed
        ? (state.completedAtIso ?? DateTime.now().toUtc().toIso8601String())
        : state.completedAtIso;
    state = state.copyWith(
      stage: stage,
      completedAtIso: nextCompletedIso,
    );
  }

  /// 状态机回调：向领域事件总线广播步骤完成或跳过事件。
  @override
  void emitStepEvent(OnboardingStepCompletedEvent event) {
    if (_disposed) {
      return;
    }
    _eventBus.publish(event);
  }

  /// 在第 1 层孵蛋唤醒仪式中执行一次心跳轻点（1..3），启用震动时触发 `beatPulse`，满 3 次自动进入 `trial00a`。
  bool tapAwakeningEgg() {
    if (_disposed || state.stage != OnboardingStageId.awakening) {
      return false;
    }
    final int nextTaps =
        (state.awakeningTaps + 1).clamp(0, OnboardingState.requiredAwakeningTaps);
    _triggerHapticIfEnabled(
      HapticPatternId.beatPulse,
      intensity: 0.55 + nextTaps * 0.15,
    );

    if (nextTaps >= OnboardingState.requiredAwakeningTaps) {
      final Set<OnboardingStageId> updatedCompleted =
          Set<OnboardingStageId>.from(state.completedStages)
            ..add(OnboardingStageId.awakening);
      state = state.copyWith(
        awakeningTaps: nextTaps,
        completedStages: updatedCompleted,
      );
      _stateMachine.advanceNext(
        timestampMs: _nextEventTimestampMs(),
        skipped: false,
      );
    } else {
      state = state.copyWith(awakeningTaps: nextTaps);
    }

    unawaited(persistToVault());
    return true;
  }

  /// 完成或跳过当前试炼/校准节点，驱动状态机沿 `trial00a -> trial00b -> trial00c -> trial00d -> calibration -> completed` 推进。
  void advanceCurrentTrial({bool skipped = false}) {
    if (_disposed || state.isCompleted) {
      return;
    }
    final OnboardingStageId departing = state.stage;
    if (!skipped) {
      final Set<OnboardingStageId> updatedCompleted =
          Set<OnboardingStageId>.from(state.completedStages)..add(departing);
      state = state.copyWith(completedStages: updatedCompleted);
    }
    final bool moved = _stateMachine.advanceNext(
      timestampMs: _nextEventTimestampMs(),
      skipped: skipped,
    );
    if (moved) {
      unawaited(persistToVault());
    }
  }

  /// 显式跳转至指定引导阶段（适用于从设置打开校准实验室或指定试炼重玩）。
  void jumpToStage(OnboardingStageId stage) {
    if (_disposed) {
      return;
    }
    if (stage == OnboardingStageId.awakening) {
      state = state.copyWith(awakeningTaps: 0);
    }
    _stateMachine.transitionToStage(stage, allowReentry: true);
    applyStage(stage);
    unawaited(persistToVault());
  }

  /// 一键跳过新手引导流程，标记 `hasSkippedOnboarding: true` 并进入 `OnboardingCompletedState`。
  void skipOnboarding() {
    if (_disposed) {
      return;
    }
    if (state.isCompleted) {
      if (!state.hasSkippedOnboarding) {
        state = state.copyWith(hasSkippedOnboarding: true);
        unawaited(persistToVault());
      }
      return;
    }
    state = state.copyWith(hasSkippedOnboarding: true);
    _stateMachine.skipToCompleted(timestampMs: _nextEventTimestampMs());
    unawaited(persistToVault());
  }

  /// 记录一次声画延迟校准拍点误差（钳位 `-120..+120ms`）；满 8 次样本时计算截尾均值并同步至 `AudioLatencyProfile`。
  int recordCalibrationTap(double rawErrorMs) {
    if (_disposed || !rawErrorMs.isFinite) {
      return state.calibratedOffsetMs;
    }
    final int clampedSample = rawErrorMs.round().clamp(
          AudioLatencyProfile.minOffsetMs,
          AudioLatencyProfile.maxOffsetMs,
        );

    final List<int> nextSamples = List<int>.from(state.calibrationTapsMs)
      ..add(clampedSample);
    if (nextSamples.length > OnboardingState.targetCalibrationSamples) {
      nextSamples.removeRange(
        0,
        nextSamples.length - OnboardingState.targetCalibrationSamples,
      );
    }

    _triggerHapticIfEnabled(HapticPatternId.uiTap, intensity: 0.6);

    int nextOffset = state.calibratedOffsetMs;
    if (nextSamples.length >= OnboardingState.targetCalibrationSamples) {
      nextOffset = computeTrimmedMeanOffsetMs(nextSamples);
      _syncGlobalLatencyOffset(nextOffset);
    }

    state = state.copyWith(
      calibrationTapsMs: nextSamples,
      calibratedOffsetMs: nextOffset,
    );
    unawaited(persistToVault());
    return nextOffset;
  }

  /// 通过滑块手动微调声画延迟偏移（钳位 `-120..+120ms`）并即时同步全局 `AudioLatencyProfile`。
  void setManualCalibrationOffset(int offsetMs) {
    if (_disposed) {
      return;
    }
    final int clamped = offsetMs.clamp(
      AudioLatencyProfile.minOffsetMs,
      AudioLatencyProfile.maxOffsetMs,
    );
    state = state.copyWith(calibratedOffsetMs: clamped);
    _syncGlobalLatencyOffset(clamped);
    unawaited(persistToVault());
  }

  /// 清空已采集的校准拍点样本并将延迟偏移重置归零（`0ms`）。
  void resetCalibration() {
    if (_disposed) {
      return;
    }
    state = state.copyWith(
      calibrationTapsMs: const <int>[],
      calibratedOffsetMs: 0,
    );
    _syncGlobalLatencyOffset(0);
    unawaited(persistToVault());
  }

  /// 确认完成延迟校准实验室并将引导状态推进至 `OnboardingStageId.completed`。
  void completeCalibration() {
    if (_disposed) {
      return;
    }
    _syncGlobalLatencyOffset(state.calibratedOffsetMs);
    final Set<OnboardingStageId> updatedCompleted =
        Set<OnboardingStageId>.from(state.completedStages)
          ..add(OnboardingStageId.calibration);
    state = state.copyWith(completedStages: updatedCompleted);

    if (state.stage == OnboardingStageId.calibration) {
      _stateMachine.advanceNext(
        timestampMs: _nextEventTimestampMs(),
        skipped: false,
      );
    } else if (!state.isCompleted) {
      _stateMachine.transitionToStage(OnboardingStageId.completed);
    }
    unawaited(persistToVault());
  }

  /// 标记玩家已阅读并关闭首次庇护所微教练聚光遮罩并持久化保存。
  void markSanctuaryCoachmarkSeen() {
    if (_disposed || state.hasSeenSanctuaryCoachmark) {
      return;
    }
    state = state.copyWith(hasSeenSanctuaryCoachmark: true);
    unawaited(persistToVault());
  }

  /// 重置引导流程回到第 0 步孵蛋唤醒（保留玩家已校准好的声画延迟偏移配置）。
  void restartOnboarding() {
    if (_disposed) {
      return;
    }
    state = state.copyWith(
      stage: OnboardingStageId.awakening,
      awakeningTaps: 0,
      completedStages: const <OnboardingStageId>{},
      hasSkippedOnboarding: false,
      clearCompletedAtIso: true,
    );
    _stateMachine.transitionToStage(
      OnboardingStageId.awakening,
      allowReentry: true,
    );
    unawaited(persistToVault());
  }

  /// 将最新校准毫秒偏移写入全局 `AudioLatencyProfile` 与绑定的 `MidiPlaybackController`。
  void _syncGlobalLatencyOffset(int offsetMs) {
    final AudioLatencyProfile base =
        _readLatencyProfile?.call() ?? AudioLatencyProfile.defaults;
    final AudioLatencyProfile updated = base.copyWith(offsetMs: offsetMs);
    _playbackController.applyLatencyProfile(updated);
    _writeLatencyProfile?.call(updated);
  }

  /// 按当前无障碍震动开关决定是否向原生感官桥接发送触觉脉冲。
  void _triggerHapticIfEnabled(
    HapticPatternId pattern, {
    double intensity = 0.65,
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

  /// 生成单调递增的领域事件时间戳（毫秒）。
  int _nextEventTimestampMs() {
    _logicalClockMs += 20;
    return _logicalClockMs;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// 内部 Riverpod 装配辅助器，连接本地仓库、事件总线、感官引擎与声画延迟配置状态。
class _OnboardingProviderWiring {
  /// 私有构造器，禁止外部实例化静态装配辅助类。
  const _OnboardingProviderWiring._();

  /// 构建四层渐进新手引导领域控制器实例。
  static OnboardingController buildController(Ref ref) {
    final ILocalVault vault = ref.watch(localVaultProvider);
    final IDomainEventBus eventBus = ref.watch(domainEventBusProvider);
    final MidiPlaybackController playback = ref.watch(
      midiPlaybackControllerProvider,
    );
    final INativeSensoryBridge sensoryBridge = ref.watch(
      nativeSensoryBridgeProvider,
    );

    return OnboardingController(
      vault: vault,
      eventBus: eventBus,
      playbackController: playback,
      sensoryBridge: sensoryBridge,
      readLatencyProfile: () => ref.read(audioLatencyProfileProvider),
      writeLatencyProfile: (AudioLatencyProfile nextProfile) {
        ref.read(audioLatencyProfileProvider.notifier).state = nextProfile;
      },
    );
  }
}

/// 提供四层渐进新手引导领域控制器与不可变聚合状态的 Riverpod Provider。
final StateNotifierProvider<OnboardingController, OnboardingState>
    onboardingControllerProvider =
    StateNotifierProvider<OnboardingController, OnboardingState>(
  _OnboardingProviderWiring.buildController,
);

import 'dart:async';

import '../../core/core.dart';
import '../channels/native_sensory_bridge.dart';
import '../strategies/sensory_material_strategy.dart';

/// 订阅领域事件总线的多感官音画触觉反馈分发器。
///
/// 【职责说明】监听战斗打击、格挡、冲刺、首领换阶段、灵宠抚摸/喂食/进化、节拍推进与成就解锁事件，结合材质策略向原生音频与触觉通道下发即时反馈。
/// 【设计模式】观察者模式（Observer Subscriber）结合策略模式（Strategy Consumer）。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），使战斗与养成领域逻辑彻底免于混入音频与震动代码。
class SensoryFeedbackDispatcher {
  /// 构造多感官反馈分发器并立即建立对 `IDomainEventBus` 的事件订阅。
  SensoryFeedbackDispatcher({
    required IDomainEventBus eventBus,
    required INativeSensoryBridge sensoryBridge,
    SensoryMaterialRegistry? materialRegistry,
    AudioLatencyProfile? initialProfile,
    this.activeCompanion = KinSpecies.lyra,
    bool syncInitialVolume = true,
  })  : _sensoryBridge = sensoryBridge,
        _materialRegistry = materialRegistry ?? SensoryMaterialRegistry(),
        _latencyProfile = initialProfile ?? AudioLatencyProfile.defaults {
    _subscription = eventBus.stream.listen(_handleDomainEvent);
    if (syncInitialVolume) {
      unawaited(_sensoryBridge.setMasterVolume(_latencyProfile.masterVolume));
    }
  }

  /// 原生音频与触觉桥接实例。
  final INativeSensoryBridge _sensoryBridge;

  /// 音色与触觉材质策略注册中心。
  final SensoryMaterialRegistry _materialRegistry;

  /// 领域事件流订阅句柄。
  StreamSubscription<DomainEvent>? _subscription;

  /// 当前生效的声画延迟、主音量与震动开关配置。
  AudioLatencyProfile _latencyProfile;

  /// 当前出战或聚焦互动的灵宠种族，用于决定主角打击共鸣音色。
  KinSpecies activeCompanion;

  /// 分发器是否已被销毁释放。
  bool _isDisposed = false;

  /// 累计已响应处理的领域事件计数。
  int _handledEventCount = 0;

  /// 获取当前生效的声画与震动配置快照。
  AudioLatencyProfile get latencyProfile => _latencyProfile;

  /// 查询分发器是否已完成释放解绑。
  bool get isDisposed => _isDisposed;

  /// 查询已处理的有效感官反馈事件总数。
  int get handledEventCount => _handledEventCount;

  /// 更新声画配置并同步将最新 `masterVolume` 推送至原生合成器。
  void updateLatencyProfile(AudioLatencyProfile profile) {
    _latencyProfile = profile;
    if (!_isDisposed) {
      unawaited(_sensoryBridge.setMasterVolume(profile.masterVolume));
    }
  }

  /// 取消对领域事件总线的订阅，防止生命周期结束后继续触发原生通道。
  Future<void> dispose() async {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    final StreamSubscription<DomainEvent>? sub = _subscription;
    _subscription = null;
    await sub?.cancel();
  }

  /// 按密封领域事件子类型路由至对应的多感官合成与震动处理分支。
  void _handleDomainEvent(DomainEvent event) {
    if (_isDisposed) {
      return;
    }

    switch (event) {
      case BeatTickEvent():
        _onBeatTick(event);
      case CombatStrikeEvent():
        _onCombatStrike(event);
      case ParrySuccessEvent():
        _onParrySuccess(event);
      case DashEvadeEvent():
        _onDashEvade(event);
      case BossPhaseShiftEvent():
        _onBossPhaseShift(event);
      case KinPettedEvent():
        _onKinPetted(event);
      case KinFedEvent():
        _onKinFed(event);
      case KinEvolvedEvent():
        _onKinEvolved(event);
      case AchievementUnlockedEvent():
        _onAchievementUnlocked(event);
      case OnboardingStepCompletedEvent():
        _onOnboardingStepCompleted(event);
      case MidiStemNoteEvent():
        // 乐谱声部音符已由 MidiPlaybackController 直接驱动发声，此处不重复回放。
        return;
    }
  }

  /// 响应节拍推进事件，按强弱拍下发节拍脉搏震动。
  void _onBeatTick(BeatTickEvent event) {
    _handledEventCount += 1;
    final double pulseIntensity = event.beatInBar == 0 ? 0.44 : 0.22;
    _triggerHapticIfEnabled(
      pattern: HapticPatternId.beatPulse,
      intensity: pulseIntensity,
    );
  }

  /// 响应玩家战斗节拍打击事件，结合当前灵宠材质策略合成打击泛音与震感。
  void _onCombatStrike(CombatStrikeEvent event) {
    _handledEventCount += 1;
    if (event.judgment == BeatJudgment.miss) {
      final ISensoryMaterialStrategy percussion =
          _materialRegistry.resolveByTimbreId(PercussionKitStrategy.id);
      final SensoryImpactDescriptor dullImpact = percussion.describeImpact(0.2);
      _emitNote(
        strategy: percussion,
        pitch: 36,
        velocity: 34,
        durationMs: dullImpact.envelopeDurationMs,
      );
      return;
    }

    final ISensoryMaterialStrategy strategy =
        _materialRegistry.resolveForSpecies(activeCompanion);
    final double force = switch (event.judgment) {
      BeatJudgment.perfect => 1.0,
      BeatJudgment.great => 0.72,
      BeatJudgment.offBeat => 0.40,
      BeatJudgment.miss => 0.0,
    };
    final int pitchOffset = switch (event.judgment) {
      BeatJudgment.perfect => event.comboCount >= 10 ? 7 : 4,
      BeatJudgment.great => 0,
      BeatJudgment.offBeat => -3,
      BeatJudgment.miss => 0,
    };

    final SensoryImpactDescriptor impact = strategy.describeImpact(force);
    _emitNote(
      strategy: strategy,
      pitch: strategy.signaturePitch + pitchOffset,
      velocity: impact.recommendedVelocity,
      durationMs: impact.envelopeDurationMs,
    );

    final HapticPatternId hapticPattern =
        event.judgment == BeatJudgment.offBeat
            ? HapticPatternId.uiTap
            : HapticPatternId.perfectHit;
    _triggerHapticIfEnabled(
      pattern: hapticPattern,
      intensity: impact.effectiveIntensity,
    );
  }

  /// 响应完美格挡成功事件，触发星穹编钟清脆金属回响与格挡金石震感。
  void _onParrySuccess(ParrySuccessEvent event) {
    _handledEventCount += 1;
    final ISensoryMaterialStrategy carillon =
        _materialRegistry.resolveByTimbreId(AstralCarillonStrategy.id);
    final double force = (0.65 + event.synergyGain * 0.35).clamp(0.0, 1.0);
    final SensoryImpactDescriptor impact = carillon.describeImpact(force);

    _emitNote(
      strategy: carillon,
      pitch: carillon.signaturePitch + 2,
      velocity: impact.recommendedVelocity,
      durationMs: impact.envelopeDurationMs,
    );
    _triggerHapticIfEnabled(
      pattern: HapticPatternId.parryClang,
      intensity: impact.effectiveIntensity,
    );
  }

  /// 响应节拍冲刺闪避事件，触发潮汐长笛气流装饰音与风声掠过震感。
  void _onDashEvade(DashEvadeEvent event) {
    _handledEventCount += 1;
    final ISensoryMaterialStrategy flute =
        _materialRegistry.resolveByTimbreId(TideFluteStrategy.id);
    final double force = event.judgment == BeatJudgment.perfect ? 0.85 : 0.55;
    final SensoryImpactDescriptor impact = flute.describeImpact(force);

    _emitNote(
      strategy: flute,
      pitch: flute.signaturePitch + 5,
      velocity: impact.recommendedVelocity,
      durationMs: (impact.envelopeDurationMs * 0.65).round(),
    );
    _triggerHapticIfEnabled(
      pattern: HapticPatternId.dashWhoosh,
      intensity: impact.effectiveIntensity,
    );
  }

  /// 响应首领换阶段事件，触发余烬战鼓重低音轰鸣与阶段切换强震。
  void _onBossPhaseShift(BossPhaseShiftEvent event) {
    _handledEventCount += 1;
    final ISensoryMaterialStrategy drum =
        _materialRegistry.resolveByTimbreId(EmberDrumStrategy.id);
    final double force = (0.75 + event.phaseIndex * 0.10).clamp(0.0, 1.0);
    final SensoryImpactDescriptor impact = drum.describeImpact(force);

    _emitNote(
      strategy: drum,
      pitch: drum.signaturePitch - 5,
      velocity: impact.recommendedVelocity,
      durationMs: impact.envelopeDurationMs + 120,
    );
    _triggerHapticIfEnabled(
      pattern: HapticPatternId.bossShift,
      intensity: impact.effectiveIntensity,
    );
  }

  /// 响应庇护所灵宠抚摸事件，按滑动手势速度驱动对应种族音色共鸣与呼噜微振。
  void _onKinPetted(KinPettedEvent event) {
    _handledEventCount += 1;
    final ISensoryMaterialStrategy strategy =
        _materialRegistry.resolveForSpecies(event.species);
    final double force = (event.strokeVelocity / 600.0).clamp(0.25, 1.0);
    final SensoryImpactDescriptor impact = strategy.describeImpact(force);

    _emitNote(
      strategy: strategy,
      pitch: strategy.signaturePitch,
      velocity: impact.recommendedVelocity,
      durationMs: impact.envelopeDurationMs,
    );
    _triggerHapticIfEnabled(
      pattern: HapticPatternId.kinPurr,
      intensity: impact.effectiveIntensity,
    );
  }

  /// 响应庇护所灵宠喂食事件，触发五度上行愉悦泛音与呼噜震动。
  void _onKinFed(KinFedEvent event) {
    _handledEventCount += 1;
    final ISensoryMaterialStrategy strategy =
        _materialRegistry.resolveForSpecies(event.species);
    final double force =
        ((event.moodAfter.resonanceMultiplier - 0.85) / 0.35).clamp(0.45, 1.0);
    final SensoryImpactDescriptor impact = strategy.describeImpact(force);

    _emitNote(
      strategy: strategy,
      pitch: strategy.signaturePitch + 7,
      velocity: impact.recommendedVelocity,
      durationMs: impact.envelopeDurationMs,
    );
    _triggerHapticIfEnabled(
      pattern: HapticPatternId.kinPurr,
      intensity: impact.effectiveIntensity,
    );
  }

  /// 响应灵宠形态进化事件，触发高八度升华礼赞长音与仪式长震。
  void _onKinEvolved(KinEvolvedEvent event) {
    _handledEventCount += 1;
    final ISensoryMaterialStrategy strategy =
        _materialRegistry.resolveForSpecies(event.species);
    final SensoryImpactDescriptor impact = strategy.describeImpact(1.0);

    _emitNote(
      strategy: strategy,
      pitch: strategy.signaturePitch + 12,
      velocity: impact.recommendedVelocity,
      durationMs: impact.envelopeDurationMs + 220,
    );
    _triggerHapticIfEnabled(
      pattern: HapticPatternId.evolutionChime,
      intensity: 1.0,
    );
  }

  /// 响应成就解锁事件，触发星穹编钟庆典礼赞音符与圣咏震感。
  void _onAchievementUnlocked(AchievementUnlockedEvent event) {
    _handledEventCount += 1;
    final ISensoryMaterialStrategy carillon =
        _materialRegistry.resolveByTimbreId(AstralCarillonStrategy.id);
    final SensoryImpactDescriptor impact = carillon.describeImpact(0.90);

    _emitNote(
      strategy: carillon,
      pitch: carillon.signaturePitch + 4,
      velocity: impact.recommendedVelocity,
      durationMs: impact.envelopeDurationMs + 140,
    );
    _triggerHapticIfEnabled(
      pattern: HapticPatternId.evolutionChime,
      intensity: 0.85,
    );
  }

  /// 响应新手引导步骤完成事件，对非跳过完成给予轻触确认微振。
  void _onOnboardingStepCompleted(OnboardingStepCompletedEvent event) {
    _handledEventCount += 1;
    if (!event.skipped) {
      _triggerHapticIfEnabled(
        pattern: HapticPatternId.uiTap,
        intensity: 0.35,
      );
    }
  }

  /// 统一钳位音高与时长后向原生音频桥接发送单音发声指令。
  void _emitNote({
    required ISensoryMaterialStrategy strategy,
    required int pitch,
    required int velocity,
    required int durationMs,
  }) {
    unawaited(
      _sensoryBridge.playMidiNote(
        channel: strategy.midiChannel,
        timbre: strategy.timbreId,
        pitch: pitch.clamp(0, 127),
        velocity: velocity.clamp(1, 127),
        durationMs: durationMs.clamp(1, 10000),
      ),
    );
  }

  /// 严格校验 `AudioLatencyProfile.hapticsEnabled` 门控，关闭时绝对禁止调用原生震动。
  void _triggerHapticIfEnabled({
    required HapticPatternId pattern,
    required double intensity,
  }) {
    if (!_latencyProfile.hapticsEnabled || _isDisposed) {
      return;
    }
    unawaited(
      _sensoryBridge.triggerHaptic(
        pattern: pattern,
        intensity: intensity.clamp(0.0, 1.0),
      ),
    );
  }
}

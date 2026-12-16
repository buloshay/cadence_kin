import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import '../../../core/core.dart';
import '../../../sensory_engine/sensory_engine.dart';
import 'combat_models.dart';
import 'combat_phase_state.dart';
import 'enemy_behavior_strategy.dart';
import 'synergy_burst_strategy.dart';

/// 120Hz 确定性 360° 节拍动作战斗核心控制器。
///
/// 【职责说明】协同 `CompiledChoreography`、`MidiPlaybackController`、`BeatClock`、`BaseStateMachine`、
/// 敌人 AI 策略与灵宠爆发策略，驱动 120Hz 物理步进、三项节拍核心动作、三选一共鸣卡暂停与渐进新手试炼钩子。
/// 【设计模式】中介者模式（Mediator）结合状态模式（State）、策略模式（Strategy）与观察者模式（Observer）。
/// 【设计原则】单一职责原则（SRP）、依赖倒置原则（DIP）与迪米特法则（LoD），完全不依赖任何 UI 组件或庇护所模块。
class CombatEngineController extends ChangeNotifier
    implements CombatPhaseMachineContext {
  /// 构造 120Hz 节拍战斗核心控制器并初始化曲目编舞、状态机与首帧战场实体。
  CombatEngineController({
    required MidiSongData song,
    CombatStageConfig config = const CombatStageConfig(),
    CompiledChoreography? choreography,
    IDomainEventBus? eventBus,
    INativeSensoryBridge? sensoryBridge,
    MidiPlaybackController? playbackController,
    AudioLatencyProfile? latencyProfile,
    ControlScheme initialControlScheme = ControlScheme.oneThumbHybrid,
    EnemyBehaviorRegistry? enemyRegistry,
    SynergyBurstRegistry? synergyRegistry,
    bool skipCountdown = false,
    double countdownDurationMs = 900.0,
    this.onGuidedGoalReached,
  })  : _song = song,
        _config = config,
        _choreography =
            choreography ?? const CombatChoreographyCompiler().compile(song),
        _eventBus = eventBus ?? StreamDomainEventBus(),
        _ownsEventBus = eventBus == null,
        _sensoryBridge = sensoryBridge ?? FakeSensoryBridge(),
        _latencyProfile = latencyProfile ?? AudioLatencyProfile.defaults,
        _controlScheme = initialControlScheme,
        _autoSynergyEnabled = config.companion.autoSynergy,
        _enemyRegistry = enemyRegistry ?? EnemyBehaviorRegistry(),
        _synergyRegistry = synergyRegistry ?? SynergyBurstRegistry(),
        _rng = math.Random(config.randomSeed),
        _modifiers = CombatRunModifiers.fromLoadout(config.companion),
        _player = CombatPlayerEntity(
          hp: config.companion.effectiveMaxHp,
          maxHp: config.companion.effectiveMaxHp,
          shield: config.companion.shieldBonus,
          maxShield: math.max(
            math.max(100, config.companion.effectiveMaxHp),
            config.companion.shieldBonus,
          ),
        ) {
    _playback = playbackController ??
        MidiPlaybackController(
          eventBus: _eventBus,
          sensoryBridge: _sensoryBridge,
          latencyProfile: _latencyProfile,
          loop: config.bossArchetype != null,
        );
    _playback.applyLatencyProfile(_latencyProfile);
    _playback.loadSong(
      _song,
      loop: config.bossArchetype != null,
      autoPlay: false,
    );

    if (_modifiers.startingShieldBonus > 0) {
      _player.maxShield = math.max(
        _player.maxShield,
        math.max(
          config.companion.effectiveMaxHp + _modifiers.startingShieldBonus,
          config.companion.shieldBonus + _modifiers.startingShieldBonus,
        ),
      );
      _player.shield = math.min(
        _player.maxShield,
        _player.shield + _modifiers.startingShieldBonus,
      );
    }

    final PhaseShiftCue? initialPhase = _choreography.phaseAtMs(0.0);
    if (initialPhase != null) {
      _currentBossPhaseIndex = initialPhase.phaseIndex;
      _highestBossPhaseLabel = initialPhase.label;
    }

    _phaseMachine =
        BaseStateMachine<CombatPhaseMachineContext, ICombatPhaseState>(
      context: this,
    );

    _seedInitialWave();

    if (skipCountdown || countdownDurationMs <= 0.0) {
      _countdownRemainingMs = 0.0;
      _phaseMachine.transitionTo(const CombatActiveState());
    } else {
      _countdownRemainingMs = countdownDurationMs;
      _phaseMachine.transitionTo(const CombatCountdownState());
    }
    _rebuildSnapshot();
  }

  /// 最大单次物理子步进时长（8.3333ms 对应 120Hz，防止大帧间隔穿透）。
  static const double maxSubstepMs = 8.333333333333334;

  /// 玩家在归一化星盘上的基础移动速度（每秒归一化单位）。
  static const double basePlayerMoveSpeed = 0.76;

  /// 基础节拍冲刺冷却毫秒数。
  static const double baseDashCooldownMs = 620.0;

  /// 基础节拍冲刺位移跨度（归一化星盘单位）。
  static const double baseDashDistance = 0.34;

  /// 基础完美格挡判定时间窗半径（毫秒）。
  static const double baseParryWindowMs = 185.0;

  /// 当前关卡绑定的解析后 MIDI 曲目。
  final MidiSongData _song;

  /// 当前关卡启动配置。
  final CombatStageConfig _config;

  /// 确定性编译完成的战斗编舞总表。
  final CompiledChoreography _choreography;

  /// 领域事件广播总线。
  final IDomainEventBus _eventBus;

  /// 标记事件总线是否由本控制器内部创建并需随 `dispose` 销毁。
  final bool _ownsEventBus;

  /// 原生音频与触觉桥接器。
  final INativeSensoryBridge _sensoryBridge;

  /// 敌人行为策略注册表。
  final EnemyBehaviorRegistry _enemyRegistry;

  /// 灵宠爆发技策略注册表。
  final SynergyBurstRegistry _synergyRegistry;

  /// 确定性伪随机数生成器（用于抽卡权重与敌人出生微扰）。
  final math.Random _rng;

  /// 玩家与同伴运行时实体。
  final CombatPlayerEntity _player;

  /// 场上活跃敌人与首领列表。
  final List<CombatEnemyEntity> _enemies = <CombatEnemyEntity>[];

  /// 场上活跃敌我弹道列表。
  final List<CombatProjectile> _projectiles = <CombatProjectile>[];

  /// 场上活跃低音预警射线列表。
  final List<ActiveTelegraph> _activeTelegraphs = <ActiveTelegraph>[];

  /// 场上活跃和声圣坛列表。
  final List<ActiveHarmonyShrine> _activeShrines = <ActiveHarmonyShrine>[];

  /// 场上活跃判定飘字列表。
  final List<FloatingJudgmentPopup> _popups = <FloatingJudgmentPopup>[];

  /// 场上活跃灵宠爆发视觉波纹列表。
  final List<SynergyWaveEffect> _synergyWaves = <SynergyWaveEffect>[];

  /// 已生成过的预警节点标识集合，避免同一轮乐曲内重复创建。
  final Set<String> _spawnedTelegraphCueIds = <String>{};

  /// 已生成过的和声圣坛节点标识集合。
  final Set<String> _spawnedShrineCueIds = <String>{};

  /// 已触发过的三选一进度里程碑索引集合。
  final Set<int> _triggeredDraftMilestones = <int>{};

  /// 当前三选一暂停界面展示的 3 张候选共鸣卡。
  final List<ResonanceCard> _draftChoices = <ResonanceCard>[];

  /// 本局已选中的共鸣卡列表。
  final List<ResonanceCard> _draftedCards = <ResonanceCard>[];

  /// 渐进试炼目标达成时的外部回调钩子。
  final VoidCallback? onGuidedGoalReached;

  /// 内部持有的多声部 MIDI 回放调度器。
  late final MidiPlaybackController _playback;

  /// 驱动战斗阶段流转的泛型有限状态机。
  late final BaseStateMachine<CombatPhaseMachineContext, ICombatPhaseState>
      _phaseMachine;

  /// 当前声画延迟与辅助配置。
  AudioLatencyProfile _latencyProfile;

  /// 当前操控方案（单指混合或双指动作）。
  ControlScheme _controlScheme;

  /// 当前是否开启满槽自动释放爆发技（Auto-Fever）。
  bool _autoSynergyEnabled;

  /// 本局实时叠加词条属性。
  CombatRunModifiers _modifiers;

  /// 当前玩家移动意图向量（模长钳位在 0.0 到 1.0）。
  Offset _moveIntent = Offset.zero;

  /// 当前阶段顶部横幅英文文案。
  String _phaseBannerText = CombatPhaseId.countdown.defaultBanner;

  /// 开场倒计时剩余毫秒数。
  double _countdownRemainingMs = 0.0;

  /// 首领换相演出剩余毫秒数。
  double _bossShiftRemainingMs = 0.0;

  /// 累计战斗运行物理毫秒数。
  double _elapsedMs = 0.0;

  /// 常规波次敌人定时刷新冷却计时器（毫秒）。
  double _enemySpawnTimerMs = 1100.0;

  /// 日耀灼烧光环周期结算累计毫秒数。
  double _auraTickAccumulatorMs = 0.0;

  /// 玩家无有效战斗操作停滞累计毫秒数（用于触发温柔手势提示）。
  double _hesitationElapsedMs = 0.0;

  /// 最近一次监测到的 MIDI 回放循环次数（用于在首领战循环回绕时重置预警游标）。
  int _lastObservedLoopCount = 0;

  /// 上一次采样记录的全局拍号索引（用于单指混合停步自动踩拍挥斩）。
  int _lastAutoStrikeBeatIndex = -1;

  /// 当前已生效的首领阶段序号。
  int _currentBossPhaseIndex = 1;

  /// 当前已进入的最高首领阶段英文标签（防止曲目循环回绕时退回 PHASE_1）。
  String _highestBossPhaseLabel = 'PHASE_1';

  /// 当前首领过载视觉强度（0.0 到 1.0）。
  double _overdriveIntensity = 0.0;

  /// 当前受击或格挡瞬时闪光强度（0.0 到 1.0）。
  double _hitFlashIntensity = 0.0;

  /// 最近一次近战挥斩弧度角。
  double? _lastSlashAngle;

  /// 最近一次近战挥斩刀光剩余显示毫秒数。
  double _lastSlashRemainingMs = 0.0;

  /// 最近一次动作的节拍判定等级。
  BeatJudgment? _lastJudgment;

  /// 最近一次动作的拍点毫秒误差。
  double _lastTimingErrorMs = 0.0;

  /// 当前连击数。
  int _comboCount = 0;

  /// 本局最高连击数。
  int _maxCombo = 0;

  /// 本局累计总得分。
  int _score = 0;

  /// 累计完美卡拍次数。
  int _perfectCount = 0;

  /// 累计优秀卡拍次数。
  int _greatCount = 0;

  /// 累计偏拍命中次数。
  int _offBeatCount = 0;

  /// 累计漏拍失误次数。
  int _missCount = 0;

  /// 累计执行节拍打击次数。
  int _strikeCount = 0;

  /// 累计执行节拍冲刺次数。
  int _dashCount = 0;

  /// 累计成功完美格挡次数。
  int _parryCount = 0;

  /// 累计击败敌人数量。
  int _enemiesDefeated = 0;

  /// 累计释放灵宠爆发技次数。
  int _synergyBurstCount = 0;

  /// 常规敌人波次已刷新序号计数器。
  int _enemySerial = 0;

  /// 飞行弹道唯一序号计数器。
  int _projectileSerial = 0;

  /// 飘字与波纹特效唯一序号计数器。
  int _fxSerial = 0;

  /// 渐进试炼目标是否已达成并触发过回调。
  bool _guidedGoalCompleted = false;

  /// 控制器是否已销毁。
  bool _isDisposed = false;

  /// 战斗结束封存的结算摘要。
  CombatResultSummary? _resultSummary;

  /// 缓存的最新不可变渲染帧快照。
  late CombatArenaSnapshot _snapshot;

  /// 获取当前最新只读战斗舞台渲染快照。
  CombatArenaSnapshot get snapshot => _snapshot;

  /// 获取编译完成的战斗编舞总表。
  CompiledChoreography get choreography => _choreography;

  /// 获取底层战斗阶段状态机只读引用（供状态流转断言）。
  BaseStateMachine<CombatPhaseMachineContext, ICombatPhaseState> get phaseMachine => _phaseMachine;

  /// 获取当前处于激活态的战斗阶段枚举。
  CombatPhaseId get currentPhase {
    return _phaseMachine.currentState?.phase ?? CombatPhaseId.countdown;
  }

  /// 获取当前操控方案。
  ControlScheme get controlScheme => _controlScheme;

  /// 获取当前是否开启 Auto-Fever 自动爆发。
  bool get autoSynergyEnabled => _autoSynergyEnabled;

  /// 获取当前生效的叠加词条增益。
  CombatRunModifiers get activeModifiers => _modifiers;

  /// 获取领域事件总线引用。
  IDomainEventBus get eventBus => _eventBus;

  /// 获取底层 MIDI 回放控制器引用。
  MidiPlaybackController get playbackController => _playback;

  /// 更新战斗操控方案（单指混合 / 双指动作）并立即刷新快照。
  void setControlScheme(ControlScheme scheme) {
    if (_controlScheme == scheme) {
      return;
    }
    _controlScheme = scheme;
    _publishSnapshot();
  }

  /// 切换或设置 Auto-Fever（满槽自动释放灵宠爆发技）开关；开启瞬间若已满槽且在激战态则立即释放。
  void setAutoSynergy(bool enabled) {
    _autoSynergyEnabled = enabled;
    if (enabled &&
        (_phaseMachine.currentState?.acceptsCombatInput ?? false) &&
        _player.synergyGauge >= 1.0 - 1e-6) {
      triggerSynergyBurst();
      return;
    }
    _publishSnapshot();
  }

  /// 动态同步最新声画延迟与变速辅助配置。
  void updateLatencyProfile(AudioLatencyProfile profile) {
    _latencyProfile = profile;
    _playback.applyLatencyProfile(profile);
    _publishSnapshot();
  }

  /// 设置玩家当前归一化二维移动方向意图（模长自动钳位至 1.0）。
  void setMoveIntent(Offset rawVector) {
    if (!rawVector.dx.isFinite || !rawVector.dy.isFinite) {
      return;
    }
    final double mag = rawVector.distance;
    if (mag <= 0.04) {
      _moveIntent = Offset.zero;
      return;
    }
    _moveIntent = mag > 1.0 ? (rawVector / mag) : rawVector;
    _player.facingAngle = math.atan2(_moveIntent.dy, _moveIntent.dx);
    _resetHesitation();
  }

  /// 手动暂停当前战斗（仅在倒计时、激战或换相阶段生效）。
  void pauseCombat() {
    final CombatPhaseId phase = currentPhase;
    if (phase == CombatPhaseId.active ||
        phase == CombatPhaseId.bossShift ||
        phase == CombatPhaseId.countdown) {
      _phaseMachine.transitionTo(const CombatPausedState());
      _publishSnapshot();
    }
  }

  /// 从手动暂停状态恢复战斗。
  void resumeCombat() {
    if (currentPhase != CombatPhaseId.paused) {
      return;
    }
    if (_countdownRemainingMs > 0.0) {
      _phaseMachine.transitionTo(const CombatCountdownState());
    } else {
      _phaseMachine.transitionTo(
        CombatActiveState(bannerOverride: _activeBossBannerOverride),
      );
    }
    _publishSnapshot();
  }

  /// 按确定性子步进（最高 120Hz / `8.333ms` 粒度）推进战斗引擎状态。
  void tick(double dtMs) {
    if (_isDisposed || !dtMs.isFinite || dtMs <= 0.0) {
      return;
    }

    final ICombatPhaseState? activeState = _phaseMachine.currentState;
    if (activeState == null || activeState.isTerminal) {
      return;
    }

    if (activeState.phase == CombatPhaseId.countdown) {
      _countdownRemainingMs = math.max(0.0, _countdownRemainingMs - dtMs);
      if (_countdownRemainingMs <= 0.0) {
        _phaseMachine.transitionTo(const CombatActiveState());
      }
      _publishSnapshot();
      return;
    }

    if (!activeState.simulatesArena) {
      return;
    }

    double remaining = dtMs;
    while (remaining > 1e-6) {
      final ICombatPhaseState? stepState = _phaseMachine.currentState;
      if (stepState == null || !stepState.simulatesArena || stepState.isTerminal) {
        break;
      }
      final double step = math.min(remaining, maxSubstepMs);
      remaining -= step;
      _stepArena(step);
    }

    _publishSnapshot();
  }

  /// 执行一次节拍打击（Beat Strike）：自动锁定最近敌人或沿指定方向挥出扇形音刃并发射音律飞矢。
  BeatJudgment performStrike({Offset? aimDirection}) {
    if (!(_phaseMachine.currentState?.acceptsCombatInput ?? false)) {
      return BeatJudgment.miss;
    }
    _resetHesitation();

    final (BeatJudgment judgment, double errorMs) = _evaluateBeatTiming();
    _recordBeatJudgment(judgment, errorMs);
    _strikeCount += 1;

    final Offset resolvedDir = _resolveAimDirection(aimDirection);
    _player.facingAngle = math.atan2(resolvedDir.dy, resolvedDir.dx);
    _lastSlashAngle = _player.facingAngle;
    _lastSlashRemainingMs = 190.0;

    final bool melodyEcho = _isMelodyEchoActiveAt(_playback.currentSongMs);
    final double judgmentFactor = switch (judgment) {
      BeatJudgment.perfect => judgment.scoreMultiplier + _modifiers.perfectDamageBonus,
      BeatJudgment.great => judgment.scoreMultiplier,
      BeatJudgment.offBeat => judgment.scoreMultiplier,
      BeatJudgment.miss => 0.55,
    };
    final double echoMultiplier = melodyEcho && judgment.preservesCombo ? 1.25 : 1.0;
    final int strikeDamage = math.max(
      1,
      (_config.companion.effectiveAttack *
              _modifiers.damageMultiplier *
              judgmentFactor *
              echoMultiplier)
          .round(),
    );

    final bool breaksShield = _modifiers.shieldBreaker &&
        (judgment == BeatJudgment.perfect || judgment == BeatJudgment.great);

    int totalDealt = 0;
    final double meleeReach = 0.34 * _modifiers.rangeMultiplier;
    for (final CombatEnemyEntity enemy in List<CombatEnemyEntity>.from(_enemies)) {
      if (!enemy.isAlive) {
        continue;
      }
      final Offset toEnemy = enemy.position - _player.position;
      final double dist = toEnemy.distance;
      if (dist <= meleeReach + enemy.archetype.hitRadius) {
        final double dot = dist > 1e-5
            ? ((toEnemy.dx * resolvedDir.dx + toEnemy.dy * resolvedDir.dy) / dist)
            : 1.0;
        if (dot >= 0.15 || dist <= 0.14) {
          totalDealt += _damageEnemy(
            enemy: enemy,
            rawDamage: strikeDamage,
            breaksShield: breaksShield,
          );
        }
      }
    }

    final int boltCount = math.max(1, _modifiers.projectileCount);
    const double boltSpread = 0.18;
    final double startAngle =
        _player.facingAngle - boltSpread * (boltCount - 1) * 0.5;
    for (int i = 0; i < boltCount; i++) {
      final double boltAngle = startAngle + boltSpread * i;
      final Offset boltDir = Offset(math.cos(boltAngle), math.sin(boltAngle));
      _projectiles.add(
        CombatProjectile(
          id: _nextProjectileId(),
          fromPlayer: true,
          position: _player.position + boltDir * 0.05,
          velocity: boltDir * (1.42 * _modifiers.rangeMultiplier.clamp(0.85, 1.45)),
          radius: 0.030,
          damage: strikeDamage,
          remainingLifeMs: 1850.0,
          remainingPierce: _modifiers.pierceCount,
          breaksShield: breaksShield,
        ),
      );
    }

    if (_modifiers.chainTargets > 0 && judgment != BeatJudgment.miss) {
      totalDealt += _applyChainLightning(
        baseDamage: (strikeDamage * 0.55).round(),
        maxTargets: _modifiers.chainTargets,
      );
    }

    if (judgment == BeatJudgment.perfect) {
      _applyPerfectMendIfEligible();
    }

    _reapDefeatedEnemies();

    final bool bossDefeatedAlready = _config.bossArchetype != null &&
        !_enemies.any((CombatEnemyEntity e) => e.isBoss && e.isAlive) &&
        _enemySerial > 0;
    if (!bossDefeatedAlready) {
      final double baseCharge = switch (judgment) {
        BeatJudgment.perfect => 0.14,
        BeatJudgment.great => 0.10,
        BeatJudgment.offBeat => 0.06,
        BeatJudgment.miss => 0.03,
      };
      _addSynergyCharge(baseCharge * (melodyEcho ? 1.25 : 1.0));
    }

    if (_isTerminal) {
      _publishSnapshot();
      return judgment;
    }

    _reapDefeatedEnemies();
    _score += (25 * judgmentFactor * (1.0 + _comboCount * 0.04)).round();
    _spawnPopup(
      label: melodyEcho && judgment == BeatJudgment.perfect
          ? 'ECHO PERFECT'
          : judgment.label,
      subLabel: _formatSignedMs(errorMs),
      position: _player.position + const Offset(0.0, -0.10),
      judgment: judgment,
    );

    _eventBus.publish(
      CombatStrikeEvent(
        timestampMs: _elapsedMs.round(),
        judgment: judgment,
        damage: math.max(strikeDamage, totalDealt),
        comboCount: _comboCount,
        timingDeltaMs: errorMs,
      ),
    );

    _checkGuidedGoal();
    _checkVictoryConditions();
    _publishSnapshot();
    return judgment;
  }

  /// 执行一次节拍冲刺（Beat Dash）：沿移动或朝向快速突进并赋予无敌帧，穿越预警射线可获额外共鸣充能。
  bool performDash({Offset? direction}) {
    if (!(_phaseMachine.currentState?.acceptsCombatInput ?? false)) {
      return false;
    }
    if (_player.dashCooldownRemainingMs > 0.0) {
      return false;
    }
    _resetHesitation();

    final (BeatJudgment judgment, double errorMs) = _evaluateBeatTiming();
    _recordBeatJudgment(judgment, errorMs);
    if (judgment == BeatJudgment.perfect) {
      _applyPerfectMendIfEligible();
    }
    _dashCount += 1;

    final Offset dashDir = _resolveDashDirection(direction);
    final double dashAngle = math.atan2(dashDir.dy, dashDir.dx);
    _player.facingAngle = dashAngle;
    _player.dashTrailOrigin = _player.position;
    _player.dashVisualRemainingMs = 240.0;

    final double beatDistanceScale =
        judgment == BeatJudgment.perfect ? 1.18 : 1.0;
    final Offset startPos = _player.position;
    final Offset rawEnd = startPos + dashDir * (baseDashDistance * beatDistanceScale);
    final double endRadius = rawEnd.distance;
    _player.position = endRadius > 0.88 ? (rawEnd / endRadius) * 0.88 : rawEnd;

    final int beatInvulnBonus = judgment == BeatJudgment.perfect
        ? 110
        : (judgment == BeatJudgment.great ? 60 : 0);
    final int invulnMs = 280 + _modifiers.dashInvulnBonusMs + beatInvulnBonus;
    _player.invulnerableRemainingMs =
        math.max(_player.invulnerableRemainingMs, invulnMs.toDouble());

    final double cdScale =
        (1.0 - _modifiers.dashCooldownReductionRatio).clamp(0.35, 1.0);
    _player.dashCooldownRemainingMs = baseDashCooldownMs * cdScale;

    bool crossedTelegraph = false;
    for (final ActiveTelegraph telegraph in _activeTelegraphs) {
      if (!telegraph.parried && !telegraph.impactResolved) {
        if (_segmentNearTelegraph(startPos, _player.position, telegraph)) {
          telegraph.evadedByDash = true;
          crossedTelegraph = true;
        }
      }
    }

    if (_modifiers.chillSlowRatio > 0.0) {
      _applyFrostChillAround(_player.position, radius: 0.36);
    }

    _addSynergyCharge(crossedTelegraph ? 0.20 : 0.09);
    if (_isTerminal) {
      _publishSnapshot();
      return true;
    }
    _collectNearbyShrines();
    if (_isTerminal) {
      _publishSnapshot();
      return true;
    }

    _spawnPopup(
      label: crossedTelegraph ? 'EVADE!' : 'DASH',
      subLabel: _formatSignedMs(errorMs),
      position: _player.position + const Offset(0.0, -0.08),
      judgment: judgment,
    );

    _eventBus.publish(
      DashEvadeEvent(
        timestampMs: _elapsedMs.round(),
        judgment: judgment,
        invulnerableMs: invulnMs,
        angleRadians: dashAngle,
      ),
    );

    _checkGuidedGoal();
    _publishSnapshot();
    return true;
  }

  /// 执行完美格挡（Perfect Parry）：在活跃预警落点窗或近身弹幕窗口内瞬间反制、破除护盾并广播 `ParrySuccessEvent`。
  bool performParry() {
    if (!(_phaseMachine.currentState?.acceptsCombatInput ?? false)) {
      return false;
    }
    _resetHesitation();

    final double songMs = _playback.currentSongMs;
    final double windowMs = _effectiveParryWindowMs;

    ActiveTelegraph? bestTelegraph;
    double bestDeltaAbs = double.infinity;
    double signedDelta = 0.0;

    for (final ActiveTelegraph active in _activeTelegraphs) {
      if (active.parried || active.impactResolved) {
        continue;
      }
      final double delta = songMs - active.cue.impactTimeMs;
      final double absDelta = delta.abs();
      if (absDelta <= windowMs && absDelta < bestDeltaAbs) {
        bestDeltaAbs = absDelta;
        signedDelta = delta;
        bestTelegraph = active;
      }
    }

    if (bestTelegraph != null) {
      bestTelegraph.parried = true;
      bestTelegraph.impactResolved = true;
      _executeParryCounter(timingDeltaMs: signedDelta);
      _publishSnapshot();
      return true;
    }

    CombatProjectile? parriedOrb;
    for (final CombatProjectile proj in _projectiles) {
      if (!proj.fromPlayer &&
          (proj.position - _player.position).distance <= 0.24) {
        parriedOrb = proj;
        break;
      }
    }
    if (parriedOrb != null) {
      _projectiles.remove(parriedOrb);
      final (_, double beatErrorMs) = _evaluateBeatTiming();
      _executeParryCounter(timingDeltaMs: beatErrorMs);
      _publishSnapshot();
      return true;
    }

    _player.parryWindowRemainingMs = windowMs;
    _publishSnapshot();
    return false;
  }

  /// 释放出战灵宠专属共鸣爆发技（`ISynergyBurstStrategy`），支持满槽手动触发或测试强制预览触发。
  SynergyBurstOutcome? triggerSynergyBurst({bool force = false}) {
    if (!(_phaseMachine.currentState?.acceptsCombatInput ?? false) && !force) {
      return null;
    }
    if (!force && _player.synergyGauge < 1.0 - 1e-6) {
      return null;
    }
    _resetHesitation();

    _player.synergyGauge = 0.0;
    _synergyBurstCount += 1;

    final ISynergyBurstStrategy strategy =
        _synergyRegistry.resolve(_config.companion.species);
    final SynergyBurstContext burstContext = SynergyBurstContext(
      player: _player,
      loadout: _config.companion,
      modifiers: _modifiers,
      enemies: _enemies,
      projectiles: _projectiles,
      enemyRegistry: _enemyRegistry,
      nextProjectileId: _nextProjectileId,
    );
    final SynergyBurstOutcome outcome = strategy.execute(burstContext);

    _reapDefeatedEnemies();
    _hitFlashIntensity = 0.78;
    _score += 220 + outcome.totalDamageDealt;

    _synergyWaves.add(
      SynergyWaveEffect(
        id: 'wave_${++_fxSerial}',
        species: strategy.species,
        skillName: strategy.skillName,
        origin: _player.position,
        remainingMs: 820.0,
      ),
    );
    _spawnPopup(
      label: strategy.skillName.toUpperCase(),
      subLabel: outcome.shieldsBroken > 0
          ? 'SHIELD SHATTER!'
          : 'SYNERGY BURST',
      position: _player.position + const Offset(0.0, -0.14),
      judgment: BeatJudgment.perfect,
    );

    if (_latencyProfile.hapticsEnabled) {
      unawaited(
        _sensoryBridge.triggerHaptic(
          pattern: HapticPatternId.evolutionChime,
          intensity: 1.0,
        ),
      );
    }

    _checkGuidedGoal();
    _checkVictoryConditions();
    _publishSnapshot();
    return outcome;
  }

  /// 在三选一共鸣卡暂停阶段根据候选卡索引（0..2）选中并立即叠加卡牌效果。
  bool selectDraftCard(int choiceIndex) {
    if (currentPhase != CombatPhaseId.draftPause) {
      return false;
    }
    if (choiceIndex < 0 || choiceIndex >= _draftChoices.length) {
      return false;
    }
    final ResonanceCard chosen = _draftChoices[choiceIndex];
    return selectResonanceCard(chosen);
  }

  /// 直接应用指定共鸣卡增益并解除三选一暂停恢复激战。
  bool selectResonanceCard(ResonanceCard card) {
    if (currentPhase != CombatPhaseId.draftPause) {
      return false;
    }
    _modifiers = _modifiers.applyCard(card);
    _draftedCards.add(card);

    if (card.maxHpGain > 0) {
      _player.maxHp += card.maxHpGain;
      _player.hp = math.min(_player.maxHp, _player.hp + card.maxHpGain);
      _player.maxShield = math.max(_player.maxShield, _player.maxHp);
    }
    if (card.instantShieldGain > 0) {
      _player.shield = math.min(
        _player.maxShield,
        _player.shield + card.instantShieldGain,
      );
    }

    _draftChoices.clear();
    _resetHesitation();
    _spawnPopup(
      label: card.title.toUpperCase(),
      subLabel: 'RESONANCE ACTIVE',
      position: _player.position + const Offset(0.0, -0.12),
      judgment: BeatJudgment.perfect,
    );
    _phaseMachine.transitionTo(
      CombatActiveState(bannerOverride: _activeBossBannerOverride),
    );
    _publishSnapshot();
    return true;
  }

  /// 显式在指定归一化星盘坐标生成一只指定原型的敌人或首领（供特定波次编排与精确单测调用）。
  CombatEnemyEntity spawnEnemy(
    EnemyArchetype archetype, {
    Offset? position,
  }) {
    final double spawnAngle = (_enemySerial * 1.37) % (math.pi * 2.0);
    final Offset resolvedPos = position ??
        (archetype.isBoss
            ? const Offset(0.0, -0.44)
            : Offset(math.cos(spawnAngle), math.sin(spawnAngle)) * 0.78);
    final int scaledHp =
        math.max(1, (archetype.baseHp * _config.difficultyMultiplier).round());
    final int shieldHp =
        archetype.startsShielded ? math.max(24, (scaledHp * 0.45).round()) : 0;

    final CombatEnemyEntity entity = CombatEnemyEntity(
      id: 'enemy_${++_enemySerial}_${archetype.id}',
      archetype: archetype,
      position: resolvedPos,
      hp: scaledHp,
      maxHp: scaledHp,
      shieldHp: shieldHp,
      maxShieldHp: shieldHp,
      phaseIndex: _currentBossPhaseIndex,
      phaseLabel: _currentBossPhaseLabel,
    );
    _enemies.add(entity);
    _rebuildSnapshot();
    return entity;
  }

  /// 显式向战场注入一条活跃低音预警射线（供引导试炼或精确格挡单测使用）。
  ActiveTelegraph injectTelegraph(
    TelegraphCue cue, {
    Offset? origin,
    double initialProgress = 0.80,
  }) {
    final Offset resolvedOrigin = origin ??
        Offset(math.cos(cue.angleRadians), math.sin(cue.angleRadians)) * 0.85;
    final ActiveTelegraph active = ActiveTelegraph(
      cue: cue,
      origin: resolvedOrigin,
      targetPoint: _player.position,
      progress: initialProgress.clamp(0.0, 1.0),
    );
    _spawnedTelegraphCueIds.add(cue.id);
    _activeTelegraphs.add(active);
    _rebuildSnapshot();
    return active;
  }

  /// 为灵宠共鸣槽注入指定比例能量（范围 0.0..1.0），若开启 Auto-Fever 且满槽则自动释放爆发技。
  void fillSynergyGauge([double delta = 1.0]) {
    _addSynergyCharge(delta, rawDirect: true);
    _publishSnapshot();
  }

  /// 确定性快进模拟指定毫秒时长（供 `CombatScreen` 首帧实战预览与压力基准测试调用）。
  void simulatePreviewMs(
    double durationMs, {
    bool autoPickDraft = true,
  }) {
    if (!durationMs.isFinite || durationMs <= 0.0) {
      return;
    }
    double left = durationMs;
    while (left > 1e-6 && !(_phaseMachine.currentState?.isTerminal ?? true)) {
      if (currentPhase == CombatPhaseId.draftPause && autoPickDraft) {
        selectDraftCard(0);
      }
      final double chunk = math.min(left, 16.6667);
      left -= chunk;
      tick(chunk);
    }
  }

  /// 状态机回调：设置当前阶段横幅英文标题。
  @override
  void setPhaseBanner(String text) {
    _phaseBannerText = text;
  }

  /// 状态机回调：联动启动或挂起底层 MIDI 多声部回放。
  @override
  void setPlaybackRunning(bool running) {
    if (running) {
      if (!_playback.isPlaying) {
        _playback.play();
      }
    } else {
      if (_playback.isPlaying) {
        unawaited(_playback.pause());
      }
    }
  }

  /// 状态机回调：在进入首领换相演出时触发舞台白光冲击效果（重低音与震动由 `BossPhaseShiftEvent` 观察者统一调度）。
  @override
  void notifyBossShiftEntered(String markerLabel) {
    _hitFlashIntensity = 0.85;
  }

  /// 状态机回调：在进入胜利或失利终态时一次性计算并锁定结算星级与摘要。
  @override
  void finalizeOutcome({required bool victory}) {
    if (_resultSummary != null) {
      return;
    }
    int stars = 0;
    if (victory) {
      final double hpRatio = _player.hp / math.max(1, _player.maxHp);
      stars = 1;
      if (hpRatio >= 0.45 || _maxCombo >= 8) {
        stars = 2;
      }
      if (hpRatio >= 0.70 && (_perfectCount + _greatCount >= _offBeatCount + 1)) {
        stars = 3;
      }
    }
    _resultSummary = CombatResultSummary(
      stageId: _config.stageId,
      victory: victory,
      score: _score,
      starsEarned: stars,
      maxCombo: _maxCombo,
      perfectCount: _perfectCount,
      greatCount: _greatCount,
      offBeatCount: _offBeatCount,
      missCount: _missCount,
      parryCount: _parryCount,
      dashEvadeCount: _dashCount,
      enemiesDefeated: _enemiesDefeated,
      synergyBurstCount: _synergyBurstCount,
      draftedCards: List<ResonanceCard>.unmodifiable(_draftedCards),
      elapsedSongMs: _playback.currentSongMs,
    );
  }

  /// 安全停止音频回放并释放内部持有的事件总线与通知器。
  @override
  void dispose() {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    unawaited(_playback.stop());
    if (_ownsEventBus) {
      unawaited(_eventBus.dispose());
    }
    super.dispose();
  }

  /// 初始化首波战场单位（若配置首领则立即召唤首领，否则召唤 2 只开场常规音律怪）。
  void _seedInitialWave() {
    final EnemyArchetype? boss = _config.bossArchetype;
    if (boss != null) {
      spawnEnemy(boss, position: const Offset(0.0, -0.44));
    }
    if (_config.allowedRegularArchetypes.isNotEmpty && boss == null) {
      final List<EnemyArchetype> pool = _config.allowedRegularArchetypes;
      spawnEnemy(pool[0], position: const Offset(-0.48, -0.42));
      spawnEnemy(
        pool[1 % pool.length],
        position: const Offset(0.48, -0.38),
      );
    }
  }

  /// 执行单个确定性物理子步进（`<= 8.333ms`）。
  void _stepArena(double dtMs) {
    final double dtSec = dtMs / 1000.0;
    _elapsedMs += dtMs;
    _hesitationElapsedMs += dtMs;

    _playback.update(dtMs);
    if (_playback.loopCount > _lastObservedLoopCount) {
      _lastObservedLoopCount = _playback.loopCount;
      _spawnedTelegraphCueIds.clear();
      _spawnedShrineCueIds.clear();
      _activeTelegraphs.clear();
      _lastAutoStrikeBeatIndex = -1;
    }

    final double songMs = _playback.currentSongMs;
    final BeatClockSnapshot? beatSnap = _playback.currentBeatSnapshot;
    final double beatPhase = beatSnap?.beatPhase ?? 0.0;
    final double bpm = beatSnap?.effectiveBpm ?? _choreography.initialBpm;

    _decayPlayerAndVisualTimers(dtMs);
    _integratePlayerMovement(dtSec);
    _syncBossPhaseMarkers(songMs);

    if (currentPhase == CombatPhaseId.bossShift) {
      _bossShiftRemainingMs -= dtMs;
      if (_bossShiftRemainingMs <= 0.0) {
        _phaseMachine.transitionTo(
          CombatActiveState(
            bannerOverride: _currentBossPhaseLabel.replaceAll('_', ' '),
          ),
        );
      }
    }

    _syncTelegraphCues(songMs);
    if (_isTerminal) {
      return;
    }
    _syncHarmonyShrines(songMs, dtMs);
    _collectNearbyShrines();
    if (_isTerminal) {
      return;
    }
    _spawnPeriodicEnemies(dtMs);
    _stepEnemies(dtMs, beatPhase, bpm);
    if (_isTerminal) {
      return;
    }
    _stepAuraDamage(dtMs);
    _stepProjectiles(dtMs);
    if (_isTerminal) {
      return;
    }
    _handleOneThumbAutoStrike(beatSnap);
    if (_isTerminal) {
      return;
    }
    _reapDefeatedEnemies();

    if (_checkVictoryConditions()) {
      return;
    }
    _checkDraftMilestones(songMs);
  }

  /// 递减玩家冷却、无敌帧、格挡窗及飘字/波纹/受击闪光等视觉计时器。
  void _decayPlayerAndVisualTimers(double dtMs) {
    _player.invulnerableRemainingMs =
        math.max(0.0, _player.invulnerableRemainingMs - dtMs);
    _player.dashCooldownRemainingMs =
        math.max(0.0, _player.dashCooldownRemainingMs - dtMs);
    _player.parryWindowRemainingMs =
        math.max(0.0, _player.parryWindowRemainingMs - dtMs);
    _player.dashVisualRemainingMs =
        math.max(0.0, _player.dashVisualRemainingMs - dtMs);
    if (_player.dashVisualRemainingMs <= 0.0) {
      _player.dashTrailOrigin = null;
    }
    _lastSlashRemainingMs = math.max(0.0, _lastSlashRemainingMs - dtMs);
    if (_lastSlashRemainingMs <= 0.0) {
      _lastSlashAngle = null;
    }
    _hitFlashIntensity = math.max(0.0, _hitFlashIntensity - dtMs / 260.0);

    for (int i = _popups.length - 1; i >= 0; i--) {
      final FloatingJudgmentPopup updated = _popups[i].advance(dtMs);
      if (updated.remainingMs <= 0.0) {
        _popups.removeAt(i);
      } else {
        _popups[i] = updated;
      }
    }

    for (int i = _synergyWaves.length - 1; i >= 0; i--) {
      final SynergyWaveEffect updated = _synergyWaves[i].advance(dtMs);
      if (updated.remainingMs <= 0.0) {
        _synergyWaves.removeAt(i);
      } else {
        _synergyWaves[i] = updated;
      }
    }
  }

  /// 按当前移动意图推进玩家在星盘内的坐标并严格钳位至安全边界（半径 0.88）。
  void _integratePlayerMovement(double dtSec) {
    if (_moveIntent == Offset.zero) {
      return;
    }
    final Offset next =
        _player.position + _moveIntent * (basePlayerMoveSpeed * dtSec);
    final double dist = next.distance;
    _player.position = dist > 0.88 ? (next / dist) * 0.88 : next;
  }

  /// 检查当前曲目进度是否跨越新的 MIDI Meta Marker（`PHASE_2` / `OVERDRIVE`）并驱动首领换相。
  void _syncBossPhaseMarkers(double songMs) {
    final PhaseShiftCue? activeCue = _choreography.phaseAtMs(songMs);
    if (activeCue == null || activeCue.phaseIndex <= _currentBossPhaseIndex) {
      return;
    }

    _currentBossPhaseIndex = activeCue.phaseIndex;
    _highestBossPhaseLabel = activeCue.label;
    final String upper = activeCue.label.toUpperCase();
    if (upper.contains('OVERDRIVE') || activeCue.phaseIndex >= 3) {
      _overdriveIntensity = 1.0;
    } else if (activeCue.phaseIndex == 2) {
      _overdriveIntensity = 0.48;
    }

    String bossId = _config.bossArchetype?.id ?? 'stage_conductor';
    for (final CombatEnemyEntity enemy in _enemies) {
      enemy.phaseIndex = activeCue.phaseIndex;
      enemy.phaseLabel = activeCue.label;
      if (enemy.isBoss) {
        bossId = enemy.id;
        if (enemy.archetype == EnemyArchetype.clockworkBell &&
            enemy.maxShieldHp > 0) {
          enemy.shieldHp = math.max(
            enemy.shieldHp,
            (enemy.maxShieldHp * 0.55).round(),
          );
        }
      }
    }

    _eventBus.publish(
      BossPhaseShiftEvent(
        timestampMs: _elapsedMs.round(),
        bossId: bossId,
        phaseLabel: activeCue.label,
        phaseIndex: activeCue.phaseIndex,
        bpm: activeCue.bpmAfter,
      ),
    );

    _bossShiftRemainingMs = 620.0;
    _phaseMachine.transitionTo(
      CombatBossShiftState(markerLabel: activeCue.label),
      allowReentry: true,
    );
  }

  /// 同步 Channel 3 低音攻击预警射线的生成、蓄力推进、自动招架反制与落点受击结算。
  void _syncTelegraphCues(double songMs) {
    for (final TelegraphCue cue in _choreography.telegraphCues) {
      if (songMs < cue.telegraphStartMs) {
        break;
      }
      if (songMs <= cue.impactTimeMs + 40.0 &&
          !_spawnedTelegraphCueIds.contains(cue.id)) {
        _spawnedTelegraphCueIds.add(cue.id);
        final CombatEnemyEntity? boss = _findActiveBoss();
        final Offset origin = boss?.position ??
            Offset(math.cos(cue.angleRadians), math.sin(cue.angleRadians)) *
                0.86;
        _activeTelegraphs.add(
          ActiveTelegraph(
            cue: cue,
            origin: origin,
            targetPoint: _player.position,
            progress: 0.0,
          ),
        );
      }
    }

    for (int i = _activeTelegraphs.length - 1; i >= 0; i--) {
      final ActiveTelegraph active = _activeTelegraphs[i];
      final double denom = math.max(1.0, active.cue.leadTimeMs);
      active.progress =
          ((songMs - active.cue.telegraphStartMs) / denom).clamp(0.0, 1.0);

      if (!active.impactResolved && songMs >= active.cue.impactTimeMs) {
        active.impactResolved = true;
        if (!active.parried && !active.evadedByDash) {
          if (_player.isParryActive) {
            active.parried = true;
            _player.parryWindowRemainingMs = 0.0;
            _executeParryCounter(
              timingDeltaMs: songMs - active.cue.impactTimeMs,
            );
          } else if (_isPlayerHitByTelegraph(active)) {
            final int rawDmg =
                ((active.cue.isHeavy ? 18 : 12) * _config.difficultyMultiplier)
                    .round();
            _applyDamageToPlayer(rawDmg);
          }
        }
      }

      if (songMs > active.cue.impactTimeMs + 140.0 || active.parried) {
        _activeTelegraphs.removeAt(i);
      }
      if (_isTerminal) {
        break;
      }
    }
  }

  /// 同步 Channel 1/2 和声圣坛在环形舞台上的刷新与超时消散。
  void _syncHarmonyShrines(double songMs, double dtMs) {
    for (final HarmonyShrineCue cue in _choreography.harmonyShrineCues) {
      if (songMs < cue.timeMs) {
        continue;
      }
      if (songMs <= cue.timeMs + 120.0 &&
          !_spawnedShrineCueIds.contains(cue.id) &&
          _activeShrines.length < 3) {
        _spawnedShrineCueIds.add(cue.id);
        final Offset pos = Offset(
              math.cos(cue.spawnAngleRadians),
              math.sin(cue.spawnAngleRadians),
            ) *
            0.52;
        const double lifetimeMs = 4200.0;
        _activeShrines.add(
          ActiveHarmonyShrine(
            cue: cue,
            position: pos,
            remainingMs: lifetimeMs,
            totalMs: lifetimeMs,
          ),
        );
      }
    }

    for (int i = _activeShrines.length - 1; i >= 0; i--) {
      final ActiveHarmonyShrine shrine = _activeShrines[i];
      shrine.remainingMs -= dtMs;
      if (shrine.collected || shrine.remainingMs <= 0.0) {
        _activeShrines.removeAt(i);
      }
    }
  }

  /// 检测玩家是否踏入和声圣坛范围，拾取护盾或爆发能量。
  void _collectNearbyShrines() {
    for (final ActiveHarmonyShrine shrine in _activeShrines) {
      if (shrine.collected) {
        continue;
      }
      if ((_player.position - shrine.position).distance <=
          shrine.radius + 0.055) {
        shrine.collected = true;
        if (shrine.isShieldShrine) {
          _player.shield = math.min(_player.maxShield, _player.shield + 20);
          _spawnPopup(
            label: 'HARMONY SHIELD',
            subLabel: '+20 SHIELD',
            position: shrine.position,
            judgment: BeatJudgment.great,
          );
        } else {
          _addSynergyCharge(0.28);
          if (_isTerminal) {
            return;
          }
          _spawnPopup(
            label: 'RESONANCE ORB',
            subLabel: '+28% SYNERGY',
            position: shrine.position,
            judgment: BeatJudgment.perfect,
          );
        }
      }
    }
  }

  /// 按节拍间隔在星盘外周持续补充常规敌人（不超过同屏上限）。
  void _spawnPeriodicEnemies(double dtMs) {
    if (_config.allowedRegularArchetypes.isEmpty) {
      return;
    }
    _enemySpawnTimerMs -= dtMs;
    if (_enemySpawnTimerMs > 0.0) {
      return;
    }

    final int regularAlive = _enemies
        .where((CombatEnemyEntity e) => !e.isBoss && e.isAlive)
        .length;
    final int cap = _config.bossArchetype != null
        ? math.min(3, _config.maxConcurrentRegularEnemies)
        : _config.maxConcurrentRegularEnemies;

    _enemySpawnTimerMs = _config.bossArchetype != null ? 3200.0 : 1850.0;
    if (regularAlive >= cap) {
      return;
    }

    final List<EnemyArchetype> pool = _config.allowedRegularArchetypes;
    final EnemyArchetype chosen = pool[_enemySerial % pool.length];
    final double angle =
        ((_enemySerial * 2.199) + _rng.nextDouble() * 0.45) % (math.pi * 2.0);
    spawnEnemy(
      chosen,
      position: Offset(math.cos(angle), math.sin(angle)) * 0.80,
    );
  }

  /// 驱动场上全部存活敌人与首领执行策略更新及近身碰撞判定。
  void _stepEnemies(double dtMs, double beatPhase, double bpm) {
    final EnemyStepContext stepContext = EnemyStepContext(
      dtMs: dtMs,
      elapsedSec: _elapsedMs / 1000.0,
      beatPhase: beatPhase,
      bpm: bpm,
      isDownbeatWindow: beatPhase < 0.12,
      playerPosition: _player.position,
      difficultyMultiplier: _config.difficultyMultiplier,
      chillSlowRatio: _modifiers.chillSlowRatio,
      nextProjectileId: _nextProjectileId,
      nextChildEnemyId: () => 'enemy_${++_enemySerial}_split_child',
    );

    for (final CombatEnemyEntity enemy in List<CombatEnemyEntity>.from(_enemies)) {
      if (!enemy.isAlive) {
        continue;
      }
      enemy.frozenRemainingMs = math.max(0.0, enemy.frozenRemainingMs - dtMs);
      enemy.chillRemainingMs = math.max(0.0, enemy.chillRemainingMs - dtMs);
      enemy.hitFlashMs = math.max(0.0, enemy.hitFlashMs - dtMs);

      final IEnemyBehaviorStrategy strategy =
          _enemyRegistry.resolve(enemy.archetype);
      strategy.updateEnemy(enemy: enemy, context: stepContext);

      final double hitDist =
          (enemy.position - _player.position).distance;
      if (!enemy.isFrozen && hitDist <= enemy.archetype.hitRadius + 0.048) {
        if (_player.isParryActive) {
          _player.parryWindowRemainingMs = 0.0;
          _executeParryCounter(timingDeltaMs: 0.0, targetOverride: enemy);
        } else if (!_player.isInvulnerable) {
          final int contactDmg =
              (enemy.archetype.contactDamage * _config.difficultyMultiplier)
                  .round();
          _applyDamageToPlayer(contactDmg);
        }
      }
      if (_isTerminal) {
        break;
      }
    }

    if (!_isTerminal && stepContext.spawnedProjectiles.isNotEmpty) {
      _projectiles.addAll(stepContext.spawnedProjectiles);
    }
  }

  /// 结算日耀过载（`Solar Overdrive`）近身灼烧光环周期伤害。
  void _stepAuraDamage(double dtMs) {
    if (_modifiers.auraDps <= 0) {
      return;
    }
    _auraTickAccumulatorMs += dtMs;
    if (_auraTickAccumulatorMs < 250.0) {
      return;
    }
    _auraTickAccumulatorMs -= 250.0;
    final int tickDmg = math.max(1, (_modifiers.auraDps * 0.25).round());
    for (final CombatEnemyEntity enemy in _enemies) {
      if (enemy.isAlive &&
          (enemy.position - _player.position).distance <= 0.34) {
        _damageEnemy(
          enemy: enemy,
          rawDamage: tickDmg,
          breaksShield: false,
        );
      }
    }
  }

  /// 推进敌我飞行弹道运动、追踪转向及命中/招架碰撞检测（使用快照遍历防御爆发清屏引起的并发修改）。
  void _stepProjectiles(double dtMs) {
    final double dtSec = dtMs / 1000.0;
    for (final CombatProjectile proj
        in List<CombatProjectile>.from(_projectiles.reversed)) {
      if (!_projectiles.contains(proj)) {
        continue;
      }
      proj.remainingLifeMs -= dtMs;
      if (proj.remainingLifeMs <= 0.0 || proj.position.distance > 1.18) {
        _projectiles.remove(proj);
        continue;
      }

      if (proj.fromPlayer && proj.homing) {
        final CombatEnemyEntity? nearest = _findNearestEnemy(proj.position);
        if (nearest != null) {
          final Offset toTarget = nearest.position - proj.position;
          final double dist = toTarget.distance;
          if (dist > 1e-5) {
            final double speed = proj.velocity.distance;
            final Offset desired = (toTarget / dist) * speed;
            final Offset steered =
                Offset.lerp(proj.velocity, desired, (dtSec * 9.0).clamp(0.0, 1.0))!;
            final double steeredMag = steered.distance;
            if (steeredMag > 1e-5) {
              proj.velocity = (steered / steeredMag) * speed;
            }
          }
        }
      }

      proj.position += proj.velocity * dtSec;

      if (proj.fromPlayer) {
        bool consumed = false;
        for (final CombatEnemyEntity enemy
            in List<CombatEnemyEntity>.from(_enemies)) {
          if (!enemy.isAlive || proj.hitEnemyIds.contains(enemy.id)) {
            continue;
          }
          final double hitRadius = proj.radius + enemy.archetype.hitRadius;
          if ((proj.position - enemy.position).distance <= hitRadius) {
            proj.hitEnemyIds.add(enemy.id);
            _damageEnemy(
              enemy: enemy,
              rawDamage: proj.damage,
              breaksShield: proj.breaksShield,
            );
            if (proj.remainingPierce > 0) {
              proj.remainingPierce -= 1;
            } else {
              consumed = true;
              break;
            }
          }
        }
        if (consumed) {
          _projectiles.remove(proj);
        }
      } else {
        final double playerHitDist = proj.radius + 0.052;
        if ((proj.position - _player.position).distance <= playerHitDist) {
          _projectiles.remove(proj);
          if (_player.isParryActive) {
            _player.parryWindowRemainingMs = 0.0;
            _executeParryCounter(timingDeltaMs: 0.0);
          } else {
            _applyDamageToPlayer(proj.damage);
          }
        }
      }
      if (_isTerminal) {
        break;
      }
    }
  }

  /// 在单指混合（`One-Thumb Hybrid`）模式下，当玩家停步驻足且场上有敌人时自动踩拍发起节拍射击。
  void _handleOneThumbAutoStrike(BeatClockSnapshot? beatSnap) {
    if (_controlScheme != ControlScheme.oneThumbHybrid || beatSnap == null) {
      return;
    }
    if (_moveIntent != Offset.zero) {
      return;
    }
    if (beatSnap.beatIndex <= _lastAutoStrikeBeatIndex) {
      return;
    }
    if (!_enemies.any((CombatEnemyEntity e) => e.isAlive)) {
      return;
    }
    if (beatSnap.beatPhase <= 0.14) {
      _lastAutoStrikeBeatIndex = beatSnap.beatIndex;
      performStrike();
    }
  }

  /// 清理本步阵亡敌人，调用 `onDefeated` 生成分裂子微灵并累加得分。
  void _reapDefeatedEnemies() {
    final List<CombatEnemyEntity> spawnedChildren = <CombatEnemyEntity>[];
    final EnemyStepContext defeatCtx = EnemyStepContext(
      dtMs: 0.0,
      elapsedSec: _elapsedMs / 1000.0,
      beatPhase: 0.0,
      bpm: _choreography.initialBpm,
      isDownbeatWindow: false,
      playerPosition: _player.position,
      difficultyMultiplier: _config.difficultyMultiplier,
      chillSlowRatio: _modifiers.chillSlowRatio,
      nextProjectileId: _nextProjectileId,
      nextChildEnemyId: () => 'enemy_${++_enemySerial}_split_child',
    );

    _enemies.removeWhere((CombatEnemyEntity enemy) {
      if (enemy.isAlive) {
        return false;
      }
      _enemiesDefeated += 1;
      _score += enemy.archetype.scoreValue;
      final IEnemyBehaviorStrategy strategy =
          _enemyRegistry.resolve(enemy.archetype);
      spawnedChildren.addAll(
        strategy.onDefeated(defeated: enemy, context: defeatCtx),
      );
      return true;
    });

    if (spawnedChildren.isNotEmpty) {
      _enemies.addAll(spawnedChildren);
    }
  }

  /// 检查是否抵达三选一共鸣卡里程碑（如 35% 与 70%）并抽取 3 张不重复候选卡切入暂停态。
  void _checkDraftMilestones(double songMs) {
    if (!_config.enableResonanceDraft ||
        _choreography.totalDurationMs <= 0.0 ||
        currentPhase != CombatPhaseId.active) {
      return;
    }
    final double progress =
        (songMs / _choreography.totalDurationMs).clamp(0.0, 1.0);
    for (int i = 0; i < _config.draftMilestones.length; i++) {
      if (_triggeredDraftMilestones.contains(i)) {
        continue;
      }
      if (progress >= _config.draftMilestones[i]) {
        _triggeredDraftMilestones.add(i);
        _drawThreeResonanceCards();
        _phaseMachine.transitionTo(const CombatDraftPauseState());
        return;
      }
    }
  }

  /// 按品质权重无放回抽取 3 张各不相同的共鸣卡填充 `_draftChoices`。
  void _drawThreeResonanceCards() {
    _draftChoices.clear();
    final List<ResonanceCard> pool =
        List<ResonanceCard>.from(ResonanceCardCatalog.allCards);
    while (_draftChoices.length < 3 && pool.isNotEmpty) {
      int totalWeight = 0;
      for (final ResonanceCard card in pool) {
        totalWeight += card.rarity.drawWeight;
      }
      int roll = _rng.nextInt(math.max(1, totalWeight));
      int pickedIndex = 0;
      for (int i = 0; i < pool.length; i++) {
        roll -= pool[i].rarity.drawWeight;
        if (roll < 0) {
          pickedIndex = i;
          break;
        }
      }
      _draftChoices.add(pool.removeAt(pickedIndex));
    }
  }

  /// 结算一次成功的完美格挡反伤、破盾、共鸣充能与 `ParrySuccessEvent` 领域事件发布。
  void _executeParryCounter({
    required double timingDeltaMs,
    CombatEnemyEntity? targetOverride,
  }) {
    _parryCount += 1;
    _perfectCount += 1;
    _comboCount += 1;
    _maxCombo = math.max(_maxCombo, _comboCount);
    _lastJudgment = BeatJudgment.perfect;
    _lastTimingErrorMs = timingDeltaMs;
    _applyPerfectMendIfEligible();

    final int reflectedDamage = math.max(
      1,
      (_config.companion.effectiveAttack *
              2.65 *
              _config.companion.parryReflectMultiplier *
              _modifiers.damageMultiplier)
          .round(),
    );

    final CombatEnemyEntity? target =
        targetOverride ?? _findNearestEnemy(_player.position);
    bool shatteredShield = false;
    if (target != null && target.isAlive) {
      shatteredShield = target.hasShield;
      _damageEnemy(
        enemy: target,
        rawDamage: reflectedDamage,
        breaksShield: true,
      );
      _reapDefeatedEnemies();
    }

    if (_modifiers.chillSlowRatio > 0.0) {
      _applyFrostChillAround(_player.position, radius: 0.45);
    }

    _player.invulnerableRemainingMs =
        math.max(_player.invulnerableRemainingMs, 260.0);
    _hitFlashIntensity = 0.92;
    _score += 180 + reflectedDamage;

    final double synergyGain =
        (0.26 * _modifiers.synergyGainMultiplier).clamp(0.05, 1.0);
    _spawnPopup(
      label: shatteredShield ? 'PARRY BREAK!' : 'PERFECT PARRY!',
      subLabel: '+$reflectedDamage DMG',
      position: _player.position + const Offset(0.0, -0.12),
      judgment: BeatJudgment.perfect,
    );

    _eventBus.publish(
      ParrySuccessEvent(
        timestampMs: _elapsedMs.round(),
        reflectedDamage: reflectedDamage,
        timingDeltaMs: timingDeltaMs,
        synergyGain: synergyGain,
      ),
    );

    _checkGuidedGoal();
    if (_checkVictoryConditions()) {
      return;
    }
    _addSynergyCharge(0.26);
    _checkGuidedGoal();
    _checkVictoryConditions();
  }

  /// 对指定敌人调用对应行为策略执行伤害与破盾扣减。
  int _damageEnemy({
    required CombatEnemyEntity enemy,
    required int rawDamage,
    required bool breaksShield,
  }) {
    final IEnemyBehaviorStrategy behavior =
        _enemyRegistry.resolve(enemy.archetype);
    return behavior.applyIncomingDamage(
      enemy: enemy,
      rawDamage: rawDamage,
      breaksShield: breaksShield,
    );
  }

  /// 对玩家结算受击伤害（优先消耗音律护盾，触发短暂受击保护无敌帧，生命归零时切入 `CombatDefeatState`）。
  void _applyDamageToPlayer(int rawDamage) {
    if (_isTerminal || _player.isInvulnerable || rawDamage <= 0) {
      return;
    }
    int remaining = rawDamage;
    if (_player.shield > 0) {
      final int absorbed = math.min(_player.shield, remaining);
      _player.shield -= absorbed;
      remaining -= absorbed;
    }
    if (remaining > 0) {
      _player.hp = math.max(0, _player.hp - remaining);
      _comboCount = 0;
    }
    _player.invulnerableRemainingMs = 380.0;
    _hitFlashIntensity = 1.0;

    _spawnPopup(
      label: remaining > 0 ? '-$remaining HP' : 'SHIELDED',
      subLabel: 'GUARD',
      position: _player.position + const Offset(0.0, 0.08),
      judgment: remaining > 0 ? BeatJudgment.miss : BeatJudgment.offBeat,
    );

    if (!_player.isAlive) {
      _phaseMachine.transitionTo(const CombatDefeatState());
    }
  }

  /// 对场上最近的指定数量敌人触发连环闪电跳跃伤害。
  int _applyChainLightning({
    required int baseDamage,
    required int maxTargets,
  }) {
    final List<CombatEnemyEntity> candidates = _enemies
        .where((CombatEnemyEntity e) => e.isAlive)
        .toList()
      ..sort(
        (CombatEnemyEntity a, CombatEnemyEntity b) =>
            (a.position - _player.position)
                .distance
                .compareTo((b.position - _player.position).distance),
      );
    int dealt = 0;
    final int count = math.min(maxTargets, candidates.length);
    for (int i = 0; i < count; i++) {
      dealt += _damageEnemy(
        enemy: candidates[i],
        rawDamage: math.max(1, baseDamage),
        breaksShield: false,
      );
    }
    return dealt;
  }

  /// 对中心点周围一定半径内的敌人施加霜冻延音减速状态。
  void _applyFrostChillAround(Offset center, {required double radius}) {
    for (final CombatEnemyEntity enemy in _enemies) {
      if (enemy.isAlive && (enemy.position - center).distance <= radius) {
        enemy.chillRemainingMs = math.max(enemy.chillRemainingMs, 2400.0);
      }
    }
  }

  /// 增加灵宠爆发槽能量，若开启 `autoSynergy` 且能量蓄满则立即触发自动爆发技。
  void _addSynergyCharge(double baseDelta, {bool rawDirect = false}) {
    final double scaled =
        rawDirect ? baseDelta : (baseDelta * _modifiers.synergyGainMultiplier);
    _player.synergyGauge = (_player.synergyGauge + scaled).clamp(0.0, 1.0);
    if (_autoSynergyEnabled &&
        (_phaseMachine.currentState?.acceptsCombatInput ?? false) &&
        _player.synergyGauge >= 1.0 - 1e-6) {
      triggerSynergyBurst();
    }
  }

  /// 检查并触发渐进试炼目标完成回调。
  void _checkGuidedGoal() {
    final GuidedTrialGoal? goal = _config.guidedTrialGoal;
    if (goal == null || _guidedGoalCompleted) {
      return;
    }
    if (goal.isSatisfied(
      strikes: _strikeCount,
      dashes: _dashCount,
      parries: _parryCount,
      synergyBursts: _synergyBurstCount,
    )) {
      _guidedGoalCompleted = true;
      onGuidedGoalReached?.call();
      if (goal.autoCompleteVictoryOnGoal) {
        _phaseMachine.transitionTo(const CombatVictoryState());
      }
    }
  }

  /// 检查当前战局是否已达成胜利或失利终态。
  bool _checkVictoryConditions() {
    if (_phaseMachine.currentState?.isTerminal ?? false) {
      return true;
    }
    if (!_player.isAlive) {
      _phaseMachine.transitionTo(const CombatDefeatState());
      return true;
    }
    if (_config.bossArchetype != null) {
      final bool anyBossAlive =
          _enemies.any((CombatEnemyEntity e) => e.isBoss && e.isAlive);
      if (!anyBossAlive && _enemySerial > 0) {
        _phaseMachine.transitionTo(const CombatVictoryState());
        return true;
      }
      return false;
    }

    if (_choreography.totalDurationMs > 0.0 &&
        !_playback.isPlaying &&
        _playback.currentSongMs >= _choreography.totalDurationMs - 1e-3) {
      _phaseMachine.transitionTo(const CombatVictoryState());
      return true;
    }
    return false;
  }

  /// 采样当前拍点时间误差并结合 `cadenceAssist` 与词条宽容度计算节拍判定等级。
  (BeatJudgment, double) _evaluateBeatTiming() {
    final BeatClockSnapshot? snap = _playback.currentBeatSnapshot;
    final double errorMs = snap?.nearestBeatErrorMs ?? 0.0;
    final double absError = errorMs.abs();
    final double assistBonus =
        (_latencyProfile.cadenceAssist ? 45.0 : 0.0) +
        _modifiers.timingWindowBonusMs;

    if (absError <= 45.0 + assistBonus * 0.55) {
      return (BeatJudgment.perfect, errorMs);
    }
    if (absError <= 95.0 + assistBonus) {
      return (BeatJudgment.great, errorMs);
    }
    if (absError <= 160.0 + assistBonus) {
      return (BeatJudgment.offBeat, errorMs);
    }
    return (BeatJudgment.miss, errorMs);
  }

  /// 累加节拍判定统计与连击计数器。
  void _recordBeatJudgment(BeatJudgment judgment, double errorMs) {
    _lastJudgment = judgment;
    _lastTimingErrorMs = errorMs;
    if (judgment.preservesCombo) {
      _comboCount += 1;
      _maxCombo = math.max(_maxCombo, _comboCount);
    } else {
      _comboCount = 0;
    }
    switch (judgment) {
      case BeatJudgment.perfect:
        _perfectCount += 1;
      case BeatJudgment.great:
        _greatCount += 1;
      case BeatJudgment.offBeat:
        _offBeatCount += 1;
      case BeatJudgment.miss:
        _missCount += 1;
    }
  }

  /// 计算当前生效的完美格挡毫秒容差半径。
  double get _effectiveParryWindowMs {
    final double assist = _latencyProfile.cadenceAssist ? 45.0 : 0.0;
    return baseParryWindowMs + assist + _modifiers.timingWindowBonusMs;
  }

  /// 当累计完美判定（含完美打击与完美格挡）达到 4 的整数倍时触发 `Perfect Mend` 生命回复。
  void _applyPerfectMendIfEligible() {
    if (_modifiers.healPerPerfectCycle > 0 &&
        _perfectCount > 0 &&
        (_perfectCount % 4 == 0)) {
      _player.hp = math.min(
        _player.maxHp,
        _player.hp + _modifiers.healPerPerfectCycle,
      );
    }
  }

  /// 获取当前战局是否已进入胜利或失利终态。
  bool get _isTerminal => _phaseMachine.currentState?.isTerminal ?? false;

  /// 获取当前应维持的首领阶段横幅覆盖文本（一阶段返回 null 交由默认活跃横幅处理）。
  String? get _activeBossBannerOverride => _currentBossPhaseIndex > 1
      ? _currentBossPhaseLabel.replaceAll('_', ' ')
      : null;

  /// 获取当前生效的首领阶段英文标签（曲目循环回绕后保持已进入的最高阶段标签）。
  String get _currentBossPhaseLabel {
    final PhaseShiftCue? cue = _choreography.phaseAtMs(_playback.currentSongMs);
    if (cue != null && cue.phaseIndex >= _currentBossPhaseIndex) {
      return cue.label;
    }
    return _highestBossPhaseLabel;
  }

  /// 判断指定曲目毫秒时刻是否处于 Channel 0 主旋律回响连携窗口。
  bool _isMelodyEchoActiveAt(double songMs) {
    for (final MelodyEchoCue cue in _choreography.melodyEchoCues) {
      if (songMs + 95.0 < cue.timeMs) {
        break;
      }
      if (songMs >= cue.timeMs - 95.0 &&
          songMs <= cue.timeMs + cue.durationMs + 95.0) {
        return true;
      }
    }
    return false;
  }

  /// 解析打击朝向：优先采用显式方向，其次自动吸附最近存活敌人，最后回退至玩家当前朝向。
  Offset _resolveAimDirection(Offset? explicitDir) {
    if (explicitDir != null && explicitDir.distance > 1e-4) {
      return explicitDir / explicitDir.distance;
    }
    final CombatEnemyEntity? nearest = _findNearestEnemy(_player.position);
    if (nearest != null) {
      final Offset delta = nearest.position - _player.position;
      if (delta.distance > 1e-4) {
        return delta / delta.distance;
      }
    }
    return Offset(math.cos(_player.facingAngle), math.sin(_player.facingAngle));
  }

  /// 解析冲刺方向：优先采用显式冲刺向量，其次采用当前摇杆移动意图，最后回退至玩家当前面朝方向。
  Offset _resolveDashDirection(Offset? explicitDir) {
    if (explicitDir != null && explicitDir.distance > 1e-4) {
      return explicitDir / explicitDir.distance;
    }
    if (_moveIntent.distance > 1e-4) {
      return _moveIntent / _moveIntent.distance;
    }
    return Offset(math.cos(_player.facingAngle), math.sin(_player.facingAngle));
  }

  /// 查找距离参考点最近的存活敌人。
  CombatEnemyEntity? _findNearestEnemy(Offset from) {
    CombatEnemyEntity? best;
    double bestDist = double.infinity;
    for (final CombatEnemyEntity enemy in List<CombatEnemyEntity>.from(_enemies)) {
      if (!enemy.isAlive) {
        continue;
      }
      final double d = (enemy.position - from).distance;
      if (d < bestDist) {
        bestDist = d;
        best = enemy;
      }
    }
    return best;
  }

  /// 查找场上当前存活的首领单位。
  CombatEnemyEntity? _findActiveBoss() {
    for (final CombatEnemyEntity enemy in _enemies) {
      if (enemy.isBoss && enemy.isAlive) {
        return enemy;
      }
    }
    return null;
  }

  /// 判断玩家在预警落点时刻是否处在与渲染一致的贯穿预警光束走廊内。
  bool _isPlayerHitByTelegraph(ActiveTelegraph telegraph) {
    if (_player.isInvulnerable) {
      return false;
    }
    return _pointToLineSegmentDistance(
          _player.position,
          telegraph.origin,
          telegraph.beamEndPoint,
        ) <=
        (telegraph.cue.isHeavy ? 0.16 : 0.12);
  }

  /// 判断玩家冲刺位移线段是否穿越或擦过与渲染一致的贯穿预警威胁带。
  bool _segmentNearTelegraph(
    Offset dashStart,
    Offset dashEnd,
    ActiveTelegraph telegraph,
  ) {
    final Offset beamStart = telegraph.origin;
    final Offset beamEnd = telegraph.beamEndPoint;
    if (_segmentsProperlyIntersect(dashStart, dashEnd, beamStart, beamEnd)) {
      return true;
    }
    final Offset mid = Offset.lerp(dashStart, dashEnd, 0.5)!;
    final double threshold = telegraph.cue.isHeavy ? 0.22 : 0.18;
    return _pointToLineSegmentDistance(dashStart, beamStart, beamEnd) <=
            threshold ||
        _pointToLineSegmentDistance(mid, beamStart, beamEnd) <= threshold ||
        _pointToLineSegmentDistance(dashEnd, beamStart, beamEnd) <= threshold;
  }

  /// 判断两条二维线段是否在内部发生交叉相交。
  bool _segmentsProperlyIntersect(Offset a, Offset b, Offset c, Offset d) {
    double cross(Offset o, Offset p, Offset q) {
      return (p.dx - o.dx) * (q.dy - o.dy) - (p.dy - o.dy) * (q.dx - o.dx);
    }

    final double d1 = cross(c, d, a);
    final double d2 = cross(c, d, b);
    final double d3 = cross(a, b, c);
    final double d4 = cross(a, b, d);
    return ((d1 > 0.0 && d2 < 0.0) || (d1 < 0.0 && d2 > 0.0)) &&
        ((d3 > 0.0 && d4 < 0.0) || (d3 < 0.0 && d4 > 0.0));
  }

  /// 计算二维点到线段的最近欧氏距离。
  double _pointToLineSegmentDistance(Offset p, Offset a, Offset b) {
    final Offset ab = b - a;
    final double lenSq = ab.dx * ab.dx + ab.dy * ab.dy;
    if (lenSq <= 1e-8) {
      return (p - a).distance;
    }
    final double t =
        (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / lenSq)
            .clamp(0.0, 1.0);
    final Offset proj = Offset(a.dx + ab.dx * t, a.dy + ab.dy * t);
    return (p - proj).distance;
  }

  /// 重置玩家犹豫停滞计时器（一旦有任何操作立即隐藏呼吸手势提示）。
  void _resetHesitation() {
    _hesitationElapsedMs = 0.0;
  }

  /// 计算当前是否应显示渐进试炼呼吸手势动画提示。
  GuidedGestureHintType _resolveActiveGestureHint() {
    final GuidedTrialGoal? goal = _config.guidedTrialGoal;
    if (goal == null ||
        _guidedGoalCompleted ||
        currentPhase != CombatPhaseId.active) {
      return GuidedGestureHintType.none;
    }
    if (_hesitationElapsedMs < _config.hesitationThresholdSec * 1000.0) {
      return GuidedGestureHintType.none;
    }
    return goal.resolveNextHint(
      strikes: _strikeCount,
      dashes: _dashCount,
      parries: _parryCount,
      synergyBursts: _synergyBurstCount,
    );
  }

  /// 生成飘字实例并限制最大同屏飘字条数防止画面杂乱。
  void _spawnPopup({
    required String label,
    required String subLabel,
    required Offset position,
    required BeatJudgment judgment,
  }) {
    if (_popups.length >= 6) {
      _popups.removeAt(0);
    }
    _popups.add(
      FloatingJudgmentPopup(
        id: 'popup_${++_fxSerial}',
        label: label,
        subLabel: subLabel,
        position: position,
        judgment: judgment,
        remainingMs: 680.0,
      ),
    );
  }

  /// 格式化带正负号的毫秒误差字符串。
  String _formatSignedMs(double errorMs) {
    final int rounded = errorMs.round();
    return rounded >= 0 ? '+$rounded ms' : '$rounded ms';
  }

  /// 生成下一个确定性弹道编号。
  String _nextProjectileId() {
    return 'proj_${++_projectileSerial}';
  }

  /// 重新构建不可变帧快照对象。
  void _rebuildSnapshot() {
    final BeatClockSnapshot? beat = _playback.currentBeatSnapshot;
    final double songMs = _playback.currentSongMs;
    _snapshot = CombatArenaSnapshot(
      stageConfig: _config,
      phaseId: _phaseMachine.currentStateId ?? CombatPhaseId.countdown.stateKey,
      phaseBannerText: _phaseBannerText,
      controlScheme: _controlScheme,
      autoSynergyEnabled: _autoSynergyEnabled,
      elapsedSec: _elapsedMs / 1000.0,
      songTimeMs: songMs,
      songDurationMs: _choreography.totalDurationMs,
      bpm: beat?.effectiveBpm ?? _choreography.initialBpm,
      beatIndex: beat?.beatIndex ?? 0,
      barIndex: beat?.barIndex ?? 0,
      beatInBar: beat?.beatInBar ?? 0,
      beatPhase: beat?.beatPhase ?? 0.0,
      lastJudgment: _lastJudgment,
      lastTimingErrorMs: _lastTimingErrorMs,
      comboCount: _comboCount,
      maxCombo: _maxCombo,
      score: _score,
      overdriveIntensity: _overdriveIntensity,
      hitFlashIntensity: _hitFlashIntensity,
      melodyEchoActive: _isMelodyEchoActiveAt(songMs),
      countdownRemainingMs: _countdownRemainingMs,
      player: _player.cloneSnapshot(),
      enemies: List<CombatEnemyEntity>.unmodifiable(
        _enemies.map((CombatEnemyEntity e) => e.cloneSnapshot()),
      ),
      projectiles: List<CombatProjectile>.unmodifiable(
        _projectiles.map((CombatProjectile p) => p.cloneSnapshot()),
      ),
      telegraphs: List<ActiveTelegraph>.unmodifiable(
        _activeTelegraphs.map((ActiveTelegraph t) => t.cloneSnapshot()),
      ),
      shrines: List<ActiveHarmonyShrine>.unmodifiable(
        _activeShrines.map((ActiveHarmonyShrine s) => s.cloneSnapshot()),
      ),
      popups: List<FloatingJudgmentPopup>.unmodifiable(_popups),
      synergyWaves: List<SynergyWaveEffect>.unmodifiable(_synergyWaves),
      activeModifiers: _modifiers,
      draftChoices: List<ResonanceCard>.unmodifiable(_draftChoices),
      draftedCards: List<ResonanceCard>.unmodifiable(_draftedCards),
      strikeCount: _strikeCount,
      dashCount: _dashCount,
      parryCount: _parryCount,
      synergyBurstCount: _synergyBurstCount,
      guidedGoalCompleted: _guidedGoalCompleted,
      activeGestureHint: _resolveActiveGestureHint(),
      lastSlashAngle: _lastSlashAngle,
      lastSlashRemainingMs: _lastSlashRemainingMs,
      resultSummary: _resultSummary,
    );
  }

  /// 重建快照并通知所有监听中的 HUD 与舞台画布重绘。
  void _publishSnapshot() {
    if (_isDisposed) {
      return;
    }
    _rebuildSnapshot();
    notifyListeners();
  }
}

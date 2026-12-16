import '../../../core/core.dart';

/// 战斗生命周期阶段枚举。
///
/// 【职责说明】枚举单局战斗从开场倒计时、激战推进、三选一共鸣卡暂停、首领换相演出、手动暂停到胜利/失败结算的全部阶段。
/// 【设计模式】状态标识值对象枚举（State Identifier Enum）。
/// 【设计原则】单一职责原则（SRP），统一提供稳定状态键名与默认英文横幅标题。
enum CombatPhaseId {
  /// 开场节拍预备倒计时阶段。
  countdown('countdown', 'READY ON THE DOWNBEAT'),

  /// 120Hz 实时节拍动作激战阶段。
  active('active', 'IN RESONANCE'),

  /// 局内三选一共鸣卡暂停选牌阶段。
  draftPause('draft_pause', 'RESONANCE DRAFT'),

  /// 首领跨越 MIDI Marker 换阶段演出阶段。
  bossShift('boss_shift', 'BOSS PHASE SHIFT'),

  /// 玩家手动触发的暂停菜单阶段。
  paused('paused', 'PAUSED'),

  /// 曲目完成或击败首领后的通关胜利阶段。
  victory('victory', 'HARMONY RESTORED'),

  /// 玩家生命归零后的失利结算阶段。
  defeat('defeat', 'CADENCE SHATTERED');

  /// 构造战斗阶段枚举项。
  const CombatPhaseId(this.stateKey, this.defaultBanner);

  /// 与 `IGameState.stateId` 严格对齐的英文状态唯一标识。
  final String stateKey;

  /// 该阶段的默认英文横幅文案。
  final String defaultBanner;
}

/// 战斗阶段状态机共享协调上下文契约。
///
/// 【职责说明】向各 `ICombatPhaseState` 具体状态暴露音频回放启停、横幅文案更新与结算钩子，隔离控制器庞杂内部实现。
/// 【设计模式】状态模式（State Pattern）窄上下文接口（Narrow Context Interface）。
/// 【设计原则】接口隔离原则（ISP）与依赖倒置原则（DIP），状态类仅调用生命周期切换所需的最小契约。
abstract interface class CombatPhaseMachineContext {
  /// 更新当前顶部或中央展示的英文阶段横幅文本。
  void setPhaseBanner(String text);

  /// 根据当前阶段需求同步启动或挂起底层 MIDI 回放控制器。
  void setPlaybackRunning(bool running);

  /// 在进入首领换相阶段时触发震动与闪光反馈。
  void notifyBossShiftEntered(String markerLabel);

  /// 在进入胜利或失败终态时封存本局结算战绩摘要。
  void finalizeOutcome({required bool victory});
}

/// 战斗生命周期状态抽象接口。
///
/// 【职责说明】扩展核心层 `IGameState`，为每个战斗阶段声明是否推进战场物理与是否响应玩家战斗输入。
/// 【设计模式】状态模式（State Pattern）抽象状态接口。
/// 【设计原则】开闭原则（OCP）与里氏替换原则（LSP），通过状态多态消除布尔标志位泥潭。
abstract interface class ICombatPhaseState
    implements IGameState<CombatPhaseMachineContext> {
  /// 当前状态对应的阶段枚举值。
  CombatPhaseId get phase;

  /// 该状态下 `tick()` 是否允许推进战场实体物理与乐谱时钟。
  bool get simulatesArena;

  /// 该状态下是否接受玩家移动、打击、冲刺、格挡与爆发操作。
  bool get acceptsCombatInput;

  /// 该状态是否属于单局已结束的终态（胜利或失败）。
  bool get isTerminal;
}

/// 开场节拍预备倒计时状态（`CombatCountdownState`）。
///
/// 【职责说明】在正式开战前提供短暂预备节拍缓冲，冻结音频推进与敌方攻击，待倒计时归零后切入 `CombatActiveState`。
/// 【设计模式】状态模式（State）具体状态类。
/// 【设计原则】单一职责原则（SRP），隔离进场过渡与正式战斗。
class CombatCountdownState implements ICombatPhaseState {
  /// 构造开场倒计时状态。
  const CombatCountdownState();

  @override
  CombatPhaseId get phase => CombatPhaseId.countdown;

  @override
  String get stateId => CombatPhaseId.countdown.stateKey;

  @override
  bool get simulatesArena => false;

  @override
  bool get acceptsCombatInput => false;

  @override
  bool get isTerminal => false;

  @override
  void onEnter(CombatPhaseMachineContext context) {
    context.setPlaybackRunning(false);
    context.setPhaseBanner(phase.defaultBanner);
  }

  @override
  void onExit(CombatPhaseMachineContext context) {}
}

/// 120Hz 实时激战运行状态（`CombatActiveState`）。
///
/// 【职责说明】激活 MIDI 多声部回放、节拍时钟、敌我弹道物理与全套节拍输入判定。
/// 【设计模式】状态模式（State）具体状态类。
/// 【设计原则】单一职责原则（SRP），进入时自动唤醒乐曲回放。
class CombatActiveState implements ICombatPhaseState {
  /// 构造实时激战运行状态。
  const CombatActiveState({this.bannerOverride});

  /// 可选自定义阶段横幅文案（如从首领换相返回后保留阶段名）。
  final String? bannerOverride;

  @override
  CombatPhaseId get phase => CombatPhaseId.active;

  @override
  String get stateId => CombatPhaseId.active.stateKey;

  @override
  bool get simulatesArena => true;

  @override
  bool get acceptsCombatInput => true;

  @override
  bool get isTerminal => false;

  @override
  void onEnter(CombatPhaseMachineContext context) {
    context.setPlaybackRunning(true);
    context.setPhaseBanner(bannerOverride ?? phase.defaultBanner);
  }

  @override
  void onExit(CombatPhaseMachineContext context) {}
}

/// 局内三选一共鸣卡选牌暂停状态（`CombatDraftPauseState`）。
///
/// 【职责说明】在 35% / 70% 里程碑进入选卡时立即挂起战场物理与乐曲播放，等待玩家从 3 张共鸣卡中择一强化。
/// 【设计模式】状态模式（State）具体状态类。
/// 【设计原则】单一职责原则（SRP），确保选卡期间零偷袭伤害、零节拍漏判。
class CombatDraftPauseState implements ICombatPhaseState {
  /// 构造三选一共鸣卡暂停状态。
  const CombatDraftPauseState();

  @override
  CombatPhaseId get phase => CombatPhaseId.draftPause;

  @override
  String get stateId => CombatPhaseId.draftPause.stateKey;

  @override
  bool get simulatesArena => false;

  @override
  bool get acceptsCombatInput => false;

  @override
  bool get isTerminal => false;

  @override
  void onEnter(CombatPhaseMachineContext context) {
    context.setPlaybackRunning(false);
    context.setPhaseBanner(phase.defaultBanner);
  }

  @override
  void onExit(CombatPhaseMachineContext context) {}
}

/// 首领跨越 MIDI Marker 换阶段演出状态（`CombatBossShiftState`）。
///
/// 【职责说明】当乐谱抵达 `PHASE_2` 或 `OVERDRIVE` 标记时展示高张力换相横幅与震颤反馈，演出计时结束后无缝衔接回 `CombatActiveState`。
/// 【设计模式】状态模式（State）具体状态类。
/// 【设计原则】单一职责原则（SRP），让音乐段落高潮与首领阶段蜕变同步可感。
class CombatBossShiftState implements ICombatPhaseState {
  /// 构造首领换阶段演出状态并携带当前触发的英文阶段标签。
  const CombatBossShiftState({required this.markerLabel});

  /// MIDI Meta Marker 中的英文阶段标签（如 `PHASE_2`、`OVERDRIVE`）。
  final String markerLabel;

  @override
  CombatPhaseId get phase => CombatPhaseId.bossShift;

  @override
  String get stateId => CombatPhaseId.bossShift.stateKey;

  @override
  bool get simulatesArena => true;

  @override
  bool get acceptsCombatInput => true;

  @override
  bool get isTerminal => false;

  @override
  void onEnter(CombatPhaseMachineContext context) {
    context.setPlaybackRunning(true);
    context.setPhaseBanner(markerLabel.replaceAll('_', ' '));
    context.notifyBossShiftEntered(markerLabel);
  }

  @override
  void onExit(CombatPhaseMachineContext context) {}
}

/// 玩家手动暂停菜单状态（`CombatPausedState`）。
///
/// 【职责说明】响应顶部暂停按钮或应用后台切换，冻结乐曲与物理推进直至玩家点击继续或撤退。
/// 【设计模式】状态模式（State）具体状态类。
/// 【设计原则】单一职责原则（SRP），提供干净无副作用的挂起边界。
class CombatPausedState implements ICombatPhaseState {
  /// 构造手动暂停状态。
  const CombatPausedState();

  @override
  CombatPhaseId get phase => CombatPhaseId.paused;

  @override
  String get stateId => CombatPhaseId.paused.stateKey;

  @override
  bool get simulatesArena => false;

  @override
  bool get acceptsCombatInput => false;

  @override
  bool get isTerminal => false;

  @override
  void onEnter(CombatPhaseMachineContext context) {
    context.setPlaybackRunning(false);
    context.setPhaseBanner(phase.defaultBanner);
  }

  @override
  void onExit(CombatPhaseMachineContext context) {}
}

/// 关卡胜利结算终态（`CombatVictoryState`）。
///
/// 【职责说明】停止战场敌对结算与回放，触发战绩星级封存并呈现通关结算面板。
/// 【设计模式】状态模式（State）具体终态类。
/// 【设计原则】单一职责原则（SRP），确保胜利结算只执行一次且不可被迟到伤害篡改。
class CombatVictoryState implements ICombatPhaseState {
  /// 构造关卡胜利终态。
  const CombatVictoryState();

  @override
  CombatPhaseId get phase => CombatPhaseId.victory;

  @override
  String get stateId => CombatPhaseId.victory.stateKey;

  @override
  bool get simulatesArena => false;

  @override
  bool get acceptsCombatInput => false;

  @override
  bool get isTerminal => true;

  @override
  void onEnter(CombatPhaseMachineContext context) {
    context.setPlaybackRunning(false);
    context.setPhaseBanner(phase.defaultBanner);
    context.finalizeOutcome(victory: true);
  }

  @override
  void onExit(CombatPhaseMachineContext context) {}
}

/// 关卡失利结算终态（`CombatDefeatState`）。
///
/// 【职责说明】在玩家生命值耗尽时停止回放与物理模拟，封存当前战绩并展示重试引导结算面板。
/// 【设计模式】状态模式（State）具体终态类。
/// 【设计原则】单一职责原则（SRP），与胜利终态对称管理结算收敛。
class CombatDefeatState implements ICombatPhaseState {
  /// 构造关卡失利终态。
  const CombatDefeatState();

  @override
  CombatPhaseId get phase => CombatPhaseId.defeat;

  @override
  String get stateId => CombatPhaseId.defeat.stateKey;

  @override
  bool get simulatesArena => false;

  @override
  bool get acceptsCombatInput => false;

  @override
  bool get isTerminal => true;

  @override
  void onEnter(CombatPhaseMachineContext context) {
    context.setPlaybackRunning(false);
    context.setPhaseBanner(phase.defaultBanner);
    context.finalizeOutcome(victory: false);
  }

  @override
  void onExit(CombatPhaseMachineContext context) {}
}

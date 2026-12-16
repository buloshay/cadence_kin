import '../../../core/core.dart';
import 'onboarding_models.dart';

/// 新手引导状态机窄上下文协调契约。
///
/// 【职责说明】向各具体引导状态暴露阶段落位与步骤完成领域事件广播钩子，隔离控制器存储与感官细节。
/// 【设计模式】状态模式（State Pattern）窄上下文接口（Narrow Context）。
/// 【设计原则】接口隔离原则（ISP）与依赖倒置原则（DIP），状态实现仅依赖最小切换契约。
abstract interface class IOnboardingStateContext {
  /// 将当前激活的引导阶段同步写入宿主状态。
  void applyStage(OnboardingStageId stage);

  /// 向领域事件总线发布一条步骤完成或跳过事件。
  void emitStepEvent(OnboardingStepCompletedEvent event);
}

/// 渐进新手引导状态抽象接口。
///
/// 【职责说明】扩展核心 `IGameState`，为每个新手引导阶段绑定 `OnboardingStageId`、下一跳目标状态与终态判定。
/// 【设计模式】状态模式（State Pattern）抽象状态接口。
/// 【设计原则】开闭原则（OCP）与里氏替换原则（LSP），各引导步骤以独立状态对象封装自身迁移语义。
abstract interface class IOnboardingState
    implements IGameState<IOnboardingStateContext> {
  /// 当前状态对应的引导阶段枚举标识。
  OnboardingStageId get stage;

  /// 当前状态是否为引导流程终态。
  bool get isTerminal;

  /// 返回顺次完成后应迁移到的下一个状态实例，终态返回空值。
  IOnboardingState? createNextState();
}

/// 第 0 步：零表单心跳孵蛋唤醒状态（`EggAwakeningState`）。
///
/// 【职责说明】承载 76 BPM 首只灵宠（Lyra）三次心跳唤醒仪式阶段，完成后切入 `Trial00aState`。
/// 【设计模式】状态模式（State）具体状态类。
/// 【设计原则】单一职责原则（SRP），专注冷启动首屏唤醒阶段状态落位。
class EggAwakeningState implements IOnboardingState {
  /// 构造孵蛋唤醒阶段状态。
  const EggAwakeningState();

  @override
  OnboardingStageId get stage => OnboardingStageId.awakening;

  @override
  String get stateId => OnboardingStageId.awakening.id;

  @override
  bool get isTerminal => false;

  @override
  IOnboardingState? createNextState() => const Trial00aState();

  @override
  void onEnter(IOnboardingStateContext context) {
    context.applyStage(stage);
  }

  @override
  void onExit(IOnboardingStateContext context) {}
}

/// 第 1 步：试炼 00a 节拍打击状态（`Trial00aState`）。
///
/// 【职责说明】管理 76 BPM 首次节拍打击微试炼阶段，达成 3 次打击后切入 `Trial00bState`。
/// 【设计模式】状态模式（State）具体状态类。
/// 【设计原则】单一职责原则（SRP），绑定 `00a_first_heartbeat.mid` 试炼生命周期。
class Trial00aState implements IOnboardingState {
  /// 构造试炼 00a 阶段状态。
  const Trial00aState();

  @override
  OnboardingStageId get stage => OnboardingStageId.trial00a;

  @override
  String get stateId => OnboardingStageId.trial00a.id;

  @override
  bool get isTerminal => false;

  @override
  IOnboardingState? createNextState() => const Trial00bState();

  @override
  void onEnter(IOnboardingStateContext context) {
    context.applyStage(stage);
  }

  @override
  void onExit(IOnboardingStateContext context) {}
}

/// 第 2 步：试炼 00b 节拍冲刺闪避状态（`Trial00bState`）。
///
/// 【职责说明】管理 82 BPM 预警射线穿越冲刺微试炼阶段，达成 2 次冲刺后切入 `Trial00cState`。
/// 【设计模式】状态模式（State）具体状态类。
/// 【设计原则】单一职责原则（SRP），绑定 `00b_echo_step.mid` 试炼生命周期。
class Trial00bState implements IOnboardingState {
  /// 构造试炼 00b 阶段状态。
  const Trial00bState();

  @override
  OnboardingStageId get stage => OnboardingStageId.trial00b;

  @override
  String get stateId => OnboardingStageId.trial00b.id;

  @override
  bool get isTerminal => false;

  @override
  IOnboardingState? createNextState() => const Trial00cState();

  @override
  void onEnter(IOnboardingStateContext context) {
    context.applyStage(stage);
  }

  @override
  void onExit(IOnboardingStateContext context) {}
}

/// 第 3 步：试炼 00c 完美格挡反制状态（`Trial00cState`）。
///
/// 【职责说明】管理 88 BPM 金窗完美格挡破盾微试炼阶段，达成 2 次格挡后切入 `Trial00dState`。
/// 【设计模式】状态模式（State）具体状态类。
/// 【设计原则】单一职责原则（SRP），绑定 `00c_counter_chime.mid` 试炼生命周期。
class Trial00cState implements IOnboardingState {
  /// 构造试炼 00c 阶段状态。
  const Trial00cState();

  @override
  OnboardingStageId get stage => OnboardingStageId.trial00c;

  @override
  String get stateId => OnboardingStageId.trial00c.id;

  @override
  bool get isTerminal => false;

  @override
  IOnboardingState? createNextState() => const Trial00dState();

  @override
  void onEnter(IOnboardingStateContext context) {
    context.applyStage(stage);
  }

  @override
  void onExit(IOnboardingStateContext context) {}
}

/// 第 4 步：试炼 00d 破壳二重奏首领与共鸣爆发状态（`Trial00dState`）。
///
/// 【职责说明】管理 92 BPM 迷你首领交锋与灵宠共鸣爆发试炼阶段，完成后切入 `CalibrationLabState`。
/// 【设计模式】状态模式（State）具体状态类。
/// 【设计原则】单一职责原则（SRP），绑定 `00d_hatching_duet.mid` 试炼生命周期。
class Trial00dState implements IOnboardingState {
  /// 构造试炼 00d 阶段状态。
  const Trial00dState();

  @override
  OnboardingStageId get stage => OnboardingStageId.trial00d;

  @override
  String get stateId => OnboardingStageId.trial00d.id;

  @override
  bool get isTerminal => false;

  @override
  IOnboardingState? createNextState() => const CalibrationLabState();

  @override
  void onEnter(IOnboardingStateContext context) {
    context.applyStage(stage);
  }

  @override
  void onExit(IOnboardingStateContext context) {}
}

/// 第 5 步：声画延迟校准实验室状态（`CalibrationLabState`）。
///
/// 【职责说明】管理 8 次踩拍截尾均值校准与手动滑块微调阶段，确认后切入 `OnboardingCompletedState`。
/// 【设计模式】状态模式（State）具体状态类。
/// 【设计原则】单一职责原则（SRP），隔离延迟校准与战斗试炼阶段。
class CalibrationLabState implements IOnboardingState {
  /// 构造声画延迟校准实验室状态。
  const CalibrationLabState();

  @override
  OnboardingStageId get stage => OnboardingStageId.calibration;

  @override
  String get stateId => OnboardingStageId.calibration.id;

  @override
  bool get isTerminal => false;

  @override
  IOnboardingState? createNextState() => const OnboardingCompletedState();

  @override
  void onEnter(IOnboardingStateContext context) {
    context.applyStage(stage);
  }

  @override
  void onExit(IOnboardingStateContext context) {}
}

/// 第 6 步：渐进新手引导完成终态（`OnboardingCompletedState`）。
///
/// 【职责说明】标记新手主引导流程圆满结束，放行玩家进入庇护所活体合唱与四幕战役星图。
/// 【设计模式】状态模式（State）具体终态类。
/// 【设计原则】单一职责原则（SRP），确保终态不可继续向后越界推进。
class OnboardingCompletedState implements IOnboardingState {
  /// 构造引导完成终态。
  const OnboardingCompletedState();

  @override
  OnboardingStageId get stage => OnboardingStageId.completed;

  @override
  String get stateId => OnboardingStageId.completed.id;

  @override
  bool get isTerminal => true;

  @override
  IOnboardingState? createNextState() => null;

  @override
  void onEnter(IOnboardingStateContext context) {
    context.applyStage(stage);
  }

  @override
  void onExit(IOnboardingStateContext context) {}
}

/// 四层渐进新手引导有限状态机。
///
/// 【职责说明】继承 `BaseStateMachine` 统筹 `awakening -> trial00a -> trial00b -> trial00c -> trial00d -> calibration -> completed` 顺序迁移、任意跳步与一键跳过，并在步骤切换时广播 `OnboardingStepCompletedEvent`。
/// 【设计模式】状态模式（State Pattern）上下文状态机与简单状态工厂。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）与里氏替换原则（LSP）。
class OnboardingStateMachine
    extends BaseStateMachine<IOnboardingStateContext, IOnboardingState> {
  /// 构造新手引导状态机并立即切入指定初始阶段。
  OnboardingStateMachine({
    required super.context,
    OnboardingStageId initialStage = OnboardingStageId.awakening,
  }) : super(initialState: stateForStage(initialStage));

  /// 根据阶段枚举返回对应的不可变状态实例。
  static IOnboardingState stateForStage(OnboardingStageId stage) {
    return switch (stage) {
      OnboardingStageId.awakening => const EggAwakeningState(),
      OnboardingStageId.trial00a => const Trial00aState(),
      OnboardingStageId.trial00b => const Trial00bState(),
      OnboardingStageId.trial00c => const Trial00cState(),
      OnboardingStageId.trial00d => const Trial00dState(),
      OnboardingStageId.calibration => const CalibrationLabState(),
      OnboardingStageId.completed => const OnboardingCompletedState(),
    };
  }

  /// 获取当前激活状态对应的引导阶段枚举。
  OnboardingStageId get currentStage =>
      currentState?.stage ?? OnboardingStageId.awakening;

  /// 完成或跳过当前单个阶段并顺序迁移至下一阶段，同时发出步骤完成领域事件。
  bool advanceNext({
    required int timestampMs,
    bool skipped = false,
  }) {
    final IOnboardingState? active = currentState;
    if (active == null || active.isTerminal) {
      return false;
    }
    final IOnboardingState? next = active.createNextState();
    if (next == null) {
      return false;
    }
    context.emitStepEvent(
      OnboardingStepCompletedEvent(
        timestampMs: timestampMs,
        stepId: active.stage.id,
        stepIndex: active.stage.stepIndex,
        skipped: skipped,
      ),
    );
    return transitionTo(next);
  }

  /// 显式切换至任意目标引导阶段（供存档恢复、实验室重开或重播引导调用）。
  bool transitionToStage(
    OnboardingStageId targetStage, {
    bool allowReentry = false,
  }) {
    return transitionTo(
      stateForStage(targetStage),
      allowReentry: allowReentry,
    );
  }

  /// 一键跳过剩余新手引导直达 `OnboardingCompletedState` 并广播 `skipped: true` 领域事件。
  bool skipToCompleted({required int timestampMs}) {
    final IOnboardingState? active = currentState;
    if (active != null && active.isTerminal) {
      return false;
    }
    final OnboardingStageId departedStage =
        active?.stage ?? OnboardingStageId.awakening;
    context.emitStepEvent(
      OnboardingStepCompletedEvent(
        timestampMs: timestampMs,
        stepId: departedStage.id,
        stepIndex: departedStage.stepIndex,
        skipped: true,
      ),
    );
    return transitionTo(const OnboardingCompletedState());
  }
}

/// 泛型游戏状态契约接口。
///
/// 【职责说明】定义新手引导阶段机、战斗生命周期状态机等场景中单个状态的进入与退出钩子。
/// 【设计模式】状态模式（State）抽象状态接口。
/// 【设计原则】开闭原则（OCP）与接口隔离原则（ISP），新增状态无需修改状态机调度核心。
abstract interface class IGameState<C> {
  /// 当前状态的稳定英文唯一标识符。
  String get stateId;

  /// 切换到该状态时触发的进入回调。
  void onEnter(C context);

  /// 离开该状态前触发的退出清理回调。
  void onExit(C context);
}

/// 泛型基础有限状态机。
///
/// 【职责说明】统一管理当前活跃状态、有序执行退出与进入钩子，并记录状态流转轨迹。
/// 【设计模式】状态模式（State）上下文协调器（Context）。
/// 【设计原则】依赖倒置原则（DIP）与单一职责原则（SRP），仅依赖泛型状态接口完成切换。
class BaseStateMachine<C, S extends IGameState<C>> {
  /// 构造基础状态机并绑定共享上下文对象，可选传入初始状态。
  BaseStateMachine({
    required C context,
    S? initialState,
  }) : _context = context {
    if (initialState != null) {
      transitionTo(initialState);
    }
  }

  final C _context;
  S? _currentState;
  /// 记录从初始化以来的状态迁移轨迹。
  final List<String> _transitionHistory = <String>[];

  /// 获取状态机绑定的业务上下文对象。
  C get context => _context;

  /// 获取当前处于激活状态的状态实例，未启动时为 null。
  S? get currentState => _currentState;

  /// 获取当前激活状态的英文标识符，未启动时为 null。
  String? get currentStateId => _currentState?.stateId;

  /// 返回从初始化以来的状态迁移标识只读列表。
  List<String> get transitionHistory {
    return List<String>.unmodifiable(_transitionHistory);
  }

  /// 判断当前是否处于指定标识符对应的状态。
  bool isInState(String stateId) => _currentState?.stateId == stateId;

  /// 迁移至目标状态，默认跳过同标识重复进入以防止副作用重入。
  bool transitionTo(S nextState, {bool allowReentry = false}) {
    final S? previous = _currentState;
    if (!allowReentry && previous != null && previous.stateId == nextState.stateId) {
      return false;
    }
    previous?.onExit(_context);
    _currentState = nextState;
    _transitionHistory.add(nextState.stateId);
    nextState.onEnter(_context);
    return true;
  }

  /// 退出当前激活状态并将状态机重置为空闲未启动态。
  void reset() {
    final S? previous = _currentState;
    if (previous != null) {
      previous.onExit(_context);
    }
    _currentState = null;
  }
}

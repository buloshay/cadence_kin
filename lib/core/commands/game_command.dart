/// 游戏可撤销命令抽象接口。
///
/// 【职责说明】将庇护所喂食、遗物镶嵌、天赋激活与灵宠命名等变更封装为可逆操作单元。
/// 【设计模式】命令模式（Command）核心契约。
/// 【设计原则】开闭原则（OCP）与依赖倒置原则（DIP），历史栈无需感知具体业务命令实现。
abstract interface class IGameCommand {
  /// 面向调试或界面撤销提示的英文操作标签。
  String get label;

  /// 执行当前命令对应的状态变更。
  void execute();

  /// 回滚当前命令产生的状态变更，使系统恢复至执行前快照。
  void undo();
}

/// 支持有限深度撤销与重做的命令历史栈。
///
/// 【职责说明】维护执行历史与重做历史双栈，自动裁剪超出最大深度的旧记录。
/// 【设计模式】命令模式（Command）调用者（Invoker）与历史管理器。
/// 【设计原则】单一职责原则（SRP），专注维护命令栈顺序与撤销重做一致性。
class CommandHistoryStack {
  /// 默认保留的最大撤销历史深度。
  static const int defaultMaxDepth = 32;

  /// 构造命令历史栈，可自定义最大历史深度（必须大于 0）。
  CommandHistoryStack({int maxDepth = defaultMaxDepth})
      : assert(maxDepth > 0, 'maxDepth must be positive'),
        maxDepth = maxDepth < 1 ? defaultMaxDepth : maxDepth;

  /// 撤销栈允许保留的最大命令条数。
  final int maxDepth;

  /// 内部撤销命令栈。
  final List<IGameCommand> _undoStack = <IGameCommand>[];

  /// 内部重做命令栈。
  final List<IGameCommand> _redoStack = <IGameCommand>[];

  /// 当前是否存在可撤销的命令。
  bool get canUndo => _undoStack.isNotEmpty;

  /// 当前是否存在可重做的命令。
  bool get canRedo => _redoStack.isNotEmpty;

  /// 当前撤销栈中的命令数量。
  int get undoCount => _undoStack.length;

  /// 当前重做栈中的命令数量。
  int get redoCount => _redoStack.length;

  /// 返回撤销栈从旧到新的不可变标签列表。
  List<String> get undoLabels => List<String>.unmodifiable(
        _undoStack.map((IGameCommand cmd) => cmd.label),
      );

  /// 返回重做栈从旧到新的不可变标签列表。
  List<String> get redoLabels => List<String>.unmodifiable(
        _redoStack.map((IGameCommand cmd) => cmd.label),
      );

  /// 立即执行指定命令并压入撤销栈，同时清空失效的重做分支。
  void executeAndPush(IGameCommand command) {
    command.execute();
    _undoStack.add(command);
    if (_undoStack.length > maxDepth) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  /// 撤销最近一次执行的命令并将其转入重做栈，成功返回 true。
  bool undo() {
    if (_undoStack.isEmpty) {
      return false;
    }
    final IGameCommand command = _undoStack.removeLast();
    command.undo();
    _redoStack.add(command);
    return true;
  }

  /// 重新执行最近一次被撤销的命令并压回撤销栈，成功返回 true。
  bool redo() {
    if (_redoStack.isEmpty) {
      return false;
    }
    final IGameCommand command = _redoStack.removeLast();
    command.execute();
    _undoStack.add(command);
    if (_undoStack.length > maxDepth) {
      _undoStack.removeAt(0);
    }
    return true;
  }

  /// 清空全部撤销与重做记录。
  void clear() {
    _undoStack.clear();
    _redoStack.clear();
  }
}

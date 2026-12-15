export 'commands/game_command.dart';
export 'di/service_locator.dart';
export 'events/domain_event.dart';
export 'events/domain_event_bus.dart';
export 'models/core_types.dart';
export 'persistence/local_vault.dart';
export 'state/state_machine.dart';

/// 核心基础设施层元数据描述符。
///
/// 【职责说明】集中声明核心层版本号、持久化模式版本与模块清单，便于启动自检与诊断日志输出。
/// 【设计模式】外观模式（Facade）聚合导出入口与不可变描述符。
/// 【设计原则】单一职责原则（SRP）与迪米特法则（LoD），外部模块只需导入 core.dart 即可使用核心能力。
class CoreLayerManifest {
  /// 私有构造器，防止外部实例化纯静态元数据描述符。
  const CoreLayerManifest._();

  /// 核心基础设施层语义化版本号。
  static const String layerVersion = '1.0.0';

  /// 当前本地存储信封模式版本号。
  static const int vaultSchemaVersion = 1;

  /// 命令历史栈默认最大深度常量。
  static const int defaultCommandHistoryDepth = 32;

  /// 核心层包含的子模块英文标识列表。
  static const List<String> modules = <String>[
    'events',
    'commands',
    'state',
    'models',
    'persistence',
    'di',
  ];

  /// 生成用于启动诊断的结构化摘要映射。
  static Map<String, Object> describe() {
    return <String, Object>{
      'layer': 'core',
      'version': layerVersion,
      'vaultSchemaVersion': vaultSchemaVersion,
      'defaultCommandHistoryDepth': defaultCommandHistoryDepth,
      'moduleCount': modules.length,
    };
  }
}

/// Cadence Kin 非标双极设计系统统一导出入口。
///
/// 职责：集中暴露主题令牌、抽象工厂、主题作用域、手绘资产目录与精灵头像、表面装饰器、120Hz 灵宠/徽记绘制器及全套零 Material 控件。
library;

export 'assets/kin_asset_catalog.dart';
export 'decorators/kin_surface_decorators.dart';
export 'painters/cadence_emblem_painter.dart';
export 'painters/kin_creature_painter.dart';
export 'theme/kin_theme_factory.dart';
export 'theme/kin_theme_scope.dart';
export 'theme/kin_theme_tokens.dart';
export 'widgets/kin_buttons.dart';
export 'widgets/kin_containers.dart';
export 'widgets/kin_controls.dart';
export 'widgets/kin_overlays.dart';

/// 非标双极设计系统层元数据描述符。
///
/// 【职责说明】集中声明设计系统版本号、无障碍对比度基准、最小触控尺寸门槛及公开组件清单，供启动自检与诊断快照读取。
/// 【设计模式】外观模式（Facade）聚合导出入口与只读元数据常量描述符。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），对外暴露单一导入入口并隔离内部子目录结构。
class DesignSystemManifest {
  /// 私有构造器，禁止外部实例化纯静态设计系统清单类。
  const DesignSystemManifest._();

  /// 设计系统语义化版本号。
  static const String systemVersion = '1.0.0';

  /// 强制执行的 WCAG AA 最小文本对比度阈值。
  static const double minWcagContrastRatio = 4.5;

  /// 强制执行的移动端可交互控件最小触控边长（逻辑像素）。
  static const double minInteractiveTouchSize = 48.0;

  /// 底部悬浮导航坞强制最小高度（逻辑像素）。
  static const double minNavDockHeight = 56.0;

  /// 设计系统内置公开组件与绘制器英文标识清单。
  static const List<String> components = <String>[
    'KinThemeScope',
    'KinThemeController',
    'KinAssetCatalog',
    'KinUiImageCache',
    'KinSpriteAvatar',
    'GrainAuraDecorator',
    'BeatGlowDecorator',
    'HardBevelDecorator',
    'TelegraphPulseDecorator',
    'CadenceEmblemPainter',
    'KinCreaturePainter',
    'KinGlyphIcon',
    'KinButton',
    'KinIconButton',
    'KinCard',
    'KinNavDock',
    'KinBadge',
    'KinSegmentedBar',
    'KinSlider',
    'KinProgressGauge',
    'KinModalSheet',
    'KinToastBanner',
    'CoachmarkSpotlight',
  ];

  /// 生成用于运行时诊断的设计系统元数据摘要映射。
  static Map<String, Object> describe() {
    return <String, Object>{
      'layer': 'design_system',
      'systemVersion': systemVersion,
      'minWcagContrastRatio': minWcagContrastRatio,
      'minInteractiveTouchSize': minInteractiveTouchSize,
      'minNavDockHeight': minNavDockHeight,
      'componentCount': components.length,
    };
  }
}

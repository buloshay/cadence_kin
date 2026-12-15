import 'package:flutter/widgets.dart';

import 'kin_theme_factory.dart';
import 'kin_theme_tokens.dart';

/// 主题极性热切换控制器。
///
/// 【职责说明】持有当前主题极性与主题快照，支持在暗夜星穹与晨光草甸之间无重启热切换并通知子树重建。
/// 【设计模式】观察者模式（Observer / ChangeNotifier）与抽象工厂协作。
/// 【设计原则】单一职责原则（SRP）、依赖倒置原则（DIP）。
class KinThemeController extends ChangeNotifier {
  /// 创建主题控制器，默认使用暗夜星穹主题。
  KinThemeController({
    KinThemePolarity initialPolarity = KinThemePolarity.twilightConservatory,
  }) : _polarity = initialPolarity,
       _theme = KinThemeFactoryRegistry.buildFor(initialPolarity);

  KinThemePolarity _polarity;
  KinThemeData _theme;

  /// 获取当前激活的主题极性。
  KinThemePolarity get polarity => _polarity;

  /// 获取当前激活的主题数据包。
  KinThemeData get theme => _theme;

  /// 切换到指定的主题极性。
  void setPolarity(KinThemePolarity nextPolarity) {
    if (_polarity == nextPolarity) {
      return;
    }
    _polarity = nextPolarity;
    _theme = KinThemeFactoryRegistry.buildFor(nextPolarity);
    notifyListeners();
  }

  /// 在暗夜星穹与晨光草甸之间切换极性。
  void togglePolarity() {
    setPolarity(
      _polarity == KinThemePolarity.twilightConservatory
          ? KinThemePolarity.sunlitMeadow
          : KinThemePolarity.twilightConservatory,
    );
  }
}

/// 设计系统主题作用域组件。
///
/// 【职责说明】通过 Flutter `InheritedWidget` 向组件树高效注入 `KinThemeData`，
/// 并提供 `KinThemeScope.of(context)` 静态便捷读取入口，支持零闪屏热切换。
/// 【设计模式】依赖注入（InheritedWidget Scope）。
/// 【设计原则】单一职责原则（SRP）、迪米特法则（LoD）。
class KinThemeScope extends InheritedWidget {
  /// 创建主题作用域组件。
  const KinThemeScope({
    required this.theme,
    required super.child,
    super.key,
  });

  /// 当前作用域绑定的主题数据包。
  final KinThemeData theme;

  /// 读取当前上下文的主题数据包；若未显式包裹作用域则回退到暗夜星穹默认主题。
  static KinThemeData of(BuildContext context) {
    final KinThemeScope? scope =
        context.dependOnInheritedWidgetOfExactType<KinThemeScope>();
    return scope?.theme ??
        KinThemeFactoryRegistry.buildFor(KinThemePolarity.twilightConservatory);
  }

  /// 尝试读取当前上下文的主题数据包；若不存在则返回 `null`。
  static KinThemeData? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<KinThemeScope>()?.theme;
  }

  @override
  bool updateShouldNotify(KinThemeScope oldWidget) {
    return oldWidget.theme.polarity != theme.polarity ||
        oldWidget.theme != theme;
  }
}

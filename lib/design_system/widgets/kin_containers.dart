import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../decorators/kin_surface_decorators.dart';
import '../theme/kin_theme_scope.dart';
import '../theme/kin_theme_tokens.dart';
import 'kin_buttons.dart';

/// 可组合装饰器非标卡片容器。
///
/// 【职责说明】作为 Cadence Kin 全站信息承载容器，支持按需组合 `GrainAuraDecorator`、
/// `BeatGlowDecorator`、`HardBevelDecorator`、`TelegraphPulseDecorator` 等装饰器。
/// 【设计模式】装饰器模式（Decorator）消费端容器。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）。
class KinCard extends StatelessWidget {
  /// 创建非标卡片容器。
  const KinCard({
    required this.child,
    this.padding,
    this.margin,
    this.backgroundColor,
    this.borderRadius,
    this.decorators = const <IKinSurfaceDecorator>[],
    this.elevated = false,
    this.onTap,
    super.key,
  });

  /// 卡片内部子组件。
  final Widget child;

  /// 内边距，缺省读取主题标准间距 `md`（16dp）。
  final EdgeInsetsGeometry? padding;

  /// 外边距。
  final EdgeInsetsGeometry? margin;

  /// 自定义卡片背景色，缺省根据 `elevated` 选择 `surface` 或 `surfaceElevated`。
  final Color? backgroundColor;

  /// 自定义圆角半径，缺省读取主题 `cardRadius`。
  final double? borderRadius;

  /// 依次叠加到卡片上的表面装饰器列表。
  final List<IKinSurfaceDecorator> decorators;

  /// 是否使用浮起层级卡面背景色。
  final bool elevated;

  /// 可选整卡点击回调。
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final double radius = borderRadius ?? theme.surface.cardRadius;
    final Color bg = backgroundColor ??
        (elevated ? theme.colors.surfaceElevated : theme.colors.surface);

    final List<IKinSurfaceDecorator> innerAuraDecorators =
        <IKinSurfaceDecorator>[];
    final List<IKinSurfaceDecorator> bevelFrameDecorators =
        <IKinSurfaceDecorator>[];
    final List<IKinSurfaceDecorator> outerEffectDecorators =
        <IKinSurfaceDecorator>[];

    for (final IKinSurfaceDecorator decorator in decorators) {
      if (KinSurfaceDecoratorChain.isInnerBackdrop(decorator)) {
        innerAuraDecorators.add(decorator);
      } else if (decorator is HardBevelDecorator) {
        bevelFrameDecorators.add(decorator);
      } else {
        outerEffectDecorators.add(decorator);
      }
    }

    final bool hasHardBevel = bevelFrameDecorators.isNotEmpty;

    Widget content = Padding(
      padding: padding ?? EdgeInsets.all(theme.spacing.md),
      child: child,
    );

    if (innerAuraDecorators.isNotEmpty) {
      content = KinSurfaceDecoratorChain.apply(
        context: context,
        decorators: innerAuraDecorators,
        child: content,
      );
    }

    Widget surface = DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: hasHardBevel
            ? BorderRadius.zero
            : BorderRadius.circular(radius),
        border: hasHardBevel
            ? null
            : Border.all(
                color: theme.colors.borderSubtle,
                width: theme.surface.strokeWidth,
              ),
      ),
      child: content,
    );

    if (bevelFrameDecorators.isNotEmpty) {
      surface = KinSurfaceDecoratorChain.apply(
        context: context,
        decorators: bevelFrameDecorators,
        child: surface,
      );
    }

    if (outerEffectDecorators.isNotEmpty) {
      surface = KinSurfaceDecoratorChain.apply(
        context: context,
        decorators: outerEffectDecorators,
        child: surface,
      );
    }

    if (onTap != null) {
      surface = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: surface,
      );
    }

    if (margin != null) {
      surface = Padding(padding: margin!, child: surface);
    }

    return surface;
  }
}

/// 底部导航坞条目数据模型。
///
/// 【职责说明】描述底部悬浮非标导航坞中单个页签的英文标题、自绘图标与可选徽标计数。
/// 【设计模式】不可变值对象（Value Object）。
/// 【设计原则】单一职责原则（SRP）。
@immutable
class KinNavDockItem {
  /// 创建底部导航坞条目。
  const KinNavDockItem({
    required this.label,
    required this.icon,
    this.badgeCount = 0,
  });

  /// 导航项英文标题（例如 `Sanctuary`、`Campaign`、`Arena`、`Codex`）。
  final String label;

  /// 导航项自绘矢量图标。
  final KinIconGlyph icon;

  /// 可选未读/待领取角标数字（大于 0 时显示）。
  final int badgeCount;
}

/// 四标签底部悬浮非标导航坞组件。
///
/// 【职责说明】提供最小高度 >= 56dp、每项触控热区 >= 48x48dp 的底部悬浮斜切金属导航坞，
/// 彻底摆脱 Material BottomNavigationBar 同质化形态。
/// 【设计模式】复合视图组件（Composite Widget）。
/// 【设计原则】单一职责原则（SRP）、迪米特法则（LoD）。
class KinNavDock extends StatelessWidget {
  /// 创建底部悬浮非标导航坞。
  const KinNavDock({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.height = 60.0,
    super.key,
  });

  /// 导航条目列表（推荐 4 项）。
  final List<KinNavDockItem> items;

  /// 当前选中的条目索引。
  final int selectedIndex;

  /// 条目选中回调。
  final ValueChanged<int> onSelected;

  /// 导航坞高度（强制下限 56.0dp）。
  final double height;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final double enforcedHeight = math.max(height, theme.spacing.navDockHeight);

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: enforcedHeight),
      child: HardBevelDecorator(
        bevelCut: theme.surface.bevelCut,
        borderColor: theme.colors.borderStrong,
      ).decorate(
        context,
        DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colors.surfaceElevated,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: theme.spacing.xs,
              vertical: theme.spacing.xxs,
            ),
            child: Row(
              children: <Widget>[
                for (int i = 0; i < items.length; i++)
                  Expanded(
                    child: _KinNavDockTab(
                      item: items[i],
                      selected: i == selectedIndex,
                      minHeight: math.max(
                        theme.spacing.minTouchTarget,
                        enforcedHeight - theme.spacing.xs,
                      ),
                      onTap: () => onSelected(i),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _KinNavDockTab extends StatelessWidget {
  const _KinNavDockTab({
    required this.item,
    required this.selected,
    required this.minHeight,
    required this.onTap,
  });

  /// 当前页签对应的导航条目数据。
  final KinNavDockItem item;

  /// 当前页签是否处于选中激活态。
  final bool selected;

  /// 页签最小触控高度。
  final double minHeight;

  /// 页签点击触发回调。
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final Color fg = selected ? theme.colors.primary : theme.colors.inkSecondary;

    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: theme.spacing.minTouchTarget,
            minHeight: minHeight,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  KinGlyphIcon(glyph: item.icon, size: 20.0, color: fg),
                  if (item.badgeCount > 0)
                    Positioned(
                      right: -8.0,
                      top: -4.0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: theme.colors.danger,
                          borderRadius: BorderRadius.circular(theme.surface.pillRadius),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4.5,
                            vertical: 1.0,
                          ),
                          child: Text(
                            item.badgeCount > 9 ? '9+' : '${item.badgeCount}',
                            style: theme.typography.caption.copyWith(
                              color: theme.colors.onDanger,
                              fontSize: 9.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3.0),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.typography.caption.copyWith(
                  color: fg,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2.0),
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                height: 2.5,
                width: selected ? 20.0 : 0.0,
                decoration: BoxDecoration(
                  color: theme.colors.primary,
                  borderRadius: BorderRadius.circular(theme.surface.pillRadius),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 徽章语义色调枚举。
///
/// 【职责说明】定义状态徽章在当前双极主题下自动映射高对比前景色与底色的语义分类。
/// 【设计模式】策略标识枚举（Variant Enum）。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）。
enum KinBadgeTone {
  /// 主强调色徽章（如 BPM、稀有度）。
  primary,

  /// 次强调共鸣色徽章（如激活声部、连携就绪）。
  accent,

  /// 成功与完美判定徽章。
  success,

  /// 警示与过载徽章。
  warning,

  /// 危险与首领警报徽章。
  danger,

  /// 中性辅助标签徽章。
  neutral,
}

/// 非标胶囊状态徽章组件。
///
/// 【职责说明】以高对比胶囊样式展示 BPM、拍号、进化阶数、连击状态或遗物词条标签。
/// 【设计模式】无状态展示组件（Stateless Widget）。
/// 【设计原则】单一职责原则（SRP）。
class KinBadge extends StatelessWidget {
  /// 创建状态徽章组件。
  const KinBadge({
    required this.label,
    this.tone = KinBadgeTone.primary,
    this.icon,
    this.compact = false,
    super.key,
  });

  /// 徽章英文文案。
  final String label;

  /// 徽章语义色调。
  final KinBadgeTone tone;

  /// 可选前置自绘图标。
  final KinIconGlyph? icon;

  /// 是否启用紧凑内边距。
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final KinColorTokens c = theme.colors;

    final (Color bg, Color fg, Color border) = switch (tone) {
      KinBadgeTone.primary => (c.primary, c.onPrimary, c.primary),
      KinBadgeTone.accent => (c.accent, c.onAccent, c.accent),
      KinBadgeTone.success => (c.success, c.onSuccess, c.success),
      KinBadgeTone.warning => (c.warning, c.onWarning, c.warning),
      KinBadgeTone.danger => (c.danger, c.onDanger, c.danger),
      KinBadgeTone.neutral => (c.surfaceElevated, c.inkPrimary, c.borderStrong),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(theme.surface.pillRadius),
        border: Border.all(color: border, width: 1.0),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8.0 : 11.0,
          vertical: compact ? 3.0 : 5.0,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              KinGlyphIcon(glyph: icon!, size: compact ? 12.0 : 14.0, color: fg),
              const SizedBox(width: 4.0),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.typography.caption.copyWith(color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

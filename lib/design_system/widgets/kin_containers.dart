import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../decorators/kin_surface_decorators.dart';
import '../theme/kin_theme_scope.dart';
import '../theme/kin_theme_tokens.dart';
import 'kin_buttons.dart';

/// 可组合装饰器磨砂鎏金温室玻璃卡片容器。
///
/// 【职责说明】作为 Cadence Kin 全站信息承载容器，默认呈现高帧率磨砂鎏金温室玻璃（Frosted Gilded Conservatory Glass）多段半透渐变、顶部镜面高光细边与柔和环境光影，并支持组合 `GrainAuraDecorator`、`BeatGlowDecorator`、`HardBevelDecorator`、`TelegraphPulseDecorator`。
/// 【设计模式】装饰器模式（Decorator）消费端容器。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP），无重度实时高斯模糊开销即可在 120Hz Impeller 下保持丝滑透景层次。
class KinCard extends StatelessWidget {
  /// 创建磨砂鎏金温室玻璃非标卡片容器。
  const KinCard({
    required this.child,
    this.padding,
    this.margin,
    this.backgroundColor,
    this.borderRadius,
    this.decorators = const <IKinSurfaceDecorator>[],
    this.elevated = false,
    this.translucent = true,
    this.onTap,
    super.key,
  });

  /// 卡片内部子组件。
  final Widget child;

  /// 内边距，缺省读取主题标准间距 `md`（16dp）。
  final EdgeInsetsGeometry? padding;

  /// 外边距。
  final EdgeInsetsGeometry? margin;

  /// 自定义卡片背景色，缺省使用磨砂鎏金温室玻璃半透渐变表面。
  final Color? backgroundColor;

  /// 自定义圆角半径，缺省读取主题 `cardRadius`。
  final double? borderRadius;

  /// 依次叠加到卡片上的表面装饰器列表。
  final List<IKinSurfaceDecorator> decorators;

  /// 是否使用浮起层级卡面亮度与鎏金暖晕。
  final bool elevated;

  /// 是否启用温室半透明玻璃叠透质感（默认为 `true`，可透出底层极光与舞台背景）。
  final bool translucent;

  /// 可选整卡点击回调。
  final VoidCallback? onTap;

  /// 构建磨砂鎏金温室玻璃垂直渐变着色器配置。
  LinearGradient _buildConservatoryGlassGradient(KinThemeData theme) {
    final KinColorTokens c = theme.colors;
    final Color? customBg = backgroundColor;
    if (customBg != null) {
      final Color topSheen = Color.lerp(
        customBg,
        c.bevelHighlight,
        theme.isLight ? 0.14 : 0.08,
      )!;
      return LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[topSheen, customBg],
      );
    }

    if (theme.isLight) {
      final double topAlpha = translucent ? 0.92 : 0.99;
      final double bottomAlpha = translucent ? 0.90 : 0.98;
      final Color topPorcelain = elevated
          ? Color.lerp(c.surface, const Color(0xFFFFFFFF), 0.35)!
          : c.surface;
      final Color bottomCream = Color.lerp(
        c.surfaceElevated,
        c.surface,
        elevated ? 0.35 : 0.15,
      )!;
      return LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          topPorcelain.withValues(alpha: topAlpha),
          bottomCream.withValues(alpha: bottomAlpha),
        ],
      );
    }

    final double topAlpha = translucent ? (elevated ? 0.88 : 0.80) : 0.96;
    final double midAlpha = translucent ? (elevated ? 0.86 : 0.82) : 0.97;
    final double bottomAlpha = translucent ? 0.86 : 0.98;
    final Color topTint = Color.lerp(
      c.surfaceElevated,
      c.primary,
      elevated ? 0.08 : 0.03,
    )!;
    final Color midTint = elevated
        ? Color.lerp(c.surface, c.surfaceElevated, 0.45)!
        : c.surface;

    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: const <double>[0.0, 0.54, 1.0],
      colors: <Color>[
        topTint.withValues(alpha: topAlpha),
        midTint.withValues(alpha: midAlpha),
        c.canvas.withValues(alpha: bottomAlpha),
      ],
    );
  }

  /// 构建卡片圆角态下的鎏金玻璃细边框颜色。
  Color _resolveGlassBorderColor(KinThemeData theme) {
    final KinColorTokens c = theme.colors;
    if (theme.isLight) {
      return Color.lerp(
        elevated ? c.borderStrong : c.borderSubtle,
        c.primary,
        elevated ? 0.22 : 0.10,
      )!;
    }
    return Color.lerp(
      elevated ? c.borderStrong : c.borderSubtle,
      c.primary,
      elevated ? 0.24 : 0.12,
    )!.withValues(alpha: 0.90);
  }

  /// 构建卡片圆角态下的柔和深景投影与浮起暖辉。
  List<BoxShadow> _buildAmbientShadows(KinThemeData theme) {
    final KinColorTokens c = theme.colors;
    if (theme.isLight) {
      return <BoxShadow>[
        BoxShadow(
          color: c.bevelShadow.withValues(alpha: elevated ? 0.26 : 0.20),
          blurRadius: elevated ? 15.0 : 11.0,
          offset: Offset(0.0, elevated ? 6.0 : 4.0),
        ),
        if (elevated)
          BoxShadow(
            color: c.glowPrimary.withValues(alpha: 0.10),
            blurRadius: 14.0,
            spreadRadius: 0.4,
          ),
      ];
    }
    return <BoxShadow>[
      BoxShadow(
        color: c.bevelShadow.withValues(alpha: 0.45),
        blurRadius: 14.0,
        offset: const Offset(0.0, 6.0),
      ),
      if (elevated)
        BoxShadow(
          color: c.glowPrimary.withValues(alpha: 0.14),
          blurRadius: 18.0,
          spreadRadius: 0.5,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final KinColorTokens c = theme.colors;
    final double radius = borderRadius ?? theme.surface.cardRadius;
    final Color fallbackSolidBg = backgroundColor ??
        (elevated ? c.surfaceElevated : c.surface);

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
    final BorderRadius resolvedRadius =
        hasHardBevel ? BorderRadius.zero : BorderRadius.circular(radius);
    final Border? glassBorder = hasHardBevel
        ? null
        : Border.all(
            color: _resolveGlassBorderColor(theme),
            width: theme.surface.strokeWidth,
          );
    final List<BoxShadow>? glassShadows =
        hasHardBevel ? null : _buildAmbientShadows(theme);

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

    Widget surface;
    if (innerAuraDecorators.isNotEmpty) {
      // 保留以 fallbackSolidBg 作为底色 DecoratedBox 的层级契约，再叠加顶部温润玻璃光泽层
      final Color crownWash = Color.lerp(
        c.surfaceElevated,
        c.primary,
        theme.isLight ? 0.05 : 0.10,
      )!.withValues(alpha: theme.isLight ? 0.30 : 0.34);

      surface = DecoratedBox(
        decoration: BoxDecoration(
          color: fallbackSolidBg,
          borderRadius: resolvedRadius,
          border: glassBorder,
          boxShadow: glassShadows,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: resolvedRadius,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                crownWash,
                const Color(0x00000000),
              ],
            ),
          ),
          child: content,
        ),
      );
    } else {
      Widget glassBody = DecoratedBox(
        decoration: BoxDecoration(
          gradient: _buildConservatoryGlassGradient(theme),
          borderRadius: resolvedRadius,
          border: glassBorder,
          boxShadow: glassShadows,
        ),
        child: content,
      );
      if (!hasHardBevel && radius > 0.0) {
        glassBody = DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: resolvedRadius,
            boxShadow: glassShadows,
          ),
          child: ClipRRect(
            borderRadius: resolvedRadius,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: _buildConservatoryGlassGradient(theme),
                borderRadius: resolvedRadius,
                border: glassBorder,
              ),
              child: content,
            ),
          ),
        );
      }
      surface = glassBody;
    }

    if (!hasHardBevel) {
      surface = CustomPaint(
        foregroundPainter: _ConservatoryGlassRimPainter(
          radius: radius,
          rimColor: theme.isLight
              ? const Color(0xB8FFFFFF)
              : c.bevelHighlight.withValues(alpha: elevated ? 0.36 : 0.28),
          strokeWidth: theme.surface.strokeWidth,
        ),
        child: surface,
      );
    }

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

class _ConservatoryGlassRimPainter extends CustomPainter {
  const _ConservatoryGlassRimPainter({
    required this.radius,
    required this.rimColor,
    required this.strokeWidth,
  });

  /// 卡片圆角半径。
  final double radius;

  /// 顶部内缘镜面高光主色。
  final Color rimColor;

  /// 外边框描边线宽（用于向内偏移 1px 镜面高光细线）。
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 12.0 || size.height < 12.0) {
      return;
    }
    final double inset = strokeWidth + 0.6;
    final Rect innerRect = Rect.fromLTWH(
      inset,
      inset,
      size.width - inset * 2.0,
      math.min(size.height - inset * 2.0, math.max(18.0, radius * 2.0)),
    );
    if (innerRect.width <= 0.0 || innerRect.height <= 0.0) {
      return;
    }
    final double innerR = math.max(0.0, radius - inset);
    final RRect rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        inset,
        inset,
        size.width - inset * 2.0,
        size.height - inset * 2.0,
      ),
      Radius.circular(innerR),
    );

    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(0.0, 0.0, size.width, inset + math.max(14.0, innerR + 3.0)),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..shader = ui.Gradient.linear(
          Offset(0.0, inset),
          Offset(size.width, inset + math.max(12.0, innerR)),
          <Color>[
            rimColor.withValues(alpha: rimColor.a * 0.30),
            rimColor,
            rimColor.withValues(alpha: rimColor.a * 0.25),
          ],
          const <double>[0.0, 0.45, 1.0],
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ConservatoryGlassRimPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.rimColor != rimColor ||
        oldDelegate.strokeWidth != strokeWidth;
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

/// 四标签底部悬浮鎏金温室玻璃导航坞组件。
///
/// 【职责说明】提供最小高度 >= 56dp、每项触控热区 >= 48x48dp 的底部悬浮斜切金属鎏金玻璃导航坞，激活态页签配柔和琥珀金胶囊背光，彻底摆脱 Material 同质化形态。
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
    final KinColorTokens c = theme.colors;
    final double enforcedHeight =
        math.max(height, theme.spacing.navDockHeight);

    final LinearGradient dockGradient = theme.isLight
        ? LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              c.surface.withValues(alpha: 0.95),
              c.surfaceElevated.withValues(alpha: 0.93),
            ],
          )
        : LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const <double>[0.0, 0.52, 1.0],
            colors: <Color>[
              Color.lerp(c.surfaceElevated, c.primary, 0.08)!
                  .withValues(alpha: 0.90),
              c.surface.withValues(alpha: 0.92),
              c.canvas.withValues(alpha: 0.95),
            ],
          );

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: enforcedHeight),
      child: DecoratedBox(
        decoration: BoxDecoration(
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: c.bevelShadow.withValues(
                alpha: theme.isLight ? 0.24 : 0.52,
              ),
              blurRadius: 16.0,
              offset: const Offset(0.0, 6.0),
            ),
            BoxShadow(
              color: c.glowPrimary.withValues(
                alpha: theme.isLight ? 0.08 : 0.14,
              ),
              blurRadius: 18.0,
            ),
          ],
        ),
        child: HardBevelDecorator(
          bevelCut: theme.surface.bevelCut,
          borderColor: Color.lerp(c.borderStrong, c.primary, 0.26),
        ).decorate(
          context,
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: dockGradient,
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
    final KinColorTokens c = theme.colors;
    final Color fg = selected ? c.primary : c.inkSecondary;

    final BoxDecoration capsuleDecoration = selected
        ? BoxDecoration(
            borderRadius: BorderRadius.circular(theme.surface.controlRadius),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                c.primary.withValues(alpha: theme.isLight ? 0.14 : 0.20),
                c.primary.withValues(alpha: theme.isLight ? 0.06 : 0.09),
              ],
            ),
            border: Border.all(
              color: c.primary.withValues(alpha: theme.isLight ? 0.34 : 0.44),
              width: 1.0,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: c.glowPrimary.withValues(
                  alpha: theme.isLight ? 0.14 : 0.24,
                ),
                blurRadius: 10.0,
              ),
            ],
          )
        : const BoxDecoration();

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
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2.0),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              decoration: capsuleDecoration,
              padding: const EdgeInsets.symmetric(
                horizontal: 4.0,
                vertical: 2.0,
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
                              color: c.danger,
                              borderRadius: BorderRadius.circular(
                                theme.surface.pillRadius,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4.5,
                                vertical: 1.0,
                              ),
                              child: Text(
                                item.badgeCount > 9
                                    ? '9+'
                                    : '${item.badgeCount}',
                                style: theme.typography.caption.copyWith(
                                  color: c.onDanger,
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
                      color: c.primary,
                      borderRadius: BorderRadius.circular(
                        theme.surface.pillRadius,
                      ),
                    ),
                  ),
                ],
              ),
            ),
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
/// 【职责说明】以带细腻金属珠光渐变的胶囊样式展示 BPM、拍号、进化阶数、连击状态或遗物词条标签。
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
      KinBadgeTone.neutral => (
        c.surfaceElevated,
        c.inkPrimary,
        Color.lerp(c.borderStrong, c.primary, 0.18)!,
      ),
    };

    final Color topTint = theme.isLight
        ? Color.lerp(bg, const Color(0xFFFFFFFF), tone == KinBadgeTone.neutral ? 0.35 : 0.06)!
        : Color.lerp(bg, const Color(0xFFFFFFFF), 0.12)!;
    final Color bottomTint = theme.isLight
        ? Color.lerp(bg, const Color(0xFF000000), tone == KinBadgeTone.neutral ? 0.03 : 0.10)!
        : Color.lerp(bg, const Color(0xFF000000), 0.12)!;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[topTint, bottomTint],
        ),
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
              KinGlyphIcon(
                glyph: icon!,
                size: compact ? 12.0 : 14.0,
                color: fg,
              ),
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

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../decorators/kin_surface_decorators.dart';
import '../theme/kin_theme_scope.dart';
import '../theme/kin_theme_tokens.dart';
import 'kin_buttons.dart';

/// 弹窗呈现形态枚举。
///
/// 【职责说明】区分底部半屏抽屉弹窗与居中仪式弹窗两种浮层布局模式。
/// 【设计模式】布局变体枚举（Variant Enum）。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）。
enum KinModalPresentation {
  /// 底部半屏抽屉形态（适用于灵宠喂食、遗物镶嵌与快捷设置）。
  bottomSheet,

  /// 居中弹窗形态（适用于进化仪式确认、延迟校准与成就解锁）。
  centerDialog,
}

/// 非标半屏 / 居中弹窗容器组件。
///
/// 【职责说明】以纯 `widgets.dart` 实现带遮罩点击关闭、硬斜角金属边线、标题栏与关闭按钮的自定义浮层，
/// 彻底摆脱 Material Dialog / BottomSheet 视觉同质化。
/// 【设计模式】复合浮层容器（Composite Overlay Widget）。
/// 【设计原则】单一职责原则（SRP）、迪米特法则（LoD）。
class KinModalSheet extends StatelessWidget {
  /// 创建非标弹窗容器。
  const KinModalSheet({
    required this.title,
    required this.child,
    this.subtitle,
    this.presentation = KinModalPresentation.bottomSheet,
    this.onClose,
    this.footer,
    this.maxWidth = 480.0,
    super.key,
  });

  /// 弹窗英文主标题。
  final String title;

  /// 可选英文副标题。
  final String? subtitle;

  /// 弹窗主体内容。
  final Widget child;

  /// 呈现形态（半屏或居中）。
  final KinModalPresentation presentation;

  /// 关闭回调函数；非空时显示关闭图标按钮并支持点击遮罩关闭。
  final VoidCallback? onClose;

  /// 可选底部操作区组件。
  final Widget? footer;

  /// 弹窗最大逻辑宽度。
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final Alignment alignment = presentation == KinModalPresentation.bottomSheet
        ? Alignment.bottomCenter
        : Alignment.center;

    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onClose,
            child: ColoredBox(color: theme.colors.surfaceScrim),
          ),
        ),
        Align(
          alignment: alignment,
          child: Padding(
            padding: EdgeInsets.all(theme.spacing.md) +
                MediaQuery.viewInsetsOf(context),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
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
                    padding: EdgeInsets.all(theme.spacing.md),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(title, style: theme.typography.headline),
                                  if (subtitle != null) ...<Widget>[
                                    const SizedBox(height: 2.0),
                                    Text(
                                      subtitle!,
                                      style: theme.typography.bodySmall,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (onClose != null)
                              KinIconButton(
                                icon: KinIconGlyph.close,
                                semanticLabel: 'Close',
                                variant: KinButtonVariant.ghost,
                                onPressed: onClose,
                              ),
                          ],
                        ),
                        SizedBox(height: theme.spacing.sm),
                        Flexible(
                          child: SingleChildScrollView(
                            child: child,
                          ),
                        ),
                        if (footer != null) ...<Widget>[
                          SizedBox(height: theme.spacing.md),
                          footer!,
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 轻提示横幅语义级别枚举。
///
/// 【职责说明】定义全局提示横幅的四种语义状态，自动映射高对比色彩与矢量图标。
/// 【设计模式】策略标识枚举（Variant Enum）。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）。
enum KinToastTone {
  /// 常规信息提示。
  info,

  /// 正向成功提示。
  success,

  /// 节拍或状态警示提示。
  warning,

  /// 错误或危险警示提示。
  danger,
}

/// 非标悬浮提示横幅组件。
///
/// 【职责说明】展示非侵入式英文反馈提示，支持可选动作按钮与手动关闭入口。
/// 【设计模式】无状态展示组件（Stateless Widget）。
/// 【设计原则】单一职责原则（SRP）、接口隔离原则（ISP）。
class KinToastBanner extends StatelessWidget {
  /// 创建悬浮提示横幅。
  const KinToastBanner({
    required this.message,
    this.tone = KinToastTone.info,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
    super.key,
  });

  /// 提示英文消息正文。
  final String message;

  /// 提示语义级别。
  final KinToastTone tone;

  /// 可选右侧快捷操作按钮英文文案。
  final String? actionLabel;

  /// 可选快捷操作回调。
  final VoidCallback? onAction;

  /// 可选关闭回调。
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final KinColorTokens c = theme.colors;

    final (Color accent, KinIconGlyph glyph) = switch (tone) {
      KinToastTone.info => (c.accent, KinIconGlyph.info),
      KinToastTone.success => (c.success, KinIconGlyph.check),
      KinToastTone.warning => (c.warning, KinIconGlyph.sparkle),
      KinToastTone.danger => (c.danger, KinIconGlyph.shield),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surfaceElevated,
        borderRadius: BorderRadius.circular(theme.surface.controlRadius),
        border: Border.all(color: accent, width: theme.surface.strongStrokeWidth),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: theme.spacing.sm,
          vertical: theme.spacing.xs,
        ),
        child: Row(
          children: <Widget>[
            KinGlyphIcon(glyph: glyph, size: 18.0, color: accent),
            SizedBox(width: theme.spacing.xs),
            Expanded(
              child: Text(
                message,
                style: theme.typography.bodySmall.copyWith(color: c.inkPrimary),
              ),
            ),
            if (actionLabel != null && onAction != null) ...<Widget>[
              SizedBox(width: theme.spacing.xs),
              KinButton(
                label: actionLabel!,
                variant: KinButtonVariant.secondary,
                onPressed: onAction,
              ),
            ],
            if (onDismiss != null) ...<Widget>[
              SizedBox(width: theme.spacing.xxs),
              KinIconButton(
                icon: KinIconGlyph.close,
                semanticLabel: 'Dismiss',
                variant: KinButtonVariant.ghost,
                onPressed: onDismiss,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 可穿透高亮引导遮罩气泡组件（Coachmark Spotlight）。
///
/// 【职责说明】用于第 4 层渐进新手引导，通过奇偶填充镂空遮罩高亮指定目标区域 `targetRect`，
/// 允许点击穿透到目标控件的同时，在安全位置展示简明英文微教练气泡与单次确认按钮。
/// 【设计模式】装饰遮罩与自定义绘制器（Overlay Cutout Spotlight）。
/// 【设计原则】单一职责原则（SRP）、迪米特法则（LoD）。
class CoachmarkSpotlight extends StatelessWidget {
  /// 创建可穿透高亮引导遮罩气泡。
  const CoachmarkSpotlight({
    required this.targetRect,
    required this.title,
    required this.description,
    required this.onDismiss,
    this.actionLabel = 'Got It',
    this.pulsePhase = 0.0,
    this.allowTargetPassThrough = true,
    super.key,
  });

  /// 需要镂空高亮的目标区域矩形（相对当前 Stack 局部坐标）。
  final Rect targetRect;

  /// 微教练引导英文标题。
  final String title;

  /// 微教练引导英文说明。
  final String description;

  /// 关闭引导气泡的回调。
  final VoidCallback onDismiss;

  /// 确认按钮英文文案（默认 `Got It`）。
  final String actionLabel;

  /// 高亮边框节拍脉冲相位（0.0 ~ 1.0）。
  final double pulsePhase;

  /// 是否允许点击事件穿透镂空高亮区域直达下层控件。
  final bool allowTargetPassThrough;

  static void _absorbScrimTap() {}

  Widget _buildScrimBlocker() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _absorbScrimTap,
      child: const SizedBox.expand(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double maxW =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 390.0;
        final double maxH =
            constraints.maxHeight.isFinite ? constraints.maxHeight : 640.0;
        final bool placeBelow = targetRect.center.dy < maxH * 0.55;
        final double cardTop = placeBelow
            ? math.min(targetRect.bottom + 16.0, math.max(16.0, maxH - 180.0))
            : math.max(16.0, targetRect.top - 168.0);

        final double holeLeft = targetRect.left.clamp(0.0, maxW);
        final double holeTop = targetRect.top.clamp(0.0, maxH);
        final double holeRight = targetRect.right.clamp(holeLeft, maxW);
        final double holeBottom = targetRect.bottom.clamp(holeTop, maxH);
        final double holeHeight = holeBottom - holeTop;

        return Stack(
          children: <Widget>[
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _SpotlightScrimPainter(
                    targetRect: targetRect,
                    scrimColor: theme.colors.surfaceScrim,
                    ringColor: theme.colors.primary,
                    pulsePhase: pulsePhase,
                  ),
                ),
              ),
            ),
            if (!allowTargetPassThrough)
              Positioned.fill(child: _buildScrimBlocker())
            else ...<Widget>[
              if (holeTop > 0.0)
                Positioned(
                  left: 0.0,
                  right: 0.0,
                  top: 0.0,
                  height: holeTop,
                  child: _buildScrimBlocker(),
                ),
              if (holeBottom < maxH)
                Positioned(
                  left: 0.0,
                  right: 0.0,
                  top: holeBottom,
                  bottom: 0.0,
                  child: _buildScrimBlocker(),
                ),
              if (holeLeft > 0.0 && holeHeight > 0.0)
                Positioned(
                  left: 0.0,
                  top: holeTop,
                  width: holeLeft,
                  height: holeHeight,
                  child: _buildScrimBlocker(),
                ),
              if (holeRight < maxW && holeHeight > 0.0)
                Positioned(
                  left: holeRight,
                  right: 0.0,
                  top: holeTop,
                  height: holeHeight,
                  child: _buildScrimBlocker(),
                ),
            ],
            Positioned(
              left: theme.spacing.md,
              right: theme.spacing.md,
              top: cardTop,
              child: HardBevelDecorator(
                bevelCut: theme.surface.bevelCut,
                borderColor: theme.colors.primary,
              ).decorate(
                context,
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colors.surfaceElevated,
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(theme.spacing.md),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(title, style: theme.typography.title),
                        SizedBox(height: theme.spacing.xxs),
                        Text(description, style: theme.typography.bodySmall),
                        SizedBox(height: theme.spacing.sm),
                        Align(
                          alignment: Alignment.centerRight,
                          child: KinButton(
                            label: actionLabel,
                            variant: KinButtonVariant.primary,
                            onPressed: onDismiss,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SpotlightScrimPainter extends CustomPainter {
  const _SpotlightScrimPainter({
    required this.targetRect,
    required this.scrimColor,
    required this.ringColor,
    required this.pulsePhase,
  });

  /// 镂空高亮的目标控件局部矩形。
  final Rect targetRect;

  /// 聚光灯外围半透明遮罩底色。
  final Color scrimColor;

  /// 高亮目标四周脉冲描边环颜色。
  final Color ringColor;

  /// 脉冲动画当前周期相位（0.0 ~ 1.0）。
  final double pulsePhase;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect paddedTarget = targetRect.inflate(6.0);
    final Path cutout = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(paddedTarget, const Radius.circular(14.0)));

    canvas.drawPath(cutout, Paint()..color = scrimColor);

    final double wave = 0.5 + 0.5 * math.sin(pulsePhase * math.pi * 2.0);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        paddedTarget.inflate(2.0 + wave * 3.0),
        const Radius.circular(16.0),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = ringColor.withValues(alpha: 0.72 + 0.28 * wave),
    );
  }

  @override
  bool shouldRepaint(_SpotlightScrimPainter oldDelegate) {
    return oldDelegate.targetRect != targetRect ||
        oldDelegate.scrimColor != scrimColor ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.pulsePhase != pulsePhase;
  }
}

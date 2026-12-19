import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../theme/kin_theme_scope.dart';
import '../theme/kin_theme_tokens.dart';

/// 自绘矢量图标枚举（零 Material Icons 依赖）。
///
/// 【职责说明】定义全应用通用的自绘几何图标集合，通过纯路径绘制避免引入 Material 字体图标。
/// 【设计模式】策略分发标识（Strategy Discriminator）。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）。
enum KinIconGlyph {
  /// 播放 / 开始演奏图标。
  play,

  /// 暂停图标。
  pause,

  /// 庇护所（圣殿穹顶）图标。
  sanctuary,

  /// 战役曲库（星图）图标。
  campaign,

  /// 战斗舞台（交锋双刃）图标。
  arena,

  /// 个人档案与商店（徽章）图标。
  profile,

  /// 设置（星盘齿轮）图标。
  settings,

  /// 关闭（斜叉）图标。
  close,

  /// 返回（左向尖矢）图标。
  back,

  /// 星芒共鸣图标。
  sparkle,

  /// 音符图标。
  musicNote,

  /// 护盾格挡图标。
  shield,

  /// 战刃攻击图标。
  sword,

  /// 羁绊心形图标。
  heart,

  /// 晨光太阳图标。
  sun,

  /// 暗夜弯月图标。
  moon,

  /// 完成勾选图标。
  check,

  /// 撤销左弧矢图标。
  undo,

  /// 重做右弧矢图标。
  redo,

  /// 信息提示图标。
  info,
}

/// 自绘矢量图标组件。
///
/// 【职责说明】使用 `CustomPainter` 精确绘制 `KinIconGlyph` 枚举中的几何矢量图标。
/// 【设计模式】无状态视图组件与绘制委托。
/// 【设计原则】单一职责原则（SRP）、依赖倒置原则（DIP）。
class KinGlyphIcon extends StatelessWidget {
  /// 创建自绘矢量图标组件。
  const KinGlyphIcon({
    required this.glyph,
    this.size = 20.0,
    this.color,
    this.strokeWidth = 2.0,
    super.key,
  });

  /// 要绘制的矢量图标枚举。
  final KinIconGlyph glyph;

  /// 图标逻辑尺寸（宽高相等）。
  final double size;

  /// 图标绘制颜色，缺省读取当前主题主文字色。
  final Color? color;

  /// 图标描边线宽。
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final Color resolvedColor =
        color ?? KinThemeScope.of(context).colors.inkPrimary;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _KinGlyphPainter(
          glyph: glyph,
          color: resolvedColor,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _KinGlyphPainter extends CustomPainter {
  const _KinGlyphPainter({
    required this.glyph,
    required this.color,
    required this.strokeWidth,
  });

  /// 待绘制的自绘几何矢量图标类型。
  final KinIconGlyph glyph;

  /// 矢量图标线条与实心填充颜色。
  final Color color;

  /// 矢量图标路径基础描边线宽。
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Offset c = Offset(w * 0.5, h * 0.5);
    final double r = math.min(w, h) * 0.38;

    final Paint stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final Paint fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (glyph) {
      case KinIconGlyph.play:
        final Path p = Path()
          ..moveTo(c.dx - r * 0.45, c.dy - r * 0.78)
          ..lineTo(c.dx + r * 0.85, c.dy)
          ..lineTo(c.dx - r * 0.45, c.dy + r * 0.78)
          ..close();
        canvas.drawPath(p, fill);
      case KinIconGlyph.pause:
        canvas.drawLine(
          Offset(c.dx - r * 0.36, c.dy - r * 0.68),
          Offset(c.dx - r * 0.36, c.dy + r * 0.68),
          stroke..strokeWidth = strokeWidth * 1.4,
        );
        canvas.drawLine(
          Offset(c.dx + r * 0.36, c.dy - r * 0.68),
          Offset(c.dx + r * 0.36, c.dy + r * 0.68),
          stroke,
        );
      case KinIconGlyph.sanctuary:
        final Path dome = Path()
          ..moveTo(c.dx - r, c.dy + r * 0.8)
          ..lineTo(c.dx - r, c.dy - r * 0.1)
          ..quadraticBezierTo(c.dx, c.dy - r * 1.15, c.dx + r, c.dy - r * 0.1)
          ..lineTo(c.dx + r, c.dy + r * 0.8)
          ..close();
        canvas.drawPath(dome, stroke);
        canvas.drawCircle(Offset(c.dx, c.dy + r * 0.2), r * 0.24, fill);
      case KinIconGlyph.campaign:
        final Path star = Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r * 0.28, c.dy - r * 0.28)
          ..lineTo(c.dx + r, c.dy)
          ..lineTo(c.dx + r * 0.28, c.dy + r * 0.28)
          ..lineTo(c.dx, c.dy + r)
          ..lineTo(c.dx - r * 0.28, c.dy + r * 0.28)
          ..lineTo(c.dx - r, c.dy)
          ..lineTo(c.dx - r * 0.28, c.dy - r * 0.28)
          ..close();
        canvas.drawPath(star, stroke);
      case KinIconGlyph.arena:
        canvas.drawLine(
          Offset(c.dx - r * 0.78, c.dy + r * 0.78),
          Offset(c.dx + r * 0.78, c.dy - r * 0.78),
          stroke,
        );
        canvas.drawLine(
          Offset(c.dx + r * 0.78, c.dy + r * 0.78),
          Offset(c.dx - r * 0.78, c.dy - r * 0.78),
          stroke,
        );
        canvas.drawLine(
          Offset(c.dx - r * 0.68, c.dy + r * 0.28),
          Offset(c.dx - r * 0.28, c.dy + r * 0.68),
          stroke,
        );
        canvas.drawLine(
          Offset(c.dx + r * 0.68, c.dy + r * 0.28),
          Offset(c.dx + r * 0.28, c.dy + r * 0.68),
          stroke,
        );
        canvas.drawCircle(c, r * 0.16, fill);
      case KinIconGlyph.profile:
        canvas.drawCircle(Offset(c.dx, c.dy - r * 0.36), r * 0.38, stroke);
        final Path body = Path()
          ..moveTo(c.dx - r * 0.82, c.dy + r * 0.85)
          ..quadraticBezierTo(
            c.dx,
            c.dy + r * 0.08,
            c.dx + r * 0.82,
            c.dy + r * 0.85,
          );
        canvas.drawPath(body, stroke);
      case KinIconGlyph.settings:
        canvas.drawCircle(c, r * 0.42, stroke);
        for (int i = 0; i < 6; i++) {
          final double a = i * math.pi / 3.0;
          canvas.drawLine(
            Offset(
              c.dx + math.cos(a) * r * 0.62,
              c.dy + math.sin(a) * r * 0.62,
            ),
            Offset(
              c.dx + math.cos(a) * r * 0.96,
              c.dy + math.sin(a) * r * 0.96,
            ),
            stroke,
          );
        }
      case KinIconGlyph.close:
        canvas.drawLine(
          Offset(c.dx - r * 0.7, c.dy - r * 0.7),
          Offset(c.dx + r * 0.7, c.dy + r * 0.7),
          stroke,
        );
        canvas.drawLine(
          Offset(c.dx + r * 0.7, c.dy - r * 0.7),
          Offset(c.dx - r * 0.7, c.dy + r * 0.7),
          stroke,
        );
      case KinIconGlyph.back:
        final Path arrow = Path()
          ..moveTo(c.dx + r * 0.3, c.dy - r * 0.7)
          ..lineTo(c.dx - r * 0.45, c.dy)
          ..lineTo(c.dx + r * 0.3, c.dy + r * 0.7);
        canvas.drawPath(arrow, stroke);
      case KinIconGlyph.sparkle:
        final Path diamond = Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r * 0.48, c.dy)
          ..lineTo(c.dx, c.dy + r)
          ..lineTo(c.dx - r * 0.48, c.dy)
          ..close();
        canvas.drawPath(diamond, fill);
      case KinIconGlyph.musicNote:
        canvas.drawCircle(
          Offset(c.dx - r * 0.32, c.dy + r * 0.52),
          r * 0.28,
          fill,
        );
        final Path stem = Path()
          ..moveTo(c.dx - r * 0.06, c.dy + r * 0.48)
          ..lineTo(c.dx - r * 0.06, c.dy - r * 0.76)
          ..lineTo(c.dx + r * 0.68, c.dy - r * 0.48);
        canvas.drawPath(stem, stroke);
      case KinIconGlyph.shield:
        final Path shield = Path()
          ..moveTo(c.dx, c.dy - r * 0.92)
          ..lineTo(c.dx + r * 0.82, c.dy - r * 0.52)
          ..lineTo(c.dx + r * 0.66, c.dy + r * 0.32)
          ..lineTo(c.dx, c.dy + r * 0.94)
          ..lineTo(c.dx - r * 0.66, c.dy + r * 0.32)
          ..lineTo(c.dx - r * 0.82, c.dy - r * 0.52)
          ..close();
        canvas.drawPath(shield, stroke);
      case KinIconGlyph.sword:
        canvas.drawLine(
          Offset(c.dx - r * 0.75, c.dy + r * 0.75),
          Offset(c.dx + r * 0.82, c.dy - r * 0.82),
          stroke,
        );
        canvas.drawLine(
          Offset(c.dx - r * 0.55, c.dy + r * 0.15),
          Offset(c.dx - r * 0.15, c.dy + r * 0.55),
          stroke,
        );
      case KinIconGlyph.heart:
        final Path heart = Path()
          ..moveTo(c.dx, c.dy + r * 0.82)
          ..cubicTo(
            c.dx - r * 1.15,
            c.dy + r * 0.10,
            c.dx - r * 0.95,
            c.dy - r * 0.92,
            c.dx,
            c.dy - r * 0.25,
          )
          ..cubicTo(
            c.dx + r * 0.95,
            c.dy - r * 0.92,
            c.dx + r * 1.15,
            c.dy + r * 0.10,
            c.dx,
            c.dy + r * 0.82,
          )
          ..close();
        canvas.drawPath(heart, fill);
      case KinIconGlyph.sun:
        canvas.drawCircle(c, r * 0.42, fill);
        for (int i = 0; i < 8; i++) {
          final double a = i * math.pi * 0.25;
          canvas.drawLine(
            Offset(
              c.dx + math.cos(a) * r * 0.68,
              c.dy + math.sin(a) * r * 0.68,
            ),
            Offset(
              c.dx + math.cos(a) * r * 0.98,
              c.dy + math.sin(a) * r * 0.98,
            ),
            stroke,
          );
        }
      case KinIconGlyph.moon:
        final Path moon = Path()
          ..moveTo(c.dx + r * 0.20, c.dy - r * 0.82)
          ..arcToPoint(
            Offset(c.dx + r * 0.56, c.dy + r * 0.62),
            radius: Radius.circular(r * 0.88),
            clockwise: false,
          )
          ..quadraticBezierTo(
            c.dx - r * 0.22,
            c.dy + r * 0.18,
            c.dx + r * 0.20,
            c.dy - r * 0.82,
          )
          ..close();
        canvas.drawPath(moon, fill);
      case KinIconGlyph.check:
        final Path ck = Path()
          ..moveTo(c.dx - r * 0.72, c.dy + r * 0.04)
          ..lineTo(c.dx - r * 0.18, c.dy + r * 0.60)
          ..lineTo(c.dx + r * 0.76, c.dy - r * 0.56);
        canvas.drawPath(ck, stroke);
      case KinIconGlyph.undo:
        final Path u = Path()
          ..moveTo(c.dx - r * 0.72, c.dy - r * 0.18)
          ..lineTo(c.dx - r * 0.24, c.dy - r * 0.64)
          ..moveTo(c.dx - r * 0.72, c.dy - r * 0.18)
          ..lineTo(c.dx - r * 0.24, c.dy + r * 0.28);
        canvas.drawPath(u, stroke);
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(c.dx + r * 0.08, c.dy + r * 0.24),
            width: r * 1.25,
            height: r * 0.95,
          ),
          -math.pi * 0.85,
          math.pi * 1.2,
          false,
          stroke,
        );
      case KinIconGlyph.redo:
        final Path rd = Path()
          ..moveTo(c.dx + r * 0.72, c.dy - r * 0.18)
          ..lineTo(c.dx + r * 0.24, c.dy - r * 0.64)
          ..moveTo(c.dx + r * 0.72, c.dy - r * 0.18)
          ..lineTo(c.dx + r * 0.24, c.dy + r * 0.28);
        canvas.drawPath(rd, stroke);
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(c.dx - r * 0.08, c.dy + r * 0.24),
            width: r * 1.25,
            height: r * 0.95,
          ),
          -math.pi * 0.15,
          -math.pi * 1.2,
          false,
          stroke,
        );
      case KinIconGlyph.info:
        canvas.drawCircle(c, r * 0.88, stroke);
        canvas.drawCircle(Offset(c.dx, c.dy - r * 0.34), r * 0.11, fill);
        canvas.drawLine(
          Offset(c.dx, c.dy - r * 0.05),
          Offset(c.dx, c.dy + r * 0.45),
          stroke,
        );
    }
  }

  @override
  bool shouldRepaint(_KinGlyphPainter oldDelegate) {
    return oldDelegate.glyph != glyph ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

/// 按钮语义变体枚举。
///
/// 【职责说明】定义非标触控按钮的拉丝锻金主按钮、磨砂温室玻璃次按钮、红宝石金属危险按钮与幽灵描边四种视觉变体。
/// 【设计模式】变体策略标识（Variant Enum）。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）。
enum KinButtonVariant {
  /// 主操作按钮（拉丝古金/锻珀勋章渐变 + 镜面顶棱 + 高对比文字）。
  primary,

  /// 次操作按钮（磨砂温室玻璃半透渐变 + 黄铜边线）。
  secondary,

  /// 危险警示按钮（红宝石金属渐变 + 锐利斜棱描边）。
  danger,

  /// 透明幽灵按钮（仅文字与细微玻璃边线）。
  ghost,
}

class _JeweledButtonVisualSpec {
  const _JeweledButtonVisualSpec({
    required this.foreground,
    required this.decoration,
    required this.topRimColor,
    required this.borderWidth,
  });

  /// 按钮前景文字与图标颜色（严格维持 WCAG AA >= 4.5:1）。
  final Color foreground;

  /// 按钮主体渐变、边框与环境发光装饰。
  final BoxDecoration decoration;

  /// 按钮上沿 1px 内侧镜面高光颜色。
  final Color topRimColor;

  /// 边框描边宽度。
  final double borderWidth;

  /// 按当前双极主题与按钮变体解析完整的珠宝/锻金视觉规格。
  static _JeweledButtonVisualSpec resolve({
    required KinThemeData theme,
    required KinButtonVariant variant,
    required bool interactive,
  }) {
    final KinColorTokens c = theme.colors;
    final double radius = theme.surface.controlRadius;
    final BorderRadius borderRadius = BorderRadius.circular(radius);
    final bool isLight = theme.isLight;

    switch (variant) {
      case KinButtonVariant.primary:
        final Color topGold = isLight
            ? Color.lerp(c.primary, const Color(0xFFB5690A), 0.34)!
            : Color.lerp(c.primary, const Color(0xFFFFF4C8), 0.22)!;
        final Color bottomGold = isLight
            ? Color.lerp(c.primary, const Color(0xFF6B3900), 0.34)!
            : Color.lerp(c.primary, const Color(0xFFD08614), 0.26)!;
        final Color borderGold = isLight
            ? Color.lerp(c.primary, const Color(0xFF562D00), 0.40)!
            : Color.lerp(c.primary, const Color(0xFFFFECA8), 0.40)!;
        final double strokeW = theme.surface.strongStrokeWidth * 0.85;

        return _JeweledButtonVisualSpec(
          foreground: c.onPrimary,
          topRimColor: isLight
              ? const Color(0x52FFF9EA)
              : const Color(0x78FFFDF2),
          borderWidth: strokeW,
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const <double>[0.0, 0.48, 1.0],
              colors: <Color>[topGold, c.primary, bottomGold],
            ),
            border: Border.all(color: borderGold, width: strokeW),
            boxShadow: interactive
                ? <BoxShadow>[
                    BoxShadow(
                      color: c.glowPrimary.withValues(
                        alpha: isLight ? 0.26 : 0.36,
                      ),
                      blurRadius: 12.0,
                      offset: const Offset(0.0, 3.0),
                    ),
                    BoxShadow(
                      color: c.bevelShadow.withValues(
                        alpha: isLight ? 0.18 : 0.36,
                      ),
                      blurRadius: 6.0,
                      offset: const Offset(0.0, 2.0),
                    ),
                  ]
                : const <BoxShadow>[],
          ),
        );

      case KinButtonVariant.secondary:
        final Color topGlass = isLight
            ? Color.lerp(c.surface, const Color(0xFFFFFFFF), 0.42)!
                .withValues(alpha: 0.95)
            : Color.lerp(c.surfaceElevated, c.primary, 0.08)!
                .withValues(alpha: 0.88);
        final Color bottomGlass = isLight
            ? c.surfaceElevated.withValues(alpha: 0.93)
            : c.surface.withValues(alpha: 0.92);
        final Color brassBorder = Color.lerp(
          c.borderStrong,
          c.primary,
          isLight ? 0.20 : 0.24,
        )!;
        final double strokeW = theme.surface.strongStrokeWidth;

        return _JeweledButtonVisualSpec(
          foreground: c.inkPrimary,
          topRimColor: isLight
              ? const Color(0xB5FFFFFF)
              : c.bevelHighlight.withValues(alpha: 0.34),
          borderWidth: strokeW,
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[topGlass, bottomGlass],
            ),
            border: Border.all(color: brassBorder, width: strokeW),
            boxShadow: interactive
                ? <BoxShadow>[
                    BoxShadow(
                      color: c.bevelShadow.withValues(
                        alpha: isLight ? 0.16 : 0.34,
                      ),
                      blurRadius: 8.0,
                      offset: const Offset(0.0, 3.0),
                    ),
                  ]
                : const <BoxShadow>[],
          ),
        );

      case KinButtonVariant.danger:
        final Color topRuby = isLight
            ? Color.lerp(c.danger, const Color(0xFFC73347), 0.30)!
            : Color.lerp(c.danger, const Color(0xFFFFB2BC), 0.22)!;
        final Color bottomRuby = isLight
            ? Color.lerp(c.danger, const Color(0xFF7D1321), 0.32)!
            : Color.lerp(c.danger, const Color(0xFFD2384B), 0.25)!;
        final Color borderRuby = isLight
            ? Color.lerp(c.danger, const Color(0xFF630D18), 0.40)!
            : Color.lerp(c.danger, const Color(0xFFFFC7CE), 0.38)!;
        final double strokeW = theme.surface.strongStrokeWidth * 0.85;

        return _JeweledButtonVisualSpec(
          foreground: c.onDanger,
          topRimColor: isLight
              ? const Color(0x4DFFF2F4)
              : const Color(0x70FFF5F7),
          borderWidth: strokeW,
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const <double>[0.0, 0.50, 1.0],
              colors: <Color>[topRuby, c.danger, bottomRuby],
            ),
            border: Border.all(color: borderRuby, width: strokeW),
            boxShadow: interactive
                ? <BoxShadow>[
                    BoxShadow(
                      color: c.danger.withValues(
                        alpha: isLight ? 0.22 : 0.32,
                      ),
                      blurRadius: 11.0,
                      offset: const Offset(0.0, 3.0),
                    ),
                  ]
                : const <BoxShadow>[],
          ),
        );

      case KinButtonVariant.ghost:
        final double strokeW = theme.surface.strokeWidth;
        return _JeweledButtonVisualSpec(
          foreground: c.inkPrimary,
          topRimColor: c.bevelHighlight.withValues(
            alpha: isLight ? 0.24 : 0.14,
          ),
          borderWidth: strokeW,
          decoration: BoxDecoration(
            color: c.surface.withValues(alpha: isLight ? 0.18 : 0.14),
            borderRadius: borderRadius,
            border: Border.all(color: c.borderSubtle, width: strokeW),
          ),
        );
    }
  }
}

class _ButtonSpecularRimPainter extends CustomPainter {
  const _ButtonSpecularRimPainter({
    required this.radius,
    required this.rimColor,
    required this.borderWidth,
  });

  /// 控件圆角半径。
  final double radius;

  /// 顶部内缘镜面高光颜色。
  final Color rimColor;

  /// 外边框线宽。
  final double borderWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 10.0 || size.height < 10.0 || rimColor.a <= 0.01) {
      return;
    }
    final double inset = borderWidth + 0.5;
    final double w = size.width - inset * 2.0;
    final double h = size.height - inset * 2.0;
    if (w <= 2.0 || h <= 2.0) {
      return;
    }
    final double innerR = math.max(0.0, radius - inset);
    final RRect innerRRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(inset, inset, w, h),
      Radius.circular(innerR),
    );

    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(0.0, 0.0, size.width, inset + math.max(10.0, innerR + 2.0)),
    );
    canvas.drawRRect(
      innerRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..shader = ui.Gradient.linear(
          Offset(0.0, inset),
          Offset(size.width, inset + innerR),
          <Color>[
            rimColor.withValues(alpha: rimColor.a * 0.25),
            rimColor,
            rimColor.withValues(alpha: rimColor.a * 0.25),
          ],
          const <double>[0.0, 0.5, 1.0],
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ButtonSpecularRimPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.rimColor != rimColor ||
        oldDelegate.borderWidth != borderWidth;
  }
}

/// 非标拉丝锻金与磨砂温室玻璃触控按钮组件。
///
/// 【职责说明】提供最小触控尺寸 >= 48x48dp、按压缩放微动效、拉丝金属/磨砂玻璃立体渐变、1px 镜面顶棱与 WCAG AA 高对比度
/// 的完全自定义按钮，不依赖任何 Material/Cupertino 控件。
/// 【设计模式】状态化交互控件（Stateful Widget）。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）、迪米特法则（LoD）。
class KinButton extends StatefulWidget {
  /// 创建非标触控按钮。
  const KinButton({
    required this.label,
    required this.onPressed,
    this.variant = KinButtonVariant.primary,
    this.leadingIcon,
    this.trailingIcon,
    this.expanded = false,
    this.compact = false,
    this.enabled = true,
    this.semanticLabel,
    this.minHeight = 48.0,
    this.minWidth = 48.0,
    super.key,
  });

  /// 按钮英文展示文案。
  final String label;

  /// 点击回调函数；为 `null` 时按钮自动进入禁用态。
  final VoidCallback? onPressed;

  /// 按钮语义变体。
  final KinButtonVariant variant;

  /// 可选前置自绘矢量图标。
  final KinIconGlyph? leadingIcon;

  /// 可选后置自绘矢量图标。
  final KinIconGlyph? trailingIcon;

  /// 是否横向撑满父容器宽度。
  final bool expanded;

  /// 是否使用紧凑横向内边距（适用于窄栏并排按钮，仍保证 >= 48x48dp 热区）。
  final bool compact;

  /// 是否允许交互。
  final bool enabled;

  /// 可选无障碍语义标签，缺省使用 `label`。
  final String? semanticLabel;

  /// 最小高度（强制下限 48.0dp）。
  final double minHeight;

  /// 最小宽度（强制下限 48.0dp）。
  final double minWidth;

  @override
  State<KinButton> createState() => _KinButtonState();
}

class _KinButtonState extends State<KinButton> {
  bool _pressed = false;

  bool get _interactive => widget.enabled && widget.onPressed != null;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final double enforcedMinH =
        math.max(widget.minHeight, theme.spacing.minTouchTarget);
    final double enforcedMinW =
        math.max(widget.minWidth, theme.spacing.minTouchTarget);

    final _JeweledButtonVisualSpec spec = _JeweledButtonVisualSpec.resolve(
      theme: theme,
      variant: widget.variant,
      interactive: _interactive,
    );
    final Color fg = spec.foreground;
    final double opacity = _interactive ? 1.0 : 0.45;

    final Widget content = Row(
      mainAxisSize: widget.expanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (widget.leadingIcon != null) ...<Widget>[
          KinGlyphIcon(glyph: widget.leadingIcon!, size: 18.0, color: fg),
          SizedBox(width: theme.spacing.xs),
        ],
        Flexible(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.typography.label.copyWith(color: fg),
          ),
        ),
        if (widget.trailingIcon != null) ...<Widget>[
          SizedBox(width: theme.spacing.xs),
          KinGlyphIcon(glyph: widget.trailingIcon!, size: 18.0, color: fg),
        ],
      ],
    );

    return Semantics(
      button: true,
      enabled: _interactive,
      label: widget.semanticLabel ?? widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _interactive ? (_) => setState(() => _pressed = true) : null,
        onTapUp: _interactive ? (_) => setState(() => _pressed = false) : null,
        onTapCancel:
            _interactive ? () => setState(() => _pressed = false) : null,
        onTap: _interactive ? widget.onPressed : null,
        child: AnimatedScale(
          scale: _pressed ? 0.96 : 1.0,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOutCubic,
          child: Opacity(
            opacity: opacity,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: enforcedMinH,
                minWidth: widget.expanded ? double.infinity : enforcedMinW,
              ),
              child: CustomPaint(
                foregroundPainter: _ButtonSpecularRimPainter(
                  radius: theme.surface.controlRadius,
                  rimColor: spec.topRimColor,
                  borderWidth: spec.borderWidth,
                ),
                child: DecoratedBox(
                  decoration: spec.decoration,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: widget.compact
                          ? theme.spacing.xs
                          : theme.spacing.md,
                      vertical: theme.spacing.sm,
                    ),
                    child: Center(
                      widthFactor: widget.expanded ? null : 1.0,
                      child: content,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 自绘矢量图标按钮组件。
///
/// 【职责说明】提供最小触控热区 >= 48x48dp、垂直立体玻璃/金属光泽与镜面顶棱高光的纯图标操作按钮，内置按压缩放微动效与无障碍语义标签。
/// 【设计模式】状态化交互控件（Stateful Widget）。
/// 【设计原则】单一职责原则（SRP）、接口隔离原则（ISP）。
class KinIconButton extends StatefulWidget {
  /// 创建自绘矢量图标按钮。
  const KinIconButton({
    required this.icon,
    required this.onPressed,
    required this.semanticLabel,
    this.variant = KinButtonVariant.secondary,
    this.size = 48.0,
    this.iconSize = 20.0,
    this.enabled = true,
    super.key,
  });

  /// 要显示的自绘矢量图标。
  final KinIconGlyph icon;

  /// 点击回调函数。
  final VoidCallback? onPressed;

  /// 必填无障碍英文语义标签（例如 `Settings`、`Close`）。
  final String semanticLabel;

  /// 按钮视觉变体。
  final KinButtonVariant variant;

  /// 触控尺寸（强制下限 48.0dp）。
  final double size;

  /// 内部矢量图标尺寸。
  final double iconSize;

  /// 是否启用交互。
  final bool enabled;

  @override
  State<KinIconButton> createState() => _KinIconButtonState();
}

class _KinIconButtonState extends State<KinIconButton> {
  bool _pressed = false;

  bool get _interactive => widget.enabled && widget.onPressed != null;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final double resolvedSize =
        math.max(widget.size, theme.spacing.minTouchTarget);

    final _JeweledButtonVisualSpec spec = _JeweledButtonVisualSpec.resolve(
      theme: theme,
      variant: widget.variant,
      interactive: _interactive,
    );

    return Semantics(
      button: true,
      enabled: _interactive,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _interactive ? (_) => setState(() => _pressed = true) : null,
        onTapUp: _interactive ? (_) => setState(() => _pressed = false) : null,
        onTapCancel:
            _interactive ? () => setState(() => _pressed = false) : null,
        onTap: _interactive ? widget.onPressed : null,
        child: AnimatedScale(
          scale: _pressed ? 0.94 : 1.0,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOutCubic,
          child: Opacity(
            opacity: _interactive ? 1.0 : 0.45,
            child: SizedBox(
              width: resolvedSize,
              height: resolvedSize,
              child: CustomPaint(
                foregroundPainter: _ButtonSpecularRimPainter(
                  radius: theme.surface.controlRadius,
                  rimColor: spec.topRimColor,
                  borderWidth: spec.borderWidth,
                ),
                child: DecoratedBox(
                  decoration: spec.decoration,
                  child: Center(
                    child: KinGlyphIcon(
                      glyph: widget.icon,
                      size: widget.iconSize,
                      color: spec.foreground,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

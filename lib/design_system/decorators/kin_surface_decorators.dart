import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../theme/kin_theme_scope.dart';
import '../theme/kin_theme_tokens.dart';

/// 表面装饰器统一接口。
///
/// 【职责说明】定义可自由串联叠加的视觉表面装饰器契约，用于为非标容器注入流光颗粒、节拍呼吸发光、
/// 硬斜角金属边线或 Boss 危险警报脉冲。
/// 【设计模式】装饰器模式（Decorator）。
/// 【设计原则】开闭原则（OCP）、接口隔离原则（ISP）、里氏替换原则（LSP）。
abstract interface class IKinSurfaceDecorator {
  /// 对传入的子组件施加表面装饰并返回包装后的组件。
  Widget decorate(BuildContext context, Widget child);
}

/// 表面装饰器组合链工具。
///
/// 【职责说明】按顺序将一组 `IKinSurfaceDecorator` 依次叠加到目标子组件外层，并提供内层背景光场装饰器识别辅助方法。
/// 【设计模式】装饰器模式（Decorator）组合辅助器。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）。
abstract final class KinSurfaceDecoratorChain {
  /// 判断指定装饰器是否属于需渲染在卡片底色之上、内容之下的内层能量光场装饰器。
  static bool isInnerBackdrop(IKinSurfaceDecorator decorator) {
    return decorator is GrainAuraDecorator;
  }

  /// 将装饰器列表依次应用到子组件。
  static Widget apply({
    required BuildContext context,
    required List<IKinSurfaceDecorator> decorators,
    required Widget child,
  }) {
    Widget current = child;
    for (final IKinSurfaceDecorator decorator in decorators) {
      current = decorator.decorate(context, current);
    }
    return current;
  }
}

/// 胶片颗粒与能量场装饰器。
///
/// 【职责说明】为容器底层渲染 Impeller GLSL 能量场着色器（当提供 `shader` 时），
/// 或在无着色器环境下降级渲染细腻程序化渐变雾光与胶片颗粒，避免浅色模式灰白晕斑。
/// 【设计模式】装饰器模式（Decorator）。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）。
class GrainAuraDecorator implements IKinSurfaceDecorator {
  /// 创建胶片颗粒与能量场装饰器。
  const GrainAuraDecorator({
    this.shader,
    this.time = 0.0,
    this.beatPhase = 0.0,
    this.borderRadius,
    this.grainDensity = 42,
  });

  /// 可选的 Impeller 片元着色器实例（例如 `sanctuary_aura.frag`）。
  final ui.FragmentShader? shader;

  /// 连续动画时间（秒）。
  final double time;

  /// 当前节拍相位（0.0 ~ 1.0）。
  final double beatPhase;

  /// 容器圆角半径，未指定时自动读取主题卡片圆角。
  final double? borderRadius;

  /// 程序化降级颗粒点数量。
  final int grainDensity;

  @override
  Widget decorate(BuildContext context, Widget child) {
    final KinThemeData theme = KinThemeScope.of(context);
    final double radius = borderRadius ?? theme.surface.cardRadius;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: CustomPaint(
        painter: _GrainAuraPainter(
          theme: theme,
          shader: shader,
          time: time,
          beatPhase: beatPhase,
          grainDensity: grainDensity,
        ),
        child: child,
      ),
    );
  }
}

class _GrainAuraPainter extends CustomPainter {
  const _GrainAuraPainter({
    required this.theme,
    required this.shader,
    required this.time,
    required this.beatPhase,
    required this.grainDensity,
  });

  /// 当前生效的双极主题数据包。
  final KinThemeData theme;

  /// 可选的 Impeller 能量场片元着色器实例。
  final ui.FragmentShader? shader;

  /// 连续动画运行时间（秒）。
  final double time;

  /// 当前音乐节拍归一化相位（0.0 ~ 1.0）。
  final double beatPhase;

  /// 程序化降级胶片颗粒采样点数量。
  final int grainDensity;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Rect rect = Offset.zero & size;
    final ui.FragmentShader? activeShader = shader;
    if (activeShader != null) {
      final Color p = theme.surface.particleTintPrimary;
      final Color a = theme.surface.particleTintAccent;
      activeShader
        ..setFloat(0, size.width)
        ..setFloat(1, size.height)
        ..setFloat(2, time)
        ..setFloat(3, beatPhase)
        ..setFloat(4, p.r)
        ..setFloat(5, p.g)
        ..setFloat(6, p.b)
        ..setFloat(7, a.r)
        ..setFloat(8, a.g)
        ..setFloat(9, a.b)
        ..setFloat(10, theme.isLight ? 1.0 : 0.0);
      canvas.drawRect(rect, Paint()..shader = activeShader);
      return;
    }

    final double pulse = math.exp(-3.5 * (beatPhase % 1.0));
    final double alphaScale = theme.isLight ? 0.10 : 0.22;
    final Paint auraPaint = Paint()
      ..shader = ui.Gradient.radial(
        Offset(size.width * 0.25, size.height * 0.18),
        size.longestSide * (0.85 + 0.12 * pulse),
        <Color>[
          theme.surface.particleTintPrimary.withValues(
            alpha: alphaScale * (0.8 + 0.4 * pulse),
          ),
          theme.surface.particleTintAccent.withValues(alpha: alphaScale * 0.45),
          theme.colors.surface.withValues(alpha: 0.0),
        ],
        const <double>[0.0, 0.48, 1.0],
      );
    canvas.drawRect(rect, auraPaint);

    final Paint grainPaint = Paint()
      ..color = (theme.isLight ? theme.colors.inkPrimary : theme.colors.primary)
          .withValues(alpha: theme.surface.grainOpacity);
    for (int i = 0; i < grainDensity; i++) {
      final double fx = _pseudoRandom(i * 19.7 + 1.3);
      final double fy = _pseudoRandom(i * 37.1 + 7.9);
      final double r = 0.6 + _pseudoRandom(i * 5.3) * 0.9;
      canvas.drawCircle(
        Offset(fx * size.width, fy * size.height),
        r,
        grainPaint,
      );
    }
  }

  static double _pseudoRandom(double seed) {
    final double x = math.sin(seed * 12.9898) * 43758.5453;
    return x - x.floorToDouble();
  }

  @override
  bool shouldRepaint(_GrainAuraPainter oldDelegate) {
    return oldDelegate.theme != theme ||
        oldDelegate.shader != shader ||
        oldDelegate.time != time ||
        oldDelegate.beatPhase != beatPhase ||
        oldDelegate.grainDensity != grainDensity;
  }
}

/// 节拍呼吸外发光装饰器。
///
/// 【职责说明】根据音乐节拍相位（0.0 ~ 1.0）驱动容器外缘的呼吸辉光强度与扩散半径。
/// 【设计模式】装饰器模式（Decorator）。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）。
class BeatGlowDecorator implements IKinSurfaceDecorator {
  /// 创建节拍呼吸外发光装饰器。
  const BeatGlowDecorator({
    required this.beatPhase,
    this.glowColor,
    this.intensity = 1.0,
    this.borderRadius,
  });

  /// 当前节拍相位（0.0 ~ 1.0，每拍起始能量最高）。
  final double beatPhase;

  /// 自定义外发光颜色，缺省读取主题主发光色。
  final Color? glowColor;

  /// 发光强度倍率（默认 1.0）。
  final double intensity;

  /// 容器圆角半径，缺省读取主题卡片圆角。
  final double? borderRadius;

  @override
  Widget decorate(BuildContext context, Widget child) {
    final KinThemeData theme = KinThemeScope.of(context);
    final double radius = borderRadius ?? theme.surface.cardRadius;
    final double envelope = math.exp(-4.0 * (beatPhase % 1.0));
    final double clampedIntensity = intensity.clamp(0.0, 2.0);
    final Color baseGlow = glowColor ?? theme.colors.glowPrimary;
    final double baseAlpha = theme.isLight ? 0.16 : 0.34;
    final double effectiveAlpha =
        (baseAlpha + envelope * 0.24 * clampedIntensity).clamp(0.0, 0.72);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: baseGlow.withValues(alpha: effectiveAlpha),
            blurRadius: 10.0 + 14.0 * envelope * clampedIntensity,
            spreadRadius: 0.5 + 2.5 * envelope * clampedIntensity,
          ),
        ],
      ),
      child: child,
    );
  }
}

/// 八边形硬斜角路径裁剪器。
///
/// 【职责说明】按指定切角深度将任意子组件精确裁剪为八边形斜切轮廓，彻底杜绝底层圆角背景漏出斜切边线之外。
/// 【设计模式】策略模式（CustomClipper 路径裁剪策略）。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）。
class KinChamferedClipper extends CustomClipper<Path> {
  /// 创建八边形硬斜角路径裁剪器。
  const KinChamferedClipper({
    required this.bevelCut,
  });

  /// 八边形四角斜切深度（逻辑像素）。
  final double bevelCut;

  @override
  Path getClip(Size size) {
    if (size.isEmpty) {
      return Path();
    }
    final double cut = math.min(
      math.max(0.0, bevelCut),
      math.min(size.width, size.height) * 0.25,
    );
    return _buildChamferedPath(Offset.zero & size, cut);
  }

  @override
  bool shouldReclip(KinChamferedClipper oldClipper) {
    return oldClipper.bevelCut != bevelCut;
  }
}

/// 硬斜角金属边线装饰器。
///
/// 【职责说明】先用 `KinChamferedClipper` 将子组件精确裁成八边形斜切轮廓，再绘制金属边框与双层高光/暗影棱线。
/// 【设计模式】装饰器模式（Decorator）。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）。
class HardBevelDecorator implements IKinSurfaceDecorator {
  /// 创建硬斜角金属边线装饰器。
  const HardBevelDecorator({
    this.bevelCut,
    this.strokeWidth,
    this.borderColor,
    this.accentCorners = true,
  });

  /// 斜角切角深度，缺省读取主题 `bevelCut`。
  final double? bevelCut;

  /// 主边框描边宽度，缺省读取主题 `strokeWidth`。
  final double? strokeWidth;

  /// 自定义边框主色，缺省读取主题 `borderStrong`。
  final Color? borderColor;

  /// 是否在左上与右下斜角绘制锻金角标细节。
  final bool accentCorners;

  @override
  Widget decorate(BuildContext context, Widget child) {
    final KinThemeData theme = KinThemeScope.of(context);
    final double resolvedCut = bevelCut ?? theme.surface.bevelCut;
    return CustomPaint(
      foregroundPainter: _HardBevelPainter(
        theme: theme,
        bevelCut: resolvedCut,
        strokeWidth: strokeWidth ?? theme.surface.strokeWidth,
        borderColor: borderColor ?? theme.colors.borderStrong,
        accentCorners: accentCorners,
      ),
      child: ClipPath(
        clipper: KinChamferedClipper(bevelCut: resolvedCut),
        child: child,
      ),
    );
  }
}

class _HardBevelPainter extends CustomPainter {
  const _HardBevelPainter({
    required this.theme,
    required this.bevelCut,
    required this.strokeWidth,
    required this.borderColor,
    required this.accentCorners,
  });

  /// 当前生效的双极主题数据包。
  final KinThemeData theme;

  /// 八边形斜切角深度（逻辑像素）。
  final double bevelCut;

  /// 金属主边框描边线宽。
  final double strokeWidth;

  /// 金属主边框绘制颜色。
  final Color borderColor;

  /// 是否绘制左上与右下锻金强调角标。
  final bool accentCorners;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 4 || size.height < 4) {
      return;
    }
    final double cut = math.min(
      math.max(0.0, bevelCut),
      math.min(size.width, size.height) * 0.25,
    );
    final double inset = strokeWidth * 0.5;
    final double insetCut = math.max(0.0, cut - inset * (2.0 - math.sqrt2));
    final Path outline = _buildChamferedPath(
      Rect.fromLTWH(
        inset,
        inset,
        size.width - strokeWidth,
        size.height - strokeWidth,
      ),
      insetCut,
    );

    final Paint borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = borderColor;
    canvas.drawPath(outline, borderPaint);

    // 左上金属高光棱线
    final Paint highlightPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * 0.85
      ..color = theme.colors.bevelHighlight;
    final Path topLeftEdge = Path()
      ..moveTo(inset, size.height * 0.42)
      ..lineTo(inset, inset + insetCut)
      ..lineTo(inset + insetCut, inset)
      ..lineTo(size.width * 0.58, inset);
    canvas.drawPath(topLeftEdge, highlightPaint);

    // 右下暗部压线
    final Paint shadowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * 0.85
      ..color = theme.colors.bevelShadow;
    final Path bottomRightEdge = Path()
      ..moveTo(size.width - inset, size.height * 0.58)
      ..lineTo(size.width - inset, size.height - inset - insetCut)
      ..lineTo(size.width - inset - insetCut, size.height - inset)
      ..lineTo(size.width * 0.42, size.height - inset);
    canvas.drawPath(bottomRightEdge, shadowPaint);

    if (accentCorners) {
      final Paint cornerPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth * 1.4
        ..strokeCap = StrokeCap.square
        ..color = theme.colors.primary;
      canvas.drawLine(
        Offset(inset + insetCut * 0.25, inset + insetCut * 1.05),
        Offset(inset + insetCut * 1.05, inset + insetCut * 0.25),
        cornerPaint,
      );
      canvas.drawLine(
        Offset(
          size.width - inset - insetCut * 1.05,
          size.height - inset - insetCut * 0.25,
        ),
        Offset(
          size.width - inset - insetCut * 0.25,
          size.height - inset - insetCut * 1.05,
        ),
        cornerPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_HardBevelPainter oldDelegate) {
    return oldDelegate.theme != theme ||
        oldDelegate.bevelCut != bevelCut ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.accentCorners != accentCorners;
  }
}

/// 危险警报红金脉冲框装饰器。
///
/// 【职责说明】用于在 Boss 蓄力预兆、受击警报或高危状态卡片外层叠加动态红金双色脉冲描边与角标。
/// 【设计模式】装饰器模式（Decorator）。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）。
class TelegraphPulseDecorator implements IKinSurfaceDecorator {
  /// 创建危险警报红金脉冲框装饰器。
  const TelegraphPulseDecorator({
    this.active = true,
    this.pulsePhase = 0.0,
    this.intensity = 1.0,
    this.bevelCut,
  });

  /// 是否启用警报脉冲渲染。
  final bool active;

  /// 脉冲周期相位（0.0 ~ 1.0）。
  final double pulsePhase;

  /// 警报强度倍率（0.0 ~ 1.5）。
  final double intensity;

  /// 斜切角深度，缺省读取主题 `bevelCut`。
  final double? bevelCut;

  @override
  Widget decorate(BuildContext context, Widget child) {
    if (!active) {
      return child;
    }
    final KinThemeData theme = KinThemeScope.of(context);
    return CustomPaint(
      foregroundPainter: _TelegraphPulsePainter(
        theme: theme,
        pulsePhase: pulsePhase,
        intensity: intensity.clamp(0.0, 1.5),
        bevelCut: bevelCut ?? theme.surface.bevelCut,
      ),
      child: child,
    );
  }
}

class _TelegraphPulsePainter extends CustomPainter {
  const _TelegraphPulsePainter({
    required this.theme,
    required this.pulsePhase,
    required this.intensity,
    required this.bevelCut,
  });

  /// 当前生效的双极主题数据包。
  final KinThemeData theme;

  /// 危险警报脉冲周期相位（0.0 ~ 1.0）。
  final double pulsePhase;

  /// 警报脉冲描边与外发光强度倍率。
  final double intensity;

  /// 斜切角深度（逻辑像素）。
  final double bevelCut;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 6 || size.height < 6) {
      return;
    }
    final double wave = 0.5 + 0.5 * math.sin(pulsePhase * math.pi * 2.0);
    final Color frameColor = Color.lerp(
      theme.colors.danger,
      theme.colors.warning,
      wave * 0.55,
    )!;

    final double cut = math.min(
      bevelCut,
      math.min(size.width, size.height) * 0.25,
    );
    final double strokeW = (1.8 + 1.4 * wave) * intensity;
    final Rect rect = Rect.fromLTWH(
      strokeW * 0.5,
      strokeW * 0.5,
      size.width - strokeW,
      size.height - strokeW,
    );
    final Path path = _buildChamferedPath(rect, cut);

    final Paint outerGlow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW + 3.0
      ..color = frameColor.withValues(alpha: (0.20 + 0.22 * wave) * intensity)
      ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 4.0);
    canvas.drawPath(path, outerGlow);

    final Paint coreStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..color = frameColor.withValues(alpha: (0.72 + 0.28 * wave).clamp(0.0, 1.0));
    canvas.drawPath(path, coreStroke);
  }

  @override
  bool shouldRepaint(_TelegraphPulsePainter oldDelegate) {
    return oldDelegate.theme != theme ||
        oldDelegate.pulsePhase != pulsePhase ||
        oldDelegate.intensity != intensity ||
        oldDelegate.bevelCut != bevelCut;
  }
}

Path _buildChamferedPath(Rect rect, double cut) {
  return Path()
    ..moveTo(rect.left + cut, rect.top)
    ..lineTo(rect.right - cut, rect.top)
    ..lineTo(rect.right, rect.top + cut)
    ..lineTo(rect.right, rect.bottom - cut)
    ..lineTo(rect.right - cut, rect.bottom)
    ..lineTo(rect.left + cut, rect.bottom)
    ..lineTo(rect.left, rect.bottom - cut)
    ..lineTo(rect.left, rect.top + cut)
    ..close();
}

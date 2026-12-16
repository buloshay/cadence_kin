import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// 灵宠视觉物种枚举。
///
/// 【职责说明】定义 4 种音律灵宠的独立视觉渲染标识，与核心业务层解耦，支持按索引安全映射。
/// 【设计模式】值对象与策略分发标识（Strategy Discriminator）。
/// 【设计原则】单一职责原则（SRP）、依赖倒置原则（DIP）。
enum KinVisualSpecies {
  /// 日耀竖琴翼灵（Lyra）：琥珀金与象牙羽翼，竖琴弦光纹。
  lyra,

  /// 熔金太鼓兽（Taiko）：赤铜熔金鼓身与雷纹鼓环。
  taiko,

  /// 潮汐长笛海灵（Vesper）：松石青与珍珠鳍羽，水波笛孔。
  vesper,

  /// 星穹编钟圣灵（Chime）：靛蓝紫晶与星辉编钟音叉。
  chime;

  /// 根据外部数值索引安全映射为灵宠视觉物种枚举。
  static KinVisualSpecies fromIndex(int index) {
    final int safeIndex = index.clamp(0, values.length - 1);
    return values[safeIndex];
  }
}

/// 灵宠视觉情绪枚举。
///
/// 【职责说明】描述灵宠在庇护所抚摸、喂食与战斗舞台中的 4 种实时情绪表情与微动作姿态。
/// 【设计模式】值对象枚举（Value Enum）。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）。
enum KinVisualMood {
  /// 和谐安宁：弯月笑眼与柔和星点共鸣。
  harmonious,

  /// 活泼雀跃：星芒大眼、欢快上扬嘴角与轻盈倾角。
  playful,

  /// 专注共鸣：凌厉定焦眉眼与紧致音律聚焦环。
  focused,

  /// 焦躁悸动：微颤眉纹、波浪口型与细碎警示电弧。
  restless;

  /// 根据外部数值索引安全映射为灵宠情绪枚举。
  static KinVisualMood fromIndex(int index) {
    final int safeIndex = index.clamp(0, values.length - 1);
    return values[safeIndex];
  }
}

/// 120Hz 音律灵宠纯数学绘制器。
///
/// 【职责说明】不依赖任何外部位图或 Material 图标，纯以数学曲线、贝塞尔路径与粒子轨道
/// 绘制 4 物种 × 3 进化阶段（0 幼体 / 1 共鸣期 / 2 飞升终极形态）× 4 情绪的 120Hz 灵宠形象，
/// 并响应抚摸弹簧偏移 `petOffset` 与节拍缩放相位 `beatPhase`。
/// 【设计模式】模板方法模式（Template Method）与物种策略绘制分派。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）、迪米特法则（LoD）。
class KinCreaturePainter extends CustomPainter {
  /// 创建 120Hz 音律灵宠绘制器。
  const KinCreaturePainter({
    required this.species,
    required this.evolutionTier,
    this.mood = KinVisualMood.harmonious,
    this.beatPhase = 0.0,
    this.petOffset = Offset.zero,
    this.time = 0.0,
    this.isLight = false,
  });

  /// 通过解耦的原始整数索引创建灵宠绘制器，便于核心层无强耦合对接。
  KinCreaturePainter.fromIndices({
    required int speciesIndex,
    required int tierIndex,
    int moodIndex = 0,
    this.beatPhase = 0.0,
    this.petOffset = Offset.zero,
    this.time = 0.0,
    this.isLight = false,
  }) : species = KinVisualSpecies.fromIndex(speciesIndex),
       evolutionTier = tierIndex.clamp(0, 2),
       mood = KinVisualMood.fromIndex(moodIndex);

  /// 灵宠视觉物种。
  final KinVisualSpecies species;

  /// 进化阶段（0：幼体萌芽，1：共鸣成长期，2：飞升终极形态）。
  final int evolutionTier;

  /// 灵宠当前情绪状态。
  final KinVisualMood mood;

  /// 当前节拍相位（0.0 ~ 1.0），用于驱动每拍弹性缩放与光环脉动。
  final double beatPhase;

  /// 抚摸交互产生的二维弹簧偏移量（逻辑像素）。
  final Offset petOffset;

  /// 连续动画时间（秒），用于驱动悬浮起伏、羽翼扇动与符文公转。
  final double time;

  /// 当前是否处于浅色模式（晨光草甸），用于自适应光晕与投影透明度。
  final bool isLight;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final int tier = evolutionTier.clamp(0, 2);
    final _SpeciesPalette palette = _paletteFor(species);
    final double unit = math.min(size.width, size.height) * 0.5;
    final double beatPulse = math.exp(-4.5 * (beatPhase % 1.0));
    final double hoverY = math.sin(time * 2.4) * unit * 0.035;
    final double moodTilt = switch (mood) {
      KinVisualMood.playful => math.sin(time * 4.5) * 0.08,
      KinVisualMood.restless => math.sin(time * 16.0) * 0.04,
      KinVisualMood.focused => 0.0,
      KinVisualMood.harmonious => math.sin(time * 1.6) * 0.03,
    };

    // 将抚摸偏移限制在合理弹簧形变区间
    final double petDx = petOffset.dx.clamp(-unit * 0.35, unit * 0.35);
    final double petDy = petOffset.dy.clamp(-unit * 0.35, unit * 0.35);
    final double stretchX = 1.0 + beatPulse * 0.055 + (petDx.abs() / unit) * 0.08;
    final double stretchY = 1.0 + beatPulse * 0.065 - (petDy / unit) * 0.06;

    final Offset center = Offset(size.width * 0.5, size.height * 0.54 + hoverY);

    // 1. 底部投影与节拍底座涟漪
    _paintGroundShadow(canvas, size, unit, palette, beatPulse);

    canvas.save();
    canvas.translate(center.dx + petDx * 0.35, center.dy + petDy * 0.35);
    canvas.rotate(moodTilt + (petDx / unit) * 0.14);
    canvas.scale(stretchX, stretchY);

    // 2. 飞升终极形态（Tier 2）外层星冠与符文轨道
    if (tier >= 2) {
      _paintAscendedHaloAndOrbit(canvas, unit, palette, beatPulse);
    }

    // 3. 共鸣成长期（Tier 1+）伴生乐器羽翼/鼓环/鳍羽/音叉
    if (tier >= 1) {
      _paintResonantAppendages(canvas, unit, tier, palette, beatPulse);
    }

    // 4. 灵宠核心躯体与物种专属特征
    _paintSpeciesBody(canvas, unit, tier, palette, beatPulse);

    // 5. 幼体阶段（Tier 0）蛋壳领环 / 萌芽冠
    if (tier == 0) {
      _paintFledglingShell(canvas, unit, palette);
    }

    // 6. 情绪五官与表情反馈
    _paintMoodFace(canvas, unit, tier, palette, petDx, petDy);

    // 7. 情绪专属微粒子 / 电弧
    _paintMoodAccents(canvas, unit, palette, beatPulse);

    canvas.restore();
  }

  void _paintGroundShadow(
    Canvas canvas,
    Size size,
    double unit,
    _SpeciesPalette palette,
    double beatPulse,
  ) {
    final Offset shadowCenter = Offset(size.width * 0.5, size.height * 0.87);
    final Rect shadowRect = Rect.fromCenter(
      center: shadowCenter,
      width: unit * (0.95 + 0.10 * beatPulse),
      height: unit * 0.22,
    );
    canvas.drawOval(
      shadowRect,
      Paint()
        ..color = (isLight ? const Color(0xFF172030) : const Color(0xFF040710))
            .withValues(alpha: isLight ? 0.14 : 0.42),
    );

    final Rect ringRect = Rect.fromCenter(
      center: shadowCenter,
      width: unit * (1.15 + 0.30 * (beatPhase % 1.0)),
      height: unit * (0.28 + 0.08 * (beatPhase % 1.0)),
    );
    canvas.drawOval(
      ringRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = palette.accent.withValues(
          alpha: (1.0 - (beatPhase % 1.0)) * (isLight ? 0.35 : 0.55),
        ),
    );
  }

  void _paintAscendedHaloAndOrbit(
    Canvas canvas,
    double unit,
    _SpeciesPalette palette,
    double beatPulse,
  ) {
    // 顶部星穹光冠
    final Offset crownCenter = Offset(0.0, -unit * 0.66);
    final Paint haloPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = unit * 0.045
      ..color = palette.highlight.withValues(alpha: 0.85);
    canvas.drawOval(
      Rect.fromCenter(
        center: crownCenter,
        width: unit * (0.72 + 0.06 * beatPulse),
        height: unit * 0.20,
      ),
      haloPaint,
    );

    // 光冠三叉星芒
    for (int i = -1; i <= 1; i++) {
      final double dx = i * unit * 0.18;
      final double dy = crownCenter.dy - (i == 0 ? unit * 0.16 : unit * 0.08);
      _drawDiamondStar(
        canvas,
        Offset(dx, dy),
        i == 0 ? unit * 0.095 : unit * 0.06,
        palette.highlight,
      );
    }

    // 符文公转轨道
    final double orbitRadius = unit * 0.82;
    canvas.drawCircle(
      Offset.zero,
      orbitRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = palette.accent.withValues(alpha: isLight ? 0.36 : 0.48),
    );

    const int runeCount = 6;
    for (int i = 0; i < runeCount; i++) {
      final double angle = time * 0.9 + (i * math.pi * 2.0 / runeCount);
      final Offset pos = Offset(
        math.cos(angle) * orbitRadius,
        math.sin(angle) * orbitRadius * 0.68,
      );
      _drawDiamondStar(
        canvas,
        pos,
        unit * (0.055 + 0.015 * beatPulse),
        i.isEven ? palette.highlight : palette.accent,
      );
    }
  }

  void _paintResonantAppendages(
    Canvas canvas,
    double unit,
    int tier,
    _SpeciesPalette palette,
    double beatPulse,
  ) {
    final double scale = tier == 2 ? 1.16 : 0.96;
    final double flap = math.sin(time * 4.0) * 0.12 + beatPulse * 0.14;

    switch (species) {
      case KinVisualSpecies.lyra:
        // 伴生竖琴光翼
        for (final double dir in const <double>[-1.0, 1.0]) {
          canvas.save();
          canvas.scale(dir, 1.0);
          canvas.rotate(-0.18 - flap);
          final Path wing = Path()
            ..moveTo(unit * 0.24, -unit * 0.05)
            ..quadraticBezierTo(
              unit * 0.72 * scale,
              -unit * 0.56 * scale,
              unit * 0.86 * scale,
              -unit * 0.12 * scale,
            )
            ..quadraticBezierTo(
              unit * 0.64 * scale,
              unit * 0.24 * scale,
              unit * 0.24,
              unit * 0.16,
            )
            ..close();
          canvas.drawPath(
            wing,
            Paint()
              ..shader = ui.Gradient.linear(
                Offset(unit * 0.2, -unit * 0.4),
                Offset(unit * 0.9, unit * 0.2),
                <Color>[palette.highlight, palette.accent],
              ),
          );
          // 翼内竖琴弦线
          final Paint stringPaint = Paint()
            ..strokeWidth = 1.4
            ..color = const Color(0xCCFFFDF6);
          for (int s = 1; s <= 3; s++) {
            final double x = unit * (0.36 + s * 0.12) * scale;
            canvas.drawLine(
              Offset(x, -unit * 0.22 * scale),
              Offset(x * 0.92, unit * 0.08 * scale),
              stringPaint,
            );
          }
          canvas.restore();
        }
      case KinVisualSpecies.taiko:
        // 熔金太鼓雷环与浮鼓珠
        final double ringR = unit * 0.66 * scale;
        canvas.drawCircle(
          Offset(0.0, -unit * 0.04),
          ringR,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = unit * 0.05
            ..color = palette.highlight.withValues(alpha: 0.78),
        );
        const int beadCount = 5;
        for (int i = 0; i < beadCount; i++) {
          final double angle = -math.pi * 0.85 + (i / (beadCount - 1)) * math.pi * 0.70;
          final Offset bead = Offset(
            math.cos(angle) * ringR,
            -unit * 0.04 + math.sin(angle) * ringR,
          );
          canvas.drawCircle(
            bead,
            unit * (0.08 + 0.015 * beatPulse),
            Paint()..color = palette.primary,
          );
          canvas.drawCircle(
            bead,
            unit * 0.042,
            Paint()..color = palette.highlight,
          );
        }
      case KinVisualSpecies.vesper:
        // 潮汐长笛双侧鳍羽
        for (final double dir in const <double>[-1.0, 1.0]) {
          canvas.save();
          canvas.scale(dir, 1.0);
          canvas.rotate(flap * 0.7);
          final Path fin = Path()
            ..moveTo(unit * 0.26, -unit * 0.10)
            ..cubicTo(
              unit * 0.65 * scale,
              -unit * 0.42 * scale,
              unit * 0.90 * scale,
              unit * 0.04 * scale,
              unit * 0.62 * scale,
              unit * 0.34 * scale,
            )
            ..quadraticBezierTo(
              unit * 0.40 * scale,
              unit * 0.20 * scale,
              unit * 0.24,
              unit * 0.14,
            )
            ..close();
          canvas.drawPath(
            fin,
            Paint()..color = palette.accent.withValues(alpha: 0.78),
          );
          // 笛孔光点
          canvas.drawCircle(
            Offset(unit * 0.56 * scale, 0.0),
            unit * 0.045,
            Paint()..color = palette.highlight,
          );
          canvas.restore();
        }
      case KinVisualSpecies.chime:
        // 星穹双侧共鸣音叉
        for (final double dir in const <double>[-1.0, 1.0]) {
          canvas.save();
          canvas.scale(dir, 1.0);
          final double baseX = unit * 0.56 * scale;
          final Paint forkPaint = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = unit * 0.045
            ..strokeCap = StrokeCap.round
            ..color = palette.highlight;
          final Path fork = Path()
            ..moveTo(baseX - unit * 0.07, -unit * 0.34 * scale)
            ..lineTo(baseX - unit * 0.07, -unit * 0.04)
            ..quadraticBezierTo(baseX, unit * 0.08, baseX + unit * 0.07, -unit * 0.04)
            ..lineTo(baseX + unit * 0.07, -unit * 0.34 * scale);
          canvas.drawPath(fork, forkPaint);
          canvas.drawLine(
            Offset(baseX, unit * 0.06),
            Offset(baseX, unit * 0.24 * scale),
            forkPaint,
          );
          canvas.restore();
        }
    }
  }

  void _paintSpeciesBody(
    Canvas canvas,
    double unit,
    int tier,
    _SpeciesPalette palette,
    double beatPulse,
  ) {
    final double bodyScale = tier == 0 ? 0.78 : (tier == 1 ? 0.94 : 1.02);
    final double r = unit * 0.46 * bodyScale;

    // 外层微光晕
    canvas.drawCircle(
      Offset.zero,
      r * (1.26 + 0.08 * beatPulse),
      Paint()
        ..color = palette.accent.withValues(alpha: isLight ? 0.14 : 0.24)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 12.0),
    );

    final Path bodyPath = switch (species) {
      KinVisualSpecies.lyra => _buildLyraBody(r),
      KinVisualSpecies.taiko => _buildTaikoBody(r),
      KinVisualSpecies.vesper => _buildVesperBody(r),
      KinVisualSpecies.chime => _buildChimeBody(r),
    };

    final Paint fillPaint = Paint()
      ..shader = ui.Gradient.radial(
        Offset(-r * 0.28, -r * 0.32),
        r * 1.45,
        <Color>[palette.highlight, palette.primary, palette.deep],
        const <double>[0.0, 0.56, 1.0],
      );
    canvas.drawPath(bodyPath, fillPaint);

    // 清晰轮廓描边，保证浅色/深色背景边界均锐利
    canvas.drawPath(
      bodyPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = palette.outline,
    );

    // 胸口共鸣徽纹
    final double crestR = r * 0.16;
    canvas.drawCircle(
      Offset(0.0, r * 0.36),
      crestR,
      Paint()..color = palette.accent.withValues(alpha: 0.90),
    );
    canvas.drawCircle(
      Offset(0.0, r * 0.36),
      crestR * 0.48,
      Paint()..color = palette.highlight,
    );
  }

  Path _buildLyraBody(double r) {
    return Path()
      ..moveTo(0.0, -r * 1.08)
      ..cubicTo(r * 0.95, -r * 0.88, r * 1.06, r * 0.36, r * 0.64, r * 0.84)
      ..quadraticBezierTo(0.0, r * 1.08, -r * 0.64, r * 0.84)
      ..cubicTo(-r * 1.06, r * 0.36, -r * 0.95, -r * 0.88, 0.0, -r * 1.08)
      ..close();
  }

  Path _buildTaikoBody(double r) {
    final Rect box = Rect.fromCenter(
      center: Offset.zero,
      width: r * 2.08,
      height: r * 1.82,
    );
    return Path()
      ..addRRect(RRect.fromRectAndRadius(box, Radius.circular(r * 0.72)));
  }

  Path _buildVesperBody(double r) {
    return Path()
      ..moveTo(0.0, -r * 1.12)
      ..quadraticBezierTo(r * 0.96, -r * 0.54, r * 0.82, r * 0.46)
      ..quadraticBezierTo(r * 0.45, r * 1.04, 0.0, r * 0.96)
      ..quadraticBezierTo(-r * 0.45, r * 1.04, -r * 0.82, r * 0.46)
      ..quadraticBezierTo(-r * 0.96, -r * 0.54, 0.0, -r * 1.12)
      ..close();
  }

  Path _buildChimeBody(double r) {
    return Path()
      ..moveTo(0.0, -r * 1.14)
      ..lineTo(r * 0.86, -r * 0.24)
      ..lineTo(r * 0.72, r * 0.82)
      ..quadraticBezierTo(0.0, r * 1.04, -r * 0.72, r * 0.82)
      ..lineTo(-r * 0.86, -r * 0.24)
      ..close();
  }

  void _paintFledglingShell(
    Canvas canvas,
    double unit,
    _SpeciesPalette palette,
  ) {
    final double r = unit * 0.38;
    // 锯齿状蛋壳底托
    final Path shell = Path()
      ..moveTo(-r * 0.95, r * 0.22)
      ..lineTo(-r * 0.55, r * 0.46)
      ..lineTo(-r * 0.20, r * 0.20)
      ..lineTo(0.0, r * 0.48)
      ..lineTo(r * 0.24, r * 0.20)
      ..lineTo(r * 0.58, r * 0.46)
      ..lineTo(r * 0.95, r * 0.22)
      ..quadraticBezierTo(r * 0.84, r * 1.08, 0.0, r * 1.10)
      ..quadraticBezierTo(-r * 0.84, r * 1.08, -r * 0.95, r * 0.22)
      ..close();
    canvas.drawPath(
      shell,
      Paint()..color = const Color(0xFFF7F2E7),
    );
    canvas.drawPath(
      shell,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = palette.outline,
    );
  }

  void _paintMoodFace(
    Canvas canvas,
    double unit,
    int tier,
    _SpeciesPalette palette,
    double petDx,
    double petDy,
  ) {
    final double scale = tier == 0 ? 0.80 : 1.0;
    final double eyeX = unit * 0.16 * scale;
    final double eyeY = -unit * 0.06 * scale + petDy * 0.08;
    final double lookX = petDx * 0.06;

    final Paint inkPaint = Paint()
      ..color = palette.faceInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.0, unit * 0.036 * scale)
      ..strokeCap = StrokeCap.round;
    final Paint fillInk = Paint()..color = palette.faceInk;

    switch (mood) {
      case KinVisualMood.harmonious:
        for (final double dir in const <double>[-1.0, 1.0]) {
          final Rect arcRect = Rect.fromCenter(
            center: Offset(dir * eyeX + lookX, eyeY),
            width: unit * 0.14 * scale,
            height: unit * 0.10 * scale,
          );
          canvas.drawArc(arcRect, math.pi, math.pi, false, inkPaint);
        }
        final Rect smile = Rect.fromCenter(
          center: Offset(lookX, eyeY + unit * 0.11 * scale),
          width: unit * 0.14 * scale,
          height: unit * 0.09 * scale,
        );
        canvas.drawArc(smile, 0.15 * math.pi, 0.70 * math.pi, false, inkPaint);
      case KinVisualMood.playful:
        for (final double dir in const <double>[-1.0, 1.0]) {
          final Offset c = Offset(dir * eyeX + lookX, eyeY);
          canvas.drawCircle(c, unit * 0.068 * scale, fillInk);
          canvas.drawCircle(
            c + Offset(-unit * 0.02 * scale, -unit * 0.02 * scale),
            unit * 0.024 * scale,
            Paint()..color = const Color(0xFFFFFFFF),
          );
        }
        final Path grin = Path()
          ..moveTo(-unit * 0.08 * scale + lookX, eyeY + unit * 0.10 * scale)
          ..quadraticBezierTo(
            lookX,
            eyeY + unit * 0.21 * scale,
            unit * 0.08 * scale + lookX,
            eyeY + unit * 0.10 * scale,
          )
          ..close();
        canvas.drawPath(grin, fillInk);
      case KinVisualMood.focused:
        for (final double dir in const <double>[-1.0, 1.0]) {
          final Offset c = Offset(dir * eyeX + lookX, eyeY);
          canvas.drawCircle(c, unit * 0.052 * scale, fillInk);
          canvas.drawLine(
            Offset(c.dx - dir * unit * 0.08 * scale, c.dy - unit * 0.09 * scale),
            Offset(c.dx + dir * unit * 0.06 * scale, c.dy - unit * 0.05 * scale),
            inkPaint,
          );
        }
        canvas.drawLine(
          Offset(-unit * 0.06 * scale + lookX, eyeY + unit * 0.12 * scale),
          Offset(unit * 0.06 * scale + lookX, eyeY + unit * 0.12 * scale),
          inkPaint,
        );
      case KinVisualMood.restless:
        for (final double dir in const <double>[-1.0, 1.0]) {
          final Offset c = Offset(dir * eyeX + lookX, eyeY);
          canvas.drawCircle(
            c,
            unit * 0.056 * scale,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.0
              ..color = palette.faceInk,
          );
          canvas.drawCircle(c, unit * 0.024 * scale, fillInk);
        }
        final Path waveMouth = Path()
          ..moveTo(-unit * 0.09 * scale + lookX, eyeY + unit * 0.13 * scale)
          ..quadraticBezierTo(
            -unit * 0.04 * scale + lookX,
            eyeY + unit * 0.09 * scale,
            lookX,
            eyeY + unit * 0.13 * scale,
          )
          ..quadraticBezierTo(
            unit * 0.04 * scale + lookX,
            eyeY + unit * 0.17 * scale,
            unit * 0.09 * scale + lookX,
            eyeY + unit * 0.13 * scale,
          );
        canvas.drawPath(waveMouth, inkPaint);
    }
  }

  void _paintMoodAccents(
    Canvas canvas,
    double unit,
    _SpeciesPalette palette,
    double beatPulse,
  ) {
    if (mood == KinVisualMood.playful || mood == KinVisualMood.harmonious) {
      _drawDiamondStar(
        canvas,
        Offset(unit * 0.56, -unit * 0.44 - beatPulse * unit * 0.05),
        unit * 0.06,
        palette.highlight,
      );
    } else if (mood == KinVisualMood.restless) {
      final Paint sparkPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = const Color(0xFFFF6B7A);
      final Path bolt = Path()
        ..moveTo(unit * 0.46, -unit * 0.52)
        ..lineTo(unit * 0.56, -unit * 0.40)
        ..lineTo(unit * 0.48, -unit * 0.36)
        ..lineTo(unit * 0.60, -unit * 0.24);
      canvas.drawPath(bolt, sparkPaint);
    }
  }

  void _drawDiamondStar(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
  ) {
    final Path star = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..lineTo(center.dx + radius * 0.55, center.dy)
      ..lineTo(center.dx, center.dy + radius)
      ..lineTo(center.dx - radius * 0.55, center.dy)
      ..close();
    canvas.drawPath(star, Paint()..color = color);
  }

  _SpeciesPalette _paletteFor(KinVisualSpecies s) {
    return switch (s) {
      KinVisualSpecies.lyra => const _SpeciesPalette(
        primary: Color(0xFFF2B644),
        highlight: Color(0xFFFFF0B8),
        deep: Color(0xFFC47A14),
        accent: Color(0xFF3EE8C8),
        outline: Color(0xFF3E2606),
        faceInk: Color(0xFF1F160A),
      ),
      KinVisualSpecies.taiko => const _SpeciesPalette(
        primary: Color(0xFFE05D3A),
        highlight: Color(0xFFFFC17A),
        deep: Color(0xFF9C2E1B),
        accent: Color(0xFFF5B942),
        outline: Color(0xFF38120B),
        faceInk: Color(0xFF1C0C08),
      ),
      KinVisualSpecies.vesper => const _SpeciesPalette(
        primary: Color(0xFF28B5A0),
        highlight: Color(0xFFB4F9EC),
        deep: Color(0xFF0E6C64),
        accent: Color(0xFF7AD6FF),
        outline: Color(0xFF083230),
        faceInk: Color(0xFF0B2428),
      ),
      KinVisualSpecies.chime => const _SpeciesPalette(
        primary: Color(0xFF7A72E8),
        highlight: Color(0xFFE3DCFF),
        deep: Color(0xFF423AA6),
        accent: Color(0xFF3EE8C8),
        outline: Color(0xFF1C174A),
        faceInk: Color(0xFF151238),
      ),
    };
  }

  @override
  bool shouldRepaint(KinCreaturePainter oldDelegate) {
    return oldDelegate.species != species ||
        oldDelegate.evolutionTier != evolutionTier ||
        oldDelegate.mood != mood ||
        oldDelegate.beatPhase != beatPhase ||
        oldDelegate.petOffset != petOffset ||
        oldDelegate.time != time ||
        oldDelegate.isLight != isLight;
  }
}

class _SpeciesPalette {
  const _SpeciesPalette({
    required this.primary,
    required this.highlight,
    required this.deep,
    required this.accent,
    required this.outline,
    required this.faceInk,
  });

  /// 物种躯体主渐变基准色。
  final Color primary;

  /// 物种受光高光与星芒点缀色。
  final Color highlight;

  /// 物种暗部体积过渡深色。
  final Color deep;

  /// 物种伴生共鸣光环与徽纹辅色。
  final Color accent;

  /// 物种外轮廓锐利描边色。
  final Color outline;

  /// 物种五官表情绘制墨色。
  final Color faceInk;
}

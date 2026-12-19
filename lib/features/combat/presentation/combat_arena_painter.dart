import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../../core/core.dart';
import '../../../design_system/design_system.dart';
import '../domain/combat_models.dart';

/// 120Hz 360° 天穹圣殿星盘节拍战斗舞台自定义绘制器。
///
/// 【职责说明】将 `CombatArenaSnapshot` 确定性地渲染为高对比天穹黑曜蓝星盘舞台（Celestial Sanctum Combat Stage），包含金青双相径向节拍涟漪、悬浮音律星火、炽白核心体积感红莲激光预警走廊、刻面晶簇常规敌人（配蓄力尖牙与弧形微型血格）、多层旋转皇冠齿轮巨像首领、灵宠刀光飞矢拖尾，以及严格悬浮于角色光环上方的胶囊判定飘字。
/// 【设计模式】委托绘制器模式（CustomPainter Delegation）与分层外观渲染管线（Layered Facade Pipeline）。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），纯只读消费帧快照，零状态变异、零动态堆分配热点、零 Material 依赖。
class CombatArenaPainter extends CustomPainter {
  /// 构造 120Hz 天穹星盘战斗舞台绘制器。
  const CombatArenaPainter({
    required this.snapshot,
    required this.theme,
    this.arenaShader,
    this.stageImage,
    this.companionImage,
    this.bossImage,
  });

  /// 当前帧只读战斗舞台快照。
  final CombatArenaSnapshot snapshot;

  /// 当前激活的双极视觉主题令牌包。
  final KinThemeData theme;

  /// 可选加载自 `shaders/arena_pulse.frag` 的 Impeller 片元着色器实例。
  final ui.FragmentShader? arenaShader;

  /// 可选已解码的 360° 手绘石质星盘主舞台底图。
  final ui.Image? stageImage;

  /// 可选已解码的出战灵宠工作室手绘精灵位图。
  final ui.Image? companionImage;

  /// 可选已解码的俯视发条巨钟首领手绘精灵位图。
  final ui.Image? bossImage;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }

    final Offset center = Offset(size.width * 0.5, size.height * 0.5);
    final double arenaRadius = math.min(size.width, size.height) * 0.455;

    _paintBackdropAndShader(canvas, size, center, arenaRadius);
    _paintAstrolabeBoundary(canvas, center, arenaRadius);
    _paintFloatingBeatSparks(canvas, center, arenaRadius);
    _paintHarmonyShrines(canvas, center, arenaRadius);
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: center, radius: arenaRadius - 2.0)),
    );
    _paintActiveTelegraphs(canvas, center, arenaRadius);
    _paintSynergyWaves(canvas, center, arenaRadius);
    canvas.restore();
    _paintPlayerAuraAndSlash(canvas, center, arenaRadius);
    _paintEnemies(canvas, center, arenaRadius);
    _paintProjectiles(canvas, center, arenaRadius);
    _paintPlayerAndCompanion(canvas, center, arenaRadius);
    _paintFloatingPopups(canvas, size, center, arenaRadius);
    _paintGuidedGestureHint(canvas, center, arenaRadius);
  }

  /// 渲染手绘石质星盘（或程序化黑曜天穹底台）、实战对比度釉面层、受控着色器星云与金青双相节拍径向扩散波纹。
  void _paintBackdropAndShader(
    Canvas canvas,
    Size size,
    Offset center,
    double arenaRadius,
  ) {
    final Rect fullRect = Offset.zero & size;
    final bool isLight = theme.isLight;
    final double phase = snapshot.beatPhase % 1.0;
    final double halfPhase = (phase + 0.5) % 1.0;
    final double overdrive = snapshot.overdriveIntensity.clamp(0.0, 1.0);

    // 1. 纯净天穹黑曜海军蓝 / 暖象牙圣殿外底，彻底杜绝橄榄绿浑浊底色
    final Color outerVoid = isLight
        ? const Color(0xFFF5F0E4)
        : const Color(0xFF070B16);
    final Color stageCenterTint = isLight
        ? const Color(0xFFFFFCF5)
        : Color.lerp(
            const Color(0xFF13203E),
            const Color(0xFF23152B),
            overdrive * 0.48,
          )!;
    final Color stageMidTint = isLight
        ? const Color(0xFFF2EAD9)
        : const Color(0xFF0B1328);
    final Color stageRimTint = isLight
        ? const Color(0xFFE6DCC8)
        : const Color(0xFF060A15);

    canvas.drawRect(fullRect, Paint()..color = outerVoid);

    // 2. 下沉式星盘圣殿圆形主舞台底盘（优先绘制手绘星盘石质地板与双主题高对比度釉面罩）
    canvas.drawCircle(
      center,
      arenaRadius * 1.03,
      Paint()
        ..color = isLight
            ? const Color(0xFFDCCFB7).withValues(alpha: 0.55)
            : const Color(0xFF040710),
    );

    final ui.Image? resolvedStage = stageImage;
    if (resolvedStage != null) {
      final Rect clipOval = Rect.fromCircle(
        center: center,
        radius: arenaRadius * 1.03,
      );
      final Rect dstStage = Rect.fromCircle(
        center: center,
        radius: arenaRadius * 1.09,
      );
      canvas.save();
      canvas.clipPath(Path()..addOval(clipOval));
      canvas.drawImageRect(
        resolvedStage,
        Rect.fromLTWH(
          0.0,
          0.0,
          resolvedStage.width.toDouble(),
          resolvedStage.height.toDouble(),
        ),
        dstStage,
        Paint()..filterQuality = FilterQuality.medium,
      );
      canvas.drawCircle(
        center,
        arenaRadius * 1.03,
        Paint()
          ..shader = ui.Gradient.radial(
            center,
            arenaRadius * 1.03,
            isLight
                ? const <Color>[
                    Color(0x64FFFDF7),
                    Color(0x5CF2EAD9),
                    Color(0x4AE6DCC8),
                  ]
                : <Color>[
                    const Color(0x22040814),
                    Color.lerp(
                      const Color(0x2C060B1A),
                      const Color(0x3623122A),
                      overdrive * 0.55,
                    )!,
                    const Color(0x48040710),
                  ],
            const <double>[0.0, 0.66, 1.0],
          ),
      );
      canvas.restore();
    } else {
      canvas.drawCircle(
        center,
        arenaRadius,
        Paint()
          ..shader = ui.Gradient.radial(
            center,
            arenaRadius,
            <Color>[stageCenterTint, stageMidTint, stageRimTint],
            const <double>[0.0, 0.64, 1.0],
          ),
      );
    }

    // 3. 若 GPU 着色器可用，裁剪于舞台圆盘内叠加动态脉冲微星云辉光
    final ui.FragmentShader? shader = arenaShader;
    if (shader != null) {
      const Color sapphire = Color(0xFF1E5CE6);
      final Color royalGold = theme.colors.particleGold;
      shader
        ..setFloat(0, size.width)
        ..setFloat(1, size.height)
        ..setFloat(2, snapshot.elapsedSec)
        ..setFloat(3, snapshot.beatPhase)
        ..setFloat(4, royalGold.r)
        ..setFloat(5, royalGold.g)
        ..setFloat(6, royalGold.b)
        ..setFloat(7, sapphire.r)
        ..setFloat(8, sapphire.g)
        ..setFloat(9, sapphire.b)
        ..setFloat(10, isLight ? 1.0 : 0.0)
        ..setFloat(11, overdrive)
        ..setFloat(12, snapshot.hitFlashIntensity.clamp(0.0, 1.0));
      canvas.save();
      canvas.clipPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: arenaRadius)),
      );
      canvas.drawRect(
        fullRect,
        Paint()
          ..shader = shader
          ..color = const Color(0xFFFFFFFF).withValues(
            alpha: isLight ? 0.36 : 0.48,
          ),
      );
      canvas.restore();
    }

    // 4. 中心天穹核心能量晕（深蓝青高光，过载时转为红金圣火）
    final double downbeatEnvelope = math.exp(-4.2 * phase);
    final Color coreGlowColor = overdrive > 0.5
        ? Color.lerp(theme.colors.particleGold, theme.colors.danger, 0.55)!
        : theme.colors.particleCyan;
    canvas.drawCircle(
      center,
      arenaRadius * (0.34 + 0.08 * downbeatEnvelope),
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          arenaRadius * 0.42,
          <Color>[
            coreGlowColor.withValues(
              alpha: (isLight ? 0.14 : 0.24) + 0.10 * downbeatEnvelope,
            ),
            coreGlowColor.withValues(alpha: 0.0),
          ],
        ),
    );

    // 5. 金色主拍径向涟漪波 + 青色半拍共鸣涟漪波
    _paintBeatRippleWave(
      canvas: canvas,
      center: center,
      arenaRadius: arenaRadius,
      wavePhase: phase,
      color: overdrive > 0.65 ? theme.colors.danger : theme.colors.particleGold,
      baseWidth: 2.6 + overdrive * 1.4,
    );
    _paintBeatRippleWave(
      canvas: canvas,
      center: center,
      arenaRadius: arenaRadius,
      wavePhase: halfPhase,
      color: theme.colors.particleCyan,
      baseWidth: 1.9,
    );

    if (snapshot.hitFlashIntensity > 0.02) {
      canvas.drawCircle(
        center,
        arenaRadius,
        Paint()
          ..color = theme.colors.primary.withValues(
            alpha: snapshot.hitFlashIntensity * (isLight ? 0.12 : 0.18),
          ),
      );
    }
  }

  /// 绘制单道带柔和外发光与锐利高光内缘的径向节拍扩散涟漪环。
  void _paintBeatRippleWave({
    required Canvas canvas,
    required Offset center,
    required double arenaRadius,
    required double wavePhase,
    required Color color,
    required double baseWidth,
  }) {
    final double radius = arenaRadius * (0.12 + 0.86 * wavePhase);
    final double fade =
        ((1.0 - wavePhase) * (0.35 + 0.65 * math.sin(wavePhase * math.pi + 0.35)))
            .clamp(0.0, 1.0);
    if (fade <= 0.02) {
      return;
    }
    final double alphaScale = theme.isLight ? 0.46 : 0.68;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = baseWidth + 4.5
        ..color = color.withValues(alpha: fade * alphaScale * 0.38)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 5.0),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = baseWidth
        ..color = color.withValues(alpha: fade * alphaScale),
    );
  }

  /// 绘制黑曜星盘精密几何地面：36 刻度音律表圈、反向旋转八芒星罗盘与十二宫经纬线。
  void _paintAstrolabeBoundary(
    Canvas canvas,
    Offset center,
    double arenaRadius,
  ) {
    final bool isLight = theme.isLight;
    final Color subtleLine = isLight
        ? const Color(0xFFBBAE94).withValues(alpha: 0.62)
        : const Color(0xFF283B6B).withValues(alpha: 0.62);
    final Color goldAccent = theme.colors.particleGold;
    final Color cyanAccent = theme.colors.particleCyan;

    final Paint ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..color = subtleLine;

    canvas.drawCircle(center, arenaRadius * 0.28, ringPaint);
    canvas.drawCircle(center, arenaRadius * 0.56, ringPaint);
    canvas.drawCircle(center, arenaRadius * 0.84, ringPaint);

    // 内嵌旋转八角星盘神圣几何框
    final double slowRot = snapshot.elapsedSec * 0.05;
    _drawRegularPolygon(
      canvas,
      center: center,
      radius: arenaRadius * 0.56,
      sides: 4,
      rotation: slowRot,
      fillColor: const Color(0x00000000),
      strokeColor: goldAccent.withValues(alpha: isLight ? 0.22 : 0.20),
      strokeWidth: 1.0,
    );
    _drawRegularPolygon(
      canvas,
      center: center,
      radius: arenaRadius * 0.56,
      sides: 4,
      rotation: slowRot + math.pi * 0.25,
      fillColor: const Color(0x00000000),
      strokeColor: cyanAccent.withValues(alpha: isLight ? 0.20 : 0.18),
      strokeWidth: 1.0,
    );

    // 12 方位音律经线
    final Paint spokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.95
      ..color = subtleLine.withValues(alpha: isLight ? 0.42 : 0.36);
    for (int i = 0; i < 12; i++) {
      final double a = (i * math.pi / 6.0) + slowRot * 0.8;
      final Offset dir = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(
        center + dir * (arenaRadius * 0.18),
        center + dir * (arenaRadius * 0.92),
        spokePaint,
      );
    }

    // 外缘 36 刻度天穹表圈与 12 主拍金菱铆钉
    for (int i = 0; i < 36; i++) {
      final double a = (i * math.pi / 18.0) - slowRot * 0.5;
      final Offset dir = Offset(math.cos(a), math.sin(a));
      final bool isMajor = i % 3 == 0;
      canvas.drawLine(
        center + dir * (arenaRadius * (isMajor ? 0.92 : 0.955)),
        center + dir * (arenaRadius * 0.99),
        Paint()
          ..strokeWidth = isMajor ? 1.8 : 1.0
          ..strokeCap = StrokeCap.round
          ..color = isMajor
              ? goldAccent.withValues(alpha: isLight ? 0.72 : 0.78)
              : cyanAccent.withValues(alpha: isLight ? 0.40 : 0.44),
      );
      if (i % 9 == 0) {
        _drawRegularPolygon(
          canvas,
          center: center + dir * (arenaRadius * 0.88),
          radius: 3.6,
          sides: 4,
          rotation: a,
          fillColor: goldAccent.withValues(alpha: 0.82),
          strokeColor: theme.colors.canvas,
          strokeWidth: 0.9,
        );
      }
    }

    // 主舞台强化金属边圈
    final Color rimColor = snapshot.overdriveIntensity > 0.4
        ? Color.lerp(
            goldAccent,
            theme.colors.danger,
            snapshot.overdriveIntensity * 0.72,
          )!
        : Color.lerp(theme.colors.borderStrong, goldAccent, 0.35)!;
    canvas.drawCircle(
      center,
      arenaRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = rimColor,
    );

    if (snapshot.melodyEchoActive) {
      canvas.drawCircle(
        center,
        arenaRadius * 0.965,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..color = cyanAccent.withValues(alpha: 0.58),
      );
    }
  }

  /// 绘制随节拍呼吸闪烁的 18 颗天穹悬浮星火微粒（零堆对象分配）。
  void _paintFloatingBeatSparks(
    Canvas canvas,
    Offset center,
    double arenaRadius,
  ) {
    final double t = snapshot.elapsedSec;
    final double beatGlow = math.exp(-3.6 * (snapshot.beatPhase % 1.0));
    final bool overdrive = snapshot.overdriveIntensity > 0.55;

    for (int i = 0; i < 18; i++) {
      final double seed = i * 1.6180339;
      final double orbitRatio =
          0.18 + ((seed * 0.37 + t * (0.04 + (i % 3) * 0.015)) % 0.76);
      final double angle =
          seed * math.pi * 2.0 + t * (i.isEven ? 0.22 : -0.17);
      final Offset pos = center +
          Offset(math.cos(angle), math.sin(angle)) * (arenaRadius * orbitRatio);
      final double twinkle =
          0.45 + 0.55 * math.sin(t * 3.4 + i * 1.9) + 0.35 * beatGlow;
      final double alpha =
          (twinkle * (theme.isLight ? 0.42 : 0.68)).clamp(0.08, 0.88);
      final Color sparkColor = switch (i % 3) {
        0 => theme.colors.particleGold,
        1 => theme.colors.particleCyan,
        _ => overdrive ? theme.colors.particleEmber : theme.colors.particleGold,
      };
      final double r = (i % 4 == 0 ? 3.2 : 2.1) + 1.1 * beatGlow;

      if (i % 3 != 2) {
        _drawFourPointStar(
          canvas,
          center: pos,
          outerRadius: r * 1.35,
          innerRadius: r * 0.36,
          rotation: t * 0.8 + i,
          color: sparkColor.withValues(alpha: alpha),
        );
      } else {
        canvas.drawCircle(
          pos,
          r * 0.85,
          Paint()..color = sparkColor.withValues(alpha: alpha),
        );
      }
    }
  }

  /// 绘制场内和声圣坛增益圈（维斯珀护盾圣坛与钟鸣能量圣坛）。
  void _paintHarmonyShrines(
    Canvas canvas,
    Offset center,
    double arenaRadius,
  ) {
    for (final ActiveHarmonyShrine shrine in snapshot.shrines) {
      final Offset pos = _toCanvas(shrine.position, center, arenaRadius);
      final double r = shrine.radius * arenaRadius;
      final Color tint = shrine.isShieldShrine
          ? theme.colors.particleCyan
          : theme.colors.particleGold;
      final double lifeRatio =
          (shrine.remainingMs / math.max(1.0, shrine.totalMs)).clamp(0.0, 1.0);

      canvas.drawCircle(
        pos,
        r,
        Paint()
          ..shader = ui.Gradient.radial(
            pos,
            r,
            <Color>[
              tint.withValues(alpha: theme.isLight ? 0.26 : 0.34),
              tint.withValues(alpha: theme.isLight ? 0.08 : 0.10),
            ],
          ),
      );
      canvas.drawArc(
        Rect.fromCircle(center: pos, radius: r),
        -math.pi * 0.5,
        math.pi * 2.0 * lifeRatio,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..color = tint,
      );
      _drawRegularPolygon(
        canvas,
        center: pos,
        radius: r * 0.42,
        sides: shrine.isShieldShrine ? 6 : 4,
        rotation: snapshot.elapsedSec * 1.5,
        fillColor: tint.withValues(alpha: 0.90),
        strokeColor: const Color(0xFFFFFCF5),
      );
    }
  }

  /// 绘制具有深色危险外边距、红莲体积光晕、推进警示尖矢与炽白高温核心的首领/低音激光预警束。
  void _paintActiveTelegraphs(
    Canvas canvas,
    Offset center,
    double arenaRadius,
  ) {
    for (final ActiveTelegraph telegraph in snapshot.telegraphs) {
      if (telegraph.parried) {
        continue;
      }
      final Offset start = _toCanvas(telegraph.origin, center, arenaRadius);
      final Offset dir = telegraph.beamDirection;
      final Offset end = _toCanvas(telegraph.beamEndPoint, center, arenaRadius);
      final double beamWidth =
          (telegraph.cue.isHeavy ? 0.175 : 0.125) * arenaRadius;
      final double progress = telegraph.progress.clamp(0.0, 1.0);
      final bool parryReady = telegraph.isInParryFlashWindow;

      final Color primaryBeamColor =
          parryReady ? theme.colors.particleGold : theme.colors.danger;
      final Color hotCoreColor = parryReady
          ? const Color(0xFFFFFBE8)
          : const Color(0xFFFFF0F2);

      // 1. 深黑曜危险隔离暗边（确保亮暗双主题下激光走廊边缘如刀锋般分明）
      canvas.drawLine(
        start,
        end,
        Paint()
          ..strokeWidth = beamWidth * 1.34
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF040711).withValues(
            alpha: theme.isLight ? 0.34 : 0.58,
          ),
      );

      // 2. 体积感红莲/鎏金外层扩散辉光
      canvas.drawLine(
        start,
        end,
        Paint()
          ..strokeWidth = beamWidth * 1.04
          ..strokeCap = StrokeCap.round
          ..color = primaryBeamColor.withValues(
            alpha: (theme.isLight ? 0.22 : 0.30) + 0.18 * progress,
          )
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 5.5),
      );

      // 3. 激光走廊底槽填充
      canvas.drawLine(
        start,
        end,
        Paint()
          ..strokeWidth = beamWidth * 0.88
          ..strokeCap = StrokeCap.round
          ..color = theme.colors.danger.withValues(
            alpha: theme.isLight ? 0.18 : 0.24,
          ),
      );

      // 4. 沿光束向前推进的危险方向V形尖矢（Hazard Chevrons）
      final Offset perpUnit = Offset(-dir.dy, dir.dx);
      final double spanPx = (end - start).distance;
      const double chevronStep = 36.0;
      final double scrollPx = (snapshot.elapsedSec * 110.0) % chevronStep;
      final Paint chevronPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = primaryBeamColor.withValues(alpha: 0.46 + 0.30 * progress);
      for (double d = scrollPx + 18.0; d < spanPx - 16.0; d += chevronStep) {
        final Offset tip = start + dir * (d + 8.0);
        final Offset wingBase = start + dir * d;
        final Offset wingOffset = perpUnit * (beamWidth * 0.34);
        final Path chev = Path()
          ..moveTo(wingBase.dx + wingOffset.dx, wingBase.dy + wingOffset.dy)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(wingBase.dx - wingOffset.dx, wingBase.dy - wingOffset.dy);
        canvas.drawPath(chev, chevronPaint);
      }

      // 5. 高压充能红莲等离子主束 + 炽白激光内核
      final Offset fillEnd =
          Offset.lerp(start, end, (0.22 + 0.78 * progress).clamp(0.0, 1.0))!;
      final double plasmaWidth = beamWidth * (0.26 + 0.44 * progress);
      canvas.drawLine(
        start,
        fillEnd,
        Paint()
          ..strokeWidth = plasmaWidth
          ..strokeCap = StrokeCap.round
          ..color = primaryBeamColor.withValues(alpha: parryReady ? 0.86 : 0.76),
      );
      canvas.drawLine(
        start,
        fillEnd,
        Paint()
          ..strokeWidth = math.max(2.2, plasmaWidth * 0.36)
          ..strokeCap = StrokeCap.round
          ..color = hotCoreColor.withValues(alpha: 0.65 + 0.35 * progress),
      );

      // 6. 双侧高对比警戒边轨
      final Offset perp = perpUnit * (beamWidth * 0.5);
      final Paint edgePaint = Paint()
        ..strokeWidth = parryReady ? 2.5 : 1.7
        ..color = primaryBeamColor.withValues(alpha: 0.94);
      canvas.drawLine(start + perp, end + perp, edgePaint);
      canvas.drawLine(start - perp, end - perp, edgePaint);

      // 7. 炮口聚能星芒闪耀点
      canvas.drawCircle(
        start,
        beamWidth * (0.34 + 0.14 * progress),
        Paint()..color = primaryBeamColor.withValues(alpha: 0.85),
      );
      _drawFourPointStar(
        canvas,
        center: start,
        outerRadius: beamWidth * (0.48 + 0.22 * progress),
        innerRadius: beamWidth * 0.14,
        rotation: snapshot.elapsedSec * 4.0,
        color: hotCoreColor,
      );
    }
  }

  /// 绘制灵宠共鸣爆发全屏扩散视觉波纹。
  void _paintSynergyWaves(
    Canvas canvas,
    Offset center,
    double arenaRadius,
  ) {
    for (final SynergyWaveEffect wave in snapshot.synergyWaves) {
      final Offset origin = _toCanvas(wave.origin, center, arenaRadius);
      final double p = wave.progress;
      final double fade = (1.0 - p).clamp(0.0, 1.0);
      final Color waveColor = switch (wave.species) {
        KinSpecies.lyra => theme.colors.particleGold,
        KinSpecies.taiko => theme.colors.particleEmber,
        KinSpecies.vesper => theme.colors.accent,
        KinSpecies.chime => theme.colors.particleCyan,
      };

      final double radius = arenaRadius * (0.18 + 0.92 * p);
      canvas.drawCircle(
        origin,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7.0 * fade + 3.0
          ..color = waveColor.withValues(alpha: 0.34 * fade)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 5.0),
      );
      canvas.drawCircle(
        origin,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.2 * fade + 1.5
          ..color = waveColor.withValues(alpha: 0.84 * fade),
      );

      if (wave.species == KinSpecies.lyra) {
        for (int i = 0; i < 6; i++) {
          final double a = p * 2.4 + i * (math.pi / 3.0);
          final Offset bladeTip =
              origin + Offset(math.cos(a), math.sin(a)) * radius;
          canvas.drawLine(
            origin,
            bladeTip,
            Paint()
              ..strokeWidth = 2.6
              ..color = waveColor.withValues(alpha: 0.72 * fade),
          );
        }
      }
    }
  }

  /// 绘制玩家近身日耀灼烧光环、流光冲刺残影与锐利新月发光刀光轨迹。
  void _paintPlayerAuraAndSlash(
    Canvas canvas,
    Offset center,
    double arenaRadius,
  ) {
    final Offset playerPos =
        _toCanvas(snapshot.player.position, center, arenaRadius);

    if (snapshot.activeModifiers.auraDps > 0) {
      final double auraR = arenaRadius * 0.32;
      canvas.drawCircle(
        playerPos,
        auraR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..color = theme.colors.particleEmber.withValues(alpha: 0.52),
      );
    }

    // 渐变锥形冲刺流光残影
    final Offset? trailStart = snapshot.player.dashTrailOrigin;
    if (trailStart != null && snapshot.player.dashVisualRemainingMs > 0.0) {
      final Offset fromPx = _toCanvas(trailStart, center, arenaRadius);
      final double alpha =
          (snapshot.player.dashVisualRemainingMs / 240.0).clamp(0.0, 1.0);
      canvas.drawLine(
        fromPx,
        playerPos,
        Paint()
          ..strokeWidth = 18.0 * alpha
          ..strokeCap = StrokeCap.round
          ..shader = ui.Gradient.linear(
            fromPx,
            playerPos,
            <Color>[
              theme.colors.particleCyan.withValues(alpha: 0.0),
              theme.colors.particleCyan.withValues(alpha: 0.38 * alpha),
              theme.colors.particleGold.withValues(alpha: 0.62 * alpha),
            ],
            const <double>[0.0, 0.62, 1.0],
          ),
      );
      canvas.drawLine(
        fromPx,
        playerPos,
        Paint()
          ..strokeWidth = 4.2 * alpha
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFFFCF2).withValues(alpha: 0.68 * alpha),
      );
    }

    // 多层发光新月音刃刀光与伴飞星屑
    final double? slashAngle = snapshot.lastSlashAngle;
    if (slashAngle != null && snapshot.lastSlashRemainingMs > 0.0) {
      final double alpha =
          (snapshot.lastSlashRemainingMs / 190.0).clamp(0.0, 1.0);
      final double reach =
          arenaRadius * 0.31 * snapshot.activeModifiers.rangeMultiplier;
      const double halfArc = 0.92;
      final Path crescent = Path();
      const int steps = 16;
      for (int i = 0; i <= steps; i++) {
        final double u = i / steps;
        final double a = slashAngle - halfArc + (halfArc * 2.0) * u;
        final Offset pt =
            playerPos + Offset(math.cos(a), math.sin(a)) * reach;
        if (i == 0) {
          crescent.moveTo(pt.dx, pt.dy);
        } else {
          crescent.lineTo(pt.dx, pt.dy);
        }
      }
      for (int i = steps; i >= 0; i--) {
        final double u = i / steps;
        final double taper = math.sin(u * math.pi);
        final double innerR = reach - (12.0 + 10.0 * alpha) * taper;
        final double a = slashAngle - halfArc + (halfArc * 2.0) * u;
        final Offset pt =
            playerPos + Offset(math.cos(a), math.sin(a)) * innerR;
        crescent.lineTo(pt.dx, pt.dy);
      }
      crescent.close();

      canvas.drawPath(
        crescent,
        Paint()
          ..color = theme.colors.particleCyan.withValues(alpha: 0.36 * alpha)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 5.0),
      );
      canvas.drawPath(
        crescent,
        Paint()
          ..color = theme.colors.particleGold.withValues(alpha: 0.85 * alpha),
      );
      canvas.drawArc(
        Rect.fromCircle(center: playerPos, radius: reach),
        slashAngle - halfArc * 0.88,
        halfArc * 1.76,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6 * alpha + 1.0
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFFFDF5).withValues(alpha: 0.92 * alpha),
      );

      for (int s = -1; s <= 1; s++) {
        final double sparkAngle = slashAngle + s * 0.52;
        final Offset sparkPos = playerPos +
            Offset(math.cos(sparkAngle), math.sin(sparkAngle)) *
                (reach + 6.0 * (1.0 - alpha));
        _drawFourPointStar(
          canvas,
          center: sparkPos,
          outerRadius: 4.5 * alpha + 1.5,
          innerRadius: 1.4 * alpha,
          rotation: sparkAngle,
          color: theme.colors.particleCyan.withValues(alpha: 0.85 * alpha),
        );
      }
    }
  }

  /// 分发绘制刻面晶簇常规敌人与多层皇冠齿轮天穹巨像首领。
  void _paintEnemies(
    Canvas canvas,
    Offset center,
    double arenaRadius,
  ) {
    for (final CombatEnemyEntity enemy in snapshot.enemies) {
      if (!enemy.isAlive) {
        continue;
      }
      if (enemy.isBoss) {
        _paintBossAutomaton(canvas, enemy, center, arenaRadius);
      } else {
        _paintRegularEnemy(canvas, enemy, center, arenaRadius);
      }
    }
  }

  /// 绘制带元素描边、内部晶面棱线、脉冲蓄力尖牙与弧形微型血格的常规敌人。
  void _paintRegularEnemy(
    Canvas canvas,
    CombatEnemyEntity enemy,
    Offset center,
    double arenaRadius,
  ) {
    final Offset pos = _toCanvas(enemy.position, center, arenaRadius);
    final double r = math.max(12.0, enemy.archetype.hitRadius * arenaRadius * 1.12);
    final bool windingUp =
        enemy.chargeWindupMs > 0.0 || enemy.intentCooldownMs <= 340.0;
    final double pulse = 0.5 + 0.5 * math.sin(snapshot.elapsedSec * 9.0);

    // 突袭蓄力双轨锁定瞄准线
    if (enemy.chargeWindupMs > 0.0 && enemy.lockedChargeVector != Offset.zero) {
      final Offset lockEnd = pos + enemy.lockedChargeVector * (arenaRadius * 0.74);
      canvas.drawLine(
        pos,
        lockEnd,
        Paint()
          ..strokeWidth = 5.0
          ..strokeCap = StrokeCap.round
          ..color = theme.colors.danger.withValues(alpha: 0.24),
      );
      canvas.drawLine(
        pos,
        lockEnd,
        Paint()
          ..strokeWidth = 2.0
          ..color = theme.colors.particleGold.withValues(alpha: 0.88),
      );
    }

    final (int sides, Color shellColor, Color rimColor) = switch (enemy.archetype) {
      EnemyArchetype.pulseWisp => (
          8,
          const Color(0xFFD94F70),
          const Color(0xFFFF9EBB),
        ),
      EnemyArchetype.tempoCharger => (
          3,
          const Color(0xFFE85D3F),
          theme.colors.particleGold,
        ),
      EnemyArchetype.chordTurret => (
          4,
          const Color(0xFF8C52E8),
          const Color(0xFFD2B3FF),
        ),
      EnemyArchetype.aegisBell => (
          6,
          const Color(0xFFC98A2C),
          theme.colors.particleCyan,
        ),
      EnemyArchetype.splitPhantom => (
          5,
          const Color(0xFF2FA8B8),
          const Color(0xFFA2F6FF),
        ),
      _ => (8, theme.colors.particleEmber, theme.colors.particleGold),
    };

    final Color activeFill =
        enemy.hitFlashMs > 0.0 ? const Color(0xFFFFFCF5) : shellColor;

    // 底层黑曜轮廓投影垫圈
    canvas.drawCircle(
      pos,
      r * 1.16,
      Paint()
        ..color = const Color(0xFF050812).withValues(
          alpha: theme.isLight ? 0.32 : 0.62,
        ),
    );

    // 朝向脉冲蓄力双尖牙（Pulsing Windup Fangs）
    final double fangReach = r * (windingUp ? (1.36 + 0.16 * pulse) : 1.18);
    final double fangSpread = windingUp ? 0.42 : 0.34;
    final Color fangColor =
        windingUp ? theme.colors.particleGold : rimColor.withValues(alpha: 0.85);
    for (final double sign in const <double>[-1.0, 1.0]) {
      final double baseAngle = enemy.facingAngle + sign * fangSpread;
      final Offset tip = pos +
          Offset(
                math.cos(enemy.facingAngle + sign * 0.16),
                math.sin(enemy.facingAngle + sign * 0.16),
              ) *
              fangReach;
      final Offset outerBase =
          pos + Offset(math.cos(baseAngle), math.sin(baseAngle)) * (r * 0.86);
      final Offset innerBase = pos +
          Offset(math.cos(enemy.facingAngle), math.sin(enemy.facingAngle)) *
              (r * 0.72);
      final Path fangPath = Path()
        ..moveTo(innerBase.dx, innerBase.dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(outerBase.dx, outerBase.dy)
        ..close();
      canvas.drawPath(fangPath, Paint()..color = fangColor);
    }

    // 外层刻面晶体外壳
    _drawRegularPolygon(
      canvas,
      center: pos,
      radius: r,
      sides: sides,
      rotation: enemy.facingAngle,
      fillColor: activeFill,
      strokeColor: rimColor,
      strokeWidth: 1.8,
    );

    // 内部晶面折光棱线与反向旋转晶核
    final double step = (math.pi * 2.0) / sides;
    final Paint facetLinePaint = Paint()
      ..strokeWidth = 1.0
      ..color = rimColor.withValues(alpha: 0.55);
    for (int i = 0; i < sides; i++) {
      final double a = enemy.facingAngle + step * i;
      final Offset outerVertex =
          pos + Offset(math.cos(a), math.sin(a)) * (r * 0.94);
      canvas.drawLine(pos, outerVertex, facetLinePaint);
    }
    _drawRegularPolygon(
      canvas,
      center: pos,
      radius: r * 0.46,
      sides: sides,
      rotation: -enemy.facingAngle + snapshot.elapsedSec * 1.6,
      fillColor: rimColor,
      strokeColor: const Color(0xFF0A0F1F),
      strokeWidth: 1.0,
    );

    if (enemy.hasShield) {
      _drawRegularPolygon(
        canvas,
        center: pos,
        radius: r * 1.36,
        sides: 6,
        rotation: snapshot.elapsedSec * 1.2,
        fillColor: theme.colors.particleCyan.withValues(alpha: 0.16),
        strokeColor: theme.colors.particleCyan,
        strokeWidth: 1.8,
      );
    }

    if (enemy.isFrozen) {
      canvas.drawCircle(
        pos,
        r * 1.28,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..color = theme.colors.particleCyan,
      );
    }

    // 顶部弯曲弧形微型血格（Curving Miniature HP Arc Pips）
    final double hpRatio =
        (enemy.hp / math.max(1, enemy.maxHp)).clamp(0.0, 1.0);
    const int pipCount = 5;
    const double totalArc = 1.68;
    const double gapRad = 0.08;
    const double pipSweep = (totalArc - gapRad * (pipCount - 1)) / pipCount;
    const double startBase = -math.pi * 0.5 - totalArc * 0.5;
    final Rect hpArcRect = Rect.fromCircle(center: pos, radius: r + 7.0);

    for (int p = 0; p < pipCount; p++) {
      final double a0 = startBase + p * (pipSweep + gapRad);
      final double pipFill =
          ((hpRatio - (p / pipCount)) * pipCount).clamp(0.0, 1.0);
      canvas.drawArc(
        hpArcRect,
        a0,
        pipSweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF080D1B).withValues(
            alpha: theme.isLight ? 0.35 : 0.78,
          ),
      );
      if (pipFill > 0.02) {
        canvas.drawArc(
          hpArcRect,
          a0,
          pipSweep * pipFill,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round
            ..color = Color.lerp(
              theme.colors.danger,
              theme.colors.particleGold,
              p / (pipCount - 1),
            )!,
        );
      }
    }
  }

  /// 绘制多层旋转皇冠齿轮光环、俯视手绘发条巨钟精灵（或八角机甲回退）与红宝脉冲核心的天穹机械巨像首领（`enemy.isBoss`）。
  void _paintBossAutomaton(
    Canvas canvas,
    CombatEnemyEntity boss,
    Offset center,
    double arenaRadius,
  ) {
    final Offset pos = _toCanvas(boss.position, center, arenaRadius);
    final double bossR =
        math.max(27.0, boss.archetype.hitRadius * arenaRadius * 1.28);
    final double t = snapshot.elapsedSec;
    final double beatPulse = math.exp(-3.8 * (snapshot.beatPhase % 1.0));
    final bool isEnraged =
        boss.phaseIndex >= 2 || snapshot.overdriveIntensity >= 0.45;

    final Color crownGold = theme.colors.particleGold;
    final Color crimsonCore = theme.colors.danger;

    // 1. 巨像脚下深渊暗影盘与旋转红金危险日冕极光晕
    canvas.drawCircle(
      pos,
      bossR * 1.72,
      Paint()
        ..shader = ui.Gradient.radial(
          pos,
          bossR * 1.72,
          <Color>[
            (isEnraged ? crimsonCore : crownGold).withValues(
              alpha: (theme.isLight ? 0.24 : 0.38) + 0.14 * beatPulse,
            ),
            crimsonCore.withValues(alpha: theme.isLight ? 0.08 : 0.14),
            const Color(0x00000000),
          ],
          const <double>[0.0, 0.58, 1.0],
        ),
    );
    canvas.drawCircle(
      pos,
      bossR * 1.28,
      Paint()
        ..color = const Color(0xFF050814).withValues(
          alpha: theme.isLight ? 0.48 : 0.78,
        ),
    );

    // 2. 第一层：旋转天穹皇冠齿轮日冕光环（Rotating Crowned Gear / Coronal Energy Halo）
    final double gearRot = t * (isEnraged ? 1.05 : 0.62);
    final Path crownGear = Path();
    const int teeth = 12;
    for (int i = 0; i < teeth * 2; i++) {
      final double a = gearRot + (i * math.pi / teeth);
      final bool isSpire = i.isEven;
      final double spireBoost = (i % 4 == 0) ? 1.56 : 1.40;
      final double rad = bossR * (isSpire ? spireBoost : 1.22);
      final Offset pt = pos + Offset(math.cos(a), math.sin(a)) * rad;
      if (i == 0) {
        crownGear.moveTo(pt.dx, pt.dy);
      } else {
        crownGear.lineTo(pt.dx, pt.dy);
      }
    }
    crownGear.close();
    canvas.drawPath(
      crownGear,
      Paint()
        ..color = const Color(0xFF141B34).withValues(
          alpha: bossImage != null ? 0.74 : 0.86,
        ),
    );
    canvas.drawPath(
      crownGear,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1
        ..color = isEnraged
            ? Color.lerp(crownGold, crimsonCore, 0.45)!
            : crownGold,
    );

    // 反向旋转四象轨道浮游棱塔（Orbital Pylons）
    final double pylonOrbitR = bossR * 1.44;
    for (int k = 0; k < 4; k++) {
      final double pa = -gearRot * 1.3 + k * (math.pi * 0.5);
      final Offset pylonPos =
          pos + Offset(math.cos(pa), math.sin(pa)) * pylonOrbitR;
      _drawRegularPolygon(
        canvas,
        center: pylonPos,
        radius: 5.4 + 1.2 * beatPulse,
        sides: 4,
        rotation: pa,
        fillColor: isEnraged ? crimsonCore : crownGold,
        strokeColor: const Color(0xFFFFF8E8),
        strokeWidth: 1.2,
      );
    }

    // 3. 第二与第三层：优先绘制俯视发条巨钟手绘立绘与红宝石脉冲晶核，缺省回退程序化八角重装躯壳
    final ui.Image? resolvedBoss = bossImage;
    if (resolvedBoss != null) {
      final double drawR = bossR * 1.62;
      final double slowBellSpin =
          boss.facingAngle * 0.25 + t * (isEnraged ? 0.42 : 0.22);
      final Paint bossSpritePaint = Paint()
        ..filterQuality = FilterQuality.medium;
      if (boss.hitFlashMs > 0.0) {
        bossSpritePaint.colorFilter = const ui.ColorFilter.mode(
          Color(0x8CFFFBF2),
          BlendMode.srcATop,
        );
      }

      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(slowBellSpin);
      canvas.drawImageRect(
        resolvedBoss,
        Rect.fromLTWH(
          0.0,
          0.0,
          resolvedBoss.width.toDouble(),
          resolvedBoss.height.toDouble(),
        ),
        Rect.fromCircle(center: Offset.zero, radius: drawR),
        bossSpritePaint,
      );
      canvas.restore();

      // 脉冲红宝石核心闪耀（Glowing Pulsing Ruby Core Flare）
      final double flareR = bossR * (0.38 + 0.10 * beatPulse);
      canvas.drawCircle(
        pos,
        flareR * 1.45,
        Paint()
          ..shader = ui.Gradient.radial(
            pos,
            flareR * 1.45,
            <Color>[
              crimsonCore.withValues(alpha: 0.62 + 0.22 * beatPulse),
              crownGold.withValues(alpha: 0.26),
              const Color(0x00000000),
            ],
            const <double>[0.0, 0.55, 1.0],
          ),
      );
      _drawFourPointStar(
        canvas,
        center: pos,
        outerRadius: flareR * 0.76,
        innerRadius: flareR * 0.24,
        rotation: t * 2.1,
        color: const Color(0xFFFFF6F2).withValues(
          alpha: (0.72 + 0.26 * beatPulse).clamp(0.0, 1.0),
        ),
      );

      if (boss.hitFlashMs > 0.0) {
        canvas.drawCircle(
          pos,
          drawR * 0.88,
          Paint()
            ..shader = ui.Gradient.radial(
              pos,
              drawR * 0.88,
              <Color>[
                const Color(0x88FFFFFF),
                const Color(0x00FFFFFF),
              ],
            ),
        );
      }
    } else {
      final Color hullFill = boss.hitFlashMs > 0.0
          ? const Color(0xFFFFFBF2)
          : const Color(0xFF261224);
      _drawRegularPolygon(
        canvas,
        center: pos,
        radius: bossR,
        sides: 8,
        rotation: boss.facingAngle + math.pi * 0.125,
        fillColor: hullFill,
        strokeColor: crownGold,
        strokeWidth: 2.4,
      );
      _drawRegularPolygon(
        canvas,
        center: pos,
        radius: bossR * 0.78,
        sides: 8,
        rotation: -gearRot * 0.6,
        fillColor: crimsonCore.withValues(alpha: 0.88),
        strokeColor: crownGold.withValues(alpha: 0.9),
        strokeWidth: 1.5,
      );

      for (int i = 0; i < 8; i++) {
        final double a =
            boss.facingAngle + math.pi * 0.125 + i * (math.pi * 0.25);
        final Offset dir = Offset(math.cos(a), math.sin(a));
        canvas.drawLine(
          pos + dir * (bossR * 0.46),
          pos + dir * (bossR * 0.98),
          Paint()
            ..strokeWidth = 1.4
            ..color = crownGold.withValues(alpha: 0.72),
        );
      }

      final double prismR = bossR * (0.44 + 0.07 * beatPulse);
      canvas.drawCircle(
        pos,
        prismR * 1.25,
        Paint()
          ..color = crimsonCore.withValues(alpha: 0.52)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 5.0),
      );
      _drawRegularPolygon(
        canvas,
        center: pos,
        radius: prismR,
        sides: 4,
        rotation: -t * 2.1,
        fillColor: crownGold,
        strokeColor: const Color(0xFFFFFCF2),
        strokeWidth: 1.8,
      );
      _drawFourPointStar(
        canvas,
        center: pos,
        outerRadius: prismR * 0.72,
        innerRadius: prismR * 0.24,
        rotation: t * 2.1,
        color: const Color(0xFFFFFDF8),
      );
    }

    // 4. 第四层：首领旋转青色六角音律圣盾穹顶与冰封环
    if (boss.hasShield) {
      final double shieldR = bossR * (bossImage != null ? 1.66 : 1.58);
      _drawRegularPolygon(
        canvas,
        center: pos,
        radius: shieldR,
        sides: 6,
        rotation: t * 0.85,
        fillColor: theme.colors.particleCyan.withValues(alpha: 0.13),
        strokeColor: theme.colors.particleCyan,
        strokeWidth: 2.4,
      );
      for (int v = 0; v < 6; v++) {
        final double va = t * 0.85 + v * (math.pi / 3.0);
        final Offset node =
            pos + Offset(math.cos(va), math.sin(va)) * shieldR;
        canvas.drawCircle(
          node,
          3.4,
          Paint()..color = const Color(0xFFE6FFFF),
        );
      }
    }

    if (boss.isFrozen) {
      canvas.drawCircle(
        pos,
        bossR * (bossImage != null ? 1.58 : 1.50),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0
          ..color = theme.colors.particleCyan,
      );
    }
  }

  /// 绘制带彗星流光拖尾的我方音律飞矢与高对比黑边红莲敌方弹幕。
  void _paintProjectiles(
    Canvas canvas,
    Offset center,
    double arenaRadius,
  ) {
    for (final CombatProjectile proj in snapshot.projectiles) {
      final Offset pos = _toCanvas(proj.position, center, arenaRadius);
      final double r = math.max(4.8, proj.radius * arenaRadius);
      final double speed = proj.velocity.distance;
      final Offset dir =
          speed > 1e-4 ? (proj.velocity / speed) : const Offset(0.0, -1.0);

      if (proj.fromPlayer) {
        final Color boltColor = proj.homing
            ? theme.colors.particleCyan
            : theme.colors.particleGold;
        final Offset tailEnd = pos - dir * (r * 4.4);

        // 伴飞飞矢流光彗尾
        canvas.drawLine(
          tailEnd,
          pos,
          Paint()
            ..strokeWidth = r * 1.55
            ..strokeCap = StrokeCap.round
            ..shader = ui.Gradient.linear(
              tailEnd,
              pos,
              <Color>[
                boltColor.withValues(alpha: 0.0),
                boltColor.withValues(alpha: 0.78),
              ],
            ),
        );
        _drawFourPointStar(
          canvas,
          center: pos,
          outerRadius: r * 1.65,
          innerRadius: r * 0.55,
          rotation: math.atan2(dir.dy, dir.dx) + math.pi * 0.25,
          color: boltColor,
        );
        canvas.drawCircle(
          pos,
          r * 0.48,
          Paint()..color = const Color(0xFFFFFDF6),
        );
      } else {
        // 敌方威胁弹球：黑曜外衬 + 猩红等离子环 + 亮白危险核
        canvas.drawCircle(
          pos,
          r * 1.38,
          Paint()
            ..color = const Color(0xFF050812).withValues(
              alpha: theme.isLight ? 0.42 : 0.72,
            ),
        );
        canvas.drawCircle(
          pos,
          r * 1.12,
          Paint()..color = theme.colors.danger,
        );
        canvas.drawCircle(
          pos,
          r * 0.46,
          Paint()..color = const Color(0xFFFFF2F4),
        );
      }
    }
  }

  /// 绘制玩家护盾环、格挡光环、朝向准星，并优先渲染工作室手绘灵宠精灵（缺省回退 `KinCreaturePainter`）。
  void _paintPlayerAndCompanion(
    Canvas canvas,
    Offset center,
    double arenaRadius,
  ) {
    final CombatPlayerEntity player = snapshot.player;
    final Offset pos = _toCanvas(player.position, center, arenaRadius);
    final double spriteSize = math.max(46.0, arenaRadius * 0.28);
    final double drawSize = math.max(58.0, arenaRadius * 0.32);
    final double ringRefSize =
        companionImage != null ? math.max(spriteSize, drawSize * 0.88) : spriteSize;

    // 1. 脚底天穹定位光盘，确保主角立绘层次分明
    canvas.drawCircle(
      pos,
      ringRefSize * 0.56,
      Paint()
        ..color = theme.colors.particleCyan.withValues(
          alpha: theme.isLight ? 0.14 : 0.18,
        ),
    );

    if (player.shield > 0) {
      canvas.drawCircle(
        pos,
        ringRefSize * 0.62,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..color = theme.colors.particleCyan.withValues(alpha: 0.90),
      );
    }

    if (player.isParryActive) {
      canvas.drawCircle(
        pos,
        ringRefSize * 0.74,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..color = theme.colors.particleGold,
      );
    } else if (player.isInvulnerable) {
      canvas.drawCircle(
        pos,
        ringRefSize * 0.68,
        Paint()
          ..color = theme.colors.particleGold.withValues(alpha: 0.16),
      );
    }

    final Offset aimDir = Offset(
      math.cos(player.facingAngle),
      math.sin(player.facingAngle),
    );
    final Offset reticleTip = pos + aimDir * (ringRefSize * 0.72);
    _drawRegularPolygon(
      canvas,
      center: reticleTip,
      radius: 5.2,
      sides: 3,
      rotation: player.facingAngle,
      fillColor: theme.colors.particleGold,
      strokeColor: const Color(0xFF0A0E1A),
    );

    // 2. 在定位底盘、护盾/格挡光环与金色方向准星正上方绘制工作室手绘灵宠精灵（或矢量回退）
    final ui.Image? resolvedCompanion = companionImage;
    if (resolvedCompanion != null) {
      final double phase = snapshot.beatPhase % 1.0;
      final double bounceY = -math.sin(phase * 2.0 * math.pi) * 2.5;
      final double tiltRad =
          ((player.facingAngle % math.pi) * 0.04).clamp(-0.14, 0.14);
      final bool invulnFlicker =
          player.isInvulnerable && (snapshot.elapsedSec * 14.0).floor().isEven;
      final double hitFlashAlpha = math.max(
        (snapshot.hitFlashIntensity * 0.52).clamp(0.0, 0.55),
        invulnFlicker ? 0.34 : 0.0,
      );

      final Paint spritePaint = Paint()..filterQuality = FilterQuality.medium;
      if (hitFlashAlpha > 0.02) {
        spritePaint.colorFilter = ui.ColorFilter.mode(
          const Color(0xFFFFFCF2).withValues(alpha: hitFlashAlpha),
          BlendMode.srcATop,
        );
      }

      canvas.save();
      canvas.translate(pos.dx, pos.dy + bounceY);
      canvas.rotate(tiltRad);
      canvas.drawImageRect(
        resolvedCompanion,
        Rect.fromLTWH(
          0.0,
          0.0,
          resolvedCompanion.width.toDouble(),
          resolvedCompanion.height.toDouble(),
        ),
        Rect.fromCenter(
          center: Offset.zero,
          width: drawSize,
          height: drawSize,
        ),
        spritePaint,
      );
      canvas.restore();
      return;
    }

    final CombatCompanionLoadout companion = snapshot.stageConfig.companion;
    final KinCreaturePainter creaturePainter = KinCreaturePainter.fromIndices(
      speciesIndex: companion.species.index,
      tierIndex: companion.evolutionTier.index,
      moodIndex: companion.mood.index,
      beatPhase: snapshot.beatPhase,
      time: snapshot.elapsedSec,
      isLight: theme.isLight,
    );

    canvas.save();
    canvas.translate(pos.dx - spriteSize * 0.5, pos.dy - spriteSize * 0.5);
    creaturePainter.paint(canvas, Size.square(spriteSize));
    canvas.restore();
  }

  /// 绘制带暗色圆角胶囊背板辉光的战斗判定与伤害飘字，严格锚定在灵宠光环与敌人头顶上方，绝不遮挡面部。
  void _paintFloatingPopups(
    Canvas canvas,
    Size canvasSize,
    Offset center,
    double arenaRadius,
  ) {
    if (snapshot.popups.isEmpty) {
      return;
    }

    final Offset playerPos =
        _toCanvas(snapshot.player.position, center, arenaRadius);
    final double playerSpriteSize = math.max(46.0, arenaRadius * 0.28);
    final double playerAuraRadius = playerSpriteSize * 0.74;

    final List<Offset> placedCenters = <Offset>[];

    for (final FloatingJudgmentPopup popup in snapshot.popups) {
      final double t = popup.normalizedProgress;
      final double easeOut = 1.0 - (1.0 - t) * (1.0 - t);
      final double alpha = (1.0 - t * t).clamp(0.0, 1.0);
      if (alpha <= 0.02) {
        continue;
      }

      final Offset rawAnchor = _toCanvas(popup.position, center, arenaRadius);
      double targetX = rawAnchor.dx;
      double targetY = rawAnchor.dy;

      // 1. 严禁将玩家受击/格挡/判定文字印在 Lyra 脸上：全部抬升至玩家光环顶缘 26px 以上
      final bool isPlayerDamageOrGuard = popup.subLabel == 'GUARD' ||
          popup.label == 'SHIELDED' ||
          popup.label.endsWith('HP');
      final bool nearPlayer =
          (rawAnchor - playerPos).distance <= playerAuraRadius + 30.0;
      if (isPlayerDamageOrGuard || nearPlayer) {
        targetX = playerPos.dx;
        targetY = math.min(targetY, playerPos.dy - playerAuraRadius - 26.0);
      }

      // 2. 若锚点靠近任意存活敌人或首领，同样抬升至该敌人外环与血格上方
      for (final CombatEnemyEntity enemy in snapshot.enemies) {
        if (!enemy.isAlive) {
          continue;
        }
        final Offset enemyPos = _toCanvas(enemy.position, center, arenaRadius);
        final double enemyHaloR = enemy.isBoss
            ? math.max(27.0, enemy.archetype.hitRadius * arenaRadius * 1.28) *
                1.52
            : math.max(12.0, enemy.archetype.hitRadius * arenaRadius * 1.12) +
                14.0;
        if ((Offset(targetX, targetY) - enemyPos).distance <
            enemyHaloR + 20.0) {
          targetY = math.min(targetY, enemyPos.dy - enemyHaloR - 20.0);
        }
      }

      // 3. 轻盈上浮位移与多条飘字防重叠阶梯错位（不同双行胶囊保持 >= 48px 纵距并大半径水平分流，绝不擦边）
      targetY -= 22.0 * easeOut;
      if (isPlayerDamageOrGuard &&
          placedCenters.any(
            (Offset p) => (p.dx - targetX).abs() < 118.0 && (p.dy - targetY).abs() < 52.0,
          )) {
        targetX = (playerPos.dx + 112.0).clamp(68.0, canvasSize.width - 56.0);
        targetY = math.max(30.0, targetY - 20.0);
      }
      for (final Offset prev in placedCenters) {
        if ((targetX - prev.dx).abs() < 116.0 &&
            (targetY - prev.dy).abs() < 48.0) {
          targetY = prev.dy - 50.0;
        }
      }

      final Color accentColor = switch (popup.judgment) {
        BeatJudgment.perfect => theme.colors.particleGold,
        BeatJudgment.great => theme.colors.particleCyan,
        BeatJudgment.offBeat => const Color(0xFFD6E0F5),
        BeatJudgment.miss => theme.colors.danger,
      };

      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: popup.subLabel.isNotEmpty
              ? '${popup.label}\n'
              : popup.label,
          style: theme.typography.label.copyWith(
            color: accentColor.withValues(alpha: alpha),
            fontSize: 12.0,
            fontWeight: FontWeight.w800,
            height: 1.15,
          ),
          children: <InlineSpan>[
            if (popup.subLabel.isNotEmpty)
              TextSpan(
                text: popup.subLabel,
                style: theme.typography.caption.copyWith(
                  color: const Color(0xFFF4F7FF).withValues(alpha: alpha * 0.94),
                  fontSize: 9.8,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                ),
              ),
          ],
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 164.0);

      final double pillW = tp.width + 18.0;
      final double pillH = tp.height + 8.0;
      final double clampedX = targetX.clamp(
        pillW * 0.5 + 6.0,
        math.max(pillW * 0.5 + 6.0, canvasSize.width - pillW * 0.5 - 6.0),
      );
      final double clampedY = targetY.clamp(
        pillH * 0.5 + 6.0,
        math.max(pillH * 0.5 + 6.0, canvasSize.height - pillH * 0.5 - 6.0),
      );
      final Offset finalCenter = Offset(clampedX, clampedY);
      placedCenters.add(finalCenter);

      final RRect pillRRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: finalCenter, width: pillW, height: pillH),
        const Radius.circular(999.0),
      );

      // 深色半透明胶囊衬底与柔和彩色外发光
      canvas.drawRRect(
        pillRRect,
        Paint()
          ..color = accentColor.withValues(alpha: 0.24 * alpha)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 4.5),
      );
      canvas.drawRRect(
        pillRRect,
        Paint()
          ..color = const Color(0xFF0A1020).withValues(alpha: 0.86 * alpha),
      );
      canvas.drawRRect(
        pillRRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.15
          ..color = accentColor.withValues(alpha: 0.76 * alpha),
      );

      tp.paint(
        canvas,
        finalCenter - Offset(tp.width * 0.5, tp.height * 0.5),
      );
      tp.dispose();
    }
  }

  /// 在玩家于渐进试炼中停滞超时后，绘制温柔呼吸的非阻塞透明手势动画环。
  void _paintGuidedGestureHint(
    Canvas canvas,
    Offset center,
    double arenaRadius,
  ) {
    final GuidedGestureHintType hint = snapshot.activeGestureHint;
    if (hint == GuidedGestureHintType.none) {
      return;
    }

    final double breath = 0.5 + 0.5 * math.sin(snapshot.elapsedSec * 3.2);
    final Offset hintCenter = Offset(center.dx, center.dy + arenaRadius * 0.36);
    final double baseR = 24.0 + 10.0 * breath;

    canvas.drawCircle(
      hintCenter,
      baseR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = theme.colors.accent.withValues(alpha: 0.35 + 0.35 * breath),
    );
    canvas.drawCircle(
      hintCenter,
      10.0,
      Paint()
        ..color = theme.colors.primary.withValues(alpha: 0.30 + 0.30 * breath),
    );

    if (hint == GuidedGestureHintType.swipeBeatDash) {
      final double slide = (snapshot.elapsedSec * 1.4) % 1.0;
      final Offset arrowEnd = hintCenter + Offset(28.0 + 24.0 * slide, -12.0);
      canvas.drawLine(
        hintCenter,
        arrowEnd,
        Paint()
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..color = theme.colors.primary.withValues(alpha: 0.65),
      );
    }

    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: hint.hintCaption,
        style: theme.typography.caption.copyWith(
          color: theme.colors.inkPrimary.withValues(alpha: 0.90),
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: arenaRadius * 1.8);

    tp.paint(
      canvas,
      Offset(hintCenter.dx - tp.width * 0.5, hintCenter.dy + baseR + 6.0),
    );
    tp.dispose();
  }

  /// 将归一化星盘坐标 `[-1..1]` 映射为画布像素坐标。
  Offset _toCanvas(Offset normalized, Offset center, double arenaRadius) {
    return Offset(
      center.dx + normalized.dx * arenaRadius,
      center.dy + normalized.dy * arenaRadius,
    );
  }

  /// 绘制四芒星几何闪光体（用于炮口聚能、飞矢弹头与节拍星火）。
  void _drawFourPointStar(
    Canvas canvas, {
    required Offset center,
    required double outerRadius,
    required double innerRadius,
    required double rotation,
    required Color color,
  }) {
    if (outerRadius <= 0.0) {
      return;
    }
    final Path star = Path();
    for (int i = 0; i < 8; i++) {
      final double a = rotation + i * (math.pi * 0.25);
      final double r = i.isEven ? outerRadius : innerRadius;
      final Offset pt =
          Offset(center.dx + math.cos(a) * r, center.dy + math.sin(a) * r);
      if (i == 0) {
        star.moveTo(pt.dx, pt.dy);
      } else {
        star.lineTo(pt.dx, pt.dy);
      }
    }
    star.close();
    canvas.drawPath(star, Paint()..color = color);
  }

  /// 绘制带旋转角的正多边形几何实体与清晰边界描边。
  void _drawRegularPolygon(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required int sides,
    required double rotation,
    required Color fillColor,
    required Color strokeColor,
    double strokeWidth = 1.6,
  }) {
    if (sides < 3 || radius <= 0.0) {
      return;
    }
    final Path path = Path();
    final double step = (math.pi * 2.0) / sides;
    for (int i = 0; i < sides; i++) {
      final double a = rotation + step * i;
      final Offset pt = Offset(
        center.dx + math.cos(a) * radius,
        center.dy + math.sin(a) * radius,
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    if (fillColor.a > 0.0) {
      canvas.drawPath(path, Paint()..color = fillColor);
    }
    if (strokeWidth > 0.0 && strokeColor.a > 0.0) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..color = strokeColor,
      );
    }
  }

  @override
  bool shouldRepaint(CombatArenaPainter oldDelegate) {
    return oldDelegate.snapshot != snapshot ||
        oldDelegate.theme != theme ||
        oldDelegate.arenaShader != arenaShader ||
        oldDelegate.stageImage != stageImage ||
        oldDelegate.companionImage != companionImage ||
        oldDelegate.bossImage != bossImage;
  }
}

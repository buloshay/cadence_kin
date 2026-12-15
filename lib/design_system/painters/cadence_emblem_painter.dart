import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Cadence Kin 品牌徽记自绘器。
///
/// 【职责说明】以八边形星盘与节拍音叉几何图形绘制 Cadence Kin 专属项目徽记，
/// 支持随节拍相位产生律动辉光，适配深浅双极主题配色。
/// 【设计模式】自定义绘制器（CustomPainter View Renderer）。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）。
class CadenceEmblemPainter extends CustomPainter {
  /// 创建 Cadence Kin 品牌徽记绘制器。
  const CadenceEmblemPainter({
    required this.primaryColor,
    required this.accentColor,
    required this.surfaceColor,
    this.beatPhase = 0.0,
  });

  /// 主品牌金/锻金色。
  final Color primaryColor;

  /// 次品牌共鸣青色。
  final Color accentColor;

  /// 徽记内底盘表面色。
  final Color surfaceColor;

  /// 当前节拍相位（0.0 ~ 1.0）。
  final double beatPhase;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Offset center = Offset(size.width * 0.5, size.height * 0.5);
    final double radius = math.min(size.width, size.height) * 0.46;
    final double pulse = math.exp(-4.0 * (beatPhase % 1.0));

    // 八边形星盘底盘
    final Path octagon = _buildRegularOctagon(center, radius);
    canvas.drawPath(octagon, Paint()..color = surfaceColor);
    canvas.drawPath(
      octagon,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.8, radius * 0.08)
        ..color = primaryColor,
    );

    // 内环节拍刻度
    final double innerR = radius * (0.70 + 0.04 * pulse);
    canvas.drawCircle(
      center,
      innerR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, radius * 0.045)
        ..color = accentColor.withValues(alpha: 0.85),
    );

    // 8 方位节拍刻度线
    final Paint tickPaint = Paint()
      ..strokeWidth = math.max(1.2, radius * 0.04)
      ..strokeCap = StrokeCap.round
      ..color = primaryColor;
    for (int i = 0; i < 8; i++) {
      final double angle = i * math.pi * 0.25;
      final Offset p1 = Offset(
        center.dx + math.cos(angle) * (radius * 0.78),
        center.dy + math.sin(angle) * (radius * 0.78),
      );
      final Offset p2 = Offset(
        center.dx + math.cos(angle) * (radius * 0.90),
        center.dy + math.sin(angle) * (radius * 0.90),
      );
      canvas.drawLine(p1, p2, tickPaint);
    }

    // 中央音叉 + 菱形节拍核心
    final Paint forkPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.0, radius * 0.095)
      ..strokeCap = StrokeCap.round
      ..color = primaryColor;
    final Path tuningFork = Path()
      ..moveTo(center.dx - radius * 0.22, center.dy - radius * 0.36)
      ..lineTo(center.dx - radius * 0.22, center.dy - radius * 0.04)
      ..quadraticBezierTo(
        center.dx,
        center.dy + radius * 0.16,
        center.dx + radius * 0.22,
        center.dy - radius * 0.04,
      )
      ..lineTo(center.dx + radius * 0.22, center.dy - radius * 0.36);
    canvas.drawPath(tuningFork, forkPaint);
    canvas.drawLine(
      Offset(center.dx, center.dy + radius * 0.10),
      Offset(center.dx, center.dy + radius * 0.42),
      forkPaint,
    );

    // 共鸣中心菱星
    final double starR = radius * (0.14 + 0.03 * pulse);
    final Path star = Path()
      ..moveTo(center.dx, center.dy - radius * 0.20 - starR)
      ..lineTo(center.dx + starR * 0.75, center.dy - radius * 0.20)
      ..lineTo(center.dx, center.dy - radius * 0.20 + starR)
      ..lineTo(center.dx - starR * 0.75, center.dy - radius * 0.20)
      ..close();
    canvas.drawPath(star, Paint()..color = accentColor);
  }

  Path _buildRegularOctagon(Offset center, double radius) {
    final Path path = Path();
    for (int i = 0; i < 8; i++) {
      final double angle = (math.pi / 8.0) + i * (math.pi / 4.0);
      final Offset pt = Offset(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(CadenceEmblemPainter oldDelegate) {
    return oldDelegate.primaryColor != primaryColor ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.surfaceColor != surfaceColor ||
        oldDelegate.beatPhase != beatPhase;
  }
}

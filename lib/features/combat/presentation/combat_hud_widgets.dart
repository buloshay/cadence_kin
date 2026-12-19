import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../../core/core.dart';
import '../../../design_system/design_system.dart';
import '../domain/combat_models.dart';

/// Muse Dash / Soundfall 式双向汇聚视觉节拍条（Converging Beat Metronome Bar）。
///
/// 【职责说明】将当前乐拍相位渲染为从左右两侧向中心菱形准星同步汇聚的高对比音符光标，并实时输出 `EARLY / PERFECT / LATE (+/- XX ms)` 误差读数。
/// 【设计模式】无状态展示组件（Stateless Widget）配合自定义矢量绘制器。
/// 【设计原则】单一职责原则（SRP），将高频节奏提示浓缩为无视线遮挡的紧凑横条。
class ConvergingBeatBar extends StatelessWidget {
  /// 创建双向汇聚视觉节拍条组件。
  const ConvergingBeatBar({
    required this.beatPhase,
    required this.timingReadoutText,
    this.lastJudgment,
    this.bpm = 120.0,
    super.key,
  });

  /// 当前归一化拍内相位（0.0 到 1.0）。
  final double beatPhase;

  /// 实时格式化后的英文毫秒误差提示文案。
  final String timingReadoutText;

  /// 最近一次动作的节拍判定等级。
  final BeatJudgment? lastJudgment;

  /// 当前实时有效曲速（BPM）。
  final double bpm;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final Color statusColor = switch (lastJudgment) {
      BeatJudgment.perfect => theme.colors.primary,
      BeatJudgment.great => theme.colors.accent,
      BeatJudgment.offBeat => theme.colors.warning,
      BeatJudgment.miss => theme.colors.danger,
      null => theme.colors.inkSecondary,
    };

    final Color gildedRim = Color.lerp(
      theme.colors.borderStrong,
      theme.colors.primary,
      theme.isLight ? 0.42 : 0.48,
    )!;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color.lerp(
              theme.colors.surfaceElevated,
              theme.colors.primary,
              theme.isLight ? 0.08 : 0.10,
            )!.withValues(alpha: theme.isLight ? 0.93 : 0.86),
            theme.colors.surface.withValues(
              alpha: theme.isLight ? 0.90 : 0.82,
            ),
          ],
        ),
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(
          color: gildedRim,
          width: 1.25,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: theme.colors.glowPrimary.withValues(
              alpha: theme.isLight ? 0.10 : 0.18,
            ),
            blurRadius: 10.0,
            offset: const Offset(0.0, 2.0),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: theme.spacing.sm,
          vertical: 5.0,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              height: 18.0,
              width: double.infinity,
              child: CustomPaint(
                painter: _ConvergingBeatBarPainter(
                  theme: theme,
                  beatPhase: beatPhase,
                  accentOverride: statusColor,
                ),
              ),
            ),
            const SizedBox(height: 2.0),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  '${bpm.round()} BPM',
                  style: theme.typography.caption.copyWith(
                    color: theme.colors.inkSecondary,
                    fontWeight: FontWeight.w600,
                    fontSize: 10.5,
                  ),
                ),
                const SizedBox(width: 8.0),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      timingReadoutText,
                      maxLines: 1,
                      style: theme.typography.monoMetric.copyWith(
                        fontSize: 11.5,
                        color: statusColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 汇聚节拍条内部鎏金毛玻璃轨道与菱形宝石准星绘制器。
class _ConvergingBeatBarPainter extends CustomPainter {
  /// 构造汇聚节拍条内部绘制器。
  const _ConvergingBeatBarPainter({
    required this.theme,
    required this.beatPhase,
    required this.accentOverride,
  });

  /// 当前主题令牌包。
  final KinThemeData theme;

  /// 当前归一化拍相位（0.0 到 1.0）。
  final double beatPhase;

  /// 中心准星高亮颜色。
  final Color accentOverride;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final double cy = size.height * 0.5;
    final double cx = size.width * 0.5;
    final double halfSpan = math.max(16.0, cx - 10.0);
    final double impactPulse = math.exp(-5.0 * (beatPhase % 1.0));

    // 1. 随节拍闪烁的鎏金流光导轨底槽（Beat Pulse Track Sheen）
    final Rect railRect = Rect.fromCenter(
      center: Offset(cx, cy),
      width: halfSpan * 2.0,
      height: 3.2,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(railRect, const Radius.circular(2.0)),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(cx - halfSpan, cy),
          Offset(cx + halfSpan, cy),
          <Color>[
            theme.colors.borderSubtle.withValues(alpha: 0.45),
            Color.lerp(
              theme.colors.primary,
              accentOverride,
              0.45,
            )!.withValues(
              alpha: (theme.isLight ? 0.34 : 0.46) + 0.28 * impactPulse,
            ),
            theme.colors.borderSubtle.withValues(alpha: 0.45),
          ],
          const <double>[0.0, 0.5, 1.0],
        ),
    );

    // 2. 中心命中甜区柔和发光窗口
    final double sweetZoneW = math.min(36.0, halfSpan * 0.25);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, cy),
          width: sweetZoneW * 2.0,
          height: 7.0,
        ),
        const Radius.circular(3.5),
      ),
      Paint()
        ..color = accentOverride.withValues(
          alpha: (theme.isLight ? 0.18 : 0.24) + 0.14 * impactPulse,
        ),
    );

    // 3. 两侧双拍汇聚音符游标（带柔和光晕与锐利宝石芯）
    for (int k = 0; k < 2; k++) {
      final double rawProgress = ((beatPhase % 1.0) + k * 0.5) % 1.0;
      final double distRatio = 1.0 - rawProgress;
      final double dx = halfSpan * distRatio;
      final double pipAlpha = (0.42 + 0.58 * rawProgress).clamp(0.0, 1.0);
      final Color pipColor =
          k == 0 ? theme.colors.particleCyan : theme.colors.particleGold;

      for (final double dir in const <double>[-1.0, 1.0]) {
        final Offset pipCenter = Offset(cx + dir * dx, cy);
        final RRect pipRRect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: pipCenter, width: 5.4, height: 12.0),
          const Radius.circular(2.7),
        );
        canvas.drawRRect(
          pipRRect,
          Paint()
            ..color = pipColor.withValues(alpha: pipAlpha * 0.40)
            ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 3.0),
        );
        canvas.drawRRect(
          pipRRect,
          Paint()..color = pipColor.withValues(alpha: pipAlpha),
        );
      }
    }

    // 4. 中心菱形节拍命中准星（Richer Diamond Crosshair Glow + Jewel Facet Core）
    final double r = 6.5 + 3.0 * impactPulse;
    canvas.drawCircle(
      Offset(cx, cy),
      r * 1.45,
      Paint()
        ..color = accentOverride.withValues(
          alpha: (theme.isLight ? 0.26 : 0.42) + 0.22 * impactPulse,
        )
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 5.2),
    );

    final Path diamond = Path()
      ..moveTo(cx, cy - r)
      ..lineTo(cx + r, cy)
      ..lineTo(cx, cy + r)
      ..lineTo(cx - r, cy)
      ..close();
    canvas.drawPath(diamond, Paint()..color = accentOverride);
    canvas.drawPath(
      diamond,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFFFFFCF2),
    );
    canvas.drawCircle(
      Offset(cx, cy),
      1.9 + 0.9 * impactPulse,
      Paint()..color = const Color(0xFFFFFDF8),
    );
  }

  @override
  bool shouldRepaint(_ConvergingBeatBarPainter oldDelegate) {
    return oldDelegate.theme != theme ||
        oldDelegate.beatPhase != beatPhase ||
        oldDelegate.accentOverride != accentOverride;
  }
}

/// 战斗舞台顶部中央多阶段首领分段血条横幅（Top-Center Boss Phase & Segmented HP Banner）。
///
/// 【职责说明】当战场上存在任何首领单位（`enemy.isBoss`）时，在屏幕顶中醒目展示首领头衔、当前阶段胶囊（`PHASE 1` / `PHASE 2` / `OVERDRIVE`）、护盾徽标与红金发光十段式装甲血条。
/// 【设计模式】无状态展示组件（Stateless Widget）结合表面装饰器链与自绘分段血条。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），独立承载首领战高潮视觉焦点且双端零溢出。
class CombatBossPhaseBanner extends StatelessWidget {
  /// 创建顶中首领阶段与分段发光血条横幅。
  const CombatBossPhaseBanner({
    required this.boss,
    required this.beatPhase,
    required this.overdriveIntensity,
    super.key,
  });

  /// 当前场上的首领运行时实体快照。
  final CombatEnemyEntity boss;

  /// 当前节拍归一化相位（驱动脉冲边框与发光呼吸）。
  final double beatPhase;

  /// 当前过载狂暴强度（0.0 到 1.0）。
  final double overdriveIntensity;

  /// 将首领阶段原始标记规范化为玩家可读的阶段胶囊文案（`PHASE 1` / `PHASE 2` / `OVERDRIVE`）。
  String _resolvePhasePillLabel() {
    final String raw = boss.phaseLabel.trim().replaceAll('_', ' ').toUpperCase();
    if (raw.contains('OVERDRIVE') || boss.phaseIndex >= 3) {
      return 'OVERDRIVE';
    }
    if (raw.contains('2') || boss.phaseIndex == 2) {
      return 'PHASE 2';
    }
    if (raw.isEmpty || raw.contains('1')) {
      return 'PHASE 1';
    }
    return raw;
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final String phaseText = _resolvePhasePillLabel();
    final bool isOverdrive = phaseText == 'OVERDRIVE' || overdriveIntensity >= 0.75;
    final bool isPhaseTwo = phaseText == 'PHASE 2' || boss.phaseIndex == 2;

    final double hpRatio = (boss.hp / math.max(1, boss.maxHp)).clamp(0.0, 1.0);
    final double shieldRatio = boss.maxShieldHp > 0
        ? (boss.shieldHp / boss.maxShieldHp).clamp(0.0, 1.0)
        : (boss.hasShield ? 1.0 : 0.0);

    final Color frameBorder = isOverdrive
        ? theme.colors.danger
        : (isPhaseTwo ? theme.colors.particleEmber : theme.colors.primary);
    final Color pillBg = isOverdrive
        ? theme.colors.danger
        : (isPhaseTwo ? theme.colors.particleEmber : theme.colors.primary);
    final Color pillFg = isOverdrive ? theme.colors.onDanger : theme.colors.onPrimary;

    Widget banner = HardBevelDecorator(
      bevelCut: 9.0,
      strokeWidth: 1.5,
      borderColor: frameBorder,
      accentCorners: true,
    ).decorate(
      context,
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color.lerp(
                theme.colors.surfaceElevated,
                theme.colors.danger,
                theme.isLight ? 0.10 : 0.20,
              )!,
              theme.colors.surface.withValues(alpha: theme.isLight ? 0.96 : 0.94),
            ],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12.0, 6.0, 12.0, 7.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  KinGlyphIcon(
                    glyph: KinIconGlyph.arena,
                    size: 15.0,
                    color: frameBorder,
                  ),
                  const SizedBox(width: 6.0),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            boss.archetype.displayName.toUpperCase(),
                            style: theme.typography.label.copyWith(
                              fontSize: 13.0,
                              letterSpacing: 0.75,
                              color: theme.colors.inkPrimary,
                            ),
                          ),
                          if (boss.hasShield) ...<Widget>[
                            const SizedBox(width: 6.0),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: theme.colors.accent.withValues(
                                  alpha: theme.isLight ? 0.16 : 0.22,
                                ),
                                borderRadius: BorderRadius.circular(99.0),
                                border: Border.all(
                                  color: theme.colors.accent,
                                  width: 1.0,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6.0,
                                  vertical: 1.5,
                                ),
                                child: Text(
                                  'AEGIS ${boss.shieldHp}',
                                  style: theme.typography.caption.copyWith(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: theme.colors.accent,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: pillBg,
                      borderRadius: BorderRadius.circular(99.0),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8.0,
                        vertical: 2.0,
                      ),
                      child: Text(
                        phaseText,
                        style: theme.typography.caption.copyWith(
                          fontSize: 9.8,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          color: pillFg,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${boss.hp}/${boss.maxHp}',
                      style: theme.typography.monoMetric.copyWith(
                        fontSize: 12.0,
                        color: theme.colors.inkPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5.0),
              SizedBox(
                height: 11.0,
                width: double.infinity,
                child: CustomPaint(
                  painter: _BossSegmentedHpPainter(
                    theme: theme,
                    hpRatio: hpRatio,
                    shieldRatio: shieldRatio,
                    beatPhase: beatPhase,
                    isOverdrive: isOverdrive,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    banner = TelegraphPulseDecorator(
      active: isPhaseTwo || isOverdrive,
      pulsePhase: beatPhase,
      intensity: isOverdrive ? 1.25 : 0.9,
      bevelCut: 9.0,
    ).decorate(context, banner);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540.0),
        child: banner,
      ),
    );
  }
}

/// 首领红金发光十段式装甲血条与音律护盾边缘绘制器。
class _BossSegmentedHpPainter extends CustomPainter {
  /// 构造首领分段发光血条绘制器。
  const _BossSegmentedHpPainter({
    required this.theme,
    required this.hpRatio,
    required this.shieldRatio,
    required this.beatPhase,
    required this.isOverdrive,
  });

  /// 当前双极主题数据包。
  final KinThemeData theme;

  /// 首领剩余生命归一化比例（0.0 到 1.0）。
  final double hpRatio;

  /// 首领剩余音律护盾归一化比例（0.0 到 1.0）。
  final double shieldRatio;

  /// 当前节拍归一化相位（0.0 到 1.0）。
  final double beatPhase;

  /// 是否处于终章过载狂暴阶段。
  final bool isOverdrive;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    const int segments = 10;
    const double gap = 3.0;
    final double barH = shieldRatio > 0.0 ? size.height - 3.0 : size.height;
    final double segW =
        math.max(4.0, (size.width - gap * (segments - 1)) / segments);
    final double pulse = 0.5 + 0.5 * math.cos(beatPhase * math.pi * 2.0);

    // 底层红金发光晕染
    if (hpRatio > 0.0) {
      final Rect glowRect = Rect.fromLTWH(0.0, 0.0, size.width * hpRatio, barH);
      canvas.drawRRect(
        RRect.fromRectAndRadius(glowRect, const Radius.circular(3.0)),
        Paint()
          ..color = (isOverdrive ? theme.colors.danger : theme.colors.particleGold)
              .withValues(alpha: (theme.isLight ? 0.18 : 0.34) + 0.12 * pulse)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 4.5),
      );
    }

    final Paint activeShaderPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(size.width, 0.0),
        <Color>[
          theme.colors.danger,
          theme.colors.particleEmber,
          theme.colors.particleGold,
        ],
        const <double>[0.0, 0.62, 1.0],
      );

    for (int i = 0; i < segments; i++) {
      final double left = i * (segW + gap);
      final Rect segRect = Rect.fromLTWH(left, 0.0, segW, barH);
      final RRect segRRect =
          RRect.fromRectAndRadius(segRect, const Radius.circular(2.2));

      canvas.drawRRect(
        segRRect,
        Paint()
          ..color = theme.colors.canvas.withValues(
            alpha: theme.isLight ? 0.55 : 0.78,
          ),
      );
      canvas.drawRRect(
        segRRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = theme.colors.borderSubtle,
      );

      final double segStart = i / segments;
      final double segEnd = (i + 1) / segments;
      final double localFill =
          ((hpRatio - segStart) / (segEnd - segStart)).clamp(0.0, 1.0);
      if (localFill > 0.0) {
        final Rect fillRect =
            Rect.fromLTWH(left, 0.0, segW * localFill, barH);
        canvas.save();
        canvas.clipRRect(segRRect);
        canvas.drawRect(fillRect, activeShaderPaint);
        // 顶部金色镜面高光细线
        canvas.drawRect(
          Rect.fromLTWH(left, 0.0, segW * localFill, 1.8),
          Paint()
            ..color = const Color(0xFFFFF6DC).withValues(
              alpha: theme.isLight ? 0.45 : 0.58,
            ),
        );
        canvas.restore();
      }
    }

    // 换相阈值金刻线（30% 与 65%）
    for (final double marker in const <double>[0.30, 0.65]) {
      final double mx = size.width * marker;
      canvas.drawLine(
        Offset(mx, -1.0),
        Offset(mx, barH + 1.0),
        Paint()
          ..strokeWidth = 1.6
          ..color = theme.colors.primary,
      );
    }

    // 音律护盾发光青色底轨
    if (shieldRatio > 0.0) {
      final Rect shdTrack =
          Rect.fromLTWH(0.0, size.height - 2.0, size.width * shieldRatio, 2.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(shdTrack, const Radius.circular(1.0)),
        Paint()..color = theme.colors.particleCyan,
      );
    }
  }

  @override
  bool shouldRepaint(_BossSegmentedHpPainter oldDelegate) {
    return oldDelegate.theme != theme ||
        oldDelegate.hpRatio != hpRatio ||
        oldDelegate.shieldRatio != shieldRatio ||
        oldDelegate.beatPhase != beatPhase ||
        oldDelegate.isOverdrive != isOverdrive;
  }
}

/// 战斗舞台顶部自适应状态抬头栏（Top HUD）。
///
/// 【职责说明】紧凑展示暂停按钮（>= 48dp）、关卡名、阶段/连击/得分、零截断玩家生命护盾与灵宠共鸣计量卡、顶中多阶段首领分段血条横幅及试炼目标进度。
/// 【设计模式】无状态复合视图组件（Composite Stateless Widget）。
/// 【设计原则】单一职责原则（SRP），严格使用弹性缩放确保 390px iPhone 与 iPad 双端零省略号截断、零溢出。
class CombatTopHud extends StatelessWidget {
  /// 创建战斗顶部状态抬头栏。
  const CombatTopHud({
    required this.snapshot,
    required this.onPausePressed,
    super.key,
  });

  /// 当前帧战斗舞台只读快照。
  final CombatArenaSnapshot snapshot;

  /// 点击暂停按钮触发的回调。
  final VoidCallback onPausePressed;

  /// 查找场上任意首领单位（优先返回存活首领，兼容所有包含 `isBoss` 的快照帧）。
  CombatEnemyEntity? _resolveBossEntity() {
    final CombatEnemyEntity? aliveBoss = snapshot.activeBoss;
    if (aliveBoss != null) {
      return aliveBoss;
    }
    for (final CombatEnemyEntity enemy in snapshot.enemies) {
      if (enemy.isBoss) {
        return enemy;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final CombatPlayerEntity player = snapshot.player;
    final CombatEnemyEntity? boss = _resolveBossEntity();
    final GuidedTrialGoal? trialGoal = snapshot.stageConfig.guidedTrialGoal;

    final double hpProgress =
        (player.hp / math.max(1, player.maxHp)).clamp(0.0, 1.0);
    final double shieldProgress = player.maxShield > 0
        ? (player.shield / player.maxShield).clamp(0.0, 1.0)
        : 0.0;
    final bool burstReady = player.synergyGauge >= 1.0 - 1e-6;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            KinIconButton(
              icon: KinIconGlyph.pause,
              semanticLabel: 'Pause Combat',
              onPressed: onPausePressed,
            ),
            SizedBox(width: theme.spacing.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    snapshot.stageConfig.stageTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typography.title,
                  ),
                  const SizedBox(height: 2.0),
                  Wrap(
                    spacing: 6.0,
                    runSpacing: 4.0,
                    children: <Widget>[
                      KinBadge(
                        label: snapshot.phaseBannerText,
                        tone: snapshot.overdriveIntensity > 0.5
                            ? KinBadgeTone.danger
                            : KinBadgeTone.accent,
                        compact: true,
                      ),
                      if (snapshot.comboCount > 1)
                        KinBadge(
                          label: '${snapshot.comboCount}x COMBO',
                          tone: KinBadgeTone.primary,
                          compact: true,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(width: theme.spacing.xs),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text('SCORE', style: theme.typography.caption),
                Text(
                  '${snapshot.score}',
                  style: theme.typography.monoMetric,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 6.0),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620.0),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _CombatVitalityGaugeCard(
                    label: 'VITALITY',
                    hpText: '${player.hp}/${player.maxHp}',
                    shieldText: player.shield > 0 ? '+${player.shield}' : null,
                    primaryProgress: hpProgress,
                    overlayProgress: shieldProgress,
                    fillColor: theme.colors.success,
                    overlayColor: theme.colors.particleCyan,
                  ),
                ),
                SizedBox(width: theme.spacing.xs),
                Expanded(
                  child: _CombatVitalityGaugeCard(
                    label: snapshot.stageConfig.companion.species.displayName
                        .toUpperCase(),
                    hpText: '${(player.synergyGauge * 100).round()}%',
                    shieldText: burstReady ? 'READY' : null,
                    primaryProgress: player.synergyGauge.clamp(0.0, 1.0),
                    overlayProgress: 0.0,
                    fillColor: theme.colors.primary,
                    overlayColor: theme.colors.accent,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (boss != null) ...<Widget>[
          const SizedBox(height: 6.0),
          CombatBossPhaseBanner(
            boss: boss,
            beatPhase: snapshot.beatPhase,
            overdriveIntensity: snapshot.overdriveIntensity,
          ),
        ],
        if (trialGoal != null) ...<Widget>[
          SizedBox(height: theme.spacing.xxs),
          _GuidedTrialBanner(snapshot: snapshot, goal: trialGoal),
        ],
      ],
    );
  }
}

/// 零省略号截断的生命护盾与共鸣能量紧凑计量卡。
class _CombatVitalityGaugeCard extends StatelessWidget {
  /// 构造零截断状态计量卡。
  const _CombatVitalityGaugeCard({
    required this.label,
    required this.hpText,
    required this.primaryProgress,
    required this.overlayProgress,
    required this.fillColor,
    required this.overlayColor,
    this.shieldText,
  });

  /// 左侧紧凑英文指标名（如 `VITALITY`、`LYRA`）。
  final String label;

  /// 主等宽数值文本（如 `328/328`、`100%`）。
  final String hpText;

  /// 可选附加护盾或满槽徽标文本（如 `+82`、`READY`）。
  final String? shieldText;

  /// 主进度条归一化比例（0.0 到 1.0）。
  final double primaryProgress;

  /// 叠加护盾层归一化比例（0.0 到 1.0）。
  final double overlayProgress;

  /// 主进度填充颜色。
  final Color fillColor;

  /// 叠加护盾或高亮徽标颜色。
  final Color overlayColor;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colors.surface.withValues(
          alpha: theme.isLight ? 0.90 : 0.80,
        ),
        borderRadius: BorderRadius.circular(10.0),
        border: Border.all(
          color: theme.colors.borderSubtle,
          width: 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 5.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(
                  label,
                  maxLines: 1,
                  style: theme.typography.caption.copyWith(
                    fontSize: 10.2,
                    letterSpacing: 0.45,
                    color: theme.colors.inkSecondary,
                  ),
                ),
                const SizedBox(width: 6.0),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            hpText,
                            maxLines: 1,
                            style: theme.typography.monoMetric.copyWith(
                              fontSize: 12.5,
                              color: theme.colors.inkPrimary,
                            ),
                          ),
                          if (shieldText != null) ...<Widget>[
                            const SizedBox(width: 4.0),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: overlayColor.withValues(
                                  alpha: theme.isLight ? 0.16 : 0.22,
                                ),
                                borderRadius: BorderRadius.circular(6.0),
                                border: Border.all(
                                  color: overlayColor.withValues(alpha: 0.8),
                                  width: 0.9,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4.5,
                                  vertical: 0.8,
                                ),
                                child: Text(
                                  shieldText!,
                                  maxLines: 1,
                                  style: theme.typography.monoMetric.copyWith(
                                    fontSize: 10.5,
                                    color: overlayColor,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4.0),
            SizedBox(
              height: 7.5,
              width: double.infinity,
              child: CustomPaint(
                painter: _DualStatTrackPainter(
                  theme: theme,
                  primaryProgress: primaryProgress,
                  overlayProgress: overlayProgress,
                  fillColor: fillColor,
                  overlayColor: overlayColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 生命+护盾双层高精度计量条绘制器。
class _DualStatTrackPainter extends CustomPainter {
  /// 构造双层计量条绘制器。
  const _DualStatTrackPainter({
    required this.theme,
    required this.primaryProgress,
    required this.overlayProgress,
    required this.fillColor,
    required this.overlayColor,
  });

  /// 当前主题数据包。
  final KinThemeData theme;

  /// 主生命或共鸣进度（0.0 到 1.0）。
  final double primaryProgress;

  /// 护盾叠加层进度（0.0 到 1.0）。
  final double overlayProgress;

  /// 主进度填充色。
  final Color fillColor;

  /// 护盾叠加描边与高光色。
  final Color overlayColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Radius r = Radius.circular(size.height * 0.5);
    final RRect fullRRect = RRect.fromRectAndRadius(Offset.zero & size, r);
    canvas.drawRRect(fullRRect, Paint()..color = theme.colors.borderSubtle);

    if (primaryProgress > 0.0) {
      final double fillW =
          math.min(size.width, math.max(size.height, size.width * primaryProgress));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0.0, 0.0, fillW, size.height),
          r,
        ),
        Paint()..color = fillColor,
      );
    }

    if (overlayProgress > 0.0) {
      final double shdW =
          math.min(size.width, math.max(size.height, size.width * overlayProgress));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0.0, 0.0, shdW, size.height),
          r,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = overlayColor,
      );
    }

    final Paint tickPaint = Paint()
      ..color = theme.colors.canvas.withValues(alpha: 0.36)
      ..strokeWidth = 1.0;
    for (int i = 1; i <= 3; i++) {
      final double x = size.width * (i / 4.0);
      canvas.drawLine(Offset(x, 1.2), Offset(x, size.height - 1.2), tickPaint);
    }
  }

  @override
  bool shouldRepaint(_DualStatTrackPainter oldDelegate) {
    return oldDelegate.theme != theme ||
        oldDelegate.primaryProgress != primaryProgress ||
        oldDelegate.overlayProgress != overlayProgress ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.overlayColor != overlayColor;
  }
}

/// 渐进试炼顶部轻量目标胶囊提示。
class _GuidedTrialBanner extends StatelessWidget {
  /// 构造渐进试炼目标提示组件。
  const _GuidedTrialBanner({
    required this.snapshot,
    required this.goal,
  });

  /// 当前战斗舞台快照。
  final CombatArenaSnapshot snapshot;

  /// 当前激活的试炼目标规格。
  final GuidedTrialGoal goal;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final List<String> parts = <String>[];
    if (goal.targetStrikes > 0) {
      parts.add('Strike ${snapshot.strikeCount}/${goal.targetStrikes}');
    }
    if (goal.targetDashes > 0) {
      parts.add('Dash ${snapshot.dashCount}/${goal.targetDashes}');
    }
    if (goal.targetParries > 0) {
      parts.add('Parry ${snapshot.parryCount}/${goal.targetParries}');
    }
    if (goal.targetSynergyBursts > 0) {
      parts.add(
        'Burst ${snapshot.synergyBurstCount}/${goal.targetSynergyBursts}',
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colors.surfaceElevated,
        borderRadius: BorderRadius.circular(theme.surface.controlRadius),
        border: Border.all(
          color: snapshot.guidedGoalCompleted
              ? theme.colors.success
              : theme.colors.accent,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.5),
        child: Row(
          children: <Widget>[
            KinGlyphIcon(
              glyph: snapshot.guidedGoalCompleted
                  ? KinIconGlyph.check
                  : KinIconGlyph.musicNote,
              size: 15.0,
              color: snapshot.guidedGoalCompleted
                  ? theme.colors.success
                  : theme.colors.accent,
            ),
            const SizedBox(width: 6.0),
            Expanded(
              child: Text(
                '${goal.title}: ${parts.join(' · ')}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.typography.caption.copyWith(
                  color: theme.colors.inkPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 360° 虚拟摇杆与单指混合触控盘组件。
///
/// 【职责说明】在 `Twin-Thumb Action` 下作为左侧 360° 虚拟移动摇杆，在 `One-Thumb Hybrid` 下额外支持轻点挥斩与快速滑动冲刺；摇杆帽内绘制锐利四向星芒准星，模式微标置于外环下方绝不溢出。
/// 【设计模式】状态化手势解析控件（Stateful Gesture Widget）。
/// 【设计原则】单一职责原则（SRP）与接口隔离原则（ISP），保证触控区 >= 104x104dp 易于盲操且零文本越界。
class CombatVirtualThumbstick extends StatefulWidget {
  /// 创建 360° 虚拟摇杆或单指混合触控盘。
  const CombatVirtualThumbstick({
    required this.onMoveChanged,
    this.onTapStrike,
    this.onFlickDash,
    this.label = 'MOVE',
    this.size = 108.0,
    super.key,
  });

  /// 移动归一化向量变更回调。
  final ValueChanged<Offset> onMoveChanged;

  /// 单指混合模式下的轻点打击回调（为空时不响应轻点打击）。
  final VoidCallback? onTapStrike;

  /// 单指混合模式下的快速滑动冲刺回调。
  final ValueChanged<Offset>? onFlickDash;

  /// 外环下方辅助模式微标英文短标签（如 `HYBRID`、`MOVE`）。
  final String label;

  /// 摇杆方形主触控盘边长（最小强制 88dp）。
  final double size;

  /// 创建虚拟摇杆手势状态实例。
  @override
  State<CombatVirtualThumbstick> createState() =>
      _CombatVirtualThumbstickState();
}

/// 虚拟摇杆内部手势追踪状态类。
class _CombatVirtualThumbstickState extends State<CombatVirtualThumbstick> {
  /// 当前摇杆帽相对盘心的归一化偏移向量。
  Offset _knobVector = Offset.zero;

  /// 将手势局部坐标换算为归一化方向向量并向外广播。
  void _updateFromLocal(Offset localPos, double ringBoxSize) {
    final Offset center = Offset(ringBoxSize * 0.5, ringBoxSize * 0.5);
    final double maxR = math.max(16.0, ringBoxSize * 0.36);
    final Offset raw = (localPos - center) / maxR;
    final double mag = raw.distance;
    final Offset clamped = mag > 1.0 ? (raw / mag) : raw;
    setState(() {
      _knobVector = clamped;
    });
    widget.onMoveChanged(clamped);
  }

  /// 松手归零摇杆向量。
  void _resetKnob() {
    setState(() {
      _knobVector = Offset.zero;
    });
    widget.onMoveChanged(Offset.zero);
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final double resolvedSize = math.max(88.0, widget.size);
    final double totalHeight = resolvedSize + 14.0;
    final bool isHybrid = widget.onTapStrike != null;

    return Semantics(
      button: isHybrid,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTapStrike,
        onPanStart: (DragStartDetails details) {
          _updateFromLocal(details.localPosition, resolvedSize);
        },
        onPanUpdate: (DragUpdateDetails details) {
          _updateFromLocal(details.localPosition, resolvedSize);
        },
        onPanEnd: (DragEndDetails details) {
          final Offset velocity = details.velocity.pixelsPerSecond;
          if (widget.onFlickDash != null && velocity.distance >= 620.0) {
            widget.onFlickDash!(velocity / velocity.distance);
          }
          _resetKnob();
        },
        onPanCancel: _resetKnob,
        child: SizedBox(
          width: resolvedSize,
          height: totalHeight,
          child: Stack(
            alignment: Alignment.topCenter,
            children: <Widget>[
              SizedBox(
                width: resolvedSize,
                height: resolvedSize,
                child: CustomPaint(
                  painter: _ThumbstickPainter(
                    theme: theme,
                    knobVector: _knobVector,
                    isHybridMode: isHybrid,
                  ),
                ),
              ),
              Positioned(
                bottom: 0.0,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: resolvedSize - 6.0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colors.surfaceElevated.withValues(
                        alpha: theme.isLight ? 0.96 : 0.94,
                      ),
                      borderRadius: BorderRadius.circular(99.0),
                      border: Border.all(
                        color: isHybrid
                            ? theme.colors.primary.withValues(alpha: 0.85)
                            : theme.colors.borderStrong,
                        width: 1.1,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8.5,
                        vertical: 2.0,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          widget.label,
                          maxLines: 1,
                          style: theme.typography.caption.copyWith(
                            fontSize: 9.2,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.9,
                            color: isHybrid
                                ? theme.colors.primary
                                : theme.colors.inkSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 虚拟摇杆星盘与四向几何准星绘制器（绝不在摇杆圆帽内绘制文字）。
class _ThumbstickPainter extends CustomPainter {
  /// 构造虚拟摇杆绘制器。
  const _ThumbstickPainter({
    required this.theme,
    required this.knobVector,
    required this.isHybridMode,
  });

  /// 当前主题令牌包。
  final KinThemeData theme;

  /// 当前摇杆帽归一化偏移。
  final Offset knobVector;

  /// 是否处于单指混合触控模式（增加星盘青金内环刻度）。
  final bool isHybridMode;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width * 0.5, size.height * 0.5);
    final double outerR = size.shortestSide * 0.44;

    // 外环星盘底托
    canvas.drawCircle(
      c,
      outerR,
      Paint()
        ..color = theme.colors.surfaceElevated.withValues(
          alpha: theme.isLight ? 0.90 : 0.80,
        ),
    );
    canvas.drawCircle(
      c,
      outerR * 0.72,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = theme.colors.borderSubtle.withValues(alpha: 0.7),
    );
    canvas.drawCircle(
      c,
      outerR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = isHybridMode
            ? Color.lerp(theme.colors.borderStrong, theme.colors.primary, 0.35)!
            : theme.colors.borderStrong,
    );

    // 外圈四方位短刻度与八向星点
    final Paint tickPaint = Paint()
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..color = theme.colors.inkMuted.withValues(alpha: 0.65);
    for (int i = 0; i < 8; i++) {
      final double angle = i * math.pi * 0.25;
      final Offset dir = Offset(math.cos(angle), math.sin(angle));
      final double innerStart = i.isEven ? outerR * 0.80 : outerR * 0.87;
      canvas.drawLine(c + dir * innerStart, c + dir * (outerR * 0.93), tickPaint);
    }

    final Offset knobCenter = c + knobVector * (outerR * 0.50);
    if (knobVector.distance > 0.05) {
      canvas.drawLine(
        c,
        knobCenter,
        Paint()
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..color = theme.colors.accent.withValues(alpha: 0.62),
      );
    }

    // 琥珀金摇杆圆帽与外微光
    final double thumbR = outerR * 0.36;
    canvas.drawCircle(
      knobCenter,
      thumbR + 2.5,
      Paint()
        ..color = theme.colors.glowPrimary.withValues(
          alpha: theme.isLight ? 0.22 : 0.36,
        )
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 4.0),
    );
    canvas.drawCircle(
      knobCenter,
      thumbR,
      Paint()..color = theme.colors.primary,
    );
    canvas.drawCircle(
      knobCenter,
      thumbR - 1.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = theme.colors.onPrimary.withValues(alpha: 0.28),
    );

    // 摇杆圆帽内锐利四向星芒几何准星（零文字溢出）
    final double starOuter = thumbR * 0.64;
    final double starWaist = thumbR * 0.20;
    final Path starReticle = Path()
      ..moveTo(knobCenter.dx, knobCenter.dy - starOuter)
      ..lineTo(knobCenter.dx + starWaist, knobCenter.dy - starWaist)
      ..lineTo(knobCenter.dx + starOuter, knobCenter.dy)
      ..lineTo(knobCenter.dx + starWaist, knobCenter.dy + starWaist)
      ..lineTo(knobCenter.dx, knobCenter.dy + starOuter)
      ..lineTo(knobCenter.dx - starWaist, knobCenter.dy + starWaist)
      ..lineTo(knobCenter.dx - starOuter, knobCenter.dy)
      ..lineTo(knobCenter.dx - starWaist, knobCenter.dy - starWaist)
      ..close();
    canvas.drawPath(
      starReticle,
      Paint()..color = theme.colors.onPrimary,
    );

    if (isHybridMode) {
      canvas.drawCircle(
        knobCenter,
        thumbR * 0.12,
        Paint()..color = theme.colors.primary,
      );
    }
  }

  @override
  bool shouldRepaint(_ThumbstickPainter oldDelegate) {
    return oldDelegate.theme != theme ||
        oldDelegate.knobVector != knobVector ||
        oldDelegate.isHybridMode != isHybridMode;
  }
}

/// 单个战斗动作斜切触控按键或轻量姿态胶囊开关（强制 >= 48x48dp 触控热区）。
///
/// 【职责说明】渲染 Strike、Dash、Parry、Burst 主战斗动作斜切键，或以 `stanceChip: true` 渲染克制优雅的 Auto-Fever 姿态切换芯片。
/// 【设计模式】装饰器模式（Decorator）与外观变体组合交互按键。
/// 【设计原则】单一职责原则（SRP），严格满足移动端 >= 48dp 无障碍触控标准且文本零截断。
class CombatActionOrbButton extends StatelessWidget {
  /// 创建战斗动作斜切按键或姿态切换芯片。
  const CombatActionOrbButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.highlighted = false,
    this.beatPhase = 0.0,
    this.accentTone = false,
    this.stanceChip = false,
    this.enabled = true,
    this.minWidth = 64.0,
    this.minHeight = 52.0,
    super.key,
  });

  /// 按键英文短标签（如 `STRIKE`、`PARRY`、`DASH`、`BURST`、`AUTO OFF`）。
  final String label;

  /// 自绘几何矢量图标。
  final KinIconGlyph icon;

  /// 点击触发回调。
  final VoidCallback? onPressed;

  /// 是否处于高亮激活/满槽就绪态。
  final bool highlighted;

  /// 当前节拍相位（驱动满槽 `BeatGlowDecorator`）。
  final double beatPhase;

  /// 是否采用辅共鸣青色调。
  final bool accentTone;

  /// 是否渲染为低调克制的横向圆角姿态切换芯片（专用于 `Auto` 开关）。
  final bool stanceChip;

  /// 是否允许点击。
  final bool enabled;

  /// 最小宽度（强制下限 48.0dp）。
  final double minWidth;

  /// 最小高度（强制下限 48.0dp）。
  final double minHeight;

  /// 构建低调克制的横向姿态胶囊芯片视图（保持 >= 48dp 无障碍点击热区）。
  Widget _buildStanceChipTile(
    BuildContext context,
    KinThemeData theme,
    double resolvedW,
    double resolvedH,
  ) {
    final Color activeColor =
        accentTone ? theme.colors.accent : theme.colors.primary;
    final Color chipBg = highlighted
        ? activeColor.withValues(alpha: theme.isLight ? 0.16 : 0.20)
        : theme.colors.surface.withValues(alpha: theme.isLight ? 0.88 : 0.76);
    final Color chipBorder =
        highlighted ? activeColor : theme.colors.borderSubtle;
    final Color chipText =
        highlighted ? activeColor : theme.colors.inkSecondary;

    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: resolvedW, minHeight: resolvedH),
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: chipBg,
            borderRadius: BorderRadius.circular(999.0),
            border: Border.all(
              color: chipBorder,
              width: highlighted ? 1.4 : 1.1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11.0, vertical: 7.0),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  SizedBox(
                    width: 6.5,
                    height: 6.5,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color:
                            highlighted ? activeColor : theme.colors.inkMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 5.5),
                  KinGlyphIcon(glyph: icon, size: 13.5, color: chipText),
                  const SizedBox(width: 4.5),
                  Text(
                    label,
                    maxLines: 1,
                    style: theme.typography.caption.copyWith(
                      color: chipText,
                      fontWeight: FontWeight.w700,
                      fontSize: 10.2,
                      letterSpacing: 0.55,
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

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final double resolvedW = math.max(minWidth, theme.spacing.minTouchTarget);
    final double resolvedH = math.max(minHeight, theme.spacing.minTouchTarget);
    final bool interactive = enabled && onPressed != null;

    if (stanceChip) {
      return Semantics(
        button: true,
        enabled: interactive,
        selected: highlighted,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: interactive ? onPressed : null,
          child: Opacity(
            opacity: interactive ? 1.0 : 0.45,
            child: _buildStanceChipTile(context, theme, resolvedW, resolvedH),
          ),
        ),
      );
    }

    final double pulse =
        0.55 + 0.45 * math.exp(-3.8 * (beatPhase % 1.0));
    final Color accentRim =
        accentTone ? theme.colors.accent : theme.colors.primary;
    final Color fg = highlighted
        ? (accentTone ? const Color(0xFF07181B) : const Color(0xFF10131C))
        : (theme.isLight ? theme.colors.inkPrimary : const Color(0xFFF3F6FF));
    final Color iconColor = highlighted
        ? fg
        : (theme.isLight
            ? Color.lerp(accentRim, theme.colors.inkPrimary, 0.25)!
            : accentRim);
    final Color haloColor = highlighted
        ? (accentTone ? theme.colors.glowAccent : theme.colors.glowPrimary)
        : (accentTone
            ? theme.colors.accent.withValues(
                alpha: theme.isLight ? 0.20 : 0.30,
              )
            : theme.colors.primary.withValues(
                alpha: theme.isLight ? 0.10 : 0.16,
              ));

    final Widget tile = ConstrainedBox(
      constraints: BoxConstraints(minWidth: resolvedW, minHeight: resolvedH),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18.0),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: haloColor.withValues(
                alpha: highlighted
                    ? ((theme.isLight ? 0.32 : 0.48) * pulse).clamp(0.14, 0.62)
                    : (accentTone
                        ? (theme.isLight ? 0.18 : 0.28)
                        : (theme.isLight ? 0.10 : 0.16)),
              ),
              blurRadius: highlighted ? (13.0 + 6.0 * pulse) : 10.0,
              spreadRadius: highlighted ? (0.8 * pulse) : 0.0,
            ),
            BoxShadow(
              color: const Color(0xFF03060E).withValues(
                alpha: theme.isLight ? 0.12 : 0.42,
              ),
              blurRadius: 7.0,
              offset: const Offset(0.0, 3.0),
            ),
          ],
        ),
        child: CustomPaint(
          painter: _SynthOrbMedallionPainter(
            theme: theme,
            highlighted: highlighted,
            accentTone: accentTone,
            pulse: pulse,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 6.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                KinGlyphIcon(glyph: icon, size: 17.5, color: iconColor),
                const SizedBox(height: 2.0),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: theme.typography.caption.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.55,
                      fontSize: 10.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: interactive,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: interactive ? onPressed : null,
        child: Opacity(
          opacity: interactive ? 1.0 : 0.45,
          child: tile,
        ),
      ),
    );
  }
}

/// 合成器黑曜玻璃 / 拉丝黄铜宝石战斗按键绘制器（圆角胶囊勋章、径向宝石光泽、斜角金属边与顶部镜面高光弧）。
class _SynthOrbMedallionPainter extends CustomPainter {
  /// 构造合成器宝石动作勋章绘制器。
  const _SynthOrbMedallionPainter({
    required this.theme,
    required this.highlighted,
    required this.accentTone,
    required this.pulse,
  });

  /// 当前激活的主题令牌包。
  final KinThemeData theme;

  /// 是否处于高亮就绪或主打击激活态。
  final bool highlighted;

  /// 是否使用辅共鸣青色宝石调性。
  final bool accentTone;

  /// 当前节拍脉冲归一化增益（0.55 ~ 1.0）。
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Rect full = Offset.zero & size;
    const Radius cornerR = Radius.circular(18.0);
    final RRect outerRRect = RRect.fromRectAndRadius(full.deflate(0.8), cornerR);

    // 1. 垂直基底渐变（熔金 / 翡翠宝石或半透明黑曜蓝 / 象牙玻璃）
    final List<Color> baseStops = highlighted
        ? (accentTone
            ? const <Color>[
                Color(0xFF54F2D6),
                Color(0xFF28C8B0),
                Color(0xFF179384),
              ]
            : const <Color>[
                Color(0xFFFAD26A),
                Color(0xFFEEAF35),
                Color(0xFFC98218),
              ])
        : (theme.isLight
            ? <Color>[
                const Color(0xFFFFFDF8).withValues(alpha: 0.96),
                const Color(0xFFF3EBDA).withValues(alpha: 0.94),
                const Color(0xFFE5D9C1).withValues(alpha: 0.95),
              ]
            : <Color>[
                const Color(0xFF1F2D52).withValues(alpha: 0.92),
                const Color(0xFF131C36).withValues(alpha: 0.94),
                const Color(0xFF0B1021).withValues(alpha: 0.96),
              ]);

    canvas.drawRRect(
      outerRRect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(size.width * 0.5, 0.0),
          Offset(size.width * 0.5, size.height),
          baseStops,
          const <double>[0.0, 0.54, 1.0],
        ),
    );

    // 2. 内部径向宝石心核微光（Inner Radial Jewel Core Glow）
    final Color jewelCore = accentTone
        ? theme.colors.particleCyan
        : theme.colors.particleGold;
    final Offset coreCenter = Offset(size.width * 0.5, size.height * 0.28);
    final double coreRadius = math.max(size.width, size.height) * 0.68;
    canvas.save();
    canvas.clipRRect(outerRRect);
    canvas.drawCircle(
      coreCenter,
      coreRadius,
      Paint()
        ..shader = ui.Gradient.radial(
          coreCenter,
          coreRadius,
          <Color>[
            (highlighted ? const Color(0xFFFFFFFF) : jewelCore).withValues(
              alpha: highlighted
                  ? (0.28 * pulse)
                  : (theme.isLight ? 0.16 : 0.22),
            ),
            jewelCore.withValues(alpha: 0.0),
          ],
        ),
    );

    // 3. 顶部精细内嵌镜面高光边（Delicate Inner Top Specular Highlight Rim）
    final RRect innerSpecular = RRect.fromRectAndRadius(
      Rect.fromLTWH(2.2, 2.0, math.max(0.0, size.width - 4.4), size.height * 0.46),
      const Radius.circular(16.0),
    );
    canvas.drawRRect(
      innerSpecular,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0.0, 2.0),
          Offset(0.0, size.height * 0.48),
          <Color>[
            const Color(0xFFFFFFFF).withValues(
              alpha: highlighted ? 0.42 : (theme.isLight ? 0.65 : 0.20),
            ),
            const Color(0xFFFFFFFF).withValues(alpha: 0.0),
          ],
        ),
    );
    canvas.restore();

    // 4. 拉丝金属斜角外圈描边（Metallic Beveled Border Rim）
    final Color topRimColor = highlighted
        ? const Color(0xFFFFF8DC)
        : (accentTone
            ? Color.lerp(theme.colors.accent, const Color(0xFFFFFFFF), 0.32)!
            : Color.lerp(theme.colors.primary, const Color(0xFFFFF2C6), 0.28)!);
    final Color bottomRimColor = highlighted
        ? (accentTone ? const Color(0xFF0E6E63) : const Color(0xFF8C550A))
        : (accentTone
            ? theme.colors.accent.withValues(alpha: 0.68)
            : Color.lerp(
                theme.colors.borderStrong,
                theme.colors.primary,
                0.45,
              )!);

    canvas.drawRRect(
      outerRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = highlighted ? 1.85 : 1.45
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(size.width, size.height),
          <Color>[topRimColor, bottomRimColor],
        ),
    );
  }

  @override
  bool shouldRepaint(_SynthOrbMedallionPainter oldDelegate) {
    return oldDelegate.theme != theme ||
        oldDelegate.highlighted != highlighted ||
        oldDelegate.accentTone != accentTone ||
        oldDelegate.pulse != pulse;
  }
}

/// 底部双模式响应式战斗操控台（`One-Thumb Hybrid` 与 `Twin-Thumb Action` 自适应切换）。
///
/// 【职责说明】在窄屏手机紧凑排布双拇指热区；在 `width >= 700` 平板宽屏将 `PARRY`、`DASH`、`BURST` 与轻量 `Auto` 姿态芯片聚合为与左轮盘对称镜像的紧凑右手拇指簇（`maxWidth: 318..324`），彻底杜绝横跨全屏的细长条带。
/// 【设计模式】响应式策略视图切换（Responsive Control Scheme Strategy View）。
/// 【设计原则】单一职责原则（SRP）与人体工学对称设计，所有按钮热区均 >= 48x48dp 且双端零溢出。
class CombatControlDeck extends StatelessWidget {
  /// 创建底部双模式响应式战斗操控台。
  const CombatControlDeck({
    required this.snapshot,
    required this.onMoveChanged,
    required this.onStrike,
    required this.onDash,
    required this.onFlickDash,
    required this.onParry,
    required this.onSynergyBurst,
    required this.onToggleAutoSynergy,
    super.key,
  });

  /// 当前帧战斗舞台快照。
  final CombatArenaSnapshot snapshot;

  /// 摇杆二维移动意图回调。
  final ValueChanged<Offset> onMoveChanged;

  /// 点击节拍打击回调。
  final VoidCallback onStrike;

  /// 点击节拍冲刺回调。
  final VoidCallback onDash;

  /// 滑动快速冲刺回调。
  final ValueChanged<Offset> onFlickDash;

  /// 点击完美格挡回调。
  final VoidCallback onParry;

  /// 点击释放灵宠爆发技回调。
  final VoidCallback onSynergyBurst;

  /// 切换满槽自动爆发（Auto-Fever）开关回调。
  final VoidCallback onToggleAutoSynergy;

  /// 构建轻量克制的 Auto-Fever 姿态切换芯片控件。
  Widget _buildAutoStanceChip({
    double minWidth = 96.0,
    double minHeight = 48.0,
  }) {
    return CombatActionOrbButton(
      label: snapshot.autoSynergyEnabled ? 'AUTO ON' : 'AUTO OFF',
      icon: KinIconGlyph.musicNote,
      stanceChip: true,
      highlighted: snapshot.autoSynergyEnabled,
      accentTone: true,
      beatPhase: snapshot.beatPhase,
      minWidth: minWidth,
      minHeight: minHeight,
      onPressed: onToggleAutoSynergy,
    );
  }

  /// 构建宽屏/平板（`width >= 700`）左右镜像对称的紧凑右手拇指操控簇布局。
  Widget _buildWideTabletDeck({
    required KinThemeData theme,
    required bool burstReady,
    required bool dashReady,
  }) {
    if (snapshot.controlScheme == ControlScheme.oneThumbHybrid) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          CombatVirtualThumbstick(
            label: 'HYBRID',
            size: 114.0,
            onMoveChanged: onMoveChanged,
            onTapStrike: onStrike,
            onFlickDash: onFlickDash,
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 416.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                _buildAutoStanceChip(minWidth: 120.0, minHeight: 48.0),
                const SizedBox(height: 6.0),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: CombatActionOrbButton(
                        label: 'PARRY',
                        icon: KinIconGlyph.shield,
                        accentTone: true,
                        minHeight: 58.0,
                        onPressed: onParry,
                      ),
                    ),
                    SizedBox(width: theme.spacing.xs),
                    Expanded(
                      child: CombatActionOrbButton(
                        label: 'DASH',
                        icon: KinIconGlyph.play,
                        enabled: dashReady,
                        minHeight: 58.0,
                        onPressed: onDash,
                      ),
                    ),
                    SizedBox(width: theme.spacing.xs),
                    Expanded(
                      child: CombatActionOrbButton(
                        label: 'BURST',
                        icon: KinIconGlyph.sparkle,
                        highlighted: burstReady,
                        beatPhase: snapshot.beatPhase,
                        enabled: burstReady,
                        minHeight: 58.0,
                        onPressed: onSynergyBurst,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    }

    // 平板双指模式：左侧纯净 360° 移动轮盘 + 右侧对称紧凑右手拇指簇（maxWidth: 324）
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        CombatVirtualThumbstick(
          label: 'MOVE',
          size: 114.0,
          onMoveChanged: onMoveChanged,
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: _buildAutoStanceChip(minWidth: 120.0, minHeight: 48.0),
                  ),
                  SizedBox(width: theme.spacing.xs),
                  Expanded(
                    child: CombatActionOrbButton(
                      label: 'BURST',
                      icon: KinIconGlyph.sparkle,
                      highlighted: burstReady,
                      beatPhase: snapshot.beatPhase,
                      enabled: burstReady,
                      minHeight: 52.0,
                      onPressed: onSynergyBurst,
                    ),
                  ),
                ],
              ),
              SizedBox(height: theme.spacing.xs),
              Row(
                children: <Widget>[
                  Expanded(
                    child: CombatActionOrbButton(
                      label: 'PARRY',
                      icon: KinIconGlyph.shield,
                      accentTone: true,
                      minHeight: 56.0,
                      onPressed: onParry,
                    ),
                  ),
                  SizedBox(width: theme.spacing.xs),
                  Expanded(
                    child: CombatActionOrbButton(
                      label: 'DASH',
                      icon: KinIconGlyph.play,
                      enabled: dashReady,
                      minHeight: 56.0,
                      onPressed: onDash,
                    ),
                  ),
                  SizedBox(width: theme.spacing.xs),
                  Expanded(
                    child: CombatActionOrbButton(
                      label: 'STRIKE',
                      icon: KinIconGlyph.sword,
                      highlighted: true,
                      beatPhase: snapshot.beatPhase,
                      minHeight: 56.0,
                      onPressed: onStrike,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final bool burstReady = snapshot.player.synergyGauge >= 1.0 - 1e-6;
    final bool dashReady = snapshot.player.dashCooldownRemainingMs <= 0.0;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double screenW =
            MediaQuery.maybeSizeOf(context)?.width ?? constraints.maxWidth;
        if (screenW >= 700.0 || constraints.maxWidth >= 660.0) {
          return _buildWideTabletDeck(
            theme: theme,
            burstReady: burstReady,
            dashReady: dashReady,
          );
        }

        if (snapshot.controlScheme == ControlScheme.oneThumbHybrid) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              CombatVirtualThumbstick(
                label: 'HYBRID',
                size: 104.0,
                onMoveChanged: onMoveChanged,
                onTapStrike: onStrike,
                onFlickDash: onFlickDash,
              ),
              SizedBox(width: theme.spacing.xs),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: CombatActionOrbButton(
                            label: 'PARRY',
                            icon: KinIconGlyph.shield,
                            accentTone: true,
                            minHeight: 50.0,
                            onPressed: onParry,
                          ),
                        ),
                        SizedBox(width: theme.spacing.xs),
                        Expanded(
                          child: CombatActionOrbButton(
                            label: 'DASH',
                            icon: KinIconGlyph.play,
                            enabled: dashReady,
                            minHeight: 50.0,
                            onPressed: onDash,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: theme.spacing.xs),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: CombatActionOrbButton(
                            label: 'BURST',
                            icon: KinIconGlyph.sparkle,
                            highlighted: burstReady,
                            beatPhase: snapshot.beatPhase,
                            enabled: burstReady,
                            minHeight: 50.0,
                            onPressed: onSynergyBurst,
                          ),
                        ),
                        SizedBox(width: theme.spacing.xs),
                        Expanded(
                          child: _buildAutoStanceChip(
                            minWidth: 84.0,
                            minHeight: 48.0,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        }

        // 窄屏手机 Twin-Thumb Action：左姿态芯片+摇杆，右四键紧凑矩阵
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _buildAutoStanceChip(minWidth: 104.0, minHeight: 48.0),
                const SizedBox(height: 4.0),
                CombatVirtualThumbstick(
                  label: 'MOVE',
                  size: 104.0,
                  onMoveChanged: onMoveChanged,
                ),
              ],
            ),
            SizedBox(width: theme.spacing.xs),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: CombatActionOrbButton(
                          label: 'PARRY',
                          icon: KinIconGlyph.shield,
                          accentTone: true,
                          minHeight: 52.0,
                          onPressed: onParry,
                        ),
                      ),
                      SizedBox(width: theme.spacing.xs),
                      Expanded(
                        child: CombatActionOrbButton(
                          label: 'BURST',
                          icon: KinIconGlyph.sparkle,
                          highlighted: burstReady,
                          beatPhase: snapshot.beatPhase,
                          enabled: burstReady,
                          minHeight: 52.0,
                          onPressed: onSynergyBurst,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: theme.spacing.xs),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: CombatActionOrbButton(
                          label: 'DASH',
                          icon: KinIconGlyph.play,
                          enabled: dashReady,
                          minHeight: 54.0,
                          onPressed: onDash,
                        ),
                      ),
                      SizedBox(width: theme.spacing.xs),
                      Expanded(
                        child: CombatActionOrbButton(
                          label: 'STRIKE',
                          icon: KinIconGlyph.sword,
                          highlighted: true,
                          beatPhase: snapshot.beatPhase,
                          minHeight: 54.0,
                          onPressed: onStrike,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Archero 2 式局内非 Material 三选一共鸣卡浮层（Resonance Draft Overlay）。
///
/// 【职责说明】在 35% 与 70% 进度节点冻结战场并展示 3 张候选共鸣卡，在 iPad 横宽屏横向三列并排、在 iPhone 窄竖屏可滚动纵向排布，绝不溢出。
/// 【设计模式】响应式复合遮罩组件（Responsive Overlay Widget）。
/// 【设计原则】单一职责原则（SRP）与装饰器复用（`HardBevelDecorator` + `BeatGlowDecorator`）。
class ResonanceDraftOverlay extends StatelessWidget {
  /// 创建三选一共鸣卡浮层。
  const ResonanceDraftOverlay({
    required this.choices,
    required this.beatPhase,
    required this.onSelectCard,
    super.key,
  });

  /// 当前抽取出的 3 张候选共鸣卡。
  final List<ResonanceCard> choices;

  /// 当前节拍相位（用于神话卡呼吸微光）。
  final double beatPhase;

  /// 玩家点击选择某张候选卡索引（0..2）时的回调。
  final ValueChanged<int> onSelectCard;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);

    return ColoredBox(
      color: theme.colors.surfaceScrim,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool useWideRow = constraints.maxWidth >= 680.0;

            return Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(theme.spacing.md),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: useWideRow ? 860.0 : 420.0,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const KinBadge(
                        label: 'HARMONIC MILESTONE',
                        tone: KinBadgeTone.accent,
                        icon: KinIconGlyph.sparkle,
                      ),
                      SizedBox(height: theme.spacing.xs),
                      Text(
                        'CHOOSE A RESONANCE CARD',
                        textAlign: TextAlign.center,
                        style: theme.typography.headline,
                      ),
                      const SizedBox(height: 4.0),
                      Text(
                        'Select 1 harmonic blessing to empower this run',
                        textAlign: TextAlign.center,
                        style: theme.typography.bodySmall,
                      ),
                      SizedBox(height: theme.spacing.md),
                      if (useWideRow)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            for (int i = 0; i < choices.length; i++) ...<Widget>[
                              if (i > 0) SizedBox(width: theme.spacing.sm),
                              Expanded(
                                child: _ResonanceDraftCardTile(
                                  card: choices[i],
                                  beatPhase: beatPhase,
                                  onSelect: () => onSelectCard(i),
                                ),
                              ),
                            ],
                          ],
                        )
                      else
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            for (int i = 0; i < choices.length; i++) ...<Widget>[
                              if (i > 0) SizedBox(height: theme.spacing.sm),
                              _ResonanceDraftCardTile(
                                card: choices[i],
                                beatPhase: beatPhase,
                                onSelect: () => onSelectCard(i),
                              ),
                            ],
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 单张共鸣卡八边斜切选择卡片组件。
class _ResonanceDraftCardTile extends StatelessWidget {
  /// 构造单张共鸣卡选择卡片。
  const _ResonanceDraftCardTile({
    required this.card,
    required this.beatPhase,
    required this.onSelect,
  });

  /// 共鸣卡数据模型。
  final ResonanceCard card;

  /// 节拍呼吸相位。
  final double beatPhase;

  /// 点击选中回调。
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final (KinBadgeTone rarityTone, Color borderColor) = switch (card.rarity) {
      ResonanceCardRarity.common =>
        (KinBadgeTone.neutral, theme.colors.borderStrong),
      ResonanceCardRarity.rare => (KinBadgeTone.accent, theme.colors.accent),
      ResonanceCardRarity.mythic => (KinBadgeTone.primary, theme.colors.primary),
    };
    final KinIconGlyph categoryGlyph = switch (card.category) {
      ResonanceCardCategory.projectile => KinIconGlyph.sword,
      ResonanceCardCategory.elemental => KinIconGlyph.sparkle,
      ResonanceCardCategory.survival => KinIconGlyph.shield,
      ResonanceCardCategory.rhythm => KinIconGlyph.musicNote,
    };

    return KinCard(
      elevated: true,
      onTap: onSelect,
      padding: EdgeInsets.all(theme.spacing.sm),
      decorators: <IKinSurfaceDecorator>[
        HardBevelDecorator(borderColor: borderColor),
        if (card.rarity == ResonanceCardRarity.mythic)
          BeatGlowDecorator(beatPhase: beatPhase),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              KinGlyphIcon(glyph: categoryGlyph, size: 18.0, color: borderColor),
              const SizedBox(width: 6.0),
              Expanded(
                child: Text(
                  card.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.typography.title,
                ),
              ),
              KinBadge(
                label: card.rarity.displayName.toUpperCase(),
                tone: rarityTone,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 6.0),
          Text(
            card.description,
            style: theme.typography.bodySmall.copyWith(
              color: theme.colors.inkPrimary,
            ),
          ),
          SizedBox(height: theme.spacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: Text(
                  card.category.displayName.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.typography.caption,
                ),
              ),
              const SizedBox(width: 6.0),
              KinButton(
                label: 'Attune',
                leadingIcon: KinIconGlyph.check,
                onPressed: onSelect,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 战斗暂停菜单非 Material 遮罩弹窗。
///
/// 【职责说明】允许玩家在局内继续演奏、实时切换单指/双指操控模式、开关 Auto-Fever 或退出当前舞台。
/// 【设计模式】无状态展示浮层（Stateless Modal Overlay）。
/// 【设计原则】单一职责原则（SRP），复用设计系统 `KinModalSheet` 与 `KinButton`。
class CombatPauseOverlay extends StatelessWidget {
  /// 创建战斗暂停菜单弹窗。
  const CombatPauseOverlay({
    required this.controlScheme,
    required this.autoSynergyEnabled,
    required this.onResume,
    required this.onToggleControlScheme,
    required this.onToggleAutoSynergy,
    this.onExit,
    super.key,
  });

  /// 当前操控模式。
  final ControlScheme controlScheme;

  /// 当前是否开启自动爆发。
  final bool autoSynergyEnabled;

  /// 点击继续战斗回调。
  final VoidCallback onResume;

  /// 点击切换操控模式回调。
  final VoidCallback onToggleControlScheme;

  /// 点击切换自动爆发回调。
  final VoidCallback onToggleAutoSynergy;

  /// 可选退出战斗返回上级回调。
  final VoidCallback? onExit;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);

    return KinModalSheet(
      title: 'COMBAT PAUSED',
      subtitle: 'Adjust your cadence preferences or resume battle',
      presentation: KinModalPresentation.centerDialog,
      onClose: onResume,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          KinButton(
            label: 'Resume Stage',
            leadingIcon: KinIconGlyph.play,
            expanded: true,
            onPressed: onResume,
          ),
          SizedBox(height: theme.spacing.xs),
          KinButton(
            label: 'Controls: ${controlScheme.displayName}',
            variant: KinButtonVariant.secondary,
            leadingIcon: KinIconGlyph.settings,
            expanded: true,
            onPressed: onToggleControlScheme,
          ),
          SizedBox(height: theme.spacing.xs),
          KinButton(
            label: autoSynergyEnabled
                ? 'Auto-Fever: Enabled'
                : 'Auto-Fever: Manual',
            variant: KinButtonVariant.secondary,
            leadingIcon: KinIconGlyph.sparkle,
            expanded: true,
            onPressed: onToggleAutoSynergy,
          ),
          if (onExit != null) ...<Widget>[
            SizedBox(height: theme.spacing.xs),
            KinButton(
              label: 'Retreat to Sanctuary',
              variant: KinButtonVariant.ghost,
              leadingIcon: KinIconGlyph.back,
              expanded: true,
              onPressed: onExit,
            ),
          ],
        ],
      ),
    );
  }
}

/// 战斗胜利 / 失利结算非 Material 遮罩弹窗。
///
/// 【职责说明】展示本局星级（0~3 星）、总得分、最高连击、节拍精准率、完美格挡统计与重玩/继续操作按钮。
/// 【设计模式】无状态结算视图组件（Stateless Summary Overlay）。
/// 【设计原则】单一职责原则（SRP），基于不可变 `CombatResultSummary` 呈现清晰战报。
class CombatOutcomeOverlay extends StatelessWidget {
  /// 创建战斗结算弹窗。
  const CombatOutcomeOverlay({
    required this.summary,
    required this.onReplay,
    this.onContinue,
    super.key,
  });

  /// 单局战斗结算战绩摘要。
  final CombatResultSummary summary;

  /// 点击重玩本关回调。
  final VoidCallback onReplay;

  /// 点击完成/返回回调。
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final int accuracyPct = (summary.accuracyRatio * 100).round();

    return KinModalSheet(
      title: summary.victory ? 'HARMONY RESTORED' : 'CADENCE SHATTERED',
      subtitle: summary.victory
          ? 'Your companion resonated across every measure'
          : 'Recalibrate your rhythm and strike again',
      presentation: KinModalPresentation.centerDialog,
      footer: Row(
        children: <Widget>[
          Expanded(
            child: KinButton(
              label: 'Replay',
              variant: KinButtonVariant.secondary,
              leadingIcon: KinIconGlyph.redo,
              expanded: true,
              onPressed: onReplay,
            ),
          ),
          if (onContinue != null) ...<Widget>[
            SizedBox(width: theme.spacing.sm),
            Expanded(
              child: KinButton(
                label: 'Continue',
                leadingIcon: KinIconGlyph.check,
                expanded: true,
                onPressed: onContinue,
              ),
            ),
          ],
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              for (int i = 1; i <= 3; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6.0),
                  child: KinGlyphIcon(
                    glyph: KinIconGlyph.sparkle,
                    size: 26.0,
                    color: i <= summary.starsEarned
                        ? theme.colors.primary
                        : theme.colors.borderSubtle,
                  ),
                ),
            ],
          ),
          SizedBox(height: theme.spacing.sm),
          Row(
            children: <Widget>[
              Expanded(
                child: _MetricColumn(label: 'SCORE', value: '${summary.score}'),
              ),
              const SizedBox(width: 4.0),
              Expanded(
                child: _MetricColumn(
                  label: 'MAX COMBO',
                  value: '${summary.maxCombo}x',
                ),
              ),
              const SizedBox(width: 4.0),
              Expanded(
                child: _MetricColumn(label: 'ACCURACY', value: '$accuracyPct%'),
              ),
              const SizedBox(width: 4.0),
              Expanded(
                child: _MetricColumn(
                  label: 'PARRIES',
                  value: '${summary.parryCount}',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 结算面板单项指标列小组件。
class _MetricColumn extends StatelessWidget {
  /// 构造结算单项指标列。
  const _MetricColumn({
    required this.label,
    required this.value,
  });

  /// 指标英文标题。
  final String label;

  /// 等宽指标值文本。
  final String value;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: theme.typography.caption,
        ),
        const SizedBox(height: 2.0),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            maxLines: 1,
            textAlign: TextAlign.center,
            style: theme.typography.monoMetric,
          ),
        ),
      ],
    );
  }
}

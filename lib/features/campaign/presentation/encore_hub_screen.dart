import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../design_system/design_system.dart';
import '../../combat/combat.dart';
import '../../sanctuary/sanctuary.dart';
import '../domain/campaign_controller.dart';
import '../domain/campaign_models.dart';
import 'campaign_tempo_lab_control.dart';

/// 无尽安可与战备练习竞技场主界面（Encore & Practice Arena）。
///
/// 【职责说明】聚合无尽安可波次挑战（含零截断生涯最佳波次/得分/连击及策展级曲库混音选择器）、确定性每日谐音试炼悬赏，
/// 以及战前倍速调校、战场图鉴入口（`onOpenCodex`）与声画延迟校准室入口（`onOpenCalibration`）。
/// 【设计模式】响应式仪表盘复合视图（Responsive Arena Dashboard）与状态订阅组件（ConsumerWidget）。
/// 【设计原则】单一职责原则（SRP）与接口隔离原则（ISP），内置 `SafeArea(bottom: false)` 防状态栏碰撞、底部充足导航坞留白且全部触控目标 >= 48x48dp。
class EncoreHubScreen extends ConsumerWidget {
  /// 构造无尽安可与战备练习竞技场主界面。
  const EncoreHubScreen({
    this.onLaunchStage,
    this.onOpenCodex,
    this.onOpenCalibration,
    super.key,
  });

  /// 启动无尽安可或每日谐音试炼关卡的回调。
  final CampaignLaunchStageCallback? onLaunchStage;

  /// 打开敌人与机制战场图鉴（Field Codex）的路由回调。
  final VoidCallback? onOpenCodex;

  /// 打开声画延迟校准实验室（Latency Calibration Lab）的路由回调。
  final VoidCallback? onOpenCalibration;

  /// 平板宽屏双栏布局断点阈值（逻辑像素）。
  static const double _wideBreakpoint = 760.0;

  /// 空回调兜底函数，保证独立挂载预览时按钮仍维持清晰高对比交互反馈。
  static void _noop() {}

  /// 解析当前混音台实际生效的曲目规格（若存档曲目未解锁则回退首关）。
  CampaignStageSpec _resolveActiveRemixStage(CampaignState state) {
    final List<CampaignStageSpec> unlocked = state.unlockedEncoreStages;
    for (final CampaignStageSpec candidate in unlocked) {
      if (candidate.stageId == state.encore.selectedRemixStageId) {
        return candidate;
      }
    }
    return unlocked.isNotEmpty ? unlocked.first : CampaignCatalog.stages.first;
  }

  /// 构建并派发无尽安可首波开战事件。
  void _launchEncore({
    required CampaignController controller,
    required CampaignState campaignState,
    required SanctuaryState sanctuaryState,
    required SanctuaryCombatBonus bonus,
  }) {
    final CampaignStageSpec remixStage =
        _resolveActiveRemixStage(campaignState);
    final CombatStageConfig config = controller.buildStageConfig(
      stageId: remixStage.stageId,
      sanctuaryState: sanctuaryState,
      sanctuaryBonus: bonus,
      isEncore: true,
      encoreWave: 1,
    );
    onLaunchStage?.call(
      remixStage,
      config,
      campaignState.practiceTempoScale,
      false,
      true,
      1,
    );
  }

  /// 构建并派发每日谐音试炼开战事件。
  void _launchDailyTrial({
    required CampaignController controller,
    required CampaignState campaignState,
    required SanctuaryState sanctuaryState,
    required SanctuaryCombatBonus bonus,
  }) {
    final CampaignStageSpec dailyStage = campaignState.dailyTrial.stageSpec;
    final CombatStageConfig config = controller.buildStageConfig(
      stageId: dailyStage.stageId,
      sanctuaryState: sanctuaryState,
      sanctuaryBonus: bonus,
      isDailyTrial: true,
    );
    onLaunchStage?.call(
      dailyStage,
      config,
      campaignState.practiceTempoScale,
      true,
      false,
      1,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final KinThemeData theme = KinThemeScope.of(context);
    final CampaignState campaignState = ref.watch(campaignControllerProvider);
    final CampaignController controller =
        ref.read(campaignControllerProvider.notifier);
    final SanctuaryState sanctuaryState =
        ref.watch(sanctuaryControllerProvider);
    final SanctuaryCombatBonus bonus = ref.watch(sanctuaryCombatBonusProvider);
    final CampaignStageSpec activeRemix =
        _resolveActiveRemixStage(campaignState);

    final Widget encoreHero = _EndlessEncoreHeroCard(
      campaignState: campaignState,
      activeRemix: activeRemix,
      onSelectRemixTrack: controller.selectEncoreRemixStage,
      onStartEncore: () => _launchEncore(
        controller: controller,
        campaignState: campaignState,
        sanctuaryState: sanctuaryState,
        bonus: bonus,
      ),
    );

    final Widget dailyCard = _DailyHarmonicTrialCard(
      daily: campaignState.dailyTrial,
      tempoScale: campaignState.practiceTempoScale,
      onPlayDaily: () => _launchDailyTrial(
        controller: controller,
        campaignState: campaignState,
        sanctuaryState: sanctuaryState,
        bonus: bonus,
      ),
    );

    final Widget practiceTools = _PracticeReadinessCard(
      tempoScale: campaignState.practiceTempoScale,
      baseBpm: activeRemix.bpm,
      onTempoChanged: controller.setPracticeTempoScale,
      onOpenCodex: onOpenCodex ?? _noop,
      onOpenCalibration: onOpenCalibration ?? _noop,
    );

    final EdgeInsets scrollPadding = EdgeInsets.fromLTRB(
      theme.spacing.md,
      theme.spacing.sm,
      theme.spacing.md,
      theme.spacing.xl + theme.spacing.sm,
    );

    return ColoredBox(
      color: theme.colors.canvas,
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool isWide = constraints.maxWidth >= _wideBreakpoint;
            if (isWide) {
              return SingleChildScrollView(
                padding: scrollPadding,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      flex: 11,
                      child: encoreHero,
                    ),
                    SizedBox(width: theme.spacing.md),
                    Expanded(
                      flex: 10,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          dailyCard,
                          SizedBox(height: theme.spacing.md),
                          practiceTools,
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }

            return SingleChildScrollView(
              padding: scrollPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  encoreHero,
                  SizedBox(height: theme.spacing.md),
                  dailyCard,
                  SizedBox(height: theme.spacing.md),
                  practiceTools,
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 安可曲库章节色彩映射辅助函数。
Color _encoreActAccentColor(int actNumber) {
  return switch (actNumber) {
    1 => const Color(0xFF34B88A),
    2 => const Color(0xFFE5823D),
    3 => const Color(0xFF28C2E4),
    _ => const Color(0xFF9C7BFF),
  };
}

/// 无尽安可波次挑战主视觉英雄卡片（含零截断生涯指标与策展级 MIDI 原声混音画廊）。
class _EndlessEncoreHeroCard extends StatelessWidget {
  /// 构造无尽安可挑战英雄卡片。
  const _EndlessEncoreHeroCard({
    required this.campaignState,
    required this.activeRemix,
    required this.onSelectRemixTrack,
    required this.onStartEncore,
  });

  /// 当前战役聚合状态。
  final CampaignState campaignState;

  /// 当前选中的混音曲目规格。
  final CampaignStageSpec activeRemix;

  /// 切换混音曲目回调。
  final ValueChanged<String> onSelectRemixTrack;

  /// 启动无尽安可挑战回调。
  final VoidCallback onStartEncore;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final EncoreRunState encore = campaignState.encore;
    final List<CampaignStageSpec> selectableTracks =
        campaignState.unlockedEncoreStages;
    final Color activeActColor = _encoreActAccentColor(activeRemix.actNumber);

    return KinCard(
      elevated: true,
      padding: EdgeInsets.all(theme.spacing.md),
      decorators: const <IKinSurfaceDecorator>[
        GrainAuraDecorator(grainDensity: 34),
        HardBevelDecorator(),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            height: 108.0,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(theme.surface.controlRadius),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF0A1122),
                  borderRadius:
                      BorderRadius.circular(theme.surface.controlRadius),
                  border: Border.all(
                    color: activeActColor.withValues(alpha: 0.62),
                    width: 1.2,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    Image.asset(
                      KinAssetCatalog.biomeBannerForAct(activeRemix.actNumber),
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      filterQuality: FilterQuality.medium,
                      errorBuilder: (
                        BuildContext context,
                        Object error,
                        StackTrace? stackTrace,
                      ) =>
                          const SizedBox.shrink(),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            Color(0x32060B18),
                            Color(0x88060B18),
                            Color(0xF0060B18),
                          ],
                          stops: <double>[0.0, 0.46, 1.0],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        12.0,
                        9.0,
                        12.0,
                        10.0,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Wrap(
                            spacing: 6.0,
                            runSpacing: 4.0,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: const Color(0xDC070C1A),
                                  borderRadius: BorderRadius.circular(
                                    theme.surface.pillRadius,
                                  ),
                                  border: Border.all(
                                    color: const Color(0xFFFAD36B)
                                        .withValues(alpha: 0.72),
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8.5,
                                    vertical: 2.5,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      const KinGlyphIcon(
                                        glyph: KinIconGlyph.musicNote,
                                        size: 12.0,
                                        color: Color(0xFFFAD36B),
                                      ),
                                      const SizedBox(width: 4.5),
                                      Text(
                                        '${activeRemix.act.romanLabel} • ${activeRemix.bpm} BPM',
                                        style:
                                            theme.typography.caption.copyWith(
                                          color: const Color(0xFFFAD36B),
                                          fontSize: 10.2,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (campaignState.astralPackUnlocked)
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: const Color(0xDC070C1A),
                                    borderRadius: BorderRadius.circular(
                                      theme.surface.pillRadius,
                                    ),
                                    border: Border.all(
                                      color: const Color(0xFF6EF5E2)
                                          .withValues(alpha: 0.75),
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8.5,
                                      vertical: 2.5,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        const KinGlyphIcon(
                                          glyph: KinIconGlyph.sparkle,
                                          size: 12.0,
                                          color: Color(0xFF6EF5E2),
                                        ),
                                        const SizedBox(width: 4.5),
                                        Text(
                                          'Astral Pack Active',
                                          style: theme.typography.caption
                                              .copyWith(
                                            color: const Color(0xFF6EF5E2),
                                            fontSize: 10.2,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          Row(
                            children: <Widget>[
                              const KinGlyphIcon(
                                glyph: KinIconGlyph.arena,
                                size: 20.0,
                                color: Color(0xFFF6C655),
                              ),
                              SizedBox(width: theme.spacing.xs),
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'Endless Encore Challenge',
                                    maxLines: 1,
                                    style: theme.typography.headline.copyWith(
                                      color: const Color(0xFFF6F8FF),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8.0),
          Text(
            'Survive escalating multi-wave cadences over any unlocked MIDI track.',
            softWrap: true,
            style: theme.typography.bodySmall.copyWith(
              color: theme.colors.inkSecondary,
            ),
          ),
          SizedBox(height: theme.spacing.sm),
          Row(
            children: <Widget>[
              Expanded(
                child: CampaignStatTile(
                  label: 'Best Wave',
                  value: '${encore.bestWave}',
                  glyph: KinIconGlyph.arena,
                  valueColor: theme.colors.primary,
                ),
              ),
              SizedBox(width: theme.spacing.xs),
              Expanded(
                child: CampaignStatTile(
                  label: 'Best Score',
                  value: '${encore.bestScore}',
                  glyph: KinIconGlyph.sparkle,
                  valueColor: theme.colors.accent,
                ),
              ),
              SizedBox(width: theme.spacing.xs),
              Expanded(
                child: CampaignStatTile(
                  label: 'Max Combo',
                  value: '${encore.bestCombo}',
                  glyph: KinIconGlyph.musicNote,
                  valueColor: theme.colors.success,
                ),
              ),
            ],
          ),
          SizedBox(height: theme.spacing.md),
          Text(
            'Stage Remix Picker (${selectableTracks.length} Unlocked)',
            softWrap: true,
            style: theme.typography.label.copyWith(
              color: theme.colors.inkPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6.0),
          DecoratedBox(
            decoration: BoxDecoration(
              color: activeActColor.withValues(
                alpha: theme.isLight ? 0.12 : 0.16,
              ),
              borderRadius: BorderRadius.circular(theme.surface.pillRadius),
              border: Border.all(
                color: activeActColor.withValues(alpha: 0.58),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 10.0,
                vertical: 5.0,
              ),
              child: Row(
                children: <Widget>[
                  KinGlyphIcon(
                    glyph: KinIconGlyph.musicNote,
                    size: 14.0,
                    color: activeActColor,
                  ),
                  const SizedBox(width: 6.0),
                  Expanded(
                    child: Text(
                      'Cuing ${activeRemix.title} • ${activeRemix.bpm} BPM • ${activeRemix.timeSignature}',
                      softWrap: true,
                      style: theme.typography.caption.copyWith(
                        color: theme.colors.inkPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: theme.spacing.sm),
          for (int i = 0; i < selectableTracks.length; i++) ...<Widget>[
            _RemixTrackOptionRow(
              stage: selectableTracks[i],
              selected: selectableTracks[i].stageId == activeRemix.stageId,
              isAstralBonus:
                  !campaignState.isStageUnlocked(selectableTracks[i].stageId) &&
                      campaignState.astralPackUnlocked,
              onTap: () => onSelectRemixTrack(selectableTracks[i].stageId),
            ),
            if (i < selectableTracks.length - 1)
              SizedBox(height: theme.spacing.xs),
          ],
          SizedBox(height: theme.spacing.md),
          KinButton(
            key: const Key('encore_start_btn'),
            label: 'Start Encore',
            leadingIcon: KinIconGlyph.play,
            expanded: true,
            onPressed: onStartEncore,
          ),
        ],
      ),
    );
  }
}

/// 无尽安可策展级原声混音单条曲目卡片（含幕次声波纹章与首领流光金属边饰，>= 48dp 热区）。
class _RemixTrackOptionRow extends StatelessWidget {
  /// 构造混音台策展级曲目卡片。
  const _RemixTrackOptionRow({
    required this.stage,
    required this.selected,
    required this.isAstralBonus,
    required this.onTap,
  });

  /// 候选关卡规格。
  final CampaignStageSpec stage;

  /// 是否为当前激活混音曲目。
  final bool selected;

  /// 是否通过星穹扩展曲包特权解锁。
  final bool isAstralBonus;

  /// 点击切换该混音曲目的回调。
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final Color actColor = _encoreActAccentColor(stage.actNumber);

    return Semantics(
      button: true,
      selected: selected,
      label: 'Remix Track ${stage.title}, ${stage.bpm} BPM',
      child: GestureDetector(
        key: Key('encore_remix_track_${stage.stageId}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: theme.spacing.minTouchTarget + 8.0,
          ),
          child: CustomPaint(
            painter: _EncoreTrackFramePainter(
              theme: theme,
              actColor: actColor,
              selected: selected,
              isBoss: stage.isBoss,
              radius: theme.surface.controlRadius,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                theme.spacing.sm,
                theme.spacing.xs + 1.0,
                theme.spacing.sm,
                theme.spacing.xs + 1.0,
              ),
              child: Row(
                children: <Widget>[
                  _EncoreWaveformMedallion(
                    stage: stage,
                    actColor: actColor,
                    selected: selected,
                  ),
                  SizedBox(width: theme.spacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          '${stage.formattedIndex}. ${stage.title}',
                          softWrap: true,
                          style: theme.typography.label.copyWith(
                            color: theme.colors.inkPrimary,
                            fontWeight:
                                selected ? FontWeight.w800 : FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2.5),
                        Text(
                          '${stage.act.romanLabel} • ${stage.act.title}',
                          softWrap: true,
                          style: theme.typography.caption.copyWith(
                            color: selected
                                ? actColor
                                : theme.colors.inkSecondary,
                            fontSize: 11.2,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: theme.spacing.xs),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      KinBadge(
                        label: '${stage.bpm} BPM',
                        tone: selected
                            ? KinBadgeTone.primary
                            : (stage.isBoss
                                ? KinBadgeTone.danger
                                : KinBadgeTone.neutral),
                        compact: true,
                      ),
                      if (stage.isBoss || stage.isOddMeter || isAstralBonus) ...<Widget>[
                        const SizedBox(height: 4.0),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            if (isAstralBonus)
                              const KinBadge(
                                label: 'Astral',
                                tone: KinBadgeTone.accent,
                                compact: true,
                              ),
                            if (isAstralBonus &&
                                (stage.isOddMeter || stage.isBoss))
                              const SizedBox(width: 4.0),
                            if (stage.isOddMeter)
                              KinBadge(
                                label: stage.timeSignature,
                                tone: KinBadgeTone.accent,
                                compact: true,
                              ),
                            if (stage.isOddMeter && stage.isBoss)
                              const SizedBox(width: 4.0),
                            if (stage.isBoss)
                              const KinBadge(
                                label: 'BOSS',
                                tone: KinBadgeTone.danger,
                                compact: true,
                              ),
                          ],
                        ),
                      ],
                    ],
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

/// 曲目行左侧幕次配色微型黑胶声波纹章组件（40x40dp）。
class _EncoreWaveformMedallion extends StatelessWidget {
  /// 构造幕次微型声波纹章。
  const _EncoreWaveformMedallion({
    required this.stage,
    required this.actColor,
    required this.selected,
  });

  /// 所属曲目静态规格。
  final CampaignStageSpec stage;

  /// 所属幕次代表色彩。
  final Color actColor;

  /// 当前曲目是否被选中激活。
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    return SizedBox(
      width: 40.0,
      height: 40.0,
      child: CustomPaint(
        painter: _EncoreWaveformMedallionPainter(
          stageIndex: stage.stageIndex,
          bpm: stage.bpm,
          isBoss: stage.isBoss,
          selected: selected,
          actColor: actColor,
          theme: theme,
        ),
      ),
    );
  }
}

/// 绘制黑胶沟槽环、五柱音律频谱及首领皇冠微标的纹章绘制器。
class _EncoreWaveformMedallionPainter extends CustomPainter {
  /// 构造声波纹章绘制器。
  const _EncoreWaveformMedallionPainter({
    required this.stageIndex,
    required this.bpm,
    required this.isBoss,
    required this.selected,
    required this.actColor,
    required this.theme,
  });

  /// 曲目全局序号（1..20）。
  final int stageIndex;

  /// 曲目基准节拍速度。
  final int bpm;

  /// 是否为幕末首领曲目。
  final bool isBoss;

  /// 是否处于当前混音激活态。
  final bool selected;

  /// 所属幕次主色调。
  final Color actColor;

  /// 当前生效的双极主题数据包。
  final KinThemeData theme;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width * 0.5, size.height * 0.5);
    final double r = math.min(size.width, size.height) * 0.48;
    final Color rimColor = isBoss
        ? theme.colors.danger
        : (selected ? theme.colors.primary : actColor);

    // 纹章渐变发光圆盘底
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            actColor.withValues(alpha: selected ? 0.34 : 0.20),
            theme.colors.canvas,
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );

    // 唱片同心声纹细环
    canvas.drawCircle(
      c,
      r * 0.74,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = actColor.withValues(alpha: 0.32),
    );

    // 外圈金属描边
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected || isBoss ? 1.9 : 1.3
        ..color = rimColor,
    );

    // 5 根根据曲目 BPM 与序号确定性派生的声波频谱柱
    final Color barColor = selected
        ? theme.colors.primary
        : (isBoss ? theme.colors.danger : actColor);
    const List<double> baseProfile = <double>[0.36, 0.68, 0.92, 0.60, 0.42];
    for (int b = 0; b < 5; b++) {
      final double phase = ((stageIndex * 3 + b * 2 + (bpm ~/ 8)) % 5) * 0.08;
      final double normH = (baseProfile[b] + phase).clamp(0.30, 0.96);
      final double barH = r * 1.05 * normH;
      final double bx = c.dx + (b - 2) * 3.8;
      final double topY = (isBoss ? c.dy + 2.0 : c.dy) - barH * 0.5;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(bx - 1.2, topY, 2.4, barH),
          const Radius.circular(1.2),
        ),
        Paint()..color = barColor,
      );
    }

    // 首领曲目顶部叠加皇冠徽记
    if (isBoss) {
      final Offset crownCenter = Offset(c.dx, c.dy - r * 0.54);
      final Path crown = Path()
        ..moveTo(crownCenter.dx - 5.0, crownCenter.dy + 2.5)
        ..lineTo(crownCenter.dx - 5.6, crownCenter.dy - 1.8)
        ..lineTo(crownCenter.dx - 2.0, crownCenter.dy + 0.4)
        ..lineTo(crownCenter.dx, crownCenter.dy - 3.0)
        ..lineTo(crownCenter.dx + 2.0, crownCenter.dy + 0.4)
        ..lineTo(crownCenter.dx + 5.6, crownCenter.dy - 1.8)
        ..lineTo(crownCenter.dx + 5.0, crownCenter.dy + 2.5)
        ..close();
      canvas.drawPath(crown, Paint()..color = theme.colors.primary);
    }
  }

  @override
  bool shouldRepaint(_EncoreWaveformMedallionPainter oldDelegate) {
    return oldDelegate.stageIndex != stageIndex ||
        oldDelegate.selected != selected ||
        oldDelegate.isBoss != isBoss ||
        oldDelegate.actColor != actColor ||
        oldDelegate.theme != theme;
  }
}

/// 混音曲目卡片背景、章节色带与首领双色金属流光边框绘制器。
class _EncoreTrackFramePainter extends CustomPainter {
  /// 构造混音曲目卡片画框绘制器。
  const _EncoreTrackFramePainter({
    required this.theme,
    required this.actColor,
    required this.selected,
    required this.isBoss,
    required this.radius,
  });

  /// 当前生效的双极主题数据包。
  final KinThemeData theme;

  /// 曲目所属章节代表色彩。
  final Color actColor;

  /// 是否为当前激活曲目。
  final bool selected;

  /// 是否为幕末首领曲目（启用流光金红边框与四角铆钉）。
  final bool isBoss;

  /// 圆角半径。
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Rect full = Offset.zero & size;
    final RRect rrect = RRect.fromRectAndRadius(full, Radius.circular(radius));

    // 基础底色与幕次左侧微光渐晕
    canvas.save();
    canvas.clipRRect(rrect);
    canvas.drawRect(
      full,
      Paint()
        ..color = selected ? theme.colors.surfaceElevated : theme.colors.canvas,
    );
    canvas.drawRect(
      full,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: <Color>[
            actColor.withValues(alpha: selected ? 0.20 : 0.10),
            actColor.withValues(alpha: 0.0),
          ],
          stops: const <double>[0.0, 0.46],
        ).createShader(full),
    );

    // 首领斜向金红微光掠影与左侧幕次色带
    if (isBoss) {
      canvas.drawRect(
        full,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              theme.colors.danger.withValues(alpha: 0.14),
              theme.colors.primary.withValues(alpha: 0.08),
              theme.colors.danger.withValues(alpha: 0.0),
            ],
          ).createShader(full),
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(0.0, 0.0, 3.5, size.height),
      Paint()..color = isBoss ? theme.colors.danger : actColor,
    );
    canvas.restore();

    // 边框：仅选中条目高亮璀璨鎏金主边框；未选中首领曲目采用绯红微光边以避免与高亮态混淆
    if (isBoss) {
      final Paint shimmerBorder = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 2.4 : 1.5
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: selected
              ? <Color>[
                  theme.colors.primary,
                  theme.colors.accent,
                  theme.colors.primary,
                ]
              : <Color>[
                  theme.colors.danger.withValues(alpha: 0.85),
                  actColor.withValues(alpha: 0.65),
                  theme.colors.danger.withValues(alpha: 0.85),
                ],
        ).createShader(full);
      canvas.drawRRect(rrect.deflate(0.8), shimmerBorder);

      // 四角微型菱形金属铆钉装饰
      final Paint rivetPaint = Paint()
        ..color = selected ? theme.colors.primary : theme.colors.danger;
      for (final Offset corner in <Offset>[
        const Offset(6.5, 6.5),
        Offset(size.width - 6.5, 6.5),
        Offset(6.5, size.height - 6.5),
        Offset(size.width - 6.5, size.height - 6.5),
      ]) {
        canvas.drawCircle(corner, 1.5, rivetPaint);
      }
    } else {
      canvas.drawRRect(
        rrect.deflate(0.6),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = selected
              ? theme.surface.strongStrokeWidth
              : theme.surface.strokeWidth
          ..color = selected
              ? theme.colors.primary
              : actColor.withValues(alpha: 0.36),
      );
    }
  }

  @override
  bool shouldRepaint(_EncoreTrackFramePainter oldDelegate) {
    return oldDelegate.selected != selected ||
        oldDelegate.isBoss != isBoss ||
        oldDelegate.actColor != actColor ||
        oldDelegate.theme != theme;
  }
}

/// 每日谐音试炼（Daily Harmonic Trial）确定性曲目与碎片悬赏卡片。
class _DailyHarmonicTrialCard extends StatelessWidget {
  /// 构造每日谐音试炼详情卡片。
  const _DailyHarmonicTrialCard({
    required this.daily,
    required this.tempoScale,
    required this.onPlayDaily,
  });

  /// 当日谐音试炼规格。
  final DailyHarmonicTrialSpec daily;

  /// 当前练习倍速。
  final double tempoScale;

  /// 点击启动每日谐音试炼的回调。
  final VoidCallback onPlayDaily;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final CampaignStageSpec stage = daily.stageSpec;
    final Color actAccent = _encoreActAccentColor(stage.actNumber);
    final Color rewardInk = daily.completedToday
        ? const Color(0xFF70F5B8)
        : const Color(0xFFFAD36B);

    return KinCard(
      padding: EdgeInsets.all(theme.spacing.md),
      decorators: const <IKinSurfaceDecorator>[
        HardBevelDecorator(),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            height: 76.0,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(theme.surface.controlRadius),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF0A1122),
                  borderRadius:
                      BorderRadius.circular(theme.surface.controlRadius),
                  border: Border.all(
                    color: actAccent.withValues(alpha: 0.58),
                    width: 1.15,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    Image.asset(
                      KinAssetCatalog.biomeBannerForAct(stage.actNumber),
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      filterQuality: FilterQuality.medium,
                      errorBuilder: (
                        BuildContext context,
                        Object error,
                        StackTrace? stackTrace,
                      ) =>
                          const SizedBox.shrink(),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            Color(0x36060B18),
                            Color(0x8F060B18),
                            Color(0xEE060B18),
                          ],
                          stops: <double>[0.0, 0.48, 1.0],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11.0,
                        vertical: 7.5,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: const Color(0xD8070C1A),
                              borderRadius: BorderRadius.circular(
                                theme.surface.pillRadius,
                              ),
                              border: Border.all(
                                color: rewardInk.withValues(alpha: 0.72),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8.0,
                                vertical: 2.0,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  KinGlyphIcon(
                                    glyph: daily.completedToday
                                        ? KinIconGlyph.check
                                        : KinIconGlyph.sparkle,
                                    size: 12.0,
                                    color: rewardInk,
                                  ),
                                  const SizedBox(width: 4.5),
                                  Text(
                                    daily.completedToday
                                        ? 'Bonus Shards Claimed'
                                        : '+${daily.bonusShards} Bonus Shards',
                                    style: theme.typography.caption.copyWith(
                                      color: rewardInk,
                                      fontSize: 10.2,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Row(
                            children: <Widget>[
                              const KinGlyphIcon(
                                glyph: KinIconGlyph.sun,
                                size: 17.5,
                                color: Color(0xFFF6C655),
                              ),
                              SizedBox(width: theme.spacing.xs),
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'Daily Harmonic Trial',
                                    maxLines: 1,
                                    style: theme.typography.title.copyWith(
                                      color: const Color(0xFFF6F8FF),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: theme.spacing.xs),
          Wrap(
            spacing: 6.0,
            runSpacing: 4.0,
            children: <Widget>[
              KinBadge(
                label:
                    '${stage.title} (${(stage.bpm * tempoScale).round()} BPM)',
                icon: KinIconGlyph.musicNote,
                tone: KinBadgeTone.accent,
                compact: true,
              ),
              KinBadge(
                label: 'Target ${daily.targetScore}',
                tone: KinBadgeTone.neutral,
                compact: true,
              ),
              KinBadge(
                label: 'Date ${daily.dateKey}',
                tone: KinBadgeTone.neutral,
                compact: true,
              ),
            ],
          ),
          SizedBox(height: theme.spacing.xs),
          DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colors.canvas,
              borderRadius: BorderRadius.circular(theme.surface.controlRadius),
              border: Border.all(
                color: theme.colors.borderSubtle,
                width: theme.surface.strokeWidth,
              ),
            ),
            child: Padding(
              padding: EdgeInsets.all(theme.spacing.xs + 2.0),
              child: Text(
                daily.modifierTitle,
                softWrap: true,
                style: theme.typography.bodySmall.copyWith(
                  color: theme.colors.inkSecondary,
                ),
              ),
            ),
          ),
          SizedBox(height: theme.spacing.sm),
          KinButton(
            key: const Key('encore_play_daily_trial_btn'),
            label: 'Play Daily Trial',
            leadingIcon: KinIconGlyph.sun,
            variant: daily.completedToday
                ? KinButtonVariant.secondary
                : KinButtonVariant.primary,
            expanded: true,
            onPressed: onPlayDaily,
          ),
        ],
      ),
    );
  }
}

/// 战备工具与曲速校准卡片（Practice Speed + Field Codex + Latency Calibration Lab）。
class _PracticeReadinessCard extends StatelessWidget {
  /// 构造战备工具与曲速校准卡片。
  const _PracticeReadinessCard({
    required this.tempoScale,
    required this.baseBpm,
    required this.onTempoChanged,
    required this.onOpenCodex,
    required this.onOpenCalibration,
  });

  /// 当前练习曲速倍率。
  final double tempoScale;

  /// 当前混音曲目基准 BPM。
  final int baseBpm;

  /// 调节练习曲速回调。
  final ValueChanged<double> onTempoChanged;

  /// 打开战场图鉴回调。
  final VoidCallback onOpenCodex;

  /// 打开声画延迟校准室回调。
  final VoidCallback onOpenCalibration;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);

    return KinCard(
      padding: EdgeInsets.all(theme.spacing.md),
      decorators: const <IKinSurfaceDecorator>[
        HardBevelDecorator(),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              KinGlyphIcon(
                glyph: KinIconGlyph.settings,
                size: 18.0,
                color: theme.colors.accent,
              ),
              SizedBox(width: theme.spacing.xs),
              Expanded(
                child: Text(
                  'Practice & Readiness Tools',
                  softWrap: true,
                  style: theme.typography.title.copyWith(
                    color: theme.colors.inkPrimary,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: theme.spacing.sm),
          CampaignTempoLabControl(
            tempoScale: tempoScale,
            baseBpm: baseBpm,
            sliderKey: const Key('encore_practice_tempo_slider'),
            onTempoChanged: onTempoChanged,
          ),
          SizedBox(height: theme.spacing.md),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final Widget codexBtn = KinButton(
                key: const Key('encore_open_codex_btn'),
                label: 'Open Field Codex',
                leadingIcon: KinIconGlyph.info,
                variant: KinButtonVariant.secondary,
                compact: true,
                expanded: true,
                onPressed: onOpenCodex,
              );
              final Widget calibrationBtn = KinButton(
                key: const Key('encore_open_calibration_btn'),
                label: 'Latency Calibration Lab',
                leadingIcon: KinIconGlyph.settings,
                variant: KinButtonVariant.secondary,
                compact: true,
                expanded: true,
                onPressed: onOpenCalibration,
              );

              if (constraints.maxWidth >= 430.0) {
                return Row(
                  children: <Widget>[
                    Expanded(child: codexBtn),
                    SizedBox(width: theme.spacing.xs),
                    Expanded(child: calibrationBtn),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  codexBtn,
                  SizedBox(height: theme.spacing.xs),
                  calibrationBtn,
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

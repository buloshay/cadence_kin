import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../design_system/design_system.dart';
import '../../combat/combat.dart';
import '../../sanctuary/sanctuary.dart';
import '../domain/campaign_controller.dart';
import '../domain/campaign_models.dart';
import 'campaign_tempo_lab_control.dart';

/// 四幕星图战役主界面（4-Act Constellation Atlas & Pre-Stage Practice Lab）。
///
/// 【职责说明】呈现总星数与零截断每日谐音试炼快捷入口、四幕切换器、沉浸式生态星图画布（Act Biome Map）、20 首真实 MIDI 关卡节点卡片，
/// 以及响应式战前配装与 0.75x..1.15x 变速练习室（平板双栏等高饱满并排，手机底部渐变消隐常驻抽屉 + 可展开半屏 `KinModalSheet`）。
/// 【设计模式】响应式主从复合视图（Responsive Master-Detail View）与观察者状态绑定（Riverpod Consumer）。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）与迪米特法则（LoD），顶部遵循 `SafeArea(bottom: false)` 防状态栏遮挡且全部触控热区 >= 48x48dp。
class CampaignAtlasScreen extends ConsumerStatefulWidget {
  /// 构造四幕星图战役主界面。
  const CampaignAtlasScreen({
    this.onLaunchStage,
    this.initialPracticeSheetOpen = false,
    super.key,
  });

  /// 玩家点击开战或每日试炼入口时的关卡启动回调。
  final CampaignLaunchStageCallback? onLaunchStage;

  /// 窄屏模式下是否在初始帧默认展开半屏战前准备 `KinModalSheet`（便于测试与深链直达）。
  final bool initialPracticeSheetOpen;

  @override
  ConsumerState<CampaignAtlasScreen> createState() =>
      _CampaignAtlasScreenState();
}

/// `CampaignAtlasScreen` 内部响应式抽屉状态管理类。
class _CampaignAtlasScreenState extends ConsumerState<CampaignAtlasScreen> {
  /// 平板与宽屏双栏并排断点阈值（760dp，完整覆盖 820x1180 iPad 与 >=840dp 横屏桌面）。
  static const double _wideSplitBreakpoint = 760.0;

  /// 窄屏模式下是否展开了半屏战前准备 `KinModalSheet`。
  late bool _isMobilePracticeSheetOpen;

  @override
  void initState() {
    super.initState();
    _isMobilePracticeSheetOpen = widget.initialPracticeSheetOpen;
  }

  /// 触发当前聚焦主线关卡的战斗启动回调。
  void _handleLaunchSelectedStage({
    required CampaignController controller,
    required CampaignState campaignState,
    required SanctuaryState sanctuaryState,
    required SanctuaryCombatBonus bonus,
  }) {
    final CampaignStageSpec stage = campaignState.selectedStage;
    if (!campaignState.isStageUnlocked(stage.stageId)) {
      return;
    }
    final CombatStageConfig config = controller.buildStageConfig(
      stageId: stage.stageId,
      sanctuaryState: sanctuaryState,
      sanctuaryBonus: bonus,
    );
    if (_isMobilePracticeSheetOpen) {
      setState(() {
        _isMobilePracticeSheetOpen = false;
      });
    }
    widget.onLaunchStage?.call(
      stage,
      config,
      campaignState.practiceTempoScale,
      false,
      false,
      1,
    );
  }

  /// 触发顶部每日谐音试炼胶囊的快捷开战回调。
  void _handleLaunchDailyTrial({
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
    widget.onLaunchStage?.call(
      dailyStage,
      config,
      campaignState.practiceTempoScale,
      true,
      false,
      1,
    );
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final CampaignState campaignState = ref.watch(campaignControllerProvider);
    final CampaignController controller =
        ref.read(campaignControllerProvider.notifier);
    final SanctuaryState sanctuaryState =
        ref.watch(sanctuaryControllerProvider);
    final SanctuaryCombatBonus bonus = ref.watch(sanctuaryCombatBonusProvider);
    final CampaignAct currentAct =
        CampaignAct.fromNumber(campaignState.selectedAct);
    final List<CampaignStageSpec> actStages =
        CampaignCatalog.stagesForAct(currentAct.actNumber);

    return ColoredBox(
      color: theme.colors.canvas,
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool isWide = constraints.maxWidth >= _wideSplitBreakpoint;
            if (isWide) {
              return Padding(
                padding: EdgeInsets.fromLTRB(
                  theme.spacing.md,
                  theme.spacing.sm,
                  theme.spacing.md,
                  theme.spacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _AtlasSummaryHeader(
                      campaignState: campaignState,
                      bonus: bonus,
                      onTapDailyTrial: () => _handleLaunchDailyTrial(
                        controller: controller,
                        campaignState: campaignState,
                        sanctuaryState: sanctuaryState,
                        bonus: bonus,
                      ),
                    ),
                    SizedBox(height: theme.spacing.md),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (
                          BuildContext context,
                          BoxConstraints paneConstraints,
                        ) {
                          final double paneHeight =
                              paneConstraints.maxHeight.isFinite
                                  ? paneConstraints.maxHeight
                                  : 640.0;
                          final double wideCanvasHeight =
                              (paneHeight - 486.0).clamp(168.0, 248.0);

                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Expanded(
                                flex: 11,
                                child: SingleChildScrollView(
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minHeight: paneHeight,
                                    ),
                                    child: _ActConstellationSection(
                                      act: currentAct,
                                      actStages: actStages,
                                      campaignState: campaignState,
                                      canvasHeight: wideCanvasHeight,
                                      fillVerticalHeight: true,
                                      onSelectAct: controller.selectAct,
                                      onSelectStage: controller.selectStage,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(width: theme.spacing.md),
                              Expanded(
                                flex: 10,
                                child: SingleChildScrollView(
                                  child: _PreStagePracticeLabPanel(
                                    campaignState: campaignState,
                                    bonus: bonus,
                                    includeBattleButton: true,
                                    assignBattleButtonKey: true,
                                    minPanelHeight: paneHeight,
                                    onTempoChanged:
                                        controller.setPracticeTempoScale,
                                    onLaunchBattle: () =>
                                        _handleLaunchSelectedStage(
                                      controller: controller,
                                      campaignState: campaignState,
                                      sanctuaryState: sanctuaryState,
                                      bonus: bonus,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              );
            }

            return Stack(
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(
                      child: Stack(
                        children: <Widget>[
                          Positioned.fill(
                            child: SingleChildScrollView(
                              padding: EdgeInsets.fromLTRB(
                                theme.spacing.md,
                                theme.spacing.xs,
                                theme.spacing.md,
                                theme.spacing.xl,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  _AtlasSummaryHeader(
                                    campaignState: campaignState,
                                    bonus: bonus,
                                    onTapDailyTrial: () =>
                                        _handleLaunchDailyTrial(
                                      controller: controller,
                                      campaignState: campaignState,
                                      sanctuaryState: sanctuaryState,
                                      bonus: bonus,
                                    ),
                                  ),
                                  SizedBox(height: theme.spacing.sm),
                                  _ActConstellationSection(
                                    act: currentAct,
                                    actStages: actStages,
                                    campaignState: campaignState,
                                    canvasHeight: 148.0,
                                    fillVerticalHeight: false,
                                    onSelectAct: controller.selectAct,
                                    onSelectStage: controller.selectStage,
                                  ),
                                  if (!_isMobilePracticeSheetOpen) ...<Widget>[
                                    SizedBox(height: theme.spacing.md),
                                    _PreStagePracticeLabPanel(
                                      campaignState: campaignState,
                                      bonus: bonus,
                                      includeBattleButton: false,
                                      assignBattleButtonKey: false,
                                      onTempoChanged:
                                          controller.setPracticeTempoScale,
                                      onLaunchBattle: () =>
                                          _handleLaunchSelectedStage(
                                        controller: controller,
                                        campaignState: campaignState,
                                        sanctuaryState: sanctuaryState,
                                        bonus: bonus,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 0.0,
                            right: 0.0,
                            bottom: 0.0,
                            height: 24.0,
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: <Color>[
                                      theme.colors.canvas
                                          .withValues(alpha: 0.0),
                                      theme.colors.canvas
                                          .withValues(alpha: 0.94),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _MobilePinnedLaunchDock(
                      campaignState: campaignState,
                      assignBattleButtonKey: !_isMobilePracticeSheetOpen,
                      onOpenPracticeSheet: () {
                        setState(() {
                          _isMobilePracticeSheetOpen = true;
                        });
                      },
                      onLaunchBattle: () => _handleLaunchSelectedStage(
                        controller: controller,
                        campaignState: campaignState,
                        sanctuaryState: sanctuaryState,
                        bonus: bonus,
                      ),
                    ),
                  ],
                ),
                if (_isMobilePracticeSheetOpen)
                  KinModalSheet(
                    key: const Key('campaign_mobile_practice_sheet'),
                    title:
                        'Stage ${campaignState.selectedStage.formattedIndex}: ${campaignState.selectedStage.title}',
                    subtitle: 'Pre-Stage Loadout & Practice Speed Lab',
                    presentation: KinModalPresentation.bottomSheet,
                    onClose: () {
                      setState(() {
                        _isMobilePracticeSheetOpen = false;
                      });
                    },
                    footer: _BattleActionButton(
                      campaignState: campaignState,
                      assignKey: true,
                      onLaunchBattle: () => _handleLaunchSelectedStage(
                        controller: controller,
                        campaignState: campaignState,
                        sanctuaryState: sanctuaryState,
                        bonus: bonus,
                      ),
                    ),
                    child: _PreStagePracticeLabPanel(
                      campaignState: campaignState,
                      bonus: bonus,
                      includeBattleButton: false,
                      assignBattleButtonKey: false,
                      embeddedInModal: true,
                      onTempoChanged: controller.setPracticeTempoScale,
                      onLaunchBattle: () => _handleLaunchSelectedStage(
                        controller: controller,
                        campaignState: campaignState,
                        sanctuaryState: sanctuaryState,
                        bonus: bonus,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 四幕生态色彩与视觉主题解析工具。
class _ActBiomePalette {
  /// 构造指定章节的生态调色板。
  const _ActBiomePalette({
    required this.primaryTint,
    required this.secondaryTint,
    required this.biomeTag,
  });

  /// 章节主星云与节点强调色。
  final Color primaryTint;

  /// 章节辅星云与剪影辉光色。
  final Color secondaryTint;

  /// 章节环境特征英文微标。
  final String biomeTag;

  /// 根据幕次编号（1..4）返回对应的生态调色板。
  static _ActBiomePalette forAct(int actNumber, KinThemeData theme) {
    return switch (actNumber) {
      1 => _ActBiomePalette(
          primaryTint: const Color(0xFF34B88A),
          secondaryTint: theme.colors.primary,
          biomeTag: 'ACOUSTIC GLADE • 96–108 BPM',
        ),
      2 => const _ActBiomePalette(
          primaryTint: Color(0xFFE5823D),
          secondaryTint: Color(0xFFF2BE5C),
          biomeTag: 'BRASS FOUNDRY • 112–124 BPM',
        ),
      3 => const _ActBiomePalette(
          primaryTint: Color(0xFF28C2E4),
          secondaryTint: Color(0xFF5A8BFF),
          biomeTag: 'ABYSSAL REEF • 128–142 BPM',
        ),
      _ => _ActBiomePalette(
          primaryTint: const Color(0xFF9C7BFF),
          secondaryTint: theme.colors.primary,
          biomeTag: 'ASTRAL HALL • 146–164 BPM',
        ),
    };
  }
}

/// 统一的战前主开战按钮组件（根据关卡解锁状态自动切换激活与锁定形态）。
class _BattleActionButton extends StatelessWidget {
  /// 构造战前主开战按钮组件。
  const _BattleActionButton({
    required this.campaignState,
    required this.assignKey,
    required this.onLaunchBattle,
  });

  /// 当前战役聚合状态。
  final CampaignState campaignState;

  /// 是否绑定全局测试定位键 `campaign_launch_battle_btn`。
  final bool assignKey;

  /// 点击开战回调。
  final VoidCallback onLaunchBattle;

  @override
  Widget build(BuildContext context) {
    final CampaignStageSpec stage = campaignState.selectedStage;
    final bool unlocked = campaignState.isStageUnlocked(stage.stageId);
    return KinButton(
      key: assignKey ? const Key('campaign_launch_battle_btn') : null,
      label: unlocked ? 'Battle' : 'Locked',
      leadingIcon: unlocked ? KinIconGlyph.play : KinIconGlyph.shield,
      variant:
          unlocked ? KinButtonVariant.primary : KinButtonVariant.secondary,
      expanded: true,
      enabled: unlocked,
      semanticLabel: unlocked
          ? 'Launch Battle for ${stage.title}'
          : '${stage.title} is locked',
      onPressed: unlocked ? onLaunchBattle : null,
    );
  }
}

/// 星图顶部总览横幅（展示 60 星总进度、出战灵宠共鸣摘要与零截断双行自适应每日谐音试炼胶囊）。
class _AtlasSummaryHeader extends StatelessWidget {
  /// 构造星图顶部总览横幅。
  const _AtlasSummaryHeader({
    required this.campaignState,
    required this.bonus,
    required this.onTapDailyTrial,
  });

  /// 当前战役聚合状态。
  final CampaignState campaignState;

  /// 当前出战灵宠与庇护所套装共鸣快照。
  final SanctuaryCombatBonus bonus;

  /// 点击每日谐音试炼胶囊时的启动回调。
  final VoidCallback onTapDailyTrial;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final DailyHarmonicTrialSpec daily = campaignState.dailyTrial;
    final CampaignStageSpec dailyStage = daily.stageSpec;
    final int synergyCount = bonus.activeSetSynergyKeys.length;
    final String synergySummary = synergyCount > 0
        ? '$synergyCount Active Set ${synergyCount == 1 ? 'Synergy' : 'Synergies'}'
        : 'Base Harmony';

    return KinCard(
      padding: EdgeInsets.all(theme.spacing.sm),
      decorators: const <IKinSurfaceDecorator>[
        GrainAuraDecorator(grainDensity: 28),
        HardBevelDecorator(),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              KinGlyphIcon(
                glyph: KinIconGlyph.campaign,
                size: 20.0,
                color: theme.colors.primary,
              ),
              SizedBox(width: theme.spacing.xs),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Constellation Atlas',
                      maxLines: 1,
                      style: theme.typography.title.copyWith(
                        color: theme.colors.inkPrimary,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(width: theme.spacing.xs),
              KinBadge(
                label:
                    '${campaignState.totalStarsEarned} / ${campaignState.maxPossibleStars} Stars',
                icon: KinIconGlyph.sparkle,
                tone: KinBadgeTone.primary,
              ),
            ],
          ),
          SizedBox(height: theme.spacing.xs),
          Wrap(
            spacing: theme.spacing.xs,
            runSpacing: theme.spacing.xxs,
            children: <Widget>[
              KinBadge(
                label:
                    '${bonus.activeSpecies.displayName} Lv.${bonus.companionLevel} (${bonus.evolutionTier.displayName})',
                icon: KinIconGlyph.heart,
                tone: KinBadgeTone.accent,
                compact: true,
              ),
              KinBadge(
                label: synergySummary,
                icon: KinIconGlyph.sparkle,
                tone: synergyCount > 0
                    ? KinBadgeTone.success
                    : KinBadgeTone.neutral,
                compact: true,
              ),
              KinBadge(
                label: '${campaignState.clearedStageCount} / 20 Cleared',
                icon: KinIconGlyph.check,
                tone: KinBadgeTone.neutral,
                compact: true,
              ),
            ],
          ),
          SizedBox(height: theme.spacing.xs),
          Semantics(
            button: true,
            label: 'Daily Harmonic Trial: ${dailyStage.title}',
            child: GestureDetector(
              key: const Key('campaign_daily_trial_pill'),
              behavior: HitTestBehavior.opaque,
              onTap: onTapDailyTrial,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: theme.spacing.minTouchTarget,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colors.surfaceElevated,
                    borderRadius:
                        BorderRadius.circular(theme.surface.controlRadius),
                    border: Border.all(
                      color: daily.completedToday
                          ? theme.colors.success
                          : theme.colors.accent,
                      width: theme.surface.strokeWidth,
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: theme.spacing.sm,
                      vertical: theme.spacing.xs + 1.0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: <Widget>[
                            KinGlyphIcon(
                              glyph: daily.completedToday
                                  ? KinIconGlyph.check
                                  : KinIconGlyph.sun,
                              size: 18.0,
                              color: daily.completedToday
                                  ? theme.colors.success
                                  : theme.colors.primary,
                            ),
                            SizedBox(width: theme.spacing.xs),
                            Expanded(
                              child: Text(
                                'Daily Trial: ${dailyStage.title} (${dailyStage.bpm} BPM)',
                                softWrap: true,
                                style: theme.typography.label.copyWith(
                                  color: theme.colors.inkPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            SizedBox(width: theme.spacing.xs),
                            KinBadge(
                              label: daily.completedToday ? 'Replay' : 'Play',
                              tone: daily.completedToday
                                  ? KinBadgeTone.success
                                  : KinBadgeTone.accent,
                              compact: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4.0),
                        Text(
                          daily.completedToday
                              ? 'Bonus +${daily.bonusShards} Shards Claimed Today'
                              : '+${daily.bonusShards} Bonus Shards • ${daily.modifierTitle}',
                          softWrap: true,
                          style: theme.typography.caption.copyWith(
                            color: theme.colors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 幕次分段切换器、生态星图画布与五首关卡节点列表组合区块。
class _ActConstellationSection extends StatelessWidget {
  /// 构造幕次与星图轨迹区块。
  const _ActConstellationSection({
    required this.act,
    required this.actStages,
    required this.campaignState,
    required this.canvasHeight,
    required this.fillVerticalHeight,
    required this.onSelectAct,
    required this.onSelectStage,
  });

  /// 当前激活的章节枚举。
  final CampaignAct act;

  /// 当前章节包含的 5 首关卡规格列表。
  final List<CampaignStageSpec> actStages;

  /// 当前战役聚合状态。
  final CampaignState campaignState;

  /// 生态星图画布高度。
  final double canvasHeight;

  /// 宽屏双栏下是否均匀延展底部留白使左右双栏底边对齐。
  final bool fillVerticalHeight;

  /// 切换章节回调。
  final ValueChanged<int> onSelectAct;

  /// 选择关卡节点回调。
  final ValueChanged<String> onSelectStage;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final int actStars = campaignState.starsForAct(act.actNumber);
    int actCleared = 0;
    for (final CampaignStageSpec s in actStages) {
      if (campaignState.recordFor(s.stageId).cleared) {
        actCleared += 1;
      }
    }
    final _ActBiomePalette biome = _ActBiomePalette.forAct(
      act.actNumber,
      theme,
    );

    final Widget stageCardsColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < actStages.length; i++) ...<Widget>[
          _StageNodeCard(
            stage: actStages[i],
            record: campaignState.recordFor(actStages[i].stageId),
            selected:
                campaignState.selectedStage.stageId == actStages[i].stageId,
            biomeColor: biome.primaryTint,
            onTap: () => onSelectStage(actStages[i].stageId),
          ),
          if (i < actStages.length - 1)
            SizedBox(
              height: fillVerticalHeight
                  ? theme.spacing.xs + 2.0
                  : theme.spacing.xs,
            ),
        ],
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: fillVerticalHeight
          ? MainAxisAlignment.spaceBetween
          : MainAxisAlignment.start,
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            KinSegmentedBar(
              key: const Key('campaign_act_selector'),
              segments: const <String>['Act I', 'Act II', 'Act III', 'Act IV'],
              selectedIndex: act.actNumber - 1,
              onSelected: (int idx) => onSelectAct(idx + 1),
            ),
            SizedBox(height: theme.spacing.sm),
            KinCard(
              padding: EdgeInsets.all(theme.spacing.sm),
              decorators: <IKinSurfaceDecorator>[
                HardBevelDecorator(
                  borderColor: biome.primaryTint.withValues(alpha: 0.65),
                ),
              ],
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '${act.romanLabel} — ${act.title}',
                          softWrap: true,
                          style: theme.typography.title.copyWith(
                            color: theme.colors.inkPrimary,
                          ),
                        ),
                      ),
                      SizedBox(width: theme.spacing.xs),
                      KinBadge(
                        label: '$actStars / 15 Stars',
                        tone: actStars >= 15
                            ? KinBadgeTone.success
                            : KinBadgeTone.primary,
                        compact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3.0),
                  Text(
                    act.description,
                    softWrap: true,
                    style: theme.typography.bodySmall.copyWith(
                      color: theme.colors.inkSecondary,
                    ),
                  ),
                  SizedBox(height: theme.spacing.sm),
                  _ConstellationPathCanvas(
                    act: act,
                    stages: actStages,
                    campaignState: campaignState,
                    height: canvasHeight,
                    onSelectStage: onSelectStage,
                  ),
                ],
              ),
            ),
            SizedBox(height: theme.spacing.sm),
            stageCardsColumn,
          ],
        ),
        if (fillVerticalHeight) ...<Widget>[
          SizedBox(height: theme.spacing.sm),
          DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colors.surface,
              borderRadius: BorderRadius.circular(theme.surface.controlRadius),
              border: Border.all(
                color: biome.primaryTint.withValues(alpha: 0.45),
                width: theme.surface.strokeWidth,
              ),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: theme.spacing.sm,
                vertical: theme.spacing.xs + 2.0,
              ),
              child: Row(
                children: <Widget>[
                  KinGlyphIcon(
                    glyph: KinIconGlyph.sparkle,
                    size: 15.0,
                    color: biome.primaryTint,
                  ),
                  SizedBox(width: theme.spacing.xs),
                  Expanded(
                    child: Text(
                      '${act.romanLabel} Biome Progress: $actCleared / 5 Stages Cleared • ${actStages.last.title} Finale',
                      softWrap: true,
                      style: theme.typography.caption.copyWith(
                        color: theme.colors.inkSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// 当前幕次沉浸式生态星图画布（含分层星云、幕次剪影、辉光星轨、编号节点与加冕首领徽章）。
class _ConstellationPathCanvas extends StatelessWidget {
  /// 构造五节点生态星图画布。
  const _ConstellationPathCanvas({
    required this.act,
    required this.stages,
    required this.campaignState,
    required this.height,
    required this.onSelectStage,
  });

  /// 当前所属幕次。
  final CampaignAct act;

  /// 当前幕次的 5 首关卡列表。
  final List<CampaignStageSpec> stages;

  /// 当前战役聚合状态。
  final CampaignState campaignState;

  /// 画布逻辑高度。
  final double height;

  /// 点击星芒节点时的聚焦回调。
  final ValueChanged<String> onSelectStage;

  /// 计算指定节点（0..4）在画布内的归一化中心坐标。
  static Offset normalizedNodePoint(int index, int count) {
    if (count <= 1) {
      return const Offset(0.5, 0.5);
    }
    final double t = index / (count - 1);
    final double x = 0.11 + t * 0.78;
    const List<double> arcY = <double>[0.70, 0.36, 0.66, 0.32, 0.48];
    final double y = arcY[index % arcY.length];
    return Offset(x, y);
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final _ActBiomePalette biome = _ActBiomePalette.forAct(
      act.actNumber,
      theme,
    );

    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width =
              constraints.maxWidth.isFinite ? constraints.maxWidth : 320.0;

          return ClipRRect(
            borderRadius: BorderRadius.circular(theme.surface.controlRadius),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colors.canvas,
                borderRadius:
                    BorderRadius.circular(theme.surface.controlRadius),
                border: Border.all(
                  color: biome.primaryTint.withValues(alpha: 0.48),
                  width: theme.surface.strokeWidth,
                ),
              ),
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: Image.asset(
                      KinAssetCatalog.biomeBannerForAct(act.actNumber),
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
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: theme.isLight
                              ? const <Color>[
                                  Color(0x280B1224),
                                  Color(0x3A0B1224),
                                  Color(0x4E0B1224),
                                ]
                              : const <Color>[
                                  Color(0x55060B18),
                                  Color(0x32091228),
                                  Color(0x8C060B18),
                                ],
                          stops: const <double>[0.0, 0.48, 1.0],
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: CustomPaint(
                      key: const Key('campaign_constellation_canvas'),
                      painter: _ConstellationPathPainter(
                        actNumber: act.actNumber,
                        biome: biome,
                        stages: stages,
                        campaignState: campaignState,
                        theme: theme,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 8.0,
                    top: 6.0,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: theme.isLight
                              ? const Color(0xEDFFFDF7)
                              : const Color(0xCF070C1A),
                          borderRadius:
                              BorderRadius.circular(theme.surface.pillRadius),
                          border: Border.all(
                            color: biome.primaryTint.withValues(alpha: 0.58),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8.0,
                            vertical: 2.5,
                          ),
                          child: Text(
                            biome.biomeTag,
                            style: theme.typography.caption.copyWith(
                              fontSize: 10.0,
                              letterSpacing: 0.4,
                              fontWeight: FontWeight.w800,
                              color: theme.isLight
                                  ? Color.lerp(
                                      biome.primaryTint,
                                      const Color(0xFF0E1526),
                                      0.38,
                                    )!
                                  : Color.lerp(
                                      biome.primaryTint,
                                      const Color(0xFFFFFFFF),
                                      0.26,
                                    )!,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  for (int i = 0; i < stages.length; i++)
                    _buildHotspot(
                      theme: theme,
                      stage: stages[i],
                      center: Offset(
                        normalizedNodePoint(i, stages.length).dx * width,
                        normalizedNodePoint(i, stages.length).dy * height,
                      ),
                      maxW: width,
                      maxH: height,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// 构建每个星芒节点 >= 48x48dp 的无障碍点击热区。
  Widget _buildHotspot({
    required KinThemeData theme,
    required CampaignStageSpec stage,
    required Offset center,
    required double maxW,
    required double maxH,
  }) {
    final double size = theme.spacing.minTouchTarget;
    final double left =
        (center.dx - size * 0.5).clamp(0.0, math.max(0.0, maxW - size));
    final double top =
        (center.dy - size * 0.5).clamp(0.0, math.max(0.0, maxH - size));
    return Positioned(
      left: left,
      top: top,
      width: size,
      height: size,
      child: Semantics(
        button: true,
        label: 'Constellation Node ${stage.formattedIndex} ${stage.title}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onSelectStage(stage.stageId),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// 绘制分层生态星云、幕次剪影、谐音轨迹弧线、编号关卡星盘与皇冠首领徽记的自绘器。
class _ConstellationPathPainter extends CustomPainter {
  /// 构造生态星图绘制器。
  const _ConstellationPathPainter({
    required this.actNumber,
    required this.biome,
    required this.stages,
    required this.campaignState,
    required this.theme,
  });

  /// 当前幕次编号（1..4）。
  final int actNumber;

  /// 当前幕次生态调色板。
  final _ActBiomePalette biome;

  /// 当前幕次的 5 首关卡规格。
  final List<CampaignStageSpec> stages;

  /// 当前战役进度与聚焦状态。
  final CampaignState campaignState;

  /// 当前生效的双极主题数据包。
  final KinThemeData theme;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || stages.isEmpty) {
      return;
    }

    _paintNebulaBackdrop(canvas, size);
    _paintActBiomeSilhouettes(canvas, size);
    _paintStarfieldAndHarmonicGrid(canvas, size);

    final List<Offset> points = <Offset>[
      for (int i = 0; i < stages.length; i++)
        Offset(
          _ConstellationPathCanvas.normalizedNodePoint(i, stages.length).dx *
              size.width,
          _ConstellationPathCanvas.normalizedNodePoint(i, stages.length).dy *
              size.height,
        ),
    ];

    _paintHarmonicTrajectories(canvas, points);
    _paintStageNodes(canvas, points);
  }

  /// 绘制克制通透的双层生态微星云氛围光（0.12 alpha，确保底层手绘生态长卷清晰透现）。
  void _paintNebulaBackdrop(Canvas canvas, Size size) {
    final Rect full = Offset.zero & size;
    const double glowAlpha = 0.12;

    canvas.drawRect(
      full,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.42, -0.18),
          radius: 0.95,
          colors: <Color>[
            biome.primaryTint.withValues(alpha: glowAlpha),
            biome.primaryTint.withValues(alpha: 0.0),
          ],
        ).createShader(full),
    );

    canvas.drawRect(
      full,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.68, 0.28),
          radius: 0.85,
          colors: <Color>[
            biome.secondaryTint.withValues(alpha: glowAlpha * 0.85),
            biome.secondaryTint.withValues(alpha: 0.0),
          ],
        ).createShader(full),
    );
  }

  /// 根据幕次（1..4）绘制超低透明度精细微纹剪影（让位于手绘生态风景画而不遮挡视线）。
  void _paintActBiomeSilhouettes(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Color silhouetteFill =
        biome.primaryTint.withValues(alpha: theme.isLight ? 0.035 : 0.045);
    final Color silhouetteStroke =
        biome.primaryTint.withValues(alpha: theme.isLight ? 0.09 : 0.11);

    switch (actNumber) {
      case 1:
        // 回声草甸：层叠丘陵剪影与竖琴音柱
        final Path hills = Path()
          ..moveTo(0, h)
          ..lineTo(0, h * 0.78)
          ..quadraticBezierTo(w * 0.22, h * 0.56, w * 0.48, h * 0.76)
          ..quadraticBezierTo(w * 0.76, h * 0.94, w, h * 0.68)
          ..lineTo(w, h)
          ..close();
        canvas.drawPath(hills, Paint()..color = silhouetteFill);
        final Paint reedStroke = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = silhouetteStroke;
        for (int k = 0; k < 5; k++) {
          final double rx = w * (0.16 + k * 0.17);
          canvas.drawArc(
            Rect.fromCenter(
              center: Offset(rx, h * 0.88),
              width: 26.0,
              height: 44.0,
            ),
            -math.pi * 0.85,
            math.pi * 0.55,
            false,
            reedStroke,
          );
        }
      case 2:
        // 发条熔炉：咬合齿轮环与锻炉拱门
        final Paint gearPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = silhouetteStroke;
        for (final (Offset c, double r, int teeth) in <(Offset, double, int)>[
          (Offset(w * 0.22, h * 0.80), h * 0.30, 10),
          (Offset(w * 0.76, h * 0.24), h * 0.26, 8),
        ]) {
          canvas.drawCircle(c, r, gearPaint);
          canvas.drawCircle(c, r * 0.58, gearPaint);
          for (int t = 0; t < teeth; t++) {
            final double a = t * (math.pi * 2.0 / teeth);
            canvas.drawLine(
              Offset(c.dx + math.cos(a) * r, c.dy + math.sin(a) * r),
              Offset(
                c.dx + math.cos(a) * (r + 5.0),
                c.dy + math.sin(a) * (r + 5.0),
              ),
              gearPaint..strokeWidth = 2.2,
            );
          }
        }
      case 3:
        // 深渊珊瑚礁：双层潮汐波纹与深海管风琴柱影
        final Paint pipePaint = Paint()..color = silhouetteFill;
        for (int p = 0; p < 7; p++) {
          final double px = w * (0.60 + p * 0.052);
          final double ph = h * (0.24 + (p % 3) * 0.12);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(px, h - ph, 7.0, ph),
              const Radius.circular(3.5),
            ),
            pipePaint,
          );
        }
        final Path tide = Path()..moveTo(0, h * 0.78);
        for (int s = 0; s <= 24; s++) {
          final double tx = w * (s / 24.0);
          final double ty =
              h * 0.78 + math.sin(s * 0.65) * 6.5 + math.cos(s * 0.3) * 3.0;
          tide.lineTo(tx, ty);
        }
        canvas.drawPath(
          tide,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = silhouetteStroke,
        );
      default:
        // 星穹音乐厅：同心星盘赤道环与穹顶棱镜射线
        final Offset dome = Offset(w * 0.84, h * 0.48);
        final Paint astroPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.15
          ..color = silhouetteStroke;
        canvas.drawCircle(dome, h * 0.42, astroPaint);
        canvas.drawCircle(dome, h * 0.27, astroPaint);
        for (int r = 0; r < 6; r++) {
          final double a = -math.pi * 0.8 + r * (math.pi / 5.0);
          canvas.drawLine(
            dome,
            Offset(
              dome.dx + math.cos(a) * h * 0.56,
              dome.dy + math.sin(a) * h * 0.56,
            ),
            Paint()
              ..color = silhouetteStroke.withValues(alpha: 0.16)
              ..strokeWidth = 1.0,
          );
        }
    }
  }

  /// 绘制星尘四角星芒与五线谱弧度底纹。
  void _paintStarfieldAndHarmonicGrid(Canvas canvas, Size size) {
    final Paint staffPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = theme.colors.borderStrong.withValues(alpha: 0.22);
    for (int row = 1; row <= 3; row++) {
      final double y = size.height * (0.24 + row * 0.19);
      final Path staff = Path()
        ..moveTo(10.0, y)
        ..quadraticBezierTo(
          size.width * 0.5,
          y + (row.isEven ? -8.0 : 8.0),
          size.width - 10.0,
          y,
        );
      canvas.drawPath(staff, staffPaint);
    }

    final Paint starPaint = Paint()
      ..color = biome.secondaryTint.withValues(alpha: 0.38);
    for (int i = 0; i < 16; i++) {
      final double fx = ((i * 41 + 17) % 97) / 97.0;
      final double fy = ((i * 59 + 29) % 89) / 89.0;
      final Offset pos = Offset(fx * size.width, fy * size.height);
      if (i % 4 == 0) {
        _drawFourPointStar(canvas, pos, 3.2, starPaint);
      } else {
        canvas.drawCircle(pos, i.isEven ? 1.3 : 0.85, starPaint);
      }
    }
  }

  /// 绘制相邻关卡节点间的多层辉光谐音轨迹弧与节拍方向刻痕。
  void _paintHarmonicTrajectories(Canvas canvas, List<Offset> points) {
    for (int i = 0; i + 1 < stages.length; i++) {
      final bool fromCleared =
          campaignState.recordFor(stages[i].stageId).cleared;
      final bool toUnlocked =
          campaignState.isStageUnlocked(stages[i + 1].stageId);
      final Offset p0 = points[i];
      final Offset p1 = points[i + 1];
      final Offset ctrl = Offset(
        (p0.dx + p1.dx) * 0.5,
        (p0.dy + p1.dy) * 0.5 + (i.isEven ? -14.0 : 14.0),
      );
      final Path segment = Path()
        ..moveTo(p0.dx, p0.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, p1.dx, p1.dy);

      if (fromCleared || toUnlocked) {
        canvas.drawPath(
          segment,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7.0
            ..strokeCap = StrokeCap.round
            ..color = biome.primaryTint.withValues(alpha: 0.22),
        );
        canvas.drawPath(
          segment,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..strokeCap = StrokeCap.round
            ..color = theme.colors.primary,
        );
        // 弧线中点微星芒锚点
        final Offset mid = Offset(
          0.25 * p0.dx + 0.5 * ctrl.dx + 0.25 * p1.dx,
          0.25 * p0.dy + 0.5 * ctrl.dy + 0.25 * p1.dy,
        );
        canvas.drawCircle(
          mid,
          2.4,
          Paint()..color = biome.primaryTint,
        );
      } else {
        canvas.drawPath(
          segment,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..strokeCap = StrokeCap.round
            ..color = theme.colors.borderStrong.withValues(alpha: 0.52),
        );
      }
    }
  }

  /// 绘制带两位关卡编号的节点勋章、点亮星芒微点与加冕首领徽章。
  void _paintStageNodes(Canvas canvas, List<Offset> points) {
    for (int i = 0; i < stages.length; i++) {
      final CampaignStageSpec spec = stages[i];
      final StageProgressRecord rec = campaignState.recordFor(spec.stageId);
      final bool selected =
          campaignState.selectedStage.stageId == spec.stageId;
      final Offset pt = points[i];
      final double radius = spec.isBoss ? 15.0 : 12.0;

      if (selected) {
        canvas.drawCircle(
          pt,
          radius + 9.0,
          Paint()
            ..color = (spec.isBoss ? theme.colors.danger : biome.primaryTint)
                .withValues(alpha: 0.24),
        );
        canvas.drawCircle(
          pt,
          radius + 5.2,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.7
            ..color = spec.isBoss ? theme.colors.danger : theme.colors.accent,
        );
      }

      if (spec.isBoss) {
        // 首领放射日冕刻线 + 顶部三尖皇冠徽记
        final Color bossAccent =
            rec.unlocked ? theme.colors.danger : theme.colors.borderStrong;
        for (int ray = 0; ray < 8; ray++) {
          final double angle = ray * (math.pi / 4.0);
          canvas.drawLine(
            Offset(
              pt.dx + math.cos(angle) * (radius + 2.0),
              pt.dy + math.sin(angle) * (radius + 2.0),
            ),
            Offset(
              pt.dx + math.cos(angle) * (radius + 5.0),
              pt.dy + math.sin(angle) * (radius + 5.0),
            ),
            Paint()
              ..color = bossAccent.withValues(alpha: 0.78)
              ..strokeWidth = 1.4
              ..strokeCap = StrokeCap.round,
          );
        }
        _drawBossCrown(
          canvas,
          Offset(pt.dx, pt.dy - radius - 6.5),
          rec.unlocked ? theme.colors.primary : theme.colors.inkMuted,
          bossAccent,
        );
      }

      final Color coreFill = !rec.unlocked
          ? theme.colors.surfaceElevated
          : (spec.isBoss
              ? theme.colors.danger
              : (rec.cleared ? biome.primaryTint : theme.colors.primary));

      canvas.drawCircle(pt, radius, Paint()..color = coreFill);
      canvas.drawCircle(
        pt,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = spec.isBoss ? 2.2 : 1.8
          ..color = rec.unlocked
              ? theme.colors.bevelHighlight
              : theme.colors.borderStrong,
      );

      // 节点中心绘制清晰两位关卡序号
      final Color labelColor = !rec.unlocked
          ? theme.colors.inkMuted
          : (spec.isBoss ? theme.colors.onDanger : theme.colors.onPrimary);
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: spec.formattedIndex,
          style: theme.typography.monoMetric.copyWith(
            fontSize: spec.isBoss ? 10.5 : 9.5,
            fontWeight: FontWeight.w800,
            color: labelColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(pt.dx - tp.width * 0.5, pt.dy - tp.height * 0.5),
      );

      // 已解锁关卡底部绘制 3 颗微型星级进度点
      if (rec.unlocked) {
        for (int s = 0; s < 3; s++) {
          final double sx = pt.dx + (s - 1) * 5.2;
          final double sy = pt.dy + radius + 5.2;
          final bool lit = s < rec.bestStars;
          canvas.drawCircle(
            Offset(sx, sy),
            lit ? 2.0 : 1.5,
            Paint()
              ..color = lit
                  ? theme.colors.primary
                  : theme.colors.borderStrong.withValues(alpha: 0.6),
          );
        }
      }
    }
  }

  /// 绘制首领节点顶部的三尖皇家皇冠徽记。
  void _drawBossCrown(
    Canvas canvas,
    Offset center,
    Color fillColor,
    Color strokeColor,
  ) {
    const double w = 13.0;
    const double h = 7.5;
    final Path crown = Path()
      ..moveTo(center.dx - w * 0.46, center.dy + h * 0.5)
      ..lineTo(center.dx - w * 0.54, center.dy - h * 0.35)
      ..lineTo(center.dx - w * 0.20, center.dy + h * 0.05)
      ..lineTo(center.dx, center.dy - h * 0.58)
      ..lineTo(center.dx + w * 0.20, center.dy + h * 0.05)
      ..lineTo(center.dx + w * 0.54, center.dy - h * 0.35)
      ..lineTo(center.dx + w * 0.46, center.dy + h * 0.5)
      ..close();
    canvas.drawPath(crown, Paint()..color = fillColor);
    canvas.drawPath(
      crown,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..strokeJoin = StrokeJoin.round
        ..color = strokeColor,
    );
  }

  /// 绘制四角星芒装饰微粒。
  void _drawFourPointStar(
    Canvas canvas,
    Offset center,
    double r,
    Paint paint,
  ) {
    final Path star = Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + r * 0.32, center.dy - r * 0.32)
      ..lineTo(center.dx + r, center.dy)
      ..lineTo(center.dx + r * 0.32, center.dy + r * 0.32)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - r * 0.32, center.dy + r * 0.32)
      ..lineTo(center.dx - r, center.dy)
      ..lineTo(center.dx - r * 0.32, center.dy - r * 0.32)
      ..close();
    canvas.drawPath(star, paint);
  }

  @override
  bool shouldRepaint(_ConstellationPathPainter oldDelegate) {
    return oldDelegate.actNumber != actNumber ||
        oldDelegate.campaignState != campaignState ||
        oldDelegate.stages != stages ||
        oldDelegate.theme != theme;
  }
}

/// 单首战役关卡节点交互卡片（展示序号、英文曲名、BPM、特殊拍号、首领标识、三星进度与锁定徽章）。
class _StageNodeCard extends StatelessWidget {
  /// 构造单首战役关卡节点卡片。
  const _StageNodeCard({
    required this.stage,
    required this.record,
    required this.selected,
    required this.biomeColor,
    required this.onTap,
  });

  /// 关卡静态规格。
  final CampaignStageSpec stage;

  /// 关卡动态进度快照。
  final StageProgressRecord record;

  /// 当前是否被聚焦选中。
  final bool selected;

  /// 所属幕次的生态强调色。
  final Color biomeColor;

  /// 点击该关卡卡片的回调。
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final bool unlocked = record.unlocked;

    final List<IKinSurfaceDecorator> decorators = <IKinSurfaceDecorator>[
      if (selected)
        BeatGlowDecorator(
          beatPhase: 0.08,
          glowColor: stage.isBoss ? theme.colors.danger : biomeColor,
          intensity: 0.85,
        ),
      HardBevelDecorator(
        borderColor: selected
            ? (stage.isBoss ? theme.colors.danger : theme.colors.primary)
            : (stage.isBoss && unlocked
                ? theme.colors.danger.withValues(alpha: 0.72)
                : (unlocked
                    ? theme.colors.borderStrong
                    : theme.colors.borderSubtle)),
        strokeWidth: selected
            ? theme.surface.strongStrokeWidth
            : theme.surface.strokeWidth,
        accentCorners: selected || stage.isBoss,
      ),
    ];

    return Semantics(
      button: true,
      selected: selected,
      label:
          'Stage ${stage.formattedIndex} ${stage.title}, ${stage.bpm} BPM, ${unlocked ? 'Unlocked' : 'Locked'}',
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: theme.spacing.minTouchTarget),
        child: KinCard(
          key: Key('campaign_stage_node_${stage.stageId}'),
          elevated: selected,
          padding: EdgeInsets.symmetric(
            horizontal: theme.spacing.sm,
            vertical: theme.spacing.xs + 2.0,
          ),
          decorators: decorators,
          onTap: onTap,
          child: Row(
            children: <Widget>[
              _StageIndexMedallion(
                stage: stage,
                unlocked: unlocked,
                selected: selected,
                biomeColor: biomeColor,
              ),
              SizedBox(width: theme.spacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      'Stage ${stage.formattedIndex} • ${stage.title}',
                      softWrap: true,
                      style: theme.typography.label.copyWith(
                        color: unlocked
                            ? theme.colors.inkPrimary
                            : theme.colors.inkMuted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4.0),
                    Wrap(
                      spacing: 6.0,
                      runSpacing: 4.0,
                      children: <Widget>[
                        KinBadge(
                          label: '${stage.bpm} BPM',
                          tone: unlocked
                              ? KinBadgeTone.primary
                              : KinBadgeTone.neutral,
                          compact: true,
                        ),
                        if (stage.isOddMeter)
                          KinBadge(
                            label: stage.timeSignature,
                            icon: KinIconGlyph.musicNote,
                            tone: KinBadgeTone.accent,
                            compact: true,
                          ),
                        if (stage.isBoss)
                          const KinBadge(
                            label: 'BOSS',
                            icon: KinIconGlyph.sword,
                            tone: KinBadgeTone.danger,
                            compact: true,
                          ),
                        if (!unlocked)
                          const KinBadge(
                            label: 'Locked',
                            icon: KinIconGlyph.shield,
                            tone: KinBadgeTone.neutral,
                            compact: true,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(width: theme.spacing.xs),
              CampaignStarCluster(earnedStars: record.bestStars),
            ],
          ),
        ),
      ),
    );
  }
}

/// 关卡卡片左侧的编号/锁定星盘徽章。
class _StageIndexMedallion extends StatelessWidget {
  /// 构造关卡左侧编号徽章。
  const _StageIndexMedallion({
    required this.stage,
    required this.unlocked,
    required this.selected,
    required this.biomeColor,
  });

  /// 关卡静态规格。
  final CampaignStageSpec stage;

  /// 是否已解锁。
  final bool unlocked;

  /// 是否处于聚焦态。
  final bool selected;

  /// 幕次生态强调色。
  final Color biomeColor;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final Color borderColor = !unlocked
        ? theme.colors.borderSubtle
        : (stage.isBoss
            ? theme.colors.danger
            : (selected ? theme.colors.primary : biomeColor));

    return SizedBox(
      width: 38.0,
      height: 38.0,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: unlocked
              ? borderColor.withValues(alpha: 0.14)
              : theme.colors.canvas,
          shape: BoxShape.circle,
          border: Border.all(
            color: borderColor,
            width: selected
                ? theme.surface.strongStrokeWidth
                : theme.surface.strokeWidth,
          ),
        ),
        child: Center(
          child: unlocked
              ? Text(
                  stage.formattedIndex,
                  style: theme.typography.monoMetric.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: stage.isBoss
                        ? theme.colors.danger
                        : theme.colors.inkPrimary,
                  ),
                )
              : KinGlyphIcon(
                  glyph: KinIconGlyph.shield,
                  size: 16.0,
                  color: theme.colors.inkMuted,
                ),
        ),
      ),
    );
  }
}

/// 战前配装、敌情掉落简报、三星目标、紧凑元素共鸣芯片与 0.75x..1.15x 变速练习室面板。
class _PreStagePracticeLabPanel extends StatelessWidget {
  /// 构造战前配装与练习室面板。
  const _PreStagePracticeLabPanel({
    required this.campaignState,
    required this.bonus,
    required this.includeBattleButton,
    required this.assignBattleButtonKey,
    required this.onTempoChanged,
    required this.onLaunchBattle,
    this.embeddedInModal = false,
    this.minPanelHeight,
  });

  /// 当前战役聚合状态。
  final CampaignState campaignState;

  /// 当前出战灵宠与套装共鸣汇总。
  final SanctuaryCombatBonus bonus;

  /// 是否在面板底部直接内嵌主开战按钮。
  final bool includeBattleButton;

  /// 内嵌开战按钮是否绑定全局测试定位键 `campaign_launch_battle_btn`。
  final bool assignBattleButtonKey;

  /// 调节练习倍速回调。
  final ValueChanged<double> onTempoChanged;

  /// 点击主开战按钮回调。
  final VoidCallback onLaunchBattle;

  /// 是否嵌在 `KinModalSheet` 内部（嵌入时省略外层重复边框）。
  final bool embeddedInModal;

  /// 宽屏双栏下的最小卡片高度（用于消除底部黑洞留白并将开战按钮锚定在底部）。
  final double? minPanelHeight;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final CampaignStageSpec stage = campaignState.selectedStage;
    final StageProgressRecord record = campaignState.recordFor(stage.stageId);
    final int attackPct = ((bonus.attackMultiplier - 1.0) * 100).round();
    final int bestAccPct = (record.bestAccuracyRatio * 100).round();

    final List<Widget> upperContent = <Widget>[
      if (!embeddedInModal) ...<Widget>[
        Wrap(
          spacing: theme.spacing.xs,
          runSpacing: 4.0,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                KinGlyphIcon(
                  glyph: stage.isBoss ? KinIconGlyph.sword : KinIconGlyph.arena,
                  size: 17.0,
                  color: stage.isBoss
                      ? theme.colors.danger
                      : theme.colors.primary,
                ),
                const SizedBox(width: 6.0),
                Text(
                  'STAGE ${stage.formattedIndex} • ${stage.act.romanLabel.toUpperCase()}',
                  style: theme.typography.caption.copyWith(
                    color: stage.isBoss
                        ? theme.colors.danger
                        : theme.colors.primary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
            KinBadge(
              label: '${stage.timeSignature} • ${stage.bpm} BPM',
              tone: stage.isOddMeter
                  ? KinBadgeTone.accent
                  : KinBadgeTone.primary,
              compact: true,
            ),
          ],
        ),
        const SizedBox(height: 6.0),
        Text(
          'Pre-Stage Briefing: ${stage.title}',
          softWrap: true,
          style: theme.typography.title.copyWith(
            color: theme.colors.inkPrimary,
          ),
        ),
        const SizedBox(height: 4.0),
      ],
      Text(
        stage.flavorSubtitle,
        softWrap: true,
        style: theme.typography.bodySmall.copyWith(
          color: theme.colors.inkSecondary,
        ),
      ),
      SizedBox(height: theme.spacing.sm),

      // 敌情与首领阶段简报
      Text(
        stage.isBoss
            ? 'Encounter Forces (${stage.phaseCount}-Phase Boss Finale)'
            : 'Encounter Forces (Single-Phase Cadence Skirmish)',
        softWrap: true,
        style: theme.typography.caption.copyWith(
          color: theme.colors.inkSecondary,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 4.0),
      Wrap(
        spacing: 6.0,
        runSpacing: 4.0,
        children: <Widget>[
          if (stage.isBoss && stage.bossArchetype != null)
            KinBadge(
              label:
                  '${stage.bossArchetype!.displayName} (${stage.phaseCount} Phases)',
              icon: KinIconGlyph.sword,
              tone: KinBadgeTone.danger,
              compact: true,
            ),
          for (final EnemyArchetype enemy in stage.allowedRegularArchetypes)
            KinBadge(
              label: enemy.displayName,
              tone: KinBadgeTone.neutral,
              compact: true,
            ),
        ],
      ),
      SizedBox(height: theme.spacing.sm),

      // 碎片掉落与三星节奏目标双行简报框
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  KinGlyphIcon(
                    glyph: KinIconGlyph.sparkle,
                    size: 16.0,
                    color: theme.colors.primary,
                  ),
                  SizedBox(width: theme.spacing.xs),
                  Expanded(
                    child: Text(
                      record.cleared
                          ? 'Repeat Clear: +${stage.repeatClearShards} Shards & ${stage.featuredDropIngredient.displayName}'
                          : 'First Clear: +${stage.firstClearShards} Shards & ${stage.featuredDropIngredient.displayName}',
                      softWrap: true,
                      style: theme.typography.bodySmall.copyWith(
                        color: theme.colors.inkPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6.0),
              Row(
                children: <Widget>[
                  CampaignStarCluster(
                    earnedStars: record.bestStars,
                    starSize: 13.0,
                  ),
                  SizedBox(width: theme.spacing.xs),
                  Expanded(
                    child: Text(
                      record.cleared
                          ? 'Best: ${record.bestScore} pts ($bestAccPct% Cadence)'
                          : '3-Star Target: 90%+ On-Beat Cadence',
                      softWrap: true,
                      style: theme.typography.caption.copyWith(
                        color: theme.colors.inkSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      SizedBox(height: theme.spacing.sm),

      // 0.75x..1.15x 变速练习室控件
      CampaignTempoLabControl(
        tempoScale: campaignState.practiceTempoScale,
        baseBpm: stage.bpm,
        sliderKey: const Key('campaign_practice_tempo_slider'),
        onTempoChanged: onTempoChanged,
      ),
      SizedBox(height: theme.spacing.sm),

      // 出战灵宠与紧凑元素编码套装共鸣芯片
      Text(
        'Companion Loadout & Element Synergies',
        softWrap: true,
        style: theme.typography.caption.copyWith(
          color: theme.colors.inkSecondary,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 5.0),
      Wrap(
        spacing: 6.0,
        runSpacing: 6.0,
        children: <Widget>[
          KinBadge(
            label:
                '${bonus.activeSpecies.displayName} Lv.${bonus.companionLevel}',
            icon: KinIconGlyph.sanctuary,
            tone: KinBadgeTone.primary,
            compact: true,
          ),
          KinBadge(
            label:
                'ATK +$attackPct% • SHD +${bonus.maxShieldBonus} • Parry +${bonus.parryWindowBonusMs.round()}ms',
            tone: KinBadgeTone.accent,
            compact: true,
          ),
        ],
      ),
      const SizedBox(height: 6.0),
      Wrap(
        spacing: 6.0,
        runSpacing: 6.0,
        children: <Widget>[
          if (bonus.activeSetSynergies.isEmpty)
            const KinBadge(
              label: 'No 2pc/4pc Set Active',
              tone: KinBadgeTone.neutral,
              compact: true,
            )
          else
            for (final String synergy in bonus.activeSetSynergies)
              _ElementSynergyChip(rawSynergy: synergy),
        ],
      ),
    ];

    if (embeddedInModal) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: upperContent,
      );
    }

    final bool stretchHeight =
        minPanelHeight != null && minPanelHeight!.isFinite;

    final Widget cardInner = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.start,
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: upperContent,
        ),
        if (includeBattleButton)
          Padding(
            padding: EdgeInsets.only(top: theme.spacing.md),
            child: _BattleActionButton(
              campaignState: campaignState,
              assignKey: assignBattleButtonKey,
              onLaunchBattle: onLaunchBattle,
            ),
          ),
      ],
    );

    final Widget card = KinCard(
      elevated: true,
      padding: EdgeInsets.all(theme.spacing.md),
      decorators: const <IKinSurfaceDecorator>[
        HardBevelDecorator(),
      ],
      child: cardInner,
    );

    if (stretchHeight) {
      return ConstrainedBox(
        constraints: BoxConstraints(minHeight: minPanelHeight!),
        child: card,
      );
    }
    return card;
  }
}

/// 紧凑元素色彩编码的套装共鸣芯片（替代原先堆叠占屏的刺眼纯绿长条）。
class _ElementSynergyChip extends StatelessWidget {
  /// 构造紧凑元素编码套装共鸣芯片。
  const _ElementSynergyChip({required this.rawSynergy});

  /// 来自 `SanctuaryCombatBonus.activeSetSynergies` 的原始英文共鸣描述。
  final String rawSynergy;

  /// 解析元素色彩与适合双列横向排布的紧凑英文短标。
  (Color, String) _resolveStyleAndLabel(KinThemeData theme) {
    final String lower = rawSynergy.toLowerCase();
    Color elemColor = theme.colors.accent;
    String elemName = 'Harmony';

    if (lower.contains('solar')) {
      elemColor = const Color(0xFFE5A93B);
      elemName = 'Solar';
    } else if (lower.contains('ember')) {
      elemColor = const Color(0xFFE86E42);
      elemName = 'Ember';
    } else if (lower.contains('tide')) {
      elemColor = const Color(0xFF28C2E4);
      elemName = 'Tide';
    } else if (lower.contains('astral')) {
      elemColor = const Color(0xFF9C7BFF);
      elemName = 'Astral';
    }

    if (lower.contains('favorite element resonance')) {
      final RegExpMatch? countMatch = RegExp(r'x(\d+)').firstMatch(rawSynergy);
      final String countSuffix =
          countMatch != null ? ' x${countMatch.group(1)}' : '';
      return (elemColor, '$elemName Affinity$countSuffix');
    }

    final String compact = rawSynergy
        .replaceAll('Attack', 'ATK')
        .replaceAll('Synergy Charge', 'SYN')
        .replaceAll('Max Shield', 'SHD')
        .replaceAll('Parry Window', 'Parry')
        .replaceAll('Cooldown', 'CD')
        .replaceAll('Extra Dash Charge', 'Dash')
        .replaceAll(' & ', ' / ');
    return (elemColor, compact);
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final (Color elemColor, String compactLabel) =
        _resolveStyleAndLabel(theme);

    return Semantics(
      label: rawSynergy,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: elemColor.withValues(alpha: theme.isLight ? 0.14 : 0.18),
          borderRadius: BorderRadius.circular(theme.surface.pillRadius),
          border: Border.all(
            color: elemColor.withValues(alpha: 0.72),
            width: 1.1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 4.0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox(
                width: 7.0,
                height: 7.0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: elemColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              const SizedBox(width: 5.0),
              Flexible(
                child: Text(
                  compactLabel,
                  softWrap: true,
                  style: theme.typography.caption.copyWith(
                    color: theme.colors.inkPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 11.2,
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

/// 窄屏手机底部常驻战前操作抽屉栏（支持展开半屏 `KinModalSheet` 与一键直达开战）。
class _MobilePinnedLaunchDock extends StatelessWidget {
  /// 构造窄屏常驻战前操作抽屉栏。
  const _MobilePinnedLaunchDock({
    required this.campaignState,
    required this.assignBattleButtonKey,
    required this.onOpenPracticeSheet,
    required this.onLaunchBattle,
  });

  /// 当前战役聚合状态。
  final CampaignState campaignState;

  /// 是否在常驻开战按钮上挂载 `campaign_launch_battle_btn` 测试键。
  final bool assignBattleButtonKey;

  /// 点击展开半屏战前准备 `KinModalSheet` 的回调。
  final VoidCallback onOpenPracticeSheet;

  /// 点击开战按钮回调。
  final VoidCallback onLaunchBattle;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final CampaignStageSpec stage = campaignState.selectedStage;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colors.surfaceElevated,
        border: Border(
          top: BorderSide(
            color: theme.colors.borderStrong,
            width: theme.surface.strokeWidth,
          ),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: theme.spacing.md,
          vertical: theme.spacing.xs + 2.0,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Stage ${stage.formattedIndex}: ${stage.title} (${(stage.bpm * campaignState.practiceTempoScale).round()} BPM)',
                        maxLines: 1,
                        style: theme.typography.caption.copyWith(
                          color: theme.colors.inkSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: theme.spacing.xs),
                KinBadge(
                  label:
                      '${campaignState.practiceTempoScale.toStringAsFixed(2)}x',
                  tone: KinBadgeTone.accent,
                  compact: true,
                ),
              ],
            ),
            SizedBox(height: theme.spacing.xs),
            Row(
              children: <Widget>[
                Expanded(
                  flex: 4,
                  child: KinButton(
                    key: const Key('campaign_open_practice_sheet_btn'),
                    label: 'Prep Lab',
                    leadingIcon: KinIconGlyph.settings,
                    variant: KinButtonVariant.secondary,
                    compact: true,
                    expanded: true,
                    onPressed: onOpenPracticeSheet,
                  ),
                ),
                SizedBox(width: theme.spacing.xs),
                Expanded(
                  flex: 6,
                  child: _BattleActionButton(
                    campaignState: campaignState,
                    assignKey: assignBattleButtonKey,
                    onLaunchBattle: onLaunchBattle,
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

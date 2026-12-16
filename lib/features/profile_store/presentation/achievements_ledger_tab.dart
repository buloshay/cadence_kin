import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../design_system/design_system.dart';
import '../domain/profile_store_models.dart';

/// 全球 18 项成就总览与碎片领奖标签页视图组件。
///
/// 【职责说明】提供按全部分类及四大专精领域的成就筛选器、总解锁进度条（`X / 18`），
/// 并渲染全部匹配成就卡片、线性进度计量与已解锁待领奖的 `Claim` 交互按钮。
/// 【设计模式】状态化筛选展示组件（Stateful Presentation Widget）。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），动态消费 `AchievementCatalog` 而不硬编码成就数量。
class AchievementsLedgerTab extends StatefulWidget {
  /// 构造成就名录标签页视图。
  const AchievementsLedgerTab({
    required this.entitlementState,
    required this.onClaimReward,
    super.key,
  });

  /// 当前档案与成就进度聚合快照。
  final VaultEntitlementState entitlementState;

  /// 点击领取指定成就共鸣碎片奖励时的回调。
  final ValueChanged<String> onClaimReward;

  @override
  State<AchievementsLedgerTab> createState() => _AchievementsLedgerTabState();
}

class _AchievementsLedgerTabState extends State<AchievementsLedgerTab> {
  /// 当前选中的成就领域过滤项，为空表示展示全部 18 项。
  AchievementCategory? _selectedCategory;

  /// 切换成就分类过滤条件。
  void _selectCategory(AchievementCategory? category) {
    if (_selectedCategory == category) {
      return;
    }
    setState(() {
      _selectedCategory = category;
    });
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final KinSpacing sp = theme.spacing;
    final VaultEntitlementState state = widget.entitlementState;
    final int totalDefs = AchievementCatalog.definitions.length;
    final int unlockedTotal = state.unlockedCount;
    final int claimableTotal = state.claimableCount;
    final List<AchievementDefinition> visibleDefs =
        AchievementCatalog.forCategory(_selectedCategory);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double availWidth =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 358.0;
        final bool twoColumns = availWidth >= 640.0;
        final double cardWidth =
            twoColumns ? (availWidth - sp.md) * 0.5 : availWidth;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _buildSummaryHeader(
              theme: theme,
              unlockedTotal: unlockedTotal,
              totalDefs: totalDefs,
              claimableTotal: claimableTotal,
            ),
            SizedBox(height: sp.sm),
            _buildCategoryFilterWrap(theme),
            SizedBox(height: sp.md),
            Wrap(
              spacing: sp.md,
              runSpacing: sp.sm,
              children: <Widget>[
                for (final AchievementDefinition def in visibleDefs)
                  SizedBox(
                    width: cardWidth,
                    child: _AchievementItemCard(
                      definition: def,
                      progress: state.progressFor(def.id),
                      onClaim: () => widget.onClaimReward(def.id),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  /// 构建成就总解锁计数（`X / 18`）与进度计量汇总卡片。
  Widget _buildSummaryHeader({
    required KinThemeData theme,
    required int unlockedTotal,
    required int totalDefs,
    required int claimableTotal,
  }) {
    final double ratio = totalDefs > 0 ? unlockedTotal / totalDefs : 0.0;
    return KinCard(
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Conservatory Honors',
                  style: theme.typography.headline,
                ),
              ),
              SizedBox(width: theme.spacing.xs),
              KinBadge(
                key: const Key('achievements_unlocked_counter_badge'),
                label: '$unlockedTotal / $totalDefs Unlocked',
                tone: unlockedTotal > 0
                    ? KinBadgeTone.primary
                    : KinBadgeTone.neutral,
                icon: KinIconGlyph.sparkle,
              ),
            ],
          ),
          if (claimableTotal > 0) ...<Widget>[
            SizedBox(height: theme.spacing.xs),
            Align(
              alignment: Alignment.centerLeft,
              child: KinBadge(
                label: '$claimableTotal Reward(s) Ready to Claim',
                tone: KinBadgeTone.success,
                icon: KinIconGlyph.check,
                compact: true,
              ),
            ),
          ],
          SizedBox(height: theme.spacing.sm),
          KinProgressGauge(
            progress: ratio,
            label: 'Mastery Ledger Completion',
            valueText: '${(ratio * 100).round()}%',
            fillColor: theme.colors.primary,
          ),
        ],
      ),
    );
  }

  /// 构建每个按钮均满足 `>= 48x48dp` 触控热区的自适应成就分类筛选栏。
  Widget _buildCategoryFilterWrap(KinThemeData theme) {
    final KinSpacing sp = theme.spacing;
    return Wrap(
      spacing: sp.xs,
      runSpacing: sp.xs,
      children: <Widget>[
        KinButton(
          key: const Key('achievement_filter_all'),
          label: 'All',
          compact: true,
          variant: _selectedCategory == null
              ? KinButtonVariant.primary
              : KinButtonVariant.secondary,
          onPressed: () => _selectCategory(null),
        ),
        for (final AchievementCategory cat in AchievementCategory.values)
          KinButton(
            key: Key('achievement_filter_${cat.id}'),
            label: cat.displayName,
            compact: true,
            leadingIcon: cat.glyph,
            variant: _selectedCategory == cat
                ? KinButtonVariant.primary
                : KinButtonVariant.secondary,
            onPressed: () => _selectCategory(cat),
          ),
      ],
    );
  }
}

class _AchievementItemCard extends StatelessWidget {
  /// 构造单项成就进度与领奖卡片。
  const _AchievementItemCard({
    required this.definition,
    required this.progress,
    required this.onClaim,
  });

  /// 成就静态策划元数据定义。
  final AchievementDefinition definition;

  /// 成就当前玩家累计进度与解锁领奖状态。
  final AchievementProgress progress;

  /// 点击领取该项成就碎片奖励时的回调。
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final KinSpacing sp = theme.spacing;

    final int clampedDisplay = math.min(
      progress.unlocked
          ? math.max(progress.currentValue, definition.targetValue)
          : progress.currentValue,
      definition.targetValue,
    );
    final double ratio = progress.progressRatio(definition.targetValue);

    return KinCard(
      key: Key('achievement_card_${definition.id}'),
      decorators: progress.isClaimable
          ? <IKinSurfaceDecorator>[
              BeatGlowDecorator(
                beatPhase: 0.18,
                intensity: 0.7,
                glowColor: theme.colors.glowPrimary,
              ),
            ]
          : const <IKinSurfaceDecorator>[],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              KinGlyphIcon(
                glyph: definition.iconGlyph,
                size: 20.0,
                color: progress.unlocked
                    ? theme.colors.primary
                    : theme.colors.inkSecondary,
              ),
              SizedBox(width: sp.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      definition.title,
                      style: theme.typography.title,
                    ),
                    const SizedBox(height: 2.0),
                    Text(
                      definition.category.displayName,
                      style: theme.typography.caption,
                    ),
                  ],
                ),
              ),
              SizedBox(width: sp.xs),
              KinBadge(
                label: '+${definition.rewardShards} Shards',
                tone: progress.claimed
                    ? KinBadgeTone.neutral
                    : progress.unlocked
                        ? KinBadgeTone.primary
                        : KinBadgeTone.accent,
                icon: KinIconGlyph.sparkle,
                compact: true,
              ),
            ],
          ),
          SizedBox(height: sp.xs),
          Text(
            definition.description,
            style: theme.typography.bodySmall,
          ),
          SizedBox(height: sp.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: KinProgressGauge(
                  progress: ratio,
                  label: progress.claimed
                      ? 'Honor Collected'
                      : progress.unlocked
                          ? 'Milestone Reached'
                          : 'Progress',
                  valueText: '$clampedDisplay / ${definition.targetValue}',
                  fillColor: progress.claimed
                      ? theme.colors.success
                      : progress.unlocked
                          ? theme.colors.primary
                          : theme.colors.accent,
                ),
              ),
              if (progress.isClaimable) ...<Widget>[
                SizedBox(width: sp.sm),
                KinButton(
                  key: Key('achievement_claim_${definition.id}'),
                  label: 'Claim',
                  compact: true,
                  variant: KinButtonVariant.primary,
                  leadingIcon: KinIconGlyph.check,
                  onPressed: onClaim,
                ),
              ] else if (progress.claimed) ...<Widget>[
                SizedBox(width: sp.sm),
                KinBadge(
                  key: Key('achievement_claimed_${definition.id}'),
                  label: 'Claimed',
                  tone: KinBadgeTone.success,
                  icon: KinIconGlyph.check,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

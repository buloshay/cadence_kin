import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../../core/core.dart';
import '../../../design_system/design_system.dart';
import '../domain/sanctuary_models.dart';
import 'sanctuary_stage_widget.dart';

/// 庇护所工坊条目宝石稀有度枚举（绿松石 Rare / 紫水晶 Epic / 璀璨金 Legendary）。
enum _JeweledRarityTier {
  /// 绿松石稀有级条目（基础料理、起始与一阶星图天赋、45-50 碎片纹章遗物）。
  rare('Rare'),

  /// 紫水晶史诗级条目（进阶料理、二阶分支天赋、60-70 碎片核心/羽饰遗物）。
  epic('Epic'),

  /// 璀璨金传说级条目（星光神馔、终极核心基石天赋、80+ 碎片冠冕遗物）。
  legendary('Legendary');

  /// 构造宝石稀有度枚举项。
  const _JeweledRarityTier(this.label);

  /// 面向玩家的英文稀有度名称。
  final String label;
}

/// 磨砂玻璃工坊卡片的宝石稀有度视觉配色规格。
@immutable
class _JeweledRarityPalette {
  /// 构造宝石稀有度配色规格。
  const _JeweledRarityPalette({
    required this.rim,
    required this.glow,
    required this.glassTop,
    required this.glassBottom,
    required this.badgeBg,
    required this.badgeInk,
  });

  /// 宝石切面镶边主色。
  final Color rim;

  /// 外圈柔光宝石辉光色。
  final Color glow;

  /// 磨砂玻璃左上高光渐变起点色。
  final Color glassTop;

  /// 磨砂玻璃右下深邃渐变终点色。
  final Color glassBottom;

  /// 稀有度宝石胶囊底色。
  final Color badgeBg;

  /// 稀有度宝石胶囊文字色。
  final Color badgeInk;

  /// 按稀有度与当前深浅主题解析磨砂玻璃与宝石辉光边缘配色。
  static _JeweledRarityPalette resolve(
    _JeweledRarityTier tier, {
    required bool isLight,
    bool highlighted = false,
  }) {
    if (isLight) {
      return switch (tier) {
        _JeweledRarityTier.rare => _JeweledRarityPalette(
            rim: const Color(0xFF0E8F7B),
            glow: Color(highlighted ? 0x360E8F7B : 0x220E8F7B),
            glassTop: const Color(0xECFFFFFF),
            glassBottom: const Color(0xE2E6F7F3),
            badgeBg: const Color(0xFFDDF5F0),
            badgeInk: const Color(0xFF05453A),
          ),
        _JeweledRarityTier.epic => _JeweledRarityPalette(
            rim: const Color(0xFF6B46C1),
            glow: Color(highlighted ? 0x386B46C1 : 0x246B46C1),
            glassTop: const Color(0xECFFFFFF),
            glassBottom: const Color(0xE4EFEAFF),
            badgeBg: const Color(0xFFECE6FF),
            badgeInk: const Color(0xFF2D166B),
          ),
        _JeweledRarityTier.legendary => _JeweledRarityPalette(
            rim: const Color(0xFFC87D0A),
            glow: Color(highlighted ? 0x42D68B12 : 0x2AD68B12),
            glassTop: const Color(0xF2FFFDF7),
            glassBottom: const Color(0xE8FBF0D8),
            badgeBg: const Color(0xFFFDF0CF),
            badgeInk: const Color(0xFF5A3200),
          ),
      };
    }

    return switch (tier) {
      _JeweledRarityTier.rare => _JeweledRarityPalette(
          rim: const Color(0xFF39E5C8),
          glow: Color(highlighted ? 0x5239E5C8 : 0x3039E5C8),
          glassTop: const Color(0xB4102831),
          glassBottom: const Color(0xCA0A1722),
          badgeBg: const Color(0xD60E3137),
          badgeInk: const Color(0xFFA8FFF0),
        ),
      _JeweledRarityTier.epic => _JeweledRarityPalette(
          rim: const Color(0xFFB388FF),
          glow: Color(highlighted ? 0x56B388FF : 0x34B388FF),
          glassTop: const Color(0xB81E163B),
          glassBottom: const Color(0xCE110E27),
          badgeBg: const Color(0xD925194A),
          badgeInk: const Color(0xFFE7DCFF),
        ),
      _JeweledRarityTier.legendary => _JeweledRarityPalette(
          rim: const Color(0xFFFFCF5C),
          glow: Color(highlighted ? 0x62FFBD38 : 0x3DFFBD38),
          glassTop: const Color(0xBD2B1F0F),
          glassBottom: const Color(0xD216121F),
          badgeBg: const Color(0xDE3B270B),
          badgeInk: const Color(0xFFFFEDB8),
        ),
    };
  }

  /// 生成统一磨砂玻璃与宝石辉光边框的 `BoxDecoration`。
  BoxDecoration cardDecoration({
    required double radius,
    bool highlighted = false,
  }) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[glassTop, glassBottom],
      ),
      border: Border.all(
        color: rim.withValues(alpha: highlighted ? 0.96 : 0.72),
        width: highlighted ? 1.75 : 1.15,
      ),
      boxShadow: <BoxShadow>[
        BoxShadow(
          color: glow,
          blurRadius: highlighted ? 12.0 : 8.0,
          spreadRadius: highlighted ? 0.5 : 0.0,
          offset: const Offset(0.0, 2.0),
        ),
      ],
    );
  }
}

/// 紧凑宝石稀有度胶囊标签组件（显示绿松石 `Rare`、紫水晶 `Epic` 或璀璨金 `Legendary`）。
class _JeweledRarityPill extends StatelessWidget {
  /// 构造紧凑宝石稀有度胶囊标签。
  const _JeweledRarityPill({
    required this.tier,
    required this.isLight,
  });

  /// 条目所属的宝石稀有度等级。
  final _JeweledRarityTier tier;

  /// 当前是否处于浅色主题模式。
  final bool isLight;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final _JeweledRarityPalette pal = _JeweledRarityPalette.resolve(
      tier,
      isLight: isLight,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: pal.badgeBg,
        borderRadius: BorderRadius.circular(theme.surface.pillRadius),
        border: Border.all(
          color: pal.rim.withValues(alpha: 0.85),
          width: 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 1.5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            KinGlyphIcon(
              glyph: KinIconGlyph.sparkle,
              size: 9.5,
              color: pal.rim,
            ),
            const SizedBox(width: 3.0),
            Text(
              tier.label,
              style: theme.typography.caption.copyWith(
                color: pal.badgeInk,
                fontSize: 9.8,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.25,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 三大庇护所工坊顶栏共享的当前聚焦灵宠 `KinSpriteAvatar` 宝石微缩徽章。
class _WorkshopCompanionHeaderBadge extends StatelessWidget {
  /// 构造工坊顶栏灵宠精灵头像徽章。
  const _WorkshopCompanionHeaderBadge({
    required this.companion,
  });

  /// 当前工坊聚焦服务的音律灵宠状态。
  final KinCompanionState companion;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final Color stemColor =
        SanctuaryVisualBridge.stemAuraColor(companion.species, theme);

    return SizedBox(
      width: 32.0,
      height: 32.0,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: theme.colors.surfaceElevated.withValues(
            alpha: theme.isLight ? 0.85 : 0.72,
          ),
          border: Border.all(
            color: stemColor.withValues(alpha: 0.85),
            width: 1.2,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: stemColor.withValues(alpha: theme.isLight ? 0.20 : 0.34),
              blurRadius: 6.0,
            ),
          ],
        ),
        child: Center(
          child: KinSpriteAvatar(
            species: SanctuaryVisualBridge.toVisualSpecies(companion.species),
            size: 27.0,
            tierIndex:
                SanctuaryVisualBridge.toTierIndex(companion.evolutionTier),
            mood: SanctuaryVisualBridge.toVisualMood(companion.mood),
            stemGlow: companion.unlocked ? 0.35 : 0.0,
            accentColor: stemColor,
            dimmed: !companion.unlocked,
            showEvolutionHalo: false,
          ),
        ),
      ),
    );
  }
}

/// 料理烘焙与投喂厨房面板组件。
///
/// 【职责说明】展示四种基础食材库存、带 `KinSpriteAvatar` 伙伴徽章的温室一键采收栏，以及镶嵌绿松石/紫水晶/璀璨金宝石辉光边的六种磨砂玻璃料理烘焙与投喂卡片，并高亮标注最爱料理（+35% XP & Happiness）。
/// 【设计模式】无状态受控面板组件（Controlled Panel Widget）。
/// 【设计原则】单一职责原则（SRP）与无障碍触控原则（全部交互按钮 >= 48dp 且零纵向溢出）。
class SanctuaryTreatBakeryPanel extends StatelessWidget {
  /// 创建料理烘焙与投喂厨房面板。
  const SanctuaryTreatBakeryPanel({
    required this.sanctuaryState,
    required this.onBakeTreat,
    required this.onFeedTreat,
    required this.onHarvestIngredients,
    this.maxListHeight = 250.0,
    super.key,
  });

  /// 当前庇护所聚合状态。
  final SanctuaryState sanctuaryState;

  /// 点击烘焙指定料理 ID 的回调。
  final ValueChanged<String> onBakeTreat;

  /// 点击向当前灵宠投喂指定料理 ID 的回调。
  final ValueChanged<String> onFeedTreat;

  /// 点击消耗碎片补充温室食材的回调。
  final VoidCallback onHarvestIngredients;

  /// 料理滚动列表的最大约束高度（防止小屏半屏抽屉纵向溢出）。
  final double maxListHeight;

  /// 根据料理基础经验档位映射对应的宝石稀有度等级。
  static _JeweledRarityTier _rarityForTreat(TreatDefinition treat) {
    if (treat.xpGain >= 150) {
      return _JeweledRarityTier.legendary;
    }
    if (treat.xpGain >= 95) {
      return _JeweledRarityTier.epic;
    }
    return _JeweledRarityTier.rare;
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final KinCompanionState companion = sanctuaryState.selectedCompanion;
    final bool canHarvest = sanctuaryState.resonanceShards >= 20;
    final Color fadeColor = theme.isLight
        ? const Color(0xECF7F2E7)
        : const Color(0xEC0D1528);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: 6.0,
          runSpacing: 6.0,
          children: <Widget>[
            for (final SanctuaryIngredient ing in SanctuaryIngredient.values)
              KinBadge(
                label:
                    '${ing.displayName}: ${sanctuaryState.ingredientCount(ing)}',
                tone: KinBadgeTone.neutral,
                compact: true,
              ),
          ],
        ),
        SizedBox(height: theme.spacing.xs),
        Row(
          children: <Widget>[
            _WorkshopCompanionHeaderBadge(companion: companion),
            const SizedBox(width: 8.0),
            Expanded(
              child: Text(
                'Target: ${companion.customName} (Likes ${SanctuaryCatalog.findTreat(companion.favoriteTreatId)?.name ?? companion.favoriteTreatId})',
                softWrap: true,
                style: theme.typography.caption.copyWith(
                  color: theme.colors.inkSecondary,
                ),
              ),
            ),
            SizedBox(width: theme.spacing.xs),
            KinButton(
              key: const ValueKey<String>('sanctuary_harvest_ingredients'),
              label: 'Harvest (20)',
              compact: true,
              semanticLabel: 'Harvest 2 of each ingredient for 20 Shards',
              variant: KinButtonVariant.secondary,
              enabled: canHarvest,
              onPressed: canHarvest ? onHarvestIngredients : null,
            ),
          ],
        ),
        SizedBox(height: theme.spacing.xs),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxListHeight),
          child: Stack(
            children: <Widget>[
              SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 18.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (final TreatDefinition treat in SanctuaryCatalog.treats)
                      Padding(
                        padding: EdgeInsets.only(bottom: theme.spacing.xs),
                        child: _buildTreatRow(theme, companion, treat),
                      ),
                  ],
                ),
              ),
              Positioned(
                left: 0.0,
                right: 0.0,
                bottom: 0.0,
                height: 16.0,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          fadeColor.withValues(alpha: 0.0),
                          fadeColor,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 构建单道料理的磨砂玻璃宝石辉光边配方卡、最爱星标徽章与烘焙/投喂操作行。
  Widget _buildTreatRow(
    KinThemeData theme,
    KinCompanionState companion,
    TreatDefinition treat,
  ) {
    final bool isFavorite = companion.favoriteTreatId == treat.id;
    final int stock = sanctuaryState.treatCount(treat.id);
    final bool canBake = sanctuaryState.canBakeTreat(treat);
    final bool canFeed = companion.unlocked && stock > 0;
    final int xp = treat.resolveXpGain(isFavorite: isFavorite);
    final int happy = treat.resolveHappinessGain(isFavorite: isFavorite);
    final _JeweledRarityTier rarity = _rarityForTreat(treat);
    final _JeweledRarityPalette pal = _JeweledRarityPalette.resolve(
      isFavorite ? _JeweledRarityTier.legendary : rarity,
      isLight: theme.isLight,
      highlighted: isFavorite,
    );

    final String recipeSummary = treat.recipe.entries
        .map(
          (MapEntry<SanctuaryIngredient, int> e) =>
              '${e.value} ${e.key.displayName.split(' ').first}',
        )
        .join(' + ');

    return DecoratedBox(
      decoration: pal.cardDecoration(
        radius: theme.surface.controlRadius,
        highlighted: isFavorite,
      ),
      child: Padding(
        padding: EdgeInsets.all(theme.spacing.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    treat.name,
                    softWrap: true,
                    style: theme.typography.title.copyWith(fontSize: 15.0),
                  ),
                ),
                const SizedBox(width: 6.0),
                _JeweledRarityPill(tier: rarity, isLight: theme.isLight),
                const SizedBox(width: 5.0),
                KinBadge(
                  label: 'Stock: $stock',
                  tone: stock > 0 ? KinBadgeTone.accent : KinBadgeTone.neutral,
                  compact: true,
                ),
              ],
            ),
            if (isFavorite) ...<Widget>[
              const SizedBox(height: 4.0),
              Align(
                alignment: Alignment.centerLeft,
                child: KinBadge(
                  key: ValueKey<String>('sanctuary_fav_badge_${treat.id}'),
                  label: 'FAVORITE +35%',
                  icon: KinIconGlyph.sparkle,
                  tone: KinBadgeTone.primary,
                  compact: true,
                ),
              ),
            ],
            const SizedBox(height: 3.0),
            Text(
              '+$xp XP · +$happy Happiness · Recipe: $recipeSummary',
              softWrap: true,
              style: theme.typography.caption,
            ),
            SizedBox(height: theme.spacing.xs),
            Row(
              children: <Widget>[
                Expanded(
                  child: KinButton(
                    key: ValueKey<String>('sanctuary_bake_${treat.id}'),
                    label: 'Bake',
                    compact: true,
                    semanticLabel: 'Bake ${treat.name}',
                    variant: KinButtonVariant.secondary,
                    enabled: canBake,
                    onPressed: canBake ? () => onBakeTreat(treat.id) : null,
                  ),
                ),
                SizedBox(width: theme.spacing.xs),
                Expanded(
                  child: KinButton(
                    key: ValueKey<String>('sanctuary_feed_${treat.id}'),
                    label: 'Feed ($stock)',
                    compact: true,
                    semanticLabel:
                        'Feed ${treat.name} to ${companion.customName}',
                    variant: KinButtonVariant.primary,
                    enabled: canFeed,
                    onPressed: canFeed ? () => onFeedTreat(treat.id) : null,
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

/// 六节点分支星图天赋树面板组件。
///
/// 【职责说明】以带 `KinSpriteAvatar` 精灵徽章的磨砂玻璃观星台与绿松石/紫水晶/璀璨金宝石辉光边检视卡承载双分支加终极基石节点的有向星图，提供零重叠 >=48x48dp 星图节点点击检视与可撤销激活按钮。
/// 【设计模式】状态化检视面板组件（Stateful Inspector Panel）与自定义绘制委托。
/// 【设计原则】单一职责原则（SRP）与迪米特法则（LoD），严格基于 `TraitNodeDefinition` 拓扑绘制星图。
class SanctuaryTraitConstellationPanel extends StatefulWidget {
  /// 创建六节点分支星图天赋树面板。
  const SanctuaryTraitConstellationPanel({
    required this.sanctuaryState,
    required this.canUnlockTrait,
    required this.onUnlockTrait,
    super.key,
  });

  /// 当前庇护所聚合状态。
  final SanctuaryState sanctuaryState;

  /// 判断指定天赋 ID 是否满足解锁条件的函数。
  final bool Function(String traitId) canUnlockTrait;

  /// 点击解锁指定天赋 ID 的回调。
  final ValueChanged<String> onUnlockTrait;

  @override
  State<SanctuaryTraitConstellationPanel> createState() =>
      _SanctuaryTraitConstellationPanelState();
}

class _SanctuaryTraitConstellationPanelState
    extends State<SanctuaryTraitConstellationPanel> {
  /// 星图画布固定高度（逻辑像素），确保 4 层节点 48dp 热区纵向间距充足且零重叠。
  static const double constellationCanvasHeight = 240.0;

  /// 当前正在检视详情的星图节点 ID。
  String? _inspectedTraitId;

  /// 按天赋节点层级与碎片成本推导宝石稀有度（Origin/一阶 Rare，二阶 Epic，终极基石 Legendary）。
  static _JeweledRarityTier _rarityForNode(TraitNodeDefinition node) {
    if (node.isKeystone) {
      return _JeweledRarityTier.legendary;
    }
    if (node.shardCost >= 75) {
      return _JeweledRarityTier.epic;
    }
    return _JeweledRarityTier.rare;
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final KinCompanionState companion = widget.sanctuaryState.selectedCompanion;
    final List<TraitNodeDefinition> nodes =
        SanctuaryCatalog.traitsForSpecies(companion.species);

    TraitNodeDefinition activeNode = nodes.first;
    for (final TraitNodeDefinition node in nodes) {
      if (node.id == _inspectedTraitId) {
        activeNode = node;
        break;
      }
    }

    final bool isUnlocked = companion.unlockedTraitIds.contains(activeNode.id);
    final bool canUnlock = widget.canUnlockTrait(activeNode.id);
    final _JeweledRarityTier activeRarity = _rarityForNode(activeNode);
    final _JeweledRarityPalette activePalette = _JeweledRarityPalette.resolve(
      activeRarity,
      isLight: theme.isLight,
      highlighted: isUnlocked || activeNode.isKeystone,
    );
    final _JeweledRarityPalette observatoryPalette =
        _JeweledRarityPalette.resolve(
      activeRarity,
      isLight: theme.isLight,
      highlighted: false,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            _WorkshopCompanionHeaderBadge(companion: companion),
            const SizedBox(width: 8.0),
            Expanded(
              child: Text(
                '${companion.customName} Constellation (${companion.unlockedTraitIds.length}/${nodes.length})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.typography.label,
              ),
            ),
            const SizedBox(width: 6.0),
            KinBadge(
              label: '${widget.sanctuaryState.resonanceShards} Shards',
              icon: KinIconGlyph.sparkle,
              tone: KinBadgeTone.primary,
              compact: true,
            ),
          ],
        ),
        SizedBox(height: theme.spacing.xs),
        SizedBox(
          height: constellationCanvasHeight,
          child: DecoratedBox(
            decoration: observatoryPalette.cardDecoration(
              radius: theme.surface.cardRadius,
            ),
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final double w =
                    constraints.maxWidth.isFinite ? constraints.maxWidth : 320.0;
                final double h = constraints.maxHeight.isFinite
                    ? constraints.maxHeight
                    : constellationCanvasHeight;
                return Stack(
                  children: <Widget>[
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _TraitConstellationGraphPainter(
                          nodes: nodes,
                          unlockedIds: companion.unlockedTraitIds.toSet(),
                          activeColor: theme.colors.primary,
                          readyColor: theme.colors.accent,
                          lockedColor: theme.colors.borderStrong,
                          isLight: theme.isLight,
                        ),
                      ),
                    ),
                    for (final TraitNodeDefinition node in nodes)
                      _buildConstellationNodeButton(
                        theme: theme,
                        node: node,
                        canvasWidth: w,
                        canvasHeight: h,
                        unlocked: companion.unlockedTraitIds.contains(node.id),
                        unlockable: widget.canUnlockTrait(node.id),
                        inspected: node.id == activeNode.id,
                      ),
                  ],
                );
              },
            ),
          ),
        ),
        SizedBox(height: theme.spacing.xs),
        DecoratedBox(
          decoration: activePalette.cardDecoration(
            radius: theme.surface.controlRadius,
            highlighted: true,
          ),
          child: Padding(
            padding: EdgeInsets.all(theme.spacing.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        activeNode.title,
                        softWrap: true,
                        style: theme.typography.title,
                      ),
                    ),
                    const SizedBox(width: 6.0),
                    _JeweledRarityPill(
                      tier: activeRarity,
                      isLight: theme.isLight,
                    ),
                    const SizedBox(width: 5.0),
                    KinBadge(
                      label: activeNode.branchName,
                      tone: activeNode.isKeystone
                          ? KinBadgeTone.primary
                          : KinBadgeTone.accent,
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: 3.0),
                Text(
                  activeNode.description,
                  softWrap: true,
                  style: theme.typography.bodySmall,
                ),
                SizedBox(height: theme.spacing.xs),
                KinButton(
                  key: ValueKey<String>(
                    'sanctuary_unlock_trait_${activeNode.id}',
                  ),
                  label: isUnlocked
                      ? 'Trait Active'
                      : 'Unlock (${activeNode.shardCost} Shards)',
                  leadingIcon:
                      isUnlocked ? KinIconGlyph.check : KinIconGlyph.sparkle,
                  expanded: true,
                  enabled: canUnlock,
                  variant: isUnlocked
                      ? KinButtonVariant.secondary
                      : KinButtonVariant.primary,
                  onPressed:
                      canUnlock ? () => widget.onUnlockTrait(activeNode.id) : null,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// 构建星图画布上单个 >=48x48dp 且互不重叠的可点击宝石星座节点。
  Widget _buildConstellationNodeButton({
    required KinThemeData theme,
    required TraitNodeDefinition node,
    required double canvasWidth,
    required double canvasHeight,
    required bool unlocked,
    required bool unlockable,
    required bool inspected,
  }) {
    const double touchSize = 48.0;
    final double cx = (node.normalizedX * canvasWidth)
        .clamp(touchSize * 0.5 + 2.0, canvasWidth - touchSize * 0.5 - 2.0);
    final double cy = (node.normalizedY * canvasHeight)
        .clamp(touchSize * 0.5 + 1.0, canvasHeight - touchSize * 0.5 - 1.0);

    final _JeweledRarityTier rarity = _rarityForNode(node);
    final _JeweledRarityPalette jewel = _JeweledRarityPalette.resolve(
      rarity,
      isLight: theme.isLight,
      highlighted: inspected || unlocked,
    );

    final Color fill = unlocked
        ? jewel.rim
        : (unlockable ? jewel.badgeBg : jewel.glassBottom);
    final Color fg = unlocked
        ? (theme.isLight ? const Color(0xFFFFFFFF) : const Color(0xFF0A1020))
        : (unlockable ? jewel.rim : theme.colors.inkMuted);
    final Color ring = inspected
        ? theme.colors.primary
        : (unlocked || unlockable ? jewel.rim : theme.colors.borderStrong);

    return Positioned(
      left: cx - touchSize * 0.5,
      top: cy - touchSize * 0.5,
      width: touchSize,
      height: touchSize,
      child: Semantics(
        button: true,
        selected: inspected,
        label: node.title,
        child: GestureDetector(
          key: ValueKey<String>('sanctuary_trait_node_${node.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _inspectedTraitId = node.id),
          child: Center(
            child: SizedBox(
              width: node.isKeystone ? 36.0 : 32.0,
              height: node.isKeystone ? 36.0 : 32.0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: fill,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: ring,
                    width: inspected ? 2.4 : 1.6,
                  ),
                  boxShadow: <BoxShadow>[
                    if (inspected || unlocked || unlockable)
                      BoxShadow(
                        color: jewel.glow,
                        blurRadius: inspected ? 10.0 : 6.5,
                        spreadRadius: inspected ? 0.8 : 0.2,
                      ),
                  ],
                ),
                child: Center(
                  child: KinGlyphIcon(
                    glyph: unlocked
                        ? KinIconGlyph.check
                        : (node.isKeystone
                            ? KinIconGlyph.campaign
                            : KinIconGlyph.sparkle),
                    size: 15.0,
                    color: fg,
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

/// 分支天赋树观星台星环与有向星轨连线绘制器。
class _TraitConstellationGraphPainter extends CustomPainter {
  /// 构造分支天赋树星图连线绘制器。
  const _TraitConstellationGraphPainter({
    required this.nodes,
    required this.unlockedIds,
    required this.activeColor,
    required this.readyColor,
    required this.lockedColor,
    required this.isLight,
  });

  /// 当前种族的 6 个天赋节点列表。
  final List<TraitNodeDefinition> nodes;

  /// 已解锁的天赋节点 ID 集合。
  final Set<String> unlockedIds;

  /// 双端均已点亮时的金辉连线颜色。
  final Color activeColor;

  /// 前置已点亮、后继待激活时的青色引导连线颜色。
  final Color readyColor;

  /// 尚未到达的暗色星轨连线颜色。
  final Color lockedColor;

  /// 当前是否为浅色极性模式。
  final bool isLight;

  /// 将天赋节点的归一化坐标映射为画布像素坐标（与节点按钮中心严格对齐）。
  Offset _pointFor(TraitNodeDefinition node, Size size) {
    return Offset(
      (node.normalizedX * size.width).clamp(26.0, size.width - 26.0),
      (node.normalizedY * size.height).clamp(25.0, size.height - 25.0),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }

    // 轻量星盘同心轨道环，烘托透景玻璃观星仪氛围
    final Offset center = Offset(size.width * 0.5, size.height * 0.5);
    final double baseR = math.min(size.width, size.height) * 0.36;
    final Paint orbitPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..color = activeColor.withValues(alpha: isLight ? 0.16 : 0.14);
    canvas.drawCircle(center, baseR, orbitPaint);
    canvas.drawCircle(center, baseR * 1.48, orbitPaint);

    final Map<String, TraitNodeDefinition> byId = <String, TraitNodeDefinition>{
      for (final TraitNodeDefinition n in nodes) n.id: n,
    };

    for (final TraitNodeDefinition target in nodes) {
      final Offset pTarget = _pointFor(target, size);
      final bool targetUnlocked = unlockedIds.contains(target.id);
      for (final String reqId in target.prerequisiteIds) {
        final TraitNodeDefinition? source = byId[reqId];
        if (source == null) {
          continue;
        }
        final Offset pSource = _pointFor(source, size);
        final bool sourceUnlocked = unlockedIds.contains(source.id);

        final Color lineColor = (sourceUnlocked && targetUnlocked)
            ? activeColor
            : (sourceUnlocked ? readyColor : lockedColor);
        final double width = (sourceUnlocked && targetUnlocked) ? 2.6 : 1.5;

        if (sourceUnlocked) {
          canvas.drawLine(
            pSource,
            pTarget,
            Paint()
              ..color = lineColor.withValues(alpha: 0.28)
              ..strokeWidth = width + 3.0
              ..strokeCap = StrokeCap.round
              ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 3.0),
          );
        }

        canvas.drawLine(
          pSource,
          pTarget,
          Paint()
            ..color = lineColor
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_TraitConstellationGraphPainter oldDelegate) {
    return oldDelegate.nodes != nodes ||
        !setEquals(oldDelegate.unlockedIds, unlockedIds) ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.readyColor != readyColor ||
        oldDelegate.lockedColor != lockedColor ||
        oldDelegate.isLight != isLight;
  }
}

/// 元素遗物插画纹章绘制器。
///
/// 【职责说明】按四大元素套装（日耀拨片琴桥、余烬黑曜槌火、潮汐螺旋珠贝、星穹星钟棱镜）与槽位稀有度自定义绘制高辨识度矢量遗物纹章与稀有度边缘光晕，供三枚镶嵌槽位卡与十六枚锻炉条目卡共享渲染。
/// 【设计模式】策略绘制器模式（Strategy CustomPainter）结合元素色彩映射表。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），纯数学几何矢量零位图资产依赖且自动适配深浅双极主题。
class RelicEmblemPainter extends CustomPainter {
  /// 构造元素遗物插画纹章绘制器。
  const RelicEmblemPainter({
    required this.element,
    this.slotTitle = 'Crest',
    this.rarityCost = 60,
    this.isLight = false,
    this.isEquipped = false,
    this.isEmptySocket = false,
  });

  /// 遗物所属的四大元素套装类型。
  final RelicElement element;

  /// 遗物部位英文标识（`Crest`、`Core`、`Plume`、`Ring`、`Crown`）。
  final String slotTitle;

  /// 遗物锻造碎片成本，用于推导稀有度外圈辉光强度（45..90）。
  final int rarityCost;

  /// 是否处于浅色晨光草甸极性模式。
  final bool isLight;

  /// 当前遗物是否已镶嵌激活。
  final bool isEquipped;

  /// 是否绘制未镶嵌空槽位的凹刻星轨底座形态。
  final bool isEmptySocket;

  /// 解析指定元素在当前深浅主题下的（主辉光色、深珐琅底色、高光镶边色、胶囊底色、胶囊文字色）。
  static ({
    Color primary,
    Color enamel,
    Color rim,
    Color chipBg,
    Color chipInk,
  }) paletteFor(RelicElement element, {required bool isLight}) {
    if (isLight) {
      return switch (element) {
        RelicElement.solar => (
            primary: const Color(0xFFB46000),
            enamel: const Color(0xFFFFF2D4),
            rim: const Color(0xFFD67E00),
            chipBg: const Color(0xFFFDF0CF),
            chipInk: const Color(0xFF5A3000),
          ),
        RelicElement.ember => (
            primary: const Color(0xFFB82B14),
            enamel: const Color(0xFFFFE7E0),
            rim: const Color(0xFFD84527),
            chipBg: const Color(0xFFFDE6DF),
            chipInk: const Color(0xFF661406),
          ),
        RelicElement.tide => (
            primary: const Color(0xFF056E5E),
            enamel: const Color(0xFFDDF6F1),
            rim: const Color(0xFF0E8F7B),
            chipBg: const Color(0xFFE0F5F1),
            chipInk: const Color(0xFF043D34),
          ),
        RelicElement.astral => (
            primary: const Color(0xFF4736B5),
            enamel: const Color(0xFFEAE6FF),
            rim: const Color(0xFF6554D6),
            chipBg: const Color(0xFFECE8FD),
            chipInk: const Color(0xFF23196B),
          ),
      };
    }
    return switch (element) {
      RelicElement.solar => (
          primary: const Color(0xFFF7BE45),
          enamel: const Color(0xFF281C08),
          rim: const Color(0xFFFFDF8E),
          chipBg: const Color(0xFF2A1F0A),
          chipInk: const Color(0xFFFFE8AD),
        ),
      RelicElement.ember => (
          primary: const Color(0xFFFF724F),
          enamel: const Color(0xFF2B1210),
          rim: const Color(0xFFFFB19B),
          chipBg: const Color(0xFF2D1412),
          chipInk: const Color(0xFFFFD3C6),
        ),
      RelicElement.tide => (
          primary: const Color(0xFF3CE8C8),
          enamel: const Color(0xFF0A2528),
          rim: const Color(0xFFA5FAF0),
          chipBg: const Color(0xFF0D282B),
          chipInk: const Color(0xFFC2FAF1),
        ),
      RelicElement.astral => (
          primary: const Color(0xFFA194FF),
          enamel: const Color(0xFF191436),
          rim: const Color(0xFFDBD4FF),
          chipBg: const Color(0xFF1C173A),
          chipInk: const Color(0xFFE0DCFF),
        ),
    };
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Offset c = Offset(size.width * 0.5, size.height * 0.5);
    final double r = math.min(size.width, size.height) * 0.46;
    final ({
      Color primary,
      Color enamel,
      Color rim,
      Color chipBg,
      Color chipInk,
    }) pal = paletteFor(element, isLight: isLight);

    if (isEmptySocket) {
      _paintEmptySocketRune(canvas, c, r, pal.primary);
      return;
    }

    final bool isSovereign = rarityCost >= 80;
    final bool isAscendant = rarityCost >= 60;

    // 1. 稀有度边缘辉光光晕
    if (isEquipped || isSovereign || isAscendant) {
      canvas.drawCircle(
        c,
        r * 1.04,
        Paint()
          ..color = pal.primary.withValues(
            alpha: isEquipped ? 0.34 : (isSovereign ? 0.28 : 0.18),
          )
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 5.5),
      );
    }

    // 2. 八角宝石纹章底托与径向珐琅渐变
    final Path oct = Path();
    for (int i = 0; i < 8; i++) {
      final double a = (i / 8.0) * math.pi * 2.0 - math.pi / 8.0;
      final Offset pt = Offset(c.dx + math.cos(a) * r, c.dy + math.sin(a) * r);
      if (i == 0) {
        oct.moveTo(pt.dx, pt.dy);
      } else {
        oct.lineTo(pt.dx, pt.dy);
      }
    }
    oct.close();

    canvas.drawPath(
      oct,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(c.dx - r * 0.22, c.dy - r * 0.24),
          r * 1.35,
          <Color>[
            Color.lerp(pal.enamel, pal.rim, isLight ? 0.22 : 0.18)!,
            pal.enamel,
          ],
        ),
    );
    canvas.drawPath(
      oct,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSovereign ? 2.1 : 1.6
        ..color = isEquipped ? pal.rim : pal.primary,
    );

    if (isSovereign) {
      canvas.drawCircle(
        c,
        r * 0.78,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = pal.rim.withValues(alpha: 0.65),
      );
    }

    // 3. 元素主题插画主视觉图腾
    switch (element) {
      case RelicElement.solar:
        _paintSolarMotif(canvas, c, r * 0.68, pal.primary, pal.rim);
      case RelicElement.ember:
        _paintEmberMotif(canvas, c, r * 0.68, pal.primary, pal.rim);
      case RelicElement.tide:
        _paintTideMotif(canvas, c, r * 0.68, pal.primary, pal.rim);
      case RelicElement.astral:
        _paintAstralMotif(canvas, c, r * 0.68, pal.primary, pal.rim);
    }
  }

  /// 绘制空遗物镶嵌槽的凹刻星环与十字嵌孔。
  void _paintEmptySocketRune(
    Canvas canvas,
    Offset c,
    double r,
    Color tint,
  ) {
    canvas.drawCircle(
      c,
      r * 0.88,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = tint.withValues(alpha: isLight ? 0.34 : 0.30),
    );
    canvas.drawCircle(
      c,
      r * 0.54,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = tint.withValues(alpha: 0.20),
    );
    final Paint cross = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..color = tint.withValues(alpha: isLight ? 0.48 : 0.42);
    canvas.drawLine(
      Offset(c.dx - r * 0.28, c.dy),
      Offset(c.dx + r * 0.28, c.dy),
      cross,
    );
    canvas.drawLine(
      Offset(c.dx, c.dy - r * 0.28),
      Offset(c.dx, c.dy + r * 0.28),
      cross,
    );
  }

  /// 绘制日耀套装插画：太阳芒冠与竖琴拨片/琴桥/羽翼/皇冠。
  void _paintSolarMotif(
    Canvas canvas,
    Offset c,
    double u,
    Color primary,
    Color rim,
  ) {
    final Paint rayPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..color = primary.withValues(alpha: 0.72);
    for (int i = 0; i < 8; i++) {
      final double a = i * math.pi * 0.25;
      canvas.drawLine(
        Offset(c.dx + math.cos(a) * u * 0.58, c.dy + math.sin(a) * u * 0.58),
        Offset(c.dx + math.cos(a) * u * 0.94, c.dy + math.sin(a) * u * 0.94),
        rayPaint,
      );
    }

    if (slotTitle == 'Crown') {
      final Path crown = Path()
        ..moveTo(c.dx - u * 0.68, c.dy + u * 0.42)
        ..lineTo(c.dx - u * 0.56, c.dy - u * 0.26)
        ..lineTo(c.dx - u * 0.22, c.dy + u * 0.06)
        ..lineTo(c.dx, c.dy - u * 0.64)
        ..lineTo(c.dx + u * 0.22, c.dy + u * 0.06)
        ..lineTo(c.dx + u * 0.56, c.dy - u * 0.26)
        ..lineTo(c.dx + u * 0.68, c.dy + u * 0.42)
        ..close();
      canvas.drawPath(crown, Paint()..color = primary);
      canvas.drawCircle(
        Offset(c.dx, c.dy + u * 0.12),
        u * 0.16,
        Paint()..color = rim,
      );
    } else if (slotTitle == 'Core') {
      final Path arch = Path()
        ..moveTo(c.dx - u * 0.64, c.dy + u * 0.46)
        ..quadraticBezierTo(
          c.dx,
          c.dy - u * 0.72,
          c.dx + u * 0.64,
          c.dy + u * 0.46,
        );
      canvas.drawPath(
        arch,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..color = primary,
      );
      for (int s = -1; s <= 1; s++) {
        final double sx = c.dx + s * u * 0.24;
        canvas.drawLine(
          Offset(sx, c.dy - u * 0.22 + s.abs() * u * 0.14),
          Offset(sx, c.dy + u * 0.46),
          Paint()
            ..color = rim
            ..strokeWidth = 1.4,
        );
      }
    } else {
      final Path pick = Path()
        ..moveTo(c.dx, c.dy + u * 0.74)
        ..cubicTo(
          c.dx - u * 0.72,
          c.dy + u * 0.05,
          c.dx - u * 0.52,
          c.dy - u * 0.68,
          c.dx,
          c.dy - u * 0.62,
        )
        ..cubicTo(
          c.dx + u * 0.52,
          c.dy - u * 0.68,
          c.dx + u * 0.72,
          c.dy + u * 0.05,
          c.dx,
          c.dy + u * 0.74,
        )
        ..close();
      canvas.drawPath(pick, Paint()..color = primary);
      canvas.drawCircle(
        Offset(c.dx, c.dy - u * 0.08),
        u * 0.22,
        Paint()..color = rim,
      );
    }
  }

  /// 绘制余烬套装插画：黑曜战鼓槌、熔岩火焰与锻铜震环。
  void _paintEmberMotif(
    Canvas canvas,
    Offset c,
    double u,
    Color primary,
    Color rim,
  ) {
    final Path flame = Path()
      ..moveTo(c.dx, c.dy - u * 0.86)
      ..cubicTo(
        c.dx + u * 0.66,
        c.dy - u * 0.28,
        c.dx + u * 0.58,
        c.dy + u * 0.58,
        c.dx,
        c.dy + u * 0.72,
      )
      ..cubicTo(
        c.dx - u * 0.58,
        c.dy + u * 0.58,
        c.dx - u * 0.66,
        c.dy - u * 0.28,
        c.dx,
        c.dy - u * 0.86,
      )
      ..close();
    canvas.drawPath(
      flame,
      Paint()..color = primary.withValues(alpha: 0.34),
    );

    if (slotTitle == 'Crest') {
      canvas.drawLine(
        Offset(c.dx - u * 0.48, c.dy + u * 0.56),
        Offset(c.dx + u * 0.24, c.dy - u * 0.18),
        Paint()
          ..color = rim
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );
      canvas.save();
      canvas.translate(c.dx + u * 0.26, c.dy - u * 0.22);
      canvas.rotate(-math.pi * 0.25);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: u * 0.76,
            height: u * 0.46,
          ),
          Radius.circular(u * 0.14),
        ),
        Paint()..color = primary,
      );
      canvas.restore();
    } else {
      canvas.drawCircle(
        c,
        u * 0.58,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..color = primary,
      );
      canvas.drawCircle(c, u * 0.24, Paint()..color = rim);
    }
  }

  /// 绘制潮汐套装插画：螺旋珍珠海螺、珊瑚笛簧与海沫浪冠。
  void _paintTideMotif(
    Canvas canvas,
    Offset c,
    double u,
    Color primary,
    Color rim,
  ) {
    final Path spiral = Path()..moveTo(c.dx, c.dy);
    for (int step = 1; step <= 20; step++) {
      final double t = step / 20.0;
      final double angle = t * math.pi * 2.85;
      final double rad = u * 0.12 + u * 0.66 * t;
      spiral.lineTo(
        c.dx + math.cos(angle) * rad,
        c.dy + math.sin(angle) * rad,
      );
    }
    canvas.drawPath(
      spiral,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..color = primary,
    );
    canvas.drawCircle(
      Offset(c.dx - u * 0.04, c.dy - u * 0.04),
      u * 0.25,
      Paint()..color = rim,
    );
    canvas.drawCircle(
      Offset(c.dx + u * 0.44, c.dy - u * 0.42),
      u * 0.11,
      Paint()..color = primary.withValues(alpha: 0.85),
    );
  }

  /// 绘制星穹套装插画：星辰钟琴、棱镜音叉与星盘轨道。
  void _paintAstralMotif(
    Canvas canvas,
    Offset c,
    double u,
    Color primary,
    Color rim,
  ) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-0.42);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: u * 1.56,
        height: u * 0.68,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = rim.withValues(alpha: 0.75),
    );
    canvas.restore();

    if (slotTitle == 'Core') {
      final Path bell = Path()
        ..moveTo(c.dx - u * 0.52, c.dy + u * 0.36)
        ..quadraticBezierTo(
          c.dx - u * 0.36,
          c.dy - u * 0.54,
          c.dx,
          c.dy - u * 0.58,
        )
        ..quadraticBezierTo(
          c.dx + u * 0.36,
          c.dy - u * 0.54,
          c.dx + u * 0.52,
          c.dy + u * 0.36,
        )
        ..close();
      canvas.drawPath(bell, Paint()..color = primary);
      canvas.drawCircle(
        Offset(c.dx, c.dy + u * 0.50),
        u * 0.15,
        Paint()..color = rim,
      );
    } else {
      final Path star = Path()
        ..moveTo(c.dx, c.dy - u * 0.78)
        ..lineTo(c.dx + u * 0.24, c.dy - u * 0.24)
        ..lineTo(c.dx + u * 0.78, c.dy)
        ..lineTo(c.dx + u * 0.24, c.dy + u * 0.24)
        ..lineTo(c.dx, c.dy + u * 0.78)
        ..lineTo(c.dx - u * 0.24, c.dy + u * 0.24)
        ..lineTo(c.dx - u * 0.78, c.dy)
        ..lineTo(c.dx - u * 0.24, c.dy - u * 0.24)
        ..close();
      canvas.drawPath(star, Paint()..color = primary);
      canvas.drawCircle(c, u * 0.18, Paint()..color = rim);
    }
  }

  @override
  bool shouldRepaint(RelicEmblemPainter oldDelegate) {
    return oldDelegate.element != element ||
        oldDelegate.slotTitle != slotTitle ||
        oldDelegate.rarityCost != rarityCost ||
        oldDelegate.isLight != isLight ||
        oldDelegate.isEquipped != isEquipped ||
        oldDelegate.isEmptySocket != isEmptySocket;
  }
}

/// 十六枚元素遗物插画锻造与三槽视觉镶嵌面板组件。
///
/// 【职责说明】展示带 `KinSpriteAvatar` 精灵徽章的镶嵌总览顶栏、3 枚磨砂玻璃宝石辉光边视觉镶嵌槽卡（Crest / Core / Crown）、元素着色共鸣胶囊，以及镶嵌绿松石/紫水晶/璀璨金稀有度辉光边的 16 枚元素遗物锻造卡片列表。
/// 【设计模式】状态化筛选面板组件（Stateful Filterable Panel）结合 `RelicEmblemPainter` 矢量徽章。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），彻底消除表格感与省略号截断，保持 >=48dp 无障碍触控热区。
class SanctuaryRelicForgePanel extends StatefulWidget {
  /// 创建元素遗物插画锻造与镶嵌面板。
  const SanctuaryRelicForgePanel({
    required this.sanctuaryState,
    required this.onForgeRelic,
    required this.onEquipRelic,
    required this.onUnequipSlot,
    this.maxListHeight = 250.0,
    super.key,
  });

  /// 当前庇护所聚合状态。
  final SanctuaryState sanctuaryState;

  /// 点击消耗碎片锻造指定遗物 ID 的回调。
  final ValueChanged<String> onForgeRelic;

  /// 点击将已锻造遗物装备到当前灵宠身上的回调。
  final ValueChanged<String> onEquipRelic;

  /// 点击卸下当前灵宠指定槽位（0..2）遗物的回调。
  final ValueChanged<int> onUnequipSlot;

  /// 遗物列表滚动区的最大高度。
  final double maxListHeight;

  @override
  State<SanctuaryRelicForgePanel> createState() =>
      _SanctuaryRelicForgePanelState();
}

class _SanctuaryRelicForgePanelState extends State<SanctuaryRelicForgePanel> {
  /// 三枚遗物插槽的默认仪式部位标题。
  static const List<String> _defaultSlotTitles = <String>[
    'Crest',
    'Core',
    'Crown',
  ];

  /// 当前选中的元素套装页签索引（0 Solar / 1 Ember / 2 Tide / 3 Astral）。
  int _selectedElementIndex = 0;

  /// 按遗物锻造碎片成本推导对应的宝石稀有度（45-50 Rare，60-70 Epic，80+ Legendary）。
  static _JeweledRarityTier _rarityForCost(int forgeCostShards) {
    if (forgeCostShards >= 80) {
      return _JeweledRarityTier.legendary;
    }
    if (forgeCostShards >= 60) {
      return _JeweledRarityTier.epic;
    }
    return _JeweledRarityTier.rare;
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final KinCompanionState companion = widget.sanctuaryState.selectedCompanion;
    final SanctuaryCombatBonus bonus =
        widget.sanctuaryState.computeCombatBonus();
    final RelicElement currentElement =
        RelicElement.values[_selectedElementIndex];
    final List<RelicDefinition> filteredRelics =
        SanctuaryCatalog.relicsForElement(currentElement);
    final List<_FormattedSynergyChip> synergyChips =
        _collectCompactSynergyChips(companion, bonus);
    final Color fadeColor = theme.isLight
        ? const Color(0xECF7F2E7)
        : const Color(0xEC0D1528);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            _WorkshopCompanionHeaderBadge(companion: companion),
            const SizedBox(width: 8.0),
            Expanded(
              child: Text(
                '${companion.customName} Sockets (${companion.equippedRelicIds.length}/${SanctuaryCatalog.maxRelicSlotsPerKin}) · Fav ${companion.favoriteRelicElement.displayName}',
                softWrap: true,
                style: theme.typography.caption.copyWith(
                  color: theme.colors.inkPrimary,
                ),
              ),
            ),
            const SizedBox(width: 6.0),
            KinBadge(
              label: '${widget.sanctuaryState.forgedRelicIds.length}/16 Forged',
              tone: KinBadgeTone.accent,
              compact: true,
            ),
          ],
        ),
        const SizedBox(height: 6.0),
        Row(
          children: <Widget>[
            for (int slot = 0;
                slot < SanctuaryCatalog.maxRelicSlotsPerKin;
                slot++) ...<Widget>[
              if (slot > 0) const SizedBox(width: 6.0),
              Expanded(child: _buildVisualSocketCard(theme, companion, slot)),
            ],
          ],
        ),
        if (synergyChips.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6.0),
          Wrap(
            spacing: 5.0,
            runSpacing: 5.0,
            children: <Widget>[
              for (final _FormattedSynergyChip chip in synergyChips)
                _buildElementSynergyChip(theme, chip),
            ],
          ),
        ],
        const SizedBox(height: 8.0),
        KinSegmentedBar(
          segments: <String>[
            for (final RelicElement elem in RelicElement.values)
              elem.displayName,
          ],
          selectedIndex: _selectedElementIndex,
          onSelected: (int idx) => setState(() => _selectedElementIndex = idx),
        ),
        const SizedBox(height: 8.0),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: widget.maxListHeight),
          child: Stack(
            children: <Widget>[
              SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 22.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (final RelicDefinition relic in filteredRelics)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: _buildIllustratedRelicCard(
                          theme,
                          companion,
                          relic,
                        ),
                      ),
                  ],
                ),
              ),
              Positioned(
                left: 0.0,
                right: 0.0,
                bottom: 0.0,
                height: 18.0,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          fadeColor.withValues(alpha: 0.0),
                          fadeColor,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 将已激活的本命元素与 2/4 件套共鸣转换为紧凑、零截断的元素着色胶囊模型列表。
  List<_FormattedSynergyChip> _collectCompactSynergyChips(
    KinCompanionState companion,
    SanctuaryCombatBonus bonus,
  ) {
    final List<_FormattedSynergyChip> chips = <_FormattedSynergyChip>[];
    if (bonus.favoriteElementResonanceCount > 0) {
      final RelicElement fav = companion.favoriteRelicElement;
      chips.add(
        _FormattedSynergyChip(
          element: fav,
          label:
              'Fav ${fav.displayName} x${bonus.favoriteElementResonanceCount} (+35%)',
          isFavoriteResonance: true,
        ),
      );
    }

    final Map<RelicElement, int> setCounts = widget.sanctuaryState
        .countEquippedElementsAcrossChoir(focusSpecies: companion.species);
    for (final RelicElement elem in RelicElement.values) {
      final int count = setCounts[elem] ?? 0;
      if (count >= 2) {
        chips.add(
          _FormattedSynergyChip(
            element: elem,
            label: _compactTwoPieceLabel(elem),
          ),
        );
      }
      if (count >= 4) {
        chips.add(
          _FormattedSynergyChip(
            element: elem,
            label: _compactFourPieceLabel(elem),
          ),
        );
      }
    }
    return chips;
  }

  /// 返回元素二件套的精炼零截断英文词条摘要。
  String _compactTwoPieceLabel(RelicElement element) {
    return switch (element) {
      RelicElement.solar => 'Solar 2pc · +10% ATK, +12% Sync',
      RelicElement.ember => 'Ember 2pc · +12% ATK, -6% CD',
      RelicElement.tide => 'Tide 2pc · +24 Shield, +16ms Parry',
      RelicElement.astral => 'Astral 2pc · +18% Sync, -6% CD',
    };
  }

  /// 返回元素四件套的精炼零截断英文词条摘要。
  String _compactFourPieceLabel(RelicElement element) {
    return switch (element) {
      RelicElement.solar => 'Solar 4pc · +18% ATK, +15ms Parry',
      RelicElement.ember => 'Ember 4pc · +20% ATK, +1 Dash',
      RelicElement.tide => 'Tide 4pc · +48 Shield, -8% CD',
      RelicElement.astral => 'Astral 4pc · +30% Sync, +1 Dash',
    };
  }

  /// 构建单个带元素色彩编码与完整换行的紧凑套装共鸣胶囊。
  Widget _buildElementSynergyChip(
    KinThemeData theme,
    _FormattedSynergyChip chip,
  ) {
    final ({
      Color primary,
      Color enamel,
      Color rim,
      Color chipBg,
      Color chipInk,
    }) pal = RelicEmblemPainter.paletteFor(
      chip.element,
      isLight: theme.isLight,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: pal.chipBg.withValues(alpha: theme.isLight ? 0.92 : 0.84),
        borderRadius: BorderRadius.circular(theme.surface.controlRadius - 3.0),
        border: Border.all(
          color: pal.primary,
          width: chip.isFavoriteResonance ? 1.5 : 1.15,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3.5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            KinGlyphIcon(
              glyph: KinIconGlyph.sparkle,
              size: 11.0,
              color: pal.primary,
            ),
            const SizedBox(width: 4.0),
            Flexible(
              child: Text(
                chip.label,
                softWrap: true,
                style: theme.typography.caption.copyWith(
                  color: pal.chipInk,
                  fontSize: 10.8,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建带插画遗物纹章徽标与磨砂玻璃宝石辉光边的视觉镶嵌槽位卡（Crest / Core / Crown，满足 >=48dp 点击卸下热区）。
  Widget _buildVisualSocketCard(
    KinThemeData theme,
    KinCompanionState companion,
    int slotIndex,
  ) {
    final String fallbackRole =
        _defaultSlotTitles[slotIndex % _defaultSlotTitles.length];
    final bool occupied = slotIndex < companion.equippedRelicIds.length;

    if (!occupied) {
      final Color emptyGlassTop = theme.isLight
          ? const Color(0xCCFFFFFF)
          : const Color(0x78111B33);
      final Color emptyGlassBottom = theme.isLight
          ? const Color(0xB8EFE9DA)
          : const Color(0x960A1122);

      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 74.0, minWidth: 48.0),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(theme.surface.controlRadius),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[emptyGlassTop, emptyGlassBottom],
            ),
            border: Border.all(
              color: theme.colors.borderStrong.withValues(alpha: 0.55),
              width: theme.surface.strokeWidth,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 5.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  fallbackRole.toUpperCase(),
                  softWrap: true,
                  textAlign: TextAlign.center,
                  style: theme.typography.caption.copyWith(
                    fontSize: 10.0,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 3.0),
                SizedBox(
                  width: 32.0,
                  height: 32.0,
                  child: CustomPaint(
                    painter: RelicEmblemPainter(
                      element: companion.favoriteRelicElement,
                      slotTitle: fallbackRole,
                      isLight: theme.isLight,
                      isEmptySocket: true,
                    ),
                  ),
                ),
                const SizedBox(height: 2.0),
                Text(
                  'Empty',
                  softWrap: true,
                  textAlign: TextAlign.center,
                  style: theme.typography.caption.copyWith(
                    fontSize: 10.0,
                    color: theme.colors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final String relicId = companion.equippedRelicIds[slotIndex];
    final RelicDefinition? def = SanctuaryCatalog.findRelic(relicId);
    final RelicElement elem = def?.element ?? companion.favoriteRelicElement;
    final String roleLabel = def?.slotTitle ?? fallbackRole;
    final int cost = def?.forgeCostShards ?? 60;
    final _JeweledRarityTier rarity = _rarityForCost(cost);
    final _JeweledRarityPalette jewel = _JeweledRarityPalette.resolve(
      rarity,
      isLight: theme.isLight,
      highlighted: true,
    );

    return Semantics(
      button: true,
      label: 'Unequip ${def?.name ?? relicId} from slot ${slotIndex + 1}',
      child: GestureDetector(
        key: ValueKey<String>('sanctuary_unequip_slot_$slotIndex'),
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onUnequipSlot(slotIndex),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 74.0, minWidth: 48.0),
          child: DecoratedBox(
            decoration: jewel.cardDecoration(
              radius: theme.surface.controlRadius,
              highlighted: true,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 6.0,
                vertical: 5.0,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    roleLabel.toUpperCase(),
                    softWrap: true,
                    textAlign: TextAlign.center,
                    style: theme.typography.caption.copyWith(
                      color: jewel.badgeInk,
                      fontSize: 10.2,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.45,
                    ),
                  ),
                  const SizedBox(height: 3.0),
                  SizedBox(
                    width: 34.0,
                    height: 34.0,
                    child: CustomPaint(
                      painter: RelicEmblemPainter(
                        element: elem,
                        slotTitle: roleLabel,
                        rarityCost: cost,
                        isLight: theme.isLight,
                        isEquipped: true,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2.0),
                  Text(
                    '${elem.displayName} · ${rarity.label}',
                    softWrap: true,
                    textAlign: TextAlign.center,
                    style: theme.typography.caption.copyWith(
                      color: jewel.badgeInk,
                      fontSize: 9.8,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.15,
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

  /// 构建带 `RelicEmblemPainter` 插画纹章、宝石稀有度辉光玻璃边与零省略号完整词条的元素遗物卡片。
  Widget _buildIllustratedRelicCard(
    KinThemeData theme,
    KinCompanionState companion,
    RelicDefinition relic,
  ) {
    final bool isForged =
        widget.sanctuaryState.forgedRelicIds.contains(relic.id);
    final KinSpecies? owner = widget.sanctuaryState.ownerOfRelic(relic.id);
    final bool equippedHere = owner == companion.species;
    final bool isFavElem = relic.element == companion.favoriteRelicElement;
    final bool canForge = !isForged &&
        widget.sanctuaryState.resonanceShards >= relic.forgeCostShards;
    final bool canEquip = isForged && companion.unlocked && !equippedHere;

    final _JeweledRarityTier rarity = _rarityForCost(relic.forgeCostShards);
    final _JeweledRarityPalette jewel = _JeweledRarityPalette.resolve(
      rarity,
      isLight: theme.isLight,
      highlighted: equippedHere,
    );
    final ({
      Color primary,
      Color enamel,
      Color rim,
      Color chipBg,
      Color chipInk,
    }) pal = RelicEmblemPainter.paletteFor(
      relic.element,
      isLight: theme.isLight,
    );

    return DecoratedBox(
      decoration: jewel.cardDecoration(
        radius: theme.surface.controlRadius,
        highlighted: equippedHere,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 7.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            SizedBox(
              width: 44.0,
              height: 44.0,
              child: CustomPaint(
                painter: RelicEmblemPainter(
                  element: relic.element,
                  slotTitle: relic.slotTitle,
                  rarityCost: relic.forgeCostShards,
                  isLight: theme.isLight,
                  isEquipped: equippedHere,
                ),
              ),
            ),
            const SizedBox(width: 9.0),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    relic.name,
                    softWrap: true,
                    style: theme.typography.label.copyWith(
                      fontSize: 13.5,
                      letterSpacing: 0.15,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 3.0),
                  Wrap(
                    spacing: 4.0,
                    runSpacing: 3.0,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      _JeweledRarityPill(tier: rarity, isLight: theme.isLight),
                      _buildMiniMetaTag(
                        theme: theme,
                        label: relic.slotTitle,
                        bg: pal.chipBg,
                        fg: pal.chipInk,
                        border: pal.primary.withValues(alpha: 0.65),
                      ),
                      if (isFavElem)
                        _buildMiniMetaTag(
                          theme: theme,
                          label: 'FAV +35%',
                          bg: theme.colors.primary,
                          fg: theme.colors.onPrimary,
                          border: theme.colors.primary,
                        ),
                      if (owner != null && !equippedHere)
                        _buildMiniMetaTag(
                          theme: theme,
                          label: 'On ${owner.displayName}',
                          bg: theme.colors.surfaceElevated,
                          fg: theme.colors.inkSecondary,
                          border: theme.colors.borderStrong,
                        ),
                    ],
                  ),
                  const SizedBox(height: 3.0),
                  Text(
                    relic.description,
                    softWrap: true,
                    style: theme.typography.caption.copyWith(
                      color: theme.colors.inkSecondary,
                      fontSize: 11.2,
                      letterSpacing: 0.15,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8.0),
            if (!isForged)
              KinButton(
                key: ValueKey<String>('sanctuary_forge_relic_${relic.id}'),
                label: 'Forge (${relic.forgeCostShards})',
                compact: true,
                minWidth: 72.0,
                semanticLabel:
                    'Forge ${relic.name} for ${relic.forgeCostShards} Shards',
                variant: KinButtonVariant.primary,
                enabled: canForge,
                onPressed: canForge ? () => widget.onForgeRelic(relic.id) : null,
              )
            else
              KinButton(
                key: ValueKey<String>('sanctuary_equip_relic_${relic.id}'),
                label: equippedHere ? 'Equipped' : 'Equip',
                compact: true,
                minWidth: 70.0,
                semanticLabel: 'Equip ${relic.name}',
                variant: equippedHere
                    ? KinButtonVariant.secondary
                    : KinButtonVariant.primary,
                enabled: canEquip,
                onPressed: canEquip ? () => widget.onEquipRelic(relic.id) : null,
              ),
          ],
        ),
      ),
    );
  }

  /// 构建遗物标题下方的轻量属性小标签，避免抢占主标题横向宽度导致省略号。
  Widget _buildMiniMetaTag({
    required KinThemeData theme,
    required String label,
    required Color bg,
    required Color fg,
    required Color border,
  }) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(theme.surface.pillRadius),
        border: Border.all(color: border, width: 1.0),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 1.5),
        child: Text(
          label,
          softWrap: true,
          style: theme.typography.caption.copyWith(
            color: fg,
            fontSize: 9.8,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.25,
          ),
        ),
      ),
    );
  }
}

/// 精炼元素套装共鸣胶囊视图数据项。
class _FormattedSynergyChip {
  /// 构造精炼元素套装共鸣胶囊数据项。
  const _FormattedSynergyChip({
    required this.element,
    required this.label,
    this.isFavoriteResonance = false,
  });

  /// 胶囊对应的元素套装主题。
  final RelicElement element;

  /// 完整不截断的共鸣英文短语。
  final String label;

  /// 是否为灵宠本命元素 +35% 共鸣词条。
  final bool isFavoriteResonance;
}

/// 零 Material 依赖的灵宠重命名表单组件。
///
/// 【职责说明】基于纯 `EditableText`（>=48dp 磨砂金边输入热区与选区高亮）与音律预设词条提供灵宠英文改名输入，提交后触发支持 Undo/Redo 的 `RenameKinCommand`。
/// 【设计模式】状态化表单组件（Stateful Form Widget）。
/// 【设计原则】单一职责原则（SRP），严格规避 `material.dart` `TextField` 依赖。
class SanctuaryRenameDialogContent extends StatefulWidget {
  /// 创建零 Material 灵宠重命名表单。
  const SanctuaryRenameDialogContent({
    required this.initialName,
    required this.species,
    required this.onSubmitName,
    super.key,
  });

  /// 当前灵宠已生效的名字。
  final String initialName;

  /// 当前重命名的灵宠种族。
  final KinSpecies species;

  /// 确认提交新昵称的回调。
  final ValueChanged<String> onSubmitName;

  @override
  State<SanctuaryRenameDialogContent> createState() =>
      _SanctuaryRenameDialogContentState();
}

class _SanctuaryRenameDialogContentState
    extends State<SanctuaryRenameDialogContent> {
  /// 纯 `widgets.dart` 文本编辑控制器。
  late final TextEditingController _textController;

  /// 纯 `widgets.dart` 焦点节点。
  late final FocusNode _focusNode;

  /// 便捷音律灵宠候选名字列表。
  static const List<String> _presetNames = <String>[
    'Solstice',
    'Aria',
    'Cadenza',
    'Zephyr',
  ];

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.initialName);
    _focusNode = FocusNode();
  }

  @override
  void dispose() {
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final _JeweledRarityPalette goldGlass = _JeweledRarityPalette.resolve(
      _JeweledRarityTier.legendary,
      isLight: theme.isLight,
      highlighted: true,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _focusNode.requestFocus,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: theme.spacing.minTouchTarget,
            ),
            child: DecoratedBox(
              decoration: goldGlass.cardDecoration(
                radius: theme.surface.controlRadius,
                highlighted: true,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: theme.spacing.sm,
                  vertical: theme.spacing.sm,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: EditableText(
                    key: const ValueKey<String>('sanctuary_rename_editable'),
                    controller: _textController,
                    focusNode: _focusNode,
                    style: theme.typography.body,
                    cursorColor: theme.colors.primary,
                    backgroundCursorColor: theme.colors.borderSubtle,
                    selectionColor:
                        theme.colors.primary.withValues(alpha: 0.35),
                    onSubmitted: widget.onSubmitName,
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(height: theme.spacing.xs),
        Wrap(
          spacing: 6.0,
          runSpacing: 6.0,
          children: <Widget>[
            for (final String preset in _presetNames)
              KinButton(
                label: preset,
                compact: true,
                variant: KinButtonVariant.secondary,
                onPressed: () {
                  setState(() {
                    _textController.text = preset;
                  });
                },
              ),
          ],
        ),
        SizedBox(height: theme.spacing.sm),
        KinButton(
          key: const ValueKey<String>('sanctuary_confirm_rename'),
          label: 'Confirm Name',
          leadingIcon: KinIconGlyph.check,
          expanded: true,
          onPressed: () => widget.onSubmitName(_textController.text),
        ),
      ],
    );
  }
}

/// 三阶进化庆典仪式全屏动画浮层组件（Lv 10 Resonant / Lv 20 Ascended）。
///
/// 【职责说明】在灵宠跨越 10 级或 20 级进化里程碑时，渲染全屏金色礼赞射线、环绕径向星芒光轮、168dp 大尺寸高光 `KinSpriteAvatar` 升华立绘、阶级演进胶囊及新解锁加成横幅。
/// 【设计模式】装饰浮层组件（Ceremony Overlay Widget）结合 `KinSpriteAvatar` 与双层星芒 `CustomPainter`。
/// 【设计原则】单一职责原则（SRP），通过高精精灵立绘与纯数学庆典星环呈现高规格成长升华仪式。
class SanctuaryEvolutionCeremonyOverlay extends StatelessWidget {
  /// 创建三阶进化庆典全屏浮层。
  const SanctuaryEvolutionCeremonyOverlay({
    required this.ceremony,
    required this.beatPhase,
    required this.elapsedTimeSec,
    required this.onDismiss,
    super.key,
  });

  /// 本次进化庆典的前后阶级与等级快照。
  final EvolutionCeremonySnapshot ceremony;

  /// 当前节拍相位。
  final double beatPhase;

  /// 连续动画运行秒数。
  final double elapsedTimeSec;

  /// 点击完成庆典并关闭浮层的回调。
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final KinVisualSpecies visualSpecies =
        SanctuaryVisualBridge.toVisualSpecies(ceremony.species);
    final Color stemColor =
        SanctuaryVisualBridge.stemAuraColor(ceremony.species, theme);
    final _JeweledRarityPalette goldPalette = _JeweledRarityPalette.resolve(
      _JeweledRarityTier.legendary,
      isLight: theme.isLight,
      highlighted: true,
    );

    return Stack(
      key: const ValueKey<String>('sanctuary_evolution_ceremony'),
      children: <Widget>[
        Positioned.fill(
          child: ColoredBox(color: theme.colors.surfaceScrim),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _CeremonyStarburstPainter(
                primaryColor: theme.colors.primary,
                accentColor: stemColor,
                time: elapsedTimeSec,
                beatPhase: beatPhase,
              ),
            ),
          ),
        ),
        Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(theme.spacing.md),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440.0),
              child: KinCard(
                translucent: true,
                elevated: true,
                decorators: <IKinSurfaceDecorator>[
                  BeatGlowDecorator(beatPhase: beatPhase, intensity: 1.3),
                ],
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    KinBadge(
                      label: 'EVOLUTION CEREMONY · LV.${ceremony.reachedLevel}',
                      icon: KinIconGlyph.sparkle,
                      tone: KinBadgeTone.primary,
                    ),
                    SizedBox(height: theme.spacing.xs),
                    Text(
                      ceremony.headline,
                      textAlign: TextAlign.center,
                      style: theme.typography.headline,
                    ),
                    const SizedBox(height: 6.0),
                    SizedBox(
                      width: 212.0,
                      height: 196.0,
                      child: Stack(
                        alignment: Alignment.center,
                        children: <Widget>[
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _CeremonyCompanionCrownPainter(
                                  goldColor: goldPalette.rim,
                                  speciesColor: stemColor,
                                  time: elapsedTimeSec,
                                  beatPhase: beatPhase,
                                  isLight: theme.isLight,
                                ),
                              ),
                            ),
                          ),
                          KinSpriteAvatar(
                            species: visualSpecies,
                            size: 168.0,
                            tierIndex: SanctuaryVisualBridge.toTierIndex(
                              ceremony.toTier,
                            ),
                            mood: KinVisualMood.playful,
                            beatPhase: beatPhase,
                            stemGlow: 0.95,
                            accentColor: stemColor,
                            showEvolutionHalo: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6.0),
                    DecoratedBox(
                      decoration: goldPalette.cardDecoration(
                        radius: theme.surface.pillRadius,
                        highlighted: true,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14.0,
                          vertical: 5.5,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              ceremony.fromTier.displayName,
                              style: theme.typography.caption.copyWith(
                                color: theme.colors.inkSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 8.0),
                            KinGlyphIcon(
                              glyph: KinIconGlyph.sparkle,
                              size: 15.0,
                              color: goldPalette.rim,
                            ),
                            const SizedBox(width: 8.0),
                            Text(
                              ceremony.toTier.displayName,
                              style: theme.typography.label.copyWith(
                                color: goldPalette.badgeInk,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: theme.spacing.sm),
                    KinToastBanner(
                      message: ceremony.rewardSummary,
                      tone: KinToastTone.success,
                    ),
                    SizedBox(height: theme.spacing.sm),
                    KinButton(
                      key: const ValueKey<String>('sanctuary_dismiss_ceremony'),
                      label: 'Celebrate Ascension',
                      leadingIcon: KinIconGlyph.check,
                      expanded: true,
                      onPressed: onDismiss,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 进化庆典主角 `KinSpriteAvatar` 背后的环绕星芒光轮与金色礼赞光束绘制器。
class _CeremonyCompanionCrownPainter extends CustomPainter {
  /// 构造主角环绕星芒与金色礼赞光束绘制器。
  const _CeremonyCompanionCrownPainter({
    required this.goldColor,
    required this.speciesColor,
    required this.time,
    required this.beatPhase,
    required this.isLight,
  });

  /// 庆典璀璨金主色。
  final Color goldColor;

  /// 灵宠声部主题光晕色。
  final Color speciesColor;

  /// 连续动画时间（秒）。
  final double time;

  /// 当前节拍相位。
  final double beatPhase;

  /// 当前是否为浅色极性模式。
  final bool isLight;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Offset c = Offset(size.width * 0.5, size.height * 0.5);
    final double r = math.min(size.width, size.height) * 0.48;
    final double pulse = math.exp(-3.4 * (beatPhase % 1.0));

    // 1. 中心金色与声部双色柔光背光球
    canvas.drawCircle(
      c,
      r * (0.98 + 0.05 * pulse),
      Paint()
        ..shader = ui.Gradient.radial(
          c,
          r * 1.02,
          <Color>[
            goldColor.withValues(alpha: (isLight ? 0.28 : 0.36) + 0.10 * pulse),
            speciesColor.withValues(alpha: isLight ? 0.14 : 0.20),
            goldColor.withValues(alpha: 0.0),
          ],
          const <double>[0.0, 0.58, 1.0],
        ),
    );

    // 2. 16 道金色庆典放射光束（长短交替随时间缓慢旋转）
    const int beamCount = 16;
    for (int i = 0; i < beamCount; i++) {
      final bool major = i.isEven;
      final double angle = time * 0.42 + (i / beamCount) * math.pi * 2.0;
      final double inner = r * 0.54;
      final double outer = r * (major ? (1.03 + 0.06 * pulse) : 0.86);
      canvas.drawLine(
        Offset(c.dx + math.cos(angle) * inner, c.dy + math.sin(angle) * inner),
        Offset(c.dx + math.cos(angle) * outer, c.dy + math.sin(angle) * outer),
        Paint()
          ..color = (major ? goldColor : speciesColor)
              .withValues(alpha: (major ? 0.52 : 0.34) + 0.14 * pulse)
          ..strokeWidth = major ? 2.2 : 1.3
          ..strokeCap = StrokeCap.round,
      );
    }

    // 3. 环绕轨道上的 6 颗四角星芒（Orbiting Radial Starbursts）
    const int starCount = 6;
    for (int s = 0; s < starCount; s++) {
      final double orbitA = -time * 0.65 + (s / starCount) * math.pi * 2.0;
      final double orbitR = r * (0.86 + 0.04 * math.sin(time * 2.0 + s));
      final Offset sc = Offset(
        c.dx + math.cos(orbitA) * orbitR,
        c.dy + math.sin(orbitA) * orbitR,
      );
      final double sr = (s.isEven ? 6.2 : 4.6) + 1.4 * pulse;
      final Path star = Path()
        ..moveTo(sc.dx, sc.dy - sr)
        ..lineTo(sc.dx + sr * 0.28, sc.dy - sr * 0.28)
        ..lineTo(sc.dx + sr, sc.dy)
        ..lineTo(sc.dx + sr * 0.28, sc.dy + sr * 0.28)
        ..lineTo(sc.dx, sc.dy + sr)
        ..lineTo(sc.dx - sr * 0.28, sc.dy + sr * 0.28)
        ..lineTo(sc.dx - sr, sc.dy)
        ..lineTo(sc.dx - sr * 0.28, sc.dy - sr * 0.28)
        ..close();
      canvas.drawPath(
        star,
        Paint()
          ..color = (s.isEven ? goldColor : speciesColor)
              .withValues(alpha: 0.88),
      );
    }
  }

  @override
  bool shouldRepaint(_CeremonyCompanionCrownPainter oldDelegate) {
    return oldDelegate.goldColor != goldColor ||
        oldDelegate.speciesColor != speciesColor ||
        oldDelegate.time != time ||
        oldDelegate.beatPhase != beatPhase ||
        oldDelegate.isLight != isLight;
  }
}

/// 进化庆典全屏背景旋转星环与金色礼赞光芒绘制器。
class _CeremonyStarburstPainter extends CustomPainter {
  /// 构造进化庆典背景旋转星环绘制器。
  const _CeremonyStarburstPainter({
    required this.primaryColor,
    required this.accentColor,
    required this.time,
    required this.beatPhase,
  });

  /// 主星芒金色。
  final Color primaryColor;

  /// 次共鸣声部环颜色。
  final Color accentColor;

  /// 连续动画时间（秒）。
  final double time;

  /// 节拍相位。
  final double beatPhase;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Offset center = Offset(size.width * 0.5, size.height * 0.5);
    final double radius = math.min(size.width, size.height) * 0.45;
    final double pulse = math.exp(-3.6 * (beatPhase % 1.0));

    for (int ring = 1; ring <= 2; ring++) {
      canvas.drawCircle(
        center,
        radius * (0.58 * ring + 0.05 * pulse),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = (ring == 1 ? primaryColor : accentColor)
              .withValues(alpha: 0.28 + 0.14 * pulse),
      );
    }

    const int rayCount = 16;
    for (int i = 0; i < rayCount; i++) {
      final bool major = i.isEven;
      final double a = time * 0.35 + (i / rayCount) * math.pi * 2.0;
      canvas.drawLine(
        Offset(
          center.dx + math.cos(a) * radius * 0.44,
          center.dy + math.sin(a) * radius * 0.44,
        ),
        Offset(
          center.dx + math.cos(a) * radius * ((major ? 1.12 : 0.92) + 0.08 * pulse),
          center.dy + math.sin(a) * radius * ((major ? 1.12 : 0.92) + 0.08 * pulse),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = major ? 2.2 : 1.4
          ..strokeCap = StrokeCap.round
          ..color = (major ? primaryColor : accentColor)
              .withValues(alpha: (major ? 0.28 : 0.18) + 0.18 * pulse),
      );
    }
  }

  @override
  bool shouldRepaint(_CeremonyStarburstPainter oldDelegate) {
    return oldDelegate.time != time ||
        oldDelegate.beatPhase != beatPhase ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.accentColor != accentColor;
  }
}

import 'package:flutter/foundation.dart';

import '../../../design_system/design_system.dart';
import '../../../sensory_engine/sensory_engine.dart';

/// 全球成就所属领域分类枚举。
///
/// 【职责说明】将 18 项全球成就划分为节拍精准、舞台战斗、庇护所养成与殿堂专精四大领域以便筛选与统计。
/// 【设计模式】值对象枚举（Value Object Enum）。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），统一维护分类持久化标识与英文展示标题。
enum AchievementCategory {
  /// 节拍命中与完美卡拍领域。
  rhythm('rhythm', 'Rhythm', KinIconGlyph.musicNote),

  /// 格挡反制、冲刺闪避与首领突破领域。
  combat('combat', 'Combat', KinIconGlyph.sword),

  /// 灵宠抚摸、料理烘焙投喂与三阶进化领域。
  sanctuary('sanctuary', 'Sanctuary', KinIconGlyph.heart),

  /// 战役通关、星辰收集、无尽安可与圣殿赞助专精领域。
  mastery('mastery', 'Mastery', KinIconGlyph.sparkle);

  /// 构造成就分类枚举项并绑定标识、英文标签与自绘矢量图标。
  const AchievementCategory(this.id, this.displayName, this.glyph);

  /// 分类稳定英文存储标识。
  final String id;

  /// 面向玩家展示的纯英文分类名称。
  final String displayName;

  /// 分类关联的设计系统自绘几何图标（严格取自 20 项标准图标集）。
  final KinIconGlyph glyph;

  /// 根据持久化标识解析成就分类，不匹配时回退至节拍分类。
  static AchievementCategory fromId(String? raw) {
    for (final AchievementCategory item in AchievementCategory.values) {
      if (item.id == raw || item.name == raw) {
        return item;
      }
    }
    return AchievementCategory.rhythm;
  }
}

/// 单项全球成就静态元数据定义模型。
///
/// 【职责说明】不可变描述单项成就的唯一 ID、分类、英文标题与达成条件文案、目标阈值及共鸣碎片奖励额。
/// 【设计模式】享元不可变值对象（Flyweight Value Object）。
/// 【设计原则】单一职责原则（SRP），将静态策划数值与玩家动态进度状态彻底分离。
@immutable
class AchievementDefinition {
  /// 构造单项全球成就静态定义。
  const AchievementDefinition({
    required this.id,
    required this.category,
    required this.title,
    required this.description,
    required this.targetValue,
    required this.rewardShards,
    required this.iconGlyph,
  });

  /// 成就全局唯一英文标识符。
  final String id;

  /// 成就归属的领域分类。
  final AchievementCategory category;

  /// 面向玩家展示的英文成就名称。
  final String title;

  /// 面向玩家展示的英文达成条件说明。
  final String description;

  /// 解锁该成就所需的累计目标数值（正整数）。
  final int targetValue;

  /// 达成并领取时发放的共鸣碎片数量。
  final int rewardShards;

  /// 卡片展示使用的设计系统自绘矢量图标。
  final KinIconGlyph iconGlyph;
}

/// 全球 18 项标准成就静态目录注册表。
///
/// 【职责说明】集中维护 Cadence Kin 全部 18 项事件驱动与战役里程碑成就，提供按 ID 与分类的高效检索及初始进度表构造。
/// 【设计模式】注册表目录模式（Catalog Registry）。
/// 【设计原则】单一职责原则（SRP）与迪米特法则（LoD），外部控制器与界面仅通过本目录读取权威成就定义。
class AchievementCatalog {
  /// 私有构造器，禁止外部实例化纯静态成就目录。
  const AchievementCatalog._();

  /// 初次节拍打击成就 ID。
  static const String firstStrike = 'first_strike';

  /// 累计 25 次完美卡拍成就 ID。
  static const String perfect25 = 'perfect_25';

  /// 累计 150 次完美卡拍成就 ID。
  static const String perfect150 = 'perfect_150';

  /// 累计 5 次完美格挡成就 ID。
  static const String parry5 = 'parry_5';

  /// 累计 40 次完美格挡成就 ID。
  static const String parry40 = 'parry_40';

  /// 累计 15 次冲刺闪避成就 ID。
  static const String dash15 = 'dash_15';

  /// 见证 4 次首领阶段切换成就 ID。
  static const String bossPhases4 = 'boss_phases_4';

  /// 通关首关战役成就 ID。
  static const String stageClear1 = 'stage_clear_1';

  /// 通关 10 个战役关卡成就 ID。
  static const String stageClear10 = 'stage_clear_10';

  /// 累计获得 30 颗战役星辰成就 ID。
  static const String stageStars30 = 'stage_stars_30';

  /// 累计抚摸灵宠 10 次成就 ID。
  static const String pet10 = 'pet_10';

  /// 累计投喂料理 5 次成就 ID。
  static const String feed5 = 'feed_5';

  /// 累计投喂料理 20 次成就 ID。
  static const String feed20 = 'feed_20';

  /// 首次进化至二阶共鸣形态成就 ID。
  static const String evolveResonant = 'evolve_resonant';

  /// 首次进化至三阶升华形态成就 ID。
  static const String evolveAscended = 'evolve_ascended';

  /// 完成唤醒试炼新手引导成就 ID。
  static const String onboardingGrad = 'onboarding_grad';

  /// 无尽安可达到第 3 波成就 ID。
  static const String encoreWave3 = 'encore_wave_3';

  /// 完成任意商店购买或权益恢复赞助成就 ID。
  static const String founderSupporter = 'founder_supporter';

  /// 全部 18 项全球成就的权威有序常量列表。
  static const List<AchievementDefinition> definitions =
      <AchievementDefinition>[
    AchievementDefinition(
      id: firstStrike,
      category: AchievementCategory.rhythm,
      title: 'First Resonant Note',
      description: 'Land your very first beat-synced strike in the arena.',
      targetValue: 1,
      rewardShards: 40,
      iconGlyph: KinIconGlyph.musicNote,
    ),
    AchievementDefinition(
      id: perfect25,
      category: AchievementCategory.rhythm,
      title: 'Metronome Heart',
      description: 'Score 25 PERFECT beat strikes across arena performances.',
      targetValue: 25,
      rewardShards: 90,
      iconGlyph: KinIconGlyph.musicNote,
    ),
    AchievementDefinition(
      id: perfect150,
      category: AchievementCategory.rhythm,
      title: 'Chronos Virtuoso',
      description: 'Master the pulse with 150 PERFECT beat strikes.',
      targetValue: 150,
      rewardShards: 180,
      iconGlyph: KinIconGlyph.sparkle,
    ),
    AchievementDefinition(
      id: parry5,
      category: AchievementCategory.combat,
      title: 'Chime Deflector',
      description: 'Deflect 5 telegraphed enemy strikes with a timed parry.',
      targetValue: 5,
      rewardShards: 75,
      iconGlyph: KinIconGlyph.shield,
    ),
    AchievementDefinition(
      id: parry40,
      category: AchievementCategory.combat,
      title: 'Bulwark of Brass',
      description: 'Execute 40 counter-chime parries against hostile cadence.',
      targetValue: 40,
      rewardShards: 160,
      iconGlyph: KinIconGlyph.shield,
    ),
    AchievementDefinition(
      id: dash15,
      category: AchievementCategory.combat,
      title: 'Echo Stepper',
      description: 'Slip through danger with 15 beat-timed dash evades.',
      targetValue: 15,
      rewardShards: 75,
      iconGlyph: KinIconGlyph.arena,
    ),
    AchievementDefinition(
      id: bossPhases4,
      category: AchievementCategory.combat,
      title: 'Tempo Overdrive',
      description: 'Push chapter bosses across 4 musical phase transitions.',
      targetValue: 4,
      rewardShards: 110,
      iconGlyph: KinIconGlyph.sword,
    ),
    AchievementDefinition(
      id: stageClear1,
      category: AchievementCategory.mastery,
      title: 'Curtain Riser',
      description: 'Clear your first campaign movement on the star chart.',
      targetValue: 1,
      rewardShards: 80,
      iconGlyph: KinIconGlyph.campaign,
    ),
    AchievementDefinition(
      id: stageClear10,
      category: AchievementCategory.mastery,
      title: 'Foundry Conqueror',
      description: 'Clear 10 campaign movements across the conservatory acts.',
      targetValue: 10,
      rewardShards: 200,
      iconGlyph: KinIconGlyph.campaign,
    ),
    AchievementDefinition(
      id: stageStars30,
      category: AchievementCategory.mastery,
      title: 'Constellation Weaver',
      description: 'Earn 30 mastery stars across campaign arrangements.',
      targetValue: 30,
      rewardShards: 250,
      iconGlyph: KinIconGlyph.sparkle,
    ),
    AchievementDefinition(
      id: pet10,
      category: AchievementCategory.sanctuary,
      title: 'Gentle Bond',
      description: 'Comfort and pet your musical Kin 10 times in Sanctuary.',
      targetValue: 10,
      rewardShards: 60,
      iconGlyph: KinIconGlyph.heart,
    ),
    AchievementDefinition(
      id: feed5,
      category: AchievementCategory.sanctuary,
      title: 'Harmony Baker',
      description: 'Feed 5 baked treats to nurture your Kin companions.',
      targetValue: 5,
      rewardShards: 75,
      iconGlyph: KinIconGlyph.sanctuary,
    ),
    AchievementDefinition(
      id: feed20,
      category: AchievementCategory.sanctuary,
      title: 'Royal Patissier',
      description: 'Serve 20 artisan sanctuary treats to your ensemble.',
      targetValue: 20,
      rewardShards: 150,
      iconGlyph: KinIconGlyph.sanctuary,
    ),
    AchievementDefinition(
      id: evolveResonant,
      category: AchievementCategory.sanctuary,
      title: 'Resonant Awakening',
      description: 'Guide any Kin companion to its Resonant evolution tier.',
      targetValue: 1,
      rewardShards: 140,
      iconGlyph: KinIconGlyph.sun,
    ),
    AchievementDefinition(
      id: evolveAscended,
      category: AchievementCategory.sanctuary,
      title: 'Ascended Choir',
      description: 'Elevate a Kin companion to the pinnacle Ascended form.',
      targetValue: 1,
      rewardShards: 260,
      iconGlyph: KinIconGlyph.sparkle,
    ),
    AchievementDefinition(
      id: onboardingGrad,
      category: AchievementCategory.mastery,
      title: 'Conservatory Initiate',
      description: 'Complete the awakening conservatory trial graduation.',
      targetValue: 1,
      rewardShards: 100,
      iconGlyph: KinIconGlyph.check,
    ),
    AchievementDefinition(
      id: encoreWave3,
      category: AchievementCategory.mastery,
      title: 'Encore Unbroken',
      description: 'Reach Wave 3 or higher in Endless Encore performance.',
      targetValue: 3,
      rewardShards: 150,
      iconGlyph: KinIconGlyph.play,
    ),
    AchievementDefinition(
      id: founderSupporter,
      category: AchievementCategory.mastery,
      title: 'Conservatory Patron',
      description: 'Complete or restore any Conservatory Vault store item.',
      targetValue: 1,
      rewardShards: 120,
      iconGlyph: KinIconGlyph.profile,
    ),
  ];

  /// 根据成就 ID 查找静态定义，未命中时返回空值。
  static AchievementDefinition? byId(String id) {
    for (final AchievementDefinition def in definitions) {
      if (def.id == id) {
        return def;
      }
    }
    return null;
  }

  /// 按可选分类过滤成就定义列表，传入空值时返回全部 18 项。
  static List<AchievementDefinition> forCategory(
    AchievementCategory? category,
  ) {
    if (category == null) {
      return definitions;
    }
    return List<AchievementDefinition>.unmodifiable(
      definitions.where(
        (AchievementDefinition item) => item.category == category,
      ),
    );
  }

  /// 生成包含全部 18 项成就零进度条目的初始不可变映射表。
  static Map<String, AchievementProgress> initialProgressMap() {
    final Map<String, AchievementProgress> map =
        <String, AchievementProgress>{};
    for (final AchievementDefinition def in definitions) {
      map[def.id] = AchievementProgress(achievementId: def.id);
    }
    return Map<String, AchievementProgress>.unmodifiable(map);
  }
}

/// 单项成就的玩家动态累计进度与领奖状态快照。
///
/// 【职责说明】记录特定成就的当前累计值、解锁布尔位、奖励领取布尔位与 ISO-8601 解锁时间戳，并支持无损 JSON 往返序列化。
/// 【设计模式】不可变状态值对象（Immutable State Value Object）。
/// 【设计原则】单一职责原则（SRP）与防御式反序列化，保证进度非负且已领奖状态必然隐含已解锁。
@immutable
class AchievementProgress {
  /// 构造单项成就进度快照。
  const AchievementProgress({
    required this.achievementId,
    int currentValue = 0,
    this.unlocked = false,
    bool claimed = false,
    this.unlockedAtIso,
  })  : currentValue = currentValue < 0 ? 0 : currentValue,
        claimed = unlocked && claimed;

  /// 关联的成就唯一英文标识符。
  final String achievementId;

  /// 当前已累计达成的非负进度值。
  final int currentValue;

  /// 是否已跨过目标阈值完成解锁。
  final bool unlocked;

  /// 解锁后的共鸣碎片奖励是否已被玩家手动领取。
  final bool claimed;

  /// 首次解锁时刻的 UTC ISO-8601 时间戳文本，未解锁时为空值。
  final String? unlockedAtIso;

  /// 该成就是否处于已解锁但尚未领取奖励的可领奖状态。
  bool get isClaimable => unlocked && !claimed;

  /// 根据目标阈值计算归一化进度比例（0.0 到 1.0）。
  double progressRatio(int targetValue) {
    if (unlocked) {
      return 1.0;
    }
    if (targetValue <= 0) {
      return 0.0;
    }
    return (currentValue / targetValue).clamp(0.0, 1.0);
  }

  /// 复制并更新指定进度属性。
  AchievementProgress copyWith({
    int? currentValue,
    bool? unlocked,
    bool? claimed,
    String? unlockedAtIso,
  }) {
    final bool nextUnlocked = unlocked ?? this.unlocked;
    return AchievementProgress(
      achievementId: achievementId,
      currentValue: currentValue ?? this.currentValue,
      unlocked: nextUnlocked,
      claimed: nextUnlocked && (claimed ?? this.claimed),
      unlockedAtIso: unlockedAtIso ?? this.unlockedAtIso,
    );
  }

  /// 序列化为可存入 `ILocalVault` 的纯基本类型 JSON 映射。
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'achievementId': achievementId,
      'currentValue': currentValue,
      'unlocked': unlocked,
      'claimed': claimed,
      'unlockedAtIso': unlockedAtIso,
    };
  }

  /// 从 JSON 映射安全反序列化成就进度对象。
  static AchievementProgress fromJson(Map<String, Object?> json, {
    required String fallbackId,
  }) {
    final Object? rawId = json['achievementId'];
    final Object? rawCurrent = json['currentValue'];
    final Object? rawUnlocked = json['unlocked'];
    final Object? rawClaimed = json['claimed'];
    final Object? rawTime = json['unlockedAtIso'];

    final String resolvedId =
        rawId is String && rawId.isNotEmpty ? rawId : fallbackId;
    final int parsedValue = rawCurrent is num ? rawCurrent.round() : 0;
    final bool isUnlocked = rawUnlocked is bool ? rawUnlocked : false;
    final bool isClaimed = isUnlocked && (rawClaimed is bool && rawClaimed);

    return AchievementProgress(
      achievementId: resolvedId,
      currentValue: parsedValue < 0 ? 0 : parsedValue,
      unlocked: isUnlocked,
      claimed: isClaimed,
      unlockedAtIso: rawTime is String && rawTime.isNotEmpty ? rawTime : null,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is AchievementProgress &&
        other.achievementId == achievementId &&
        other.currentValue == currentValue &&
        other.unlocked == unlocked &&
        other.claimed == claimed &&
        other.unlockedAtIso == unlockedAtIso;
  }

  @override
  int get hashCode => Object.hash(
        achievementId,
        currentValue,
        unlocked,
        claimed,
        unlockedAtIso,
      );
}

/// 全球商店商品展示规格与碎片发放额度目录。
///
/// 【职责说明】统一维护 4 个全球 StoreKit 2 / Play Billing 7 商品的离线英文展示卡片文案、图标及消耗品碎片发放定额。
/// 【设计模式】常量策略查表（Catalog Specification Lookup）。
/// 【设计原则】单一职责原则（SRP），确保离线无商店宿主时仍能渲染完整透明的非诱导性商店界面。
@immutable
class StoreCatalogSpec {
  /// 构造单项商店展示与发放规格。
  const StoreCatalogSpec({
    required this.productId,
    required this.fallbackTitle,
    required this.fallbackDescription,
    required this.highlightTag,
    required this.fallbackPriceLabel,
    required this.shardGrant,
    required this.isConsumable,
    required this.glyph,
  });

  /// 共鸣碎片小袋单次购买发放碎片数（+250）。
  static const int shardsPouchGrant = 250;

  /// 共鸣碎片宝库单次购买发放碎片数（+1200）。
  static const int shardsVaultGrant = 1200;

  /// 关联的全球标准商品 ID。
  final String productId;

  /// 离线或商店未返回时的英文回退标题。
  final String fallbackTitle;

  /// 面向玩家展示的清晰非诱导性英文权益说明。
  final String fallbackDescription;

  /// 卡片右上角权益亮点英文徽标。
  final String highlightTag;

  /// 离线预览参考价格标签。
  final String fallbackPriceLabel;

  /// 购买后立即发放的共鸣碎片数（非消耗品为 0）。
  final int shardGrant;

  /// 是否为可重复购买的消耗型商品。
  final bool isConsumable;

  /// 商品展示自绘矢量图标。
  final KinIconGlyph glyph;

  /// 官方 4 项全球商品有序展示规格表。
  static const List<StoreCatalogSpec> allSpecs = <StoreCatalogSpec>[
    StoreCatalogSpec(
      productId: BillingProductCatalog.founderPass,
      fallbackTitle: 'Founder Sanctuary Pass',
      fallbackDescription:
          'Permanent conservatory crest, golden metronome aura, and patron archive badge.',
      highlightTag: 'PERMANENT PASS',
      fallbackPriceLabel: r'$4.99',
      shardGrant: 0,
      isConsumable: false,
      glyph: KinIconGlyph.sanctuary,
    ),
    StoreCatalogSpec(
      productId: BillingProductCatalog.astralMelodyPack,
      fallbackTitle: 'Astral Melody Encore Pack',
      fallbackDescription:
          'Unlocks bonus celestial ensemble arrangements and harmonic starlight trails.',
      highlightTag: 'ENCORE STEMS',
      fallbackPriceLabel: r'$2.99',
      shardGrant: 0,
      isConsumable: false,
      glyph: KinIconGlyph.musicNote,
    ),
    StoreCatalogSpec(
      productId: BillingProductCatalog.shardsPouch,
      fallbackTitle: 'Starlight Shards Pouch',
      fallbackDescription:
          'Grants +250 Resonance Shards instantly for sanctuary bakery treats and relic tuning.',
      highlightTag: '+250 SHARDS',
      fallbackPriceLabel: r'$0.99',
      shardGrant: shardsPouchGrant,
      isConsumable: true,
      glyph: KinIconGlyph.sparkle,
    ),
    StoreCatalogSpec(
      productId: BillingProductCatalog.shardsVault,
      fallbackTitle: 'Starlight Shards Vault',
      fallbackDescription:
          'Grants +1200 Resonance Shards instantly for full ensemble evolution feasts.',
      highlightTag: '+1200 SHARDS',
      fallbackPriceLabel: r'$6.99',
      shardGrant: shardsVaultGrant,
      isConsumable: true,
      glyph: KinIconGlyph.sun,
    ),
  ];

  /// 根据商品 ID 查找对应的展示与碎片发放规格。
  static StoreCatalogSpec? byProductId(String productId) {
    for (final StoreCatalogSpec spec in allSpecs) {
      if (spec.productId == productId) {
        return spec;
      }
    }
    return null;
  }

  /// 查询指定商品单次购买应发放的共鸣碎片数。
  static int shardGrantFor(String productId) {
    return byProductId(productId)?.shardGrant ?? 0;
  }
}

/// 个人档案成就、全球商店权益与账单运行时聚合状态模型。
///
/// 【职责说明】不可变承载玩家已拥有的非消耗品通行证、消耗品累计购买次数、18 项成就进度映射，
/// 以及实时商店商品列表、商店在线状态、支付进行中锁位与英文提示横幅文案。
/// 【设计模式】不可变聚合状态快照（Immutable Aggregate State）。
/// 【设计原则】单一职责原则（SRP）与持久化隔离原则，仅将持久权益与成就写入 `ILocalVault`，避免脏写瞬态账单锁。
@immutable
class VaultEntitlementState {
  /// 构造个人档案与商店聚合状态。
  const VaultEntitlementState({
    this.hasFounderPass = false,
    this.hasAstralMelodyPack = false,
    int consumablePurchaseCount = 0,
    required this.progressById,
    this.products = const <StoreProductInfo>[],
    this.storeAvailable = true,
    this.billingInFlight = false,
    this.lastBillingNotice,
  }) : consumablePurchaseCount =
            consumablePurchaseCount < 0 ? 0 : consumablePurchaseCount;

  /// 创建包含全部 18 项初始成就进度的默认状态工厂。
  factory VaultEntitlementState.initial() {
    return VaultEntitlementState(
      progressById: AchievementCatalog.initialProgressMap(),
    );
  }

  /// 档案成就与内购权益在 `ILocalVault` 中的标准持久化键名。
  static const String vaultStorageKey = 'cadence_kin.profile_store.v1';

  /// 偏好设置（主题、操控方案、延迟与音量辅助）在 `ILocalVault` 中的持久化键名。
  static const String settingsStorageKey = 'cadence_kin.profile_settings.v1';

  /// 是否已永久拥有创始人圣殿通行证。
  final bool hasFounderPass;

  /// 是否已永久拥有星穹旋律曲包。
  final bool hasAstralMelodyPack;

  /// 累计成功购买消耗型碎片礼包的总次数。
  final int consumablePurchaseCount;

  /// 按成就 ID 索引的 18 项全球成就进度只读映射表。
  final Map<String, AchievementProgress> progressById;

  /// 当前从原生商店桥接器加载到的实时可售商品列表。
  final List<StoreProductInfo> products;

  /// 当前宿主应用商店连接是否在线可用。
  final bool storeAvailable;

  /// 当前是否有正在执行中的购买或恢复异步请求。
  final bool billingInFlight;

  /// 最近一次内购、恢复或领奖操作产生的英文状态反馈消息。
  final String? lastBillingNotice;

  /// 已达成解锁的成就总数量。
  int get unlockedCount {
    int count = 0;
    for (final AchievementDefinition def in AchievementCatalog.definitions) {
      if (progressFor(def.id).unlocked) {
        count += 1;
      }
    }
    return count;
  }

  /// 已解锁且尚未领取碎片奖励的待领奖成就数量。
  int get claimableCount {
    int count = 0;
    for (final AchievementDefinition def in AchievementCatalog.definitions) {
      if (progressFor(def.id).isClaimable) {
        count += 1;
      }
    }
    return count;
  }

  /// 已完成奖励领取的成就数量。
  int get claimedCount {
    int count = 0;
    for (final AchievementDefinition def in AchievementCatalog.definitions) {
      if (progressFor(def.id).claimed) {
        count += 1;
      }
    }
    return count;
  }

  /// 安全获取指定成就的当前进度，若缺失则返回零进度默认项。
  AchievementProgress progressFor(String achievementId) {
    return progressById[achievementId] ??
        AchievementProgress(achievementId: achievementId);
  }

  /// 查找已加载商店目录中的实时商品元数据，离线或未加载时返回空值。
  StoreProductInfo? productFor(String productId) {
    for (final StoreProductInfo item in products) {
      if (item.productId == productId && item.available) {
        return item;
      }
    }
    return null;
  }

  /// 判断指定非消耗品商品是否已被当前玩家永久拥有。
  bool isProductOwned(String productId) {
    if (productId == BillingProductCatalog.founderPass) {
      return hasFounderPass;
    }
    if (productId == BillingProductCatalog.astralMelodyPack) {
      return hasAstralMelodyPack;
    }
    return false;
  }

  /// 复制并按需替换状态字段，支持显式清空 `lastBillingNotice`。
  VaultEntitlementState copyWith({
    bool? hasFounderPass,
    bool? hasAstralMelodyPack,
    int? consumablePurchaseCount,
    Map<String, AchievementProgress>? progressById,
    List<StoreProductInfo>? products,
    bool? storeAvailable,
    bool? billingInFlight,
    String? lastBillingNotice,
    bool clearBillingNotice = false,
  }) {
    return VaultEntitlementState(
      hasFounderPass: hasFounderPass ?? this.hasFounderPass,
      hasAstralMelodyPack: hasAstralMelodyPack ?? this.hasAstralMelodyPack,
      consumablePurchaseCount:
          consumablePurchaseCount ?? this.consumablePurchaseCount,
      progressById: progressById != null
          ? Map<String, AchievementProgress>.unmodifiable(progressById)
          : this.progressById,
      products: products != null
          ? List<StoreProductInfo>.unmodifiable(products)
          : this.products,
      storeAvailable: storeAvailable ?? this.storeAvailable,
      billingInFlight: billingInFlight ?? this.billingInFlight,
      lastBillingNotice: clearBillingNotice
          ? null
          : (lastBillingNotice ?? this.lastBillingNotice),
    );
  }

  /// 将持久权益与 18 项成就进度编码为 JSON 映射，瞬态 UI 字段不落盘。
  Map<String, Object?> toJson() {
    final Map<String, Object?> serializedProgress = <String, Object?>{};
    for (final AchievementDefinition def in AchievementCatalog.definitions) {
      serializedProgress[def.id] = progressFor(def.id).toJson();
    }
    return <String, Object?>{
      'hasFounderPass': hasFounderPass,
      'hasAstralMelodyPack': hasAstralMelodyPack,
      'consumablePurchaseCount': consumablePurchaseCount,
      'progressById': serializedProgress,
    };
  }

  /// 从持久化 JSON 映射恢复权益与全部 18 项成就进度，自动补齐新增成就默认项。
  static VaultEntitlementState fromJson(Map<String, Object?> json, {
    List<StoreProductInfo> products = const <StoreProductInfo>[],
    bool storeAvailable = true,
    bool billingInFlight = false,
    String? lastBillingNotice,
  }) {
    final Object? rawFounder = json['hasFounderPass'];
    final Object? rawAstral = json['hasAstralMelodyPack'];
    final Object? rawConsumables = json['consumablePurchaseCount'];
    final Object? rawProgressMap = json['progressById'];

    final Map<String, AchievementProgress> mergedProgress =
        <String, AchievementProgress>{};
    for (final AchievementDefinition def in AchievementCatalog.definitions) {
      AchievementProgress resolved = AchievementProgress(achievementId: def.id);
      if (rawProgressMap is Map<Object?, Object?>) {
        final Object? entry = rawProgressMap[def.id];
        if (entry is Map<Object?, Object?>) {
          final Map<String, Object?> typedEntry = <String, Object?>{};
          entry.forEach((Object? key, Object? value) {
            if (key is String) {
              typedEntry[key] = value;
            }
          });
          resolved = AchievementProgress.fromJson(
            typedEntry,
            fallbackId: def.id,
          );
        }
      }
      mergedProgress[def.id] = resolved;
    }

    return VaultEntitlementState(
      hasFounderPass: rawFounder is bool && rawFounder,
      hasAstralMelodyPack: rawAstral is bool && rawAstral,
      consumablePurchaseCount:
          rawConsumables is num ? rawConsumables.round() : 0,
      progressById: Map<String, AchievementProgress>.unmodifiable(
        mergedProgress,
      ),
      products: List<StoreProductInfo>.unmodifiable(products),
      storeAvailable: storeAvailable,
      billingInFlight: billingInFlight,
      lastBillingNotice: lastBillingNotice,
    );
  }
}

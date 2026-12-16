import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import '../../../core/core.dart';
import '../../../sensory_engine/sensory_engine.dart';

/// 战斗灵宠同伴出战配置值对象（与庇护所模块完全解耦）。
///
/// 【职责说明】以纯不可变值对象承载出战灵宠的种族、进化阶数、情绪、等级、料理/遗物/天赋属性加成及自动爆发开关。
/// 【设计模式】不可变值对象（Immutable Value Object）与依赖隔离数据传输契约。
/// 【设计原则】依赖倒置原则（DIP）与迪米特法则（LoD），彻底切断战斗引擎对 `features/sanctuary` 的横向耦合。
@immutable
class CombatCompanionLoadout {
  /// 构造灵宠出战属性快照，全部参数均提供开箱即用的安全默认值。
  const CombatCompanionLoadout({
    this.species = KinSpecies.lyra,
    this.evolutionTier = KinEvolutionTier.hatchling,
    this.mood = KinMood.harmonious,
    this.level = 1,
    this.baseMaxHp = 120,
    this.baseAttack = 24,
    this.attackBonusRatio = 0.0,
    this.maxHpBonus = 0,
    this.shieldBonus = 0,
    this.synergyChargeMultiplier = 1.0,
    this.timingWindowBonusMs = 0.0,
    this.dashCooldownReductionRatio = 0.0,
    this.parryReflectMultiplier = 1.0,
    this.autoSynergy = false,
    this.equippedRelicIds = const <String>[],
    this.activeSetSynergies = const <String>[],
  });

  /// 出战灵宠种族标识（决定专属爆发技与对应主奏声部）。
  final KinSpecies species;

  /// 出战灵宠当前进化形态阶段。
  final KinEvolutionTier evolutionTier;

  /// 出战灵宠当前情绪状态（影响共鸣槽充能倍率）。
  final KinMood mood;

  /// 出战灵宠等级（至少为 1 级）。
  final int level;

  /// 玩家与同伴共享的基础最大生命值。
  final int baseMaxHp;

  /// 基础节拍打击攻击力。
  final int baseAttack;

  /// 来自料理、遗物与天赋树的额外攻击百分比加成（如 0.25 表示 +25%）。
  final double attackBonusRatio;

  /// 来自遗物与天赋的固定生命上限加成。
  final int maxHpBonus;

  /// 开局附带的初始音律护盾点数。
  final int shieldBonus;

  /// 外部提供的共鸣槽充能效率倍率。
  final double synergyChargeMultiplier;

  /// 节拍判定窗口额外宽容毫秒数加成。
  final double timingWindowBonusMs;

  /// 冲刺冷却缩减比例（0.0 到 0.60）。
  final double dashCooldownReductionRatio;

  /// 完美格挡反伤倍率加成。
  final double parryReflectMultiplier;

  /// 是否启用满槽自动释放灵宠爆发技（Auto-Fever）。
  final bool autoSynergy;

  /// 当前镶嵌的元素遗物英文标识只读列表。
  final List<String> equippedRelicIds;

  /// 当前激活的元素遗物套装共鸣标识只读列表（如 `solar_2`、`tide_4`）。
  final List<String> activeSetSynergies;

  /// 计算结算等级与固定加成后的有效最大生命值。
  int get effectiveMaxHp {
    final int safeLevel = math.max(1, level);
    final int tierBonus = switch (evolutionTier) {
      KinEvolutionTier.hatchling => 0,
      KinEvolutionTier.resonant => 24,
      KinEvolutionTier.ascended => 56,
    };
    return math.max(1, baseMaxHp + maxHpBonus + tierBonus + (safeLevel - 1) * 8);
  }

  /// 计算结算等级、进化阶数与百分比加成后的有效基础攻击力。
  int get effectiveAttack {
    final int safeLevel = math.max(1, level);
    final int tierAttack = switch (evolutionTier) {
      KinEvolutionTier.hatchling => 0,
      KinEvolutionTier.resonant => 6,
      KinEvolutionTier.ascended => 14,
    };
    final double raw =
        (baseAttack + tierAttack + (safeLevel - 1) * 3) * (1.0 + attackBonusRatio);
    return math.max(1, raw.round());
  }

  /// 计算综合灵宠情绪与外部遗物倍率后的共鸣充能速率。
  double get effectiveSynergyRate {
    return math.max(0.25, synergyChargeMultiplier * mood.resonanceMultiplier);
  }

  /// 复制并按需替换指定出战属性字段。
  CombatCompanionLoadout copyWith({
    KinSpecies? species,
    KinEvolutionTier? evolutionTier,
    KinMood? mood,
    int? level,
    int? baseMaxHp,
    int? baseAttack,
    double? attackBonusRatio,
    int? maxHpBonus,
    int? shieldBonus,
    double? synergyChargeMultiplier,
    double? timingWindowBonusMs,
    double? dashCooldownReductionRatio,
    double? parryReflectMultiplier,
    bool? autoSynergy,
    List<String>? equippedRelicIds,
    List<String>? activeSetSynergies,
  }) {
    return CombatCompanionLoadout(
      species: species ?? this.species,
      evolutionTier: evolutionTier ?? this.evolutionTier,
      mood: mood ?? this.mood,
      level: level ?? this.level,
      baseMaxHp: baseMaxHp ?? this.baseMaxHp,
      baseAttack: baseAttack ?? this.baseAttack,
      attackBonusRatio: attackBonusRatio ?? this.attackBonusRatio,
      maxHpBonus: maxHpBonus ?? this.maxHpBonus,
      shieldBonus: shieldBonus ?? this.shieldBonus,
      synergyChargeMultiplier:
          synergyChargeMultiplier ?? this.synergyChargeMultiplier,
      timingWindowBonusMs: timingWindowBonusMs ?? this.timingWindowBonusMs,
      dashCooldownReductionRatio:
          dashCooldownReductionRatio ?? this.dashCooldownReductionRatio,
      parryReflectMultiplier:
          parryReflectMultiplier ?? this.parryReflectMultiplier,
      autoSynergy: autoSynergy ?? this.autoSynergy,
      equippedRelicIds: equippedRelicIds ?? this.equippedRelicIds,
      activeSetSynergies: activeSetSynergies ?? this.activeSetSynergies,
    );
  }
}

/// 战场敌人与章节首领原型枚举。
///
/// 【职责说明】集中定义 5 种常规音律敌人、1 位试炼迷你首领与 4 位章节大首领的基础数值与特殊机制标志。
/// 【设计模式】享元元数据枚举（Flyweight Metadata Enum）与策略路由键。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），将静态原型参数与动态 AI 行为策略分离。
enum EnemyArchetype {
  /// 脉动微灵：沿拍点温和环绕逼近并吐出单发节拍音球。
  pulseWisp(
    id: 'pulse_wisp',
    displayName: 'Pulse Wisp',
    isBoss: false,
    baseHp: 52,
    baseSpeed: 0.22,
    contactDamage: 10,
    hitRadius: 0.058,
    startsShielded: false,
    splitsOnDeath: false,
    scoreValue: 80,
  ),

  /// 疾拍突袭者：先锁定冲锋朝向，随后在强拍沿直线高速突刺。
  tempoCharger(
    id: 'tempo_charger',
    displayName: 'Tempo Charger',
    isBoss: false,
    baseHp: 78,
    baseSpeed: 0.30,
    contactDamage: 15,
    hitRadius: 0.066,
    startsShielded: false,
    splitsOnDeath: false,
    scoreValue: 120,
  ),

  /// 和弦炮塔：驻守外环星盘轨道，按节拍发射三音扇形弹幕。
  chordTurret(
    id: 'chord_turret',
    displayName: 'Chord Turret',
    isBoss: false,
    baseHp: 68,
    baseSpeed: 0.11,
    contactDamage: 12,
    hitRadius: 0.064,
    startsShielded: false,
    splitsOnDeath: false,
    scoreValue: 130,
  ),

  /// 圣盾编钟：自带高减伤音律护盾，需完美格挡反制、破盾重锤或太鼓震波击碎护盾。
  aegisBell(
    id: 'aegis_bell',
    displayName: 'Aegis Bell',
    isBoss: false,
    baseHp: 92,
    baseSpeed: 0.16,
    contactDamage: 14,
    hitRadius: 0.074,
    startsShielded: true,
    splitsOnDeath: false,
    scoreValue: 165,
  ),

  /// 裂影幻灵：沿折线游走，首次被击杀时分裂为两只敏捷微灵。
  splitPhantom(
    id: 'split_phantom',
    displayName: 'Split Phantom',
    isBoss: false,
    baseHp: 64,
    baseSpeed: 0.24,
    contactDamage: 11,
    hitRadius: 0.062,
    startsShielded: false,
    splitsOnDeath: true,
    scoreValue: 140,
  ),

  /// 破壳二重奏：新手试炼关迷你首领，发射节奏鲜明的双生和声波便于练习格挡。
  hatchingDuet(
    id: 'hatching_duet',
    displayName: 'Hatching Duet',
    isBoss: true,
    baseHp: 420,
    baseSpeed: 0.17,
    contactDamage: 13,
    hitRadius: 0.110,
    startsShielded: false,
    splitsOnDeath: false,
    scoreValue: 600,
  ),

  /// 荆棘节拍器：第一幕首领，钟摆式扫射藤蔓音弧并在过载阶段倍增扇面。
  briarMetronome(
    id: 'briar_metronome',
    displayName: 'Briar Metronome',
    isBoss: true,
    baseHp: 680,
    baseSpeed: 0.17,
    contactDamage: 16,
    hitRadius: 0.118,
    startsShielded: false,
    splitsOnDeath: false,
    scoreValue: 1200,
  ),

  /// 发条巨钟：第二幕首领，周期性重铸铜钟音律护盾并释放齿轮环形弹幕。
  clockworkBell(
    id: 'clockwork_bell',
    displayName: 'Clockwork Bell',
    isBoss: true,
    baseHp: 860,
    baseSpeed: 0.18,
    contactDamage: 18,
    hitRadius: 0.122,
    startsShielded: true,
    splitsOnDeath: false,
    scoreValue: 1500,
  ),

  /// 利维坦管风琴：第三幕首领，掀起潮汐声浪排炮与深渊螺旋弹幕。
  leviathanOrgan(
    id: 'leviathan_organ',
    displayName: 'Leviathan Organ',
    isBoss: true,
    baseHp: 1050,
    baseSpeed: 0.16,
    contactDamage: 20,
    hitRadius: 0.128,
    startsShielded: false,
    splitsOnDeath: false,
    scoreValue: 1850,
  ),

  /// 无声指挥家：第四幕终局首领，瞬移挥棒、切分音交叉弹幕并在终章进入极速过载。
  silentMaestro(
    id: 'silent_maestro',
    displayName: 'Silent Maestro',
    isBoss: true,
    baseHp: 1280,
    baseSpeed: 0.22,
    contactDamage: 22,
    hitRadius: 0.126,
    startsShielded: false,
    splitsOnDeath: false,
    scoreValue: 2400,
  );

  /// 构造敌人与首领原型枚举常量。
  const EnemyArchetype({
    required this.id,
    required this.displayName,
    required this.isBoss,
    required this.baseHp,
    required this.baseSpeed,
    required this.contactDamage,
    required this.hitRadius,
    required this.startsShielded,
    required this.splitsOnDeath,
    required this.scoreValue,
  });

  /// 稳定英文唯一标识符。
  final String id;

  /// 面向玩家的英文敌人或首领名称。
  final String displayName;

  /// 是否属于首领级单位。
  final bool isBoss;

  /// 标准难度下的基础生命值。
  final int baseHp;

  /// 归一化星盘每秒基础移动速度。
  final double baseSpeed;

  /// 近身接触或弹幕基础伤害值。
  final int contactDamage;

  /// 归一化星盘碰撞判定半径。
  final double hitRadius;

  /// 刷新出场时是否携带音律护盾。
  final bool startsShielded;

  /// 首次被击败时是否分裂出次级微灵。
  final bool splitsOnDeath;

  /// 击败该单位奖励的基础得分。
  final int scoreValue;

  /// 全部 5 种常规非首领敌人原型常量列表。
  static const List<EnemyArchetype> regularArchetypes = <EnemyArchetype>[
    EnemyArchetype.pulseWisp,
    EnemyArchetype.tempoCharger,
    EnemyArchetype.chordTurret,
    EnemyArchetype.aegisBell,
    EnemyArchetype.splitPhantom,
  ];

  /// 全部 5 位首领与迷你首领原型常量列表。
  static const List<EnemyArchetype> bossArchetypes = <EnemyArchetype>[
    EnemyArchetype.hatchingDuet,
    EnemyArchetype.briarMetronome,
    EnemyArchetype.clockworkBell,
    EnemyArchetype.leviathanOrgan,
    EnemyArchetype.silentMaestro,
  ];
}

/// 局内三选一共鸣卡稀有度枚举。
///
/// 【职责说明】划分局内共鸣卡的普通、稀有与神话三级品质及抽取权重。
/// 【设计模式】值对象枚举（Value Object Enum）。
/// 【设计原则】单一职责原则（SRP），统一管理抽卡权重与英文品质标签。
enum ResonanceCardRarity {
  /// 普通共鸣卡，高频基础强化。
  common('common', 'Common', 60),

  /// 稀有共鸣卡，进阶机制蜕变。
  rare('rare', 'Rare', 30),

  /// 神话共鸣卡，核心流派质变。
  mythic('mythic', 'Mythic', 10);

  /// 构造共鸣卡稀有度枚举项。
  const ResonanceCardRarity(this.id, this.displayName, this.drawWeight);

  /// 稳定英文品质标识。
  final String id;

  /// 卡片顶栏英文品质名称。
  final String displayName;

  /// 随机抽卡池中的相对权重。
  final int drawWeight;
}

/// 局内三选一共鸣卡流派分类枚举。
///
/// 【职责说明】将 12 张局内共鸣卡归类为弹道、元素、生存与节拍四大战斗流派。
/// 【设计模式】值对象枚举（Value Object Enum）。
/// 【设计原则】单一职责原则（SRP），支持 UI 按流派着色与图标映射。
enum ResonanceCardCategory {
  /// 弹道强化流派（多重弦矢、穿透与破盾）。
  projectile('projectile', 'Projectile'),

  /// 元素共鸣流派（连锁闪电、日耀灼环与霜冻延音）。
  elemental('elemental', 'Elemental'),

  /// 生存守护流派（完美回血、和声圣盾与幻影步）。
  survival('survival', 'Survival'),

  /// 节拍增幅流派（极速充能、宽容拍窗与交响终章）。
  rhythm('rhythm', 'Rhythm');

  /// 构造共鸣卡流派分类枚举项。
  const ResonanceCardCategory(this.id, this.displayName);

  /// 稳定英文分类标识。
  final String id;

  /// 面向玩家的英文流派标签。
  final String displayName;
}

/// 局内三选一共鸣卡定义模型。
///
/// 【职责说明】描述单张局内共鸣卡的标题、英文效果说明、品质、流派及全部数值/机制增益增量。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】开闭原则（OCP）与单一职责原则（SRP），新增卡牌只需配置增益字段无需改动抽卡框架。
@immutable
class ResonanceCard {
  /// 构造单张局内共鸣卡数据定义。
  const ResonanceCard({
    required this.id,
    required this.title,
    required this.description,
    required this.rarity,
    required this.category,
    this.extraProjectiles = 0,
    this.extraPierce = 0,
    this.rangeBonus = 0.0,
    this.damageMultiplierBonus = 0.0,
    this.shieldBreaker = false,
    this.chainTargets = 0,
    this.auraDps = 0,
    this.chillSlowRatio = 0.0,
    this.healPerPerfectCycle = 0,
    this.maxHpGain = 0,
    this.instantShieldGain = 0,
    this.dashInvulnBonusMs = 0,
    this.dashCooldownReduction = 0.0,
    this.synergyGainBonus = 0.0,
    this.timingWindowBonusMs = 0.0,
    this.perfectDamageBonus = 0.0,
  });

  /// 卡牌唯一英文标识符。
  final String id;

  /// 卡牌英文名称。
  final String title;

  /// 面向玩家的简洁英文机制描述。
  final String description;

  /// 卡牌稀有度等级。
  final ResonanceCardRarity rarity;

  /// 卡牌所属战斗流派。
  final ResonanceCardCategory category;

  /// 每次节拍打击额外增加的音律飞刃数量。
  final int extraProjectiles;

  /// 飞刃额外增加的穿透敌人次数。
  final int extraPierce;

  /// 近战扇形斩与飞刃射程额外比例加成。
  final double rangeBonus;

  /// 全局打击伤害百分比加成。
  final double damageMultiplierBonus;

  /// 是否赋予普通/优秀以上打击直接粉碎敌人音律护盾的能力。
  final bool shieldBreaker;

  /// 命中时跳跃触发连环闪电的额外目标数量。
  final int chainTargets;

  /// 环绕玩家每秒对近身敌人造成的日耀灼烧伤害。
  final int auraDps;

  /// 格挡与冲刺对周围敌人施加的减速比例（0.0 到 0.6）。
  final double chillSlowRatio;

  /// 每累计达成 4 次完美卡拍时自动恢复的生命点数。
  final int healPerPerfectCycle;

  /// 选中该卡时立即提升的最大生命值上限（并同步回复等量生命）。
  final int maxHpGain;

  /// 选中该卡时立即获得的音律护盾值。
  final int instantShieldGain;

  /// 节拍冲刺额外延长的无敌帧毫秒数。
  final int dashInvulnBonusMs;

  /// 节拍冲刺额外缩短的冷却比例。
  final double dashCooldownReduction;

  /// 所有动作获取灵宠爆发槽能量的额外加成比例。
  final double synergyGainBonus;

  /// 完美与优秀拍点判定窗口额外拓宽毫秒数。
  final double timingWindowBonusMs;

  /// 完美卡拍（PERFECT）触发时的额外暴击倍率加成。
  final double perfectDamageBonus;
}

/// 12 张官方局内共鸣卡标准牌库目录。
///
/// 【职责说明】集中维护全部 12 张涵盖弹道、元素、生存、节拍流派的局内三选一共鸣卡并提供确定性检索。
/// 【设计模式】注册表与享元目录模式（Flyweight Catalog）。
/// 【设计原则】单一职责原则（SRP），确保牌池平衡性与文案在一处统一维护。
class ResonanceCardCatalog {
  /// 私有构造器，禁止外部实例化纯静态牌库目录。
  const ResonanceCardCatalog._();

  /// 全部 12 张局内共鸣卡不可变常量集合。
  static const List<ResonanceCard> allCards = <ResonanceCard>[
    ResonanceCard(
      id: 'twin_strings',
      title: 'Twin Strings',
      description: 'Fire +1 parallel harmonic bolt on every Beat Strike.',
      rarity: ResonanceCardRarity.common,
      category: ResonanceCardCategory.projectile,
      extraProjectiles: 1,
    ),
    ResonanceCard(
      id: 'piercing_wave',
      title: 'Piercing Wave',
      description: 'Sonic bolts pierce +1 target with +18% strike reach.',
      rarity: ResonanceCardRarity.common,
      category: ResonanceCardCategory.projectile,
      extraPierce: 1,
      rangeBonus: 0.18,
    ),
    ResonanceCard(
      id: 'shieldbreaker_mallet',
      title: 'Shieldbreaker Mallet',
      description: 'Great and Perfect strikes shatter enemy Rhythm Shields (+18% DMG).',
      rarity: ResonanceCardRarity.rare,
      category: ResonanceCardCategory.projectile,
      shieldBreaker: true,
      damageMultiplierBonus: 0.18,
    ),
    ResonanceCard(
      id: 'chain_lightning',
      title: 'Chain Lightning',
      description: 'Beat Strikes arc resonant lightning to 2 nearby foes.',
      rarity: ResonanceCardRarity.rare,
      category: ResonanceCardCategory.elemental,
      chainTargets: 2,
    ),
    ResonanceCard(
      id: 'solar_overdrive',
      title: 'Solar Overdrive',
      description: 'Gain +32% strike damage and a searing 16 DPS harmonic aura.',
      rarity: ResonanceCardRarity.mythic,
      category: ResonanceCardCategory.elemental,
      damageMultiplierBonus: 0.32,
      auraDps: 16,
    ),
    ResonanceCard(
      id: 'frost_fermata',
      title: 'Frost Fermata',
      description: 'Dashes and Parries chill nearby enemies, slowing them by 28%.',
      rarity: ResonanceCardRarity.rare,
      category: ResonanceCardCategory.elemental,
      chillSlowRatio: 0.28,
    ),
    ResonanceCard(
      id: 'perfect_mend',
      title: 'Perfect Mend',
      description: 'Restore 10 HP on every 4th PERFECT beat judgment.',
      rarity: ResonanceCardRarity.common,
      category: ResonanceCardCategory.survival,
      healPerPerfectCycle: 10,
    ),
    ResonanceCard(
      id: 'harmonic_aegis',
      title: 'Harmonic Aegis',
      description: 'Gain +28 Max HP and +24 instant Rhythm Shield.',
      rarity: ResonanceCardRarity.common,
      category: ResonanceCardCategory.survival,
      maxHpGain: 28,
      instantShieldGain: 24,
    ),
    ResonanceCard(
      id: 'mirage_step',
      title: 'Mirage Step',
      description: 'Extend Dash i-frames by +140 ms and cut Dash cooldown by 25%.',
      rarity: ResonanceCardRarity.rare,
      category: ResonanceCardCategory.survival,
      dashInvulnBonusMs: 140,
      dashCooldownReduction: 0.25,
    ),
    ResonanceCard(
      id: 'resonance_haste',
      title: 'Resonance Haste',
      description: 'Boost Synergy Burst gauge gain by +35% across all actions.',
      rarity: ResonanceCardRarity.common,
      category: ResonanceCardCategory.rhythm,
      synergyGainBonus: 0.35,
    ),
    ResonanceCard(
      id: 'temporal_grace',
      title: 'Temporal Grace',
      description: 'Widen PERFECT and GREAT timing windows by +18 ms.',
      rarity: ResonanceCardRarity.rare,
      category: ResonanceCardCategory.rhythm,
      timingWindowBonusMs: 18.0,
    ),
    ResonanceCard(
      id: 'symphonic_finale',
      title: 'Symphonic Finale',
      description: 'Fire +1 bolt, deal +30% PERFECT damage, and gain +25% Synergy charge.',
      rarity: ResonanceCardRarity.mythic,
      category: ResonanceCardCategory.rhythm,
      extraProjectiles: 1,
      perfectDamageBonus: 0.30,
      synergyGainBonus: 0.25,
    ),
  ];

  /// 根据卡牌英文唯一标识查找对应卡牌，未命中时返回首张默认卡牌。
  static ResonanceCard findById(String id) {
    for (final ResonanceCard card in allCards) {
      if (card.id == id) {
        return card;
      }
    }
    return allCards.first;
  }
}

/// 单局战斗实时叠加的共鸣增益汇总快照。
///
/// 【职责说明】聚合初始灵宠加成与本局已选共鸣卡的全部战斗词条，供 120Hz 打击、冲刺与格挡计算直接读取。
/// 【设计模式】不可变累加器值对象（Immutable Accumulator Value Object）。
/// 【设计原则】单一职责原则（SRP），避免每帧遍历已选卡牌列表重复求和。
@immutable
class CombatRunModifiers {
  /// 构造单局实时战斗增益汇总快照。
  const CombatRunModifiers({
    this.projectileCount = 1,
    this.pierceCount = 0,
    this.rangeMultiplier = 1.0,
    this.damageMultiplier = 1.0,
    this.shieldBreaker = false,
    this.chainTargets = 0,
    this.auraDps = 0,
    this.chillSlowRatio = 0.0,
    this.healPerPerfectCycle = 0,
    this.startingShieldBonus = 0,
    this.dashInvulnBonusMs = 0,
    this.dashCooldownReductionRatio = 0.0,
    this.synergyGainMultiplier = 1.0,
    this.timingWindowBonusMs = 0.0,
    this.perfectDamageBonus = 0.0,
  });

  /// 从出战灵宠属性构建局初基础增益快照（完整对齐 Solar / Ember / Tide / Astral 二件套与四件套契约，大小写不敏感）。
  factory CombatRunModifiers.fromLoadout(CombatCompanionLoadout loadout) {
    final List<String> normalized = loadout.activeSetSynergies
        .map((String s) => s.trim().toLowerCase())
        .toList(growable: false);

    bool matchesSet(String shortKey, String labelPrefix) {
      for (final String entry in normalized) {
        if (entry == shortKey ||
            entry.contains(shortKey) ||
            entry.startsWith(labelPrefix)) {
          return true;
        }
      }
      return false;
    }

    final bool hasSolar2 = matchesSet('solar_2', 'solar 2pc');
    final bool hasSolar4 = matchesSet('solar_4', 'solar 4pc');
    final bool hasEmber2 = matchesSet('ember_2', 'ember 2pc');
    final bool hasEmber4 = matchesSet('ember_4', 'ember 4pc');
    final bool hasTide2 = matchesSet('tide_2', 'tide 2pc');
    final bool hasTide4 = matchesSet('tide_4', 'tide 4pc');
    final bool hasAstral2 = matchesSet('astral_2', 'astral 2pc');
    final bool hasAstral4 = matchesSet('astral_4', 'astral 4pc');

    double damageMult = 1.0;
    double synergyMult = loadout.effectiveSynergyRate;
    double timingBonusMs = loadout.timingWindowBonusMs;
    double cdReduction = loadout.dashCooldownReductionRatio;
    int shieldBonus = 0;
    int dashInvulnBonus = 0;

    if (hasSolar2) {
      damageMult += 0.12;
      synergyMult *= 1.12;
    }
    if (hasSolar4) {
      damageMult += 0.18;
      timingBonusMs += 15.0;
    }
    if (hasEmber2) {
      damageMult += 0.12;
      cdReduction += 0.06;
    }
    if (hasEmber4) {
      damageMult += 0.20;
      dashInvulnBonus += 80;
    }
    if (hasTide2) {
      shieldBonus += 24;
      timingBonusMs += 16.0;
    }
    if (hasTide4) {
      shieldBonus += 48;
      cdReduction += 0.08;
      if (!hasTide2) {
        timingBonusMs += 16.0;
      }
    }
    if (hasAstral2) {
      synergyMult *= 1.18;
      cdReduction += 0.06;
      timingBonusMs += 10.0;
    }
    if (hasAstral4) {
      synergyMult *= 1.30;
      dashInvulnBonus += 80;
      if (!hasAstral2) {
        timingBonusMs += 10.0;
      }
    }

    return CombatRunModifiers(
      damageMultiplier: damageMult,
      shieldBreaker: hasEmber2 || hasEmber4,
      startingShieldBonus: shieldBonus,
      dashInvulnBonusMs: dashInvulnBonus,
      dashCooldownReductionRatio: cdReduction.clamp(0.0, 0.65),
      synergyGainMultiplier: synergyMult,
      timingWindowBonusMs: timingBonusMs,
    );
  }

  /// 单次节拍打击发射的弹道总数。
  final int projectileCount;

  /// 单颗弹道可穿透敌人的次数。
  final int pierceCount;

  /// 攻击射程倍率。
  final double rangeMultiplier;

  /// 全局伤害倍率。
  final double damageMultiplier;

  /// 是否具备破盾重锤词条。
  final bool shieldBreaker;

  /// 连环闪电额外弹射目标数。
  final int chainTargets;

  /// 近身光环每秒灼烧伤害。
  final int auraDps;

  /// 冰霜减速比例（上限 0.60）。
  final double chillSlowRatio;

  /// 每 4 次完美判定的回血量。
  final int healPerPerfectCycle;

  /// 来自潮汐等元素套装共鸣提供的开局额外音律护盾与护盾上限。
  final int startingShieldBonus;

  /// 冲刺额外无敌帧毫秒数。
  final int dashInvulnBonusMs;

  /// 冲刺冷却缩减比例（上限 0.65）。
  final double dashCooldownReductionRatio;

  /// 共鸣槽充能总倍率。
  final double synergyGainMultiplier;

  /// 节拍判定窗口额外宽容毫秒数。
  final double timingWindowBonusMs;

  /// 完美判定额外伤害加成比例。
  final double perfectDamageBonus;

  /// 叠加一张新选中的共鸣卡并返回更新后的不可变增益快照。
  CombatRunModifiers applyCard(ResonanceCard card) {
    return CombatRunModifiers(
      projectileCount: projectileCount + card.extraProjectiles,
      pierceCount: pierceCount + card.extraPierce,
      rangeMultiplier: rangeMultiplier + card.rangeBonus,
      damageMultiplier: damageMultiplier + card.damageMultiplierBonus,
      shieldBreaker: shieldBreaker || card.shieldBreaker,
      chainTargets: chainTargets + card.chainTargets,
      auraDps: auraDps + card.auraDps,
      chillSlowRatio: (chillSlowRatio + card.chillSlowRatio).clamp(0.0, 0.60),
      healPerPerfectCycle: healPerPerfectCycle + card.healPerPerfectCycle,
      startingShieldBonus: startingShieldBonus,
      dashInvulnBonusMs: dashInvulnBonusMs + card.dashInvulnBonusMs,
      dashCooldownReductionRatio:
          (dashCooldownReductionRatio + card.dashCooldownReduction)
              .clamp(0.0, 0.65),
      synergyGainMultiplier:
          synergyGainMultiplier * (1.0 + card.synergyGainBonus),
      timingWindowBonusMs: timingWindowBonusMs + card.timingWindowBonusMs,
      perfectDamageBonus: perfectDamageBonus + card.perfectDamageBonus,
    );
  }
}

/// 渐进试炼手势微动画引导提示类型枚举。
///
/// 【职责说明】定义玩家在 Guided Trial 试炼关卡停滞超时后舞台中央浮现的非阻塞透明手势动画类型。
/// 【设计模式】状态标识枚举（State Discriminator Enum）。
/// 【设计原则】单一职责原则（SRP），让控制器专注计时判定而由绘制器独立负责呼吸动画渲染。
enum GuidedGestureHintType {
  /// 无手势提示（正常战斗中）。
  none('none', ''),

  /// 轻点节拍打击手势提示。
  tapBeatStrike('tap_strike', 'TAP ON THE BEAT TO STRIKE'),

  /// 滑动或点击节拍冲刺手势提示。
  swipeBeatDash('swipe_dash', 'DASH ACROSS TELEGRAPH BEAMS'),

  /// 踩拍完美格挡手势提示。
  tapPerfectParry('tap_parry', 'PARRY AT IMPACT FLASH'),

  /// 点击释放灵宠共鸣爆发手势提示。
  tapSynergyBurst('tap_synergy', 'UNLEASH KIN SYNERGY BURST');

  /// 构造试炼手势提示类型枚举项。
  const GuidedGestureHintType(this.id, this.hintCaption);

  /// 稳定英文类型标识。
  final String id;

  /// 画布透明呼吸圆环旁辅助展示的简短英文动作提示。
  final String hintCaption;
}

/// 渐进试炼目标契约值对象（Guided Trial Goal）。
///
/// 【职责说明】配置新手试炼关卡所需完成的节拍打击、冲刺、完美格挡或共鸣爆发次数门槛。
/// 【设计模式】不可变规格对象（Specification Value Object）。
/// 【设计原则】接口隔离原则（ISP）与开闭原则（OCP），引导模块无需侵入战斗主循环即可注入任意试炼目标。
@immutable
class GuidedTrialGoal {
  /// 构造渐进试炼完成目标。
  const GuidedTrialGoal({
    this.targetStrikes = 0,
    this.targetDashes = 0,
    this.targetParries = 0,
    this.targetSynergyBursts = 0,
    this.title = 'Rhythm Trial',
    this.subtitle = 'Synchronize your actions with the beat',
    this.autoCompleteVictoryOnGoal = false,
  });

  /// 需达成的累计节拍打击次数。
  final int targetStrikes;

  /// 需达成的累计节拍冲刺次数。
  final int targetDashes;

  /// 需达成的累计完美格挡次数。
  final int targetParries;

  /// 需达成的累计灵宠共鸣爆发次数。
  final int targetSynergyBursts;

  /// 顶部试炼进度胶囊英文标题。
  final String title;

  /// 顶部试炼进度胶囊英文副标题说明。
  final String subtitle;

  /// 达成全部试炼动作后是否立即判定本关试炼胜利。
  final bool autoCompleteVictoryOnGoal;

  /// 判定当前累计动作计数是否已全部满足试炼目标。
  bool isSatisfied({
    required int strikes,
    required int dashes,
    required int parries,
    required int synergyBursts,
  }) {
    return strikes >= targetStrikes &&
        dashes >= targetDashes &&
        parries >= targetParries &&
        synergyBursts >= targetSynergyBursts;
  }

  /// 根据当前尚未完成的优先子目标推导停滞时应展示的手势动画类型。
  GuidedGestureHintType resolveNextHint({
    required int strikes,
    required int dashes,
    required int parries,
    required int synergyBursts,
  }) {
    if (strikes < targetStrikes) {
      return GuidedGestureHintType.tapBeatStrike;
    }
    if (dashes < targetDashes) {
      return GuidedGestureHintType.swipeBeatDash;
    }
    if (parries < targetParries) {
      return GuidedGestureHintType.tapPerfectParry;
    }
    if (synergyBursts < targetSynergyBursts) {
      return GuidedGestureHintType.tapSynergyBurst;
    }
    return GuidedGestureHintType.none;
  }
}

/// 单局战斗舞台启动配置模型。
///
/// 【职责说明】聚合关卡曲目元数据、同伴出战属性、首领/小怪刷新池、三选一里程碑、引导钩子与随机种子。
/// 【设计模式】不可变配置对象（Configuration Value Object）。
/// 【设计原则】单一职责原则（SRP）与依赖倒置原则（DIP），使 `CombatEngineController` 完全由声明式配置驱动。
@immutable
class CombatStageConfig {
  /// 构造单局战斗舞台配置。
  const CombatStageConfig({
    this.stageId = 'stage_01_sunlit_glade',
    this.stageTitle = 'Sunlit Glade',
    this.actNumber = 1,
    this.companion = const CombatCompanionLoadout(),
    this.bossArchetype,
    this.allowedRegularArchetypes = EnemyArchetype.regularArchetypes,
    this.draftMilestones = const <double>[0.35, 0.70],
    this.enableResonanceDraft = true,
    this.guidedTrialGoal,
    this.hesitationThresholdSec = 4.0,
    this.difficultyMultiplier = 1.0,
    this.maxConcurrentRegularEnemies = 6,
    this.randomSeed = 20261216,
  });

  /// 关卡稳定英文标识符。
  final String stageId;

  /// 关卡面向玩家的英文标题。
  final String stageTitle;

  /// 所属战役幕次编号（1 到 4）。
  final int actNumber;

  /// 出战灵宠同伴属性配置（与庇护所解耦）。
  final CombatCompanionLoadout companion;

  /// 可选关卡首领原型；非空时本关作为首领战运行并响应 MIDI Marker 换相。
  final EnemyArchetype? bossArchetype;

  /// 本关允许按节拍刷新的常规敌人原型池。
  final List<EnemyArchetype> allowedRegularArchetypes;

  /// 触发局内三选一共鸣卡的曲目进度阈值列表（默认 35% 与 70%）。
  final List<double> draftMilestones;

  /// 是否启用局内三选一共鸣卡系统。
  final bool enableResonanceDraft;

  /// 可选渐进新手试炼目标钩子。
  final GuidedTrialGoal? guidedTrialGoal;

  /// 触发温柔呼吸手势提示的玩家无操作停滞秒数（默认 4.0 秒）。
  final double hesitationThresholdSec;

  /// 敌人血量与伤害难度缩放倍率。
  final double difficultyMultiplier;

  /// 场上同时允许存活的最大常规敌人数量上限（保障战场清晰可读）。
  final int maxConcurrentRegularEnemies;

  /// 确定性伪随机种子，确保回放与单元测试 100% 可复现。
  final int randomSeed;
}

/// 战场玩家与同伴实体运行时状态。
///
/// 【职责说明】记录玩家在归一化星盘（半径 1.0）中的坐标、朝向、生命、护盾、无敌帧、格挡窗与共鸣槽。
/// 【设计模式】可变领域实体与不可变快照拷贝（Entity + Snapshot Copy）。
/// 【设计原则】单一职责原则（SRP），集中封装玩家受击护盾抵扣与状态计时递减规则。
class CombatPlayerEntity {
  /// 构造战场玩家实体。
  CombatPlayerEntity({
    this.position = Offset.zero,
    this.facingAngle = -math.pi / 2.0,
    required this.hp,
    required this.maxHp,
    this.shield = 0,
    this.maxShield = 100,
    this.invulnerableRemainingMs = 0.0,
    this.dashCooldownRemainingMs = 0.0,
    this.parryWindowRemainingMs = 0.0,
    this.synergyGauge = 0.0,
    this.dashTrailOrigin,
    this.dashVisualRemainingMs = 0.0,
  });

  /// 玩家在归一化星盘中的二维位置（原点为中心，边界半径 1.0）。
  Offset position;

  /// 玩家当前面向弧度角（0 指向正右方，-pi/2 指向正上方）。
  double facingAngle;

  /// 当前生命值。
  int hp;

  /// 当前最大生命值上限。
  int maxHp;

  /// 当前音律护盾值。
  int shield;

  /// 最大音律护盾上限。
  int maxShield;

  /// 剩余无敌帧时长（毫秒）。
  double invulnerableRemainingMs;

  /// 节拍冲刺剩余冷却时长（毫秒）。
  double dashCooldownRemainingMs;

  /// 完美格挡主动招架剩余判定窗时长（毫秒）。
  double parryWindowRemainingMs;

  /// 灵宠爆发共鸣槽进度（0.0 到 1.0）。
  double synergyGauge;

  /// 最近一次冲刺起点坐标（用于绘制冲刺残影轨迹）。
  Offset? dashTrailOrigin;

  /// 冲刺残影剩余渲染时长（毫秒）。
  double dashVisualRemainingMs;

  /// 当前是否处于无敌帧保护期内。
  bool get isInvulnerable => invulnerableRemainingMs > 0.0;

  /// 当前是否处于主动格挡招架窗口期内。
  bool get isParryActive => parryWindowRemainingMs > 0.0;

  /// 当前玩家是否仍然存活。
  bool get isAlive => hp > 0;

  /// 生成供 UI 与绘制器只读消费的深拷贝快照实例。
  CombatPlayerEntity cloneSnapshot() {
    return CombatPlayerEntity(
      position: position,
      facingAngle: facingAngle,
      hp: hp,
      maxHp: maxHp,
      shield: shield,
      maxShield: maxShield,
      invulnerableRemainingMs: invulnerableRemainingMs,
      dashCooldownRemainingMs: dashCooldownRemainingMs,
      parryWindowRemainingMs: parryWindowRemainingMs,
      synergyGauge: synergyGauge,
      dashTrailOrigin: dashTrailOrigin,
      dashVisualRemainingMs: dashVisualRemainingMs,
    );
  }
}

/// 战场敌人或首领运行时实体。
///
/// 【职责说明】保存单个常规敌人或章节首领的坐标、速度、血量、音律护盾、阶段标签及冻结/减速异常状态。
/// 【设计模式】领域实体（Domain Entity），行为由 `IEnemyBehaviorStrategy` 策略驱动。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），实体仅维护状态而不硬编码具体 AI 分支。
class CombatEnemyEntity {
  /// 构造战场敌人或首领实体。
  CombatEnemyEntity({
    required this.id,
    required this.archetype,
    required this.position,
    this.velocity = Offset.zero,
    this.facingAngle = math.pi / 2.0,
    required this.hp,
    required this.maxHp,
    this.shieldHp = 0,
    this.maxShieldHp = 0,
    this.phaseIndex = 1,
    this.phaseLabel = 'PHASE_1',
    this.frozenRemainingMs = 0.0,
    this.chillRemainingMs = 0.0,
    this.intentCooldownMs = 600.0,
    this.chargeWindupMs = 0.0,
    this.lockedChargeVector = Offset.zero,
    this.attackCycleCount = 0,
    this.isSplitChild = false,
    this.hitFlashMs = 0.0,
  });

  /// 实体唯一英文运行编号。
  final String id;

  /// 敌人或首领原型枚举。
  final EnemyArchetype archetype;

  /// 归一化星盘当前二维坐标。
  Offset position;

  /// 当前归一化速度向量（单位每秒）。
  Offset velocity;

  /// 当前面向弧度角。
  double facingAngle;

  /// 当前生命值。
  int hp;

  /// 最大生命值上限。
  int maxHp;

  /// 当前音律护盾剩余耐久（大于 0 时可吸收非破盾轻击）。
  int shieldHp;

  /// 音律护盾最大耐久值。
  int maxShieldHp;

  /// 首领当前所处阶段序号（1、2 或 3）。
  int phaseIndex;

  /// 首领当前阶段英文标记（如 `PHASE_1`、`PHASE_2`、`OVERDRIVE`）。
  String phaseLabel;

  /// 维斯珀潮汐圣域施加的节拍冻结剩余毫秒数。
  double frozenRemainingMs;

  /// 霜冻延音卡牌施加的冰缓减速剩余毫秒数。
  double chillRemainingMs;

  /// 下一次战术动作或弹幕发射冷却剩余毫秒数。
  double intentCooldownMs;

  /// 突袭蓄力锁定剩余毫秒数（供 `tempoCharger` 等渲染锁定线与蓄力冲刺）。
  double chargeWindupMs;

  /// 蓄力阶段锁定的冲刺方向单位向量。
  Offset lockedChargeVector;

  /// 已执行的攻击循环计数（用于确定性交替弹幕形态）。
  int attackCycleCount;

  /// 是否为 `splitPhantom` 击败后分裂出的次级微灵（防止无限递归分裂）。
  final bool isSplitChild;

  /// 受击高亮闪烁剩余毫秒数。
  double hitFlashMs;

  /// 是否为首领单位。
  bool get isBoss => archetype.isBoss;

  /// 当前是否仍存活。
  bool get isAlive => hp > 0;

  /// 当前是否拥有尚未击碎的音律护盾。
  bool get hasShield => shieldHp > 0;

  /// 当前是否处于节拍冻结静止状态。
  bool get isFrozen => frozenRemainingMs > 0.0;

  /// 生成供绘制器安全消费的只读副本。
  CombatEnemyEntity cloneSnapshot() {
    return CombatEnemyEntity(
      id: id,
      archetype: archetype,
      position: position,
      velocity: velocity,
      facingAngle: facingAngle,
      hp: hp,
      maxHp: maxHp,
      shieldHp: shieldHp,
      maxShieldHp: maxShieldHp,
      phaseIndex: phaseIndex,
      phaseLabel: phaseLabel,
      frozenRemainingMs: frozenRemainingMs,
      chillRemainingMs: chillRemainingMs,
      intentCooldownMs: intentCooldownMs,
      chargeWindupMs: chargeWindupMs,
      lockedChargeVector: lockedChargeVector,
      attackCycleCount: attackCycleCount,
      isSplitChild: isSplitChild,
      hitFlashMs: hitFlashMs,
    );
  }
}

/// 战场飞行弹道实体（涵盖玩家音律飞刃、追踪星矢与敌人弹幕）。
///
/// 【职责说明】维护弹道在归一化星盘中的运动轨迹、碰撞半径、穿透计数与追踪属性。
/// 【设计模式】轻量实体对象（Lightweight Projectile Entity）。
/// 【设计原则】单一职责原则（SRP），统一承载敌我弹道的物理步进状态。
class CombatProjectile {
  /// 构造战场飞行弹道实体。
  CombatProjectile({
    required this.id,
    required this.fromPlayer,
    required this.position,
    required this.velocity,
    this.radius = 0.028,
    required this.damage,
    this.remainingLifeMs = 2200.0,
    this.remainingPierce = 0,
    this.homing = false,
    this.breaksShield = false,
    Set<String>? hitEnemyIds,
  }) : hitEnemyIds = hitEnemyIds ?? <String>{};

  /// 弹道唯一英文编号。
  final String id;

  /// 是否由玩家或同伴发射（`false` 表示敌方威胁弹幕）。
  final bool fromPlayer;

  /// 当前归一化星盘位置。
  Offset position;

  /// 当前归一化速度向量（单位每秒）。
  Offset velocity;

  /// 弹道碰撞判定半径。
  final double radius;

  /// 命中造成的基础伤害值。
  final int damage;

  /// 弹道剩余存活时间（毫秒）。
  double remainingLifeMs;

  /// 剩余可继续穿透敌人的次数。
  int remainingPierce;

  /// 是否启用自动寻敌转向（如钟鸣的 *Astral Barrage*）。
  final bool homing;

  /// 命中时是否可直接击碎敌人音律护盾。
  final bool breaksShield;

  /// 已命中过的敌人编号集合（防止同一穿透飞刃对同一目标重复结算）。
  final Set<String> hitEnemyIds;

  /// 生成供绘制器安全消费的只读副本。
  CombatProjectile cloneSnapshot() {
    return CombatProjectile(
      id: id,
      fromPlayer: fromPlayer,
      position: position,
      velocity: velocity,
      radius: radius,
      damage: damage,
      remainingLifeMs: remainingLifeMs,
      remainingPierce: remainingPierce,
      homing: homing,
      breaksShield: breaksShield,
      hitEnemyIds: Set<String>.from(hitEnemyIds),
    );
  }
}

/// 场内活跃的低音攻击预警射线快照（由 MIDI Channel 3 `TelegraphCue` 驱动）。
///
/// 【职责说明】将乐谱预警节点与实时充能进度、起点位置及格挡化解标记绑定，支撑高辨识度预警几何渲染与格挡判定。
/// 【设计模式】不可变视图模型 / 运行时状态载体。
/// 【设计原则】单一职责原则（SRP），清晰表达预警蓄力到落点判定的完整生命周期。
class ActiveTelegraph {
  /// 构造场内活跃攻击预警对象。
  ActiveTelegraph({
    required this.cue,
    required this.origin,
    required this.targetPoint,
    required this.progress,
    this.parried = false,
    this.evadedByDash = false,
    this.impactResolved = false,
  });

  /// 底层编译生成的确定性 MIDI 低音预警节点。
  final TelegraphCue cue;

  /// 预警射线在星盘外缘或首领处的发射起点。
  final Offset origin;

  /// 预警射线贯穿的目标方向落点。
  final Offset targetPoint;

  /// 当前距离落点的归一化蓄力进度（0.0 到 1.0，>= 0.78 进入高亮格挡金窗）。
  double progress;

  /// 该预警是否已被玩家完美格挡反制。
  bool parried;

  /// 该预警是否已被玩家使用节拍冲刺成功穿越规避。
  bool evadedByDash;

  /// 该预警落点伤害是否已结算完毕。
  bool impactResolved;

  /// 预警贯穿射线在归一化星盘空间中的固定延伸总长度。
  static const double beamSpanLength = 2.0;

  /// 计算从 `origin` 穿过 `targetPoint` 的归一化方向单位向量（过近时回退至 `cue.angleRadians`）。
  Offset get beamDirection {
    final Offset delta = targetPoint - origin;
    final double dist = delta.distance;
    if (dist > 1e-4) {
      return delta / dist;
    }
    return Offset(math.cos(cue.angleRadians), math.sin(cue.angleRadians));
  }

  /// 计算预警贯穿射线在归一化星盘空间中的终点坐标。
  Offset get beamEndPoint => origin + beamDirection * beamSpanLength;

  /// 当前是否处于完美格挡金色闪光提示窗口。
  bool get isInParryFlashWindow => !parried && !impactResolved && progress >= 0.75;

  /// 生成供绘制器消费的只读副本。
  ActiveTelegraph cloneSnapshot() {
    return ActiveTelegraph(
      cue: cue,
      origin: origin,
      targetPoint: targetPoint,
      progress: progress,
      parried: parried,
      evadedByDash: evadedByDash,
      impactResolved: impactResolved,
    );
  }
}

/// 场内活跃的和声圣坛增益圈（由 MIDI Channel 1/2 `HarmonyShrineCue` 驱动）。
///
/// 【职责说明】表示战场中定时刷新的维斯珀护盾圣坛或钟鸣能量圣坛，玩家踩入即可获取护盾或爆发充能。
/// 【设计模式】运行时实体对象（Runtime Entity）。
/// 【设计原则】单一职责原则（SRP），将声部和声事件具象化为高价值走位交互点。
class ActiveHarmonyShrine {
  /// 构造场内活跃和声圣坛实例。
  ActiveHarmonyShrine({
    required this.cue,
    required this.position,
    this.radius = 0.13,
    required this.remainingMs,
    required this.totalMs,
    this.collected = false,
  });

  /// 来源和声圣坛编舞节点。
  final HarmonyShrineCue cue;

  /// 圣坛在归一化星盘中的坐标。
  final Offset position;

  /// 玩家踏入拾取的归一化判定半径。
  final double radius;

  /// 圣坛剩余存在毫秒数。
  double remainingMs;

  /// 圣坛初始总持续毫秒数。
  final double totalMs;

  /// 是否已被玩家踏入吸收。
  bool collected;

  /// 是否为维斯珀护盾型圣坛（否则为钟鸣共鸣能量圣坛）。
  bool get isShieldShrine => cue.shrineType == 'shield';

  /// 生成供绘制器消费的只读副本。
  ActiveHarmonyShrine cloneSnapshot() {
    return ActiveHarmonyShrine(
      cue: cue,
      position: position,
      radius: radius,
      remainingMs: remainingMs,
      totalMs: totalMs,
      collected: collected,
    );
  }
}

/// 战斗节拍判定与反制飘字模型。
///
/// 【职责说明】承载战场与节拍条上浮现的 `PERFECT`、`PARRY!`、`SHIELD BREAK` 等英文实时反馈飘字。
/// 【设计模式】不可变视觉特效值对象（Visual Effect Value Object）。
/// 【设计原则】单一职责原则（SRP），纯数据驱动无状态画布飘字渲染。
@immutable
class FloatingJudgmentPopup {
  /// 构造战斗飘字实例。
  const FloatingJudgmentPopup({
    required this.id,
    required this.label,
    required this.subLabel,
    required this.position,
    required this.judgment,
    required this.remainingMs,
    this.totalMs = 680.0,
  });

  /// 飘字唯一编号。
  final String id;

  /// 主英文评级或招式文案（如 `PERFECT`、`PARRY!`）。
  final String label;

  /// 副英文数值或毫秒偏差文案（如 `-6 ms`、`+240 DMG`）。
  final String subLabel;

  /// 飘字在归一化星盘中的锚点位置。
  final Offset position;

  /// 关联的节拍判定等级（用于选择高对比语义色）。
  final BeatJudgment judgment;

  /// 剩余显示时长（毫秒）。
  final double remainingMs;

  /// 飘字总生命周期时长（毫秒）。
  final double totalMs;

  /// 计算归一化上浮与淡出进度（0.0 到 1.0）。
  double get normalizedProgress {
    if (totalMs <= 0.0) {
      return 1.0;
    }
    return (1.0 - (remainingMs / totalMs)).clamp(0.0, 1.0);
  }

  /// 返回扣除指定流逝时间后的新飘字快照。
  FloatingJudgmentPopup advance(double dtMs) {
    return FloatingJudgmentPopup(
      id: id,
      label: label,
      subLabel: subLabel,
      position: position,
      judgment: judgment,
      remainingMs: math.max(0.0, remainingMs - dtMs),
      totalMs: totalMs,
    );
  }
}

/// 灵宠共鸣爆发全屏视觉波纹特效快照。
///
/// 【职责说明】记录四只灵宠释放专属 `ISynergyBurstStrategy` 时在舞台上扩散的音刃、震波、潮汐圣域或星弦轨迹。
/// 【设计模式】不可变视觉特效值对象（Visual Effect Value Object）。
/// 【设计原则】单一职责原则（SRP），将爆发技逻辑结算与 120Hz 舞台特效绘制解耦。
@immutable
class SynergyWaveEffect {
  /// 构造灵宠爆发视觉特效快照。
  const SynergyWaveEffect({
    required this.id,
    required this.species,
    required this.skillName,
    required this.origin,
    required this.remainingMs,
    this.totalMs = 820.0,
  });

  /// 特效唯一编号。
  final String id;

  /// 释放爆发技的灵宠种族。
  final KinSpecies species;

  /// 爆发技英文名称。
  final String skillName;

  /// 爆发中心归一化坐标。
  final Offset origin;

  /// 剩余渲染毫秒数。
  final double remainingMs;

  /// 总持续渲染毫秒数。
  final double totalMs;

  /// 归一化扩散进度（0.0 到 1.0）。
  double get progress {
    if (totalMs <= 0.0) {
      return 1.0;
    }
    return (1.0 - (remainingMs / totalMs)).clamp(0.0, 1.0);
  }

  /// 返回推进时间后的新特效快照。
  SynergyWaveEffect advance(double dtMs) {
    return SynergyWaveEffect(
      id: id,
      species: species,
      skillName: skillName,
      origin: origin,
      remainingMs: math.max(0.0, remainingMs - dtMs),
      totalMs: totalMs,
    );
  }
}

/// 单局战斗结算战绩摘要。
///
/// 【职责说明】在胜利或失败结算时汇总得分、星级（0~3 星）、最高连击、各档节拍判定次数、格挡冲刺表现及本局共鸣卡。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP）与迪米特法则（LoD），为战役星图、成就与结算遮罩提供统一只读结果。
@immutable
class CombatResultSummary {
  /// 构造单局战斗结算摘要。
  const CombatResultSummary({
    required this.stageId,
    required this.victory,
    required this.score,
    required this.starsEarned,
    required this.maxCombo,
    required this.perfectCount,
    required this.greatCount,
    required this.offBeatCount,
    required this.missCount,
    required this.parryCount,
    required this.dashEvadeCount,
    required this.enemiesDefeated,
    required this.synergyBurstCount,
    required this.draftedCards,
    required this.elapsedSongMs,
  });

  /// 关卡唯一英文标识。
  final String stageId;

  /// 是否成功通关获胜。
  final bool victory;

  /// 本局总得分。
  final int score;

  /// 获得的精通星级（胜利时 1~3 星，失败时 0 星）。
  final int starsEarned;

  /// 本局达成的最高连击数。
  final int maxCombo;

  /// 累计完美卡拍（PERFECT）次数。
  final int perfectCount;

  /// 累计优秀卡拍（GREAT）次数。
  final int greatCount;

  /// 累计偏拍命中（OFF-BEAT）次数。
  final int offBeatCount;

  /// 累计漏拍失误（MISS）次数。
  final int missCount;

  /// 累计成功触发完美格挡反制次数。
  final int parryCount;

  /// 累计节拍冲刺次数。
  final int dashEvadeCount;

  /// 累计击败敌人与首领总数。
  final int enemiesDefeated;

  /// 累计释放灵宠爆发技次数。
  final int synergyBurstCount;

  /// 本局抽取并激活的共鸣卡只读列表。
  final List<ResonanceCard> draftedCards;

  /// 结算时推进的曲目总毫秒数。
  final double elapsedSongMs;

  /// 计算综合节拍精准率（0.0 到 1.0）。
  double get accuracyRatio {
    final int total = perfectCount + greatCount + offBeatCount + missCount;
    if (total <= 0) {
      return 1.0;
    }
    final double weighted =
        perfectCount * 1.0 + greatCount * 0.8 + offBeatCount * 0.45;
    return (weighted / total).clamp(0.0, 1.0);
  }
}

/// 120Hz 战斗舞台完整帧只读渲染快照。
///
/// 【职责说明】聚合单帧所有实体、弹道、预警线、圣坛、节拍相位、误差毫秒、三选一候选卡与结算摘要，亦支持作为首帧预览钩子注入。
/// 【设计模式】不可变快照模式（Immutable Memento / View Snapshot）。
/// 【设计原则】单一职责原则（SRP）与读写分离，保证 UI 渲染层绝不直接修改物理引擎内部可变集合。
@immutable
class CombatArenaSnapshot {
  /// 构造单帧战斗舞台完整渲染快照。
  const CombatArenaSnapshot({
    required this.stageConfig,
    required this.phaseId,
    required this.phaseBannerText,
    required this.controlScheme,
    required this.autoSynergyEnabled,
    required this.elapsedSec,
    required this.songTimeMs,
    required this.songDurationMs,
    required this.bpm,
    required this.beatIndex,
    required this.barIndex,
    required this.beatInBar,
    required this.beatPhase,
    required this.lastJudgment,
    required this.lastTimingErrorMs,
    required this.comboCount,
    required this.maxCombo,
    required this.score,
    required this.overdriveIntensity,
    required this.hitFlashIntensity,
    required this.melodyEchoActive,
    required this.countdownRemainingMs,
    required this.player,
    required this.enemies,
    required this.projectiles,
    required this.telegraphs,
    required this.shrines,
    required this.popups,
    required this.synergyWaves,
    required this.activeModifiers,
    required this.draftChoices,
    required this.draftedCards,
    required this.strikeCount,
    required this.dashCount,
    required this.parryCount,
    required this.synergyBurstCount,
    required this.guidedGoalCompleted,
    required this.activeGestureHint,
    this.lastSlashAngle,
    this.lastSlashRemainingMs = 0.0,
    this.resultSummary,
  });

  /// 当前关卡配置。
  final CombatStageConfig stageConfig;

  /// 当前战斗生命周期状态英文标识（如 `countdown`、`active`、`draft_pause`）。
  final String phaseId;

  /// 当前阶段横幅提示英文文案（如 `PHASE 2`、`OVERDRIVE!`）。
  final String phaseBannerText;

  /// 当前生效的战斗操控模式。
  final ControlScheme controlScheme;

  /// 当前是否开启满槽自动释放爆发技（Auto-Fever）。
  final bool autoSynergyEnabled;

  /// 累计战斗运行秒数（驱动着色器 `uTime` 与灵宠悬浮呼吸）。
  final double elapsedSec;

  /// 当前曲目播放毫秒位置。
  final double songTimeMs;

  /// 当前曲目总时长（毫秒）。
  final double songDurationMs;

  /// 当前实时有效曲速（BPM）。
  final double bpm;

  /// 当前全局拍索引。
  final int beatIndex;

  /// 当前小节索引。
  final int barIndex;

  /// 当前小节内拍序。
  final int beatInBar;

  /// 当前拍内归一化相位（0.0 到 1.0，驱动着色器 `uBeatPhase` 与汇聚节拍条）。
  final double beatPhase;

  /// 最近一次玩家动作的节拍判定等级。
  final BeatJudgment? lastJudgment;

  /// 最近一次玩家动作相对理想拍点的毫秒误差（负数为 EARLY，正数为 LATE）。
  final double lastTimingErrorMs;

  /// 当前连击数。
  final int comboCount;

  /// 本局最高连击数。
  final int maxCombo;

  /// 当前累计得分。
  final int score;

  /// 首领过载狂暴视觉强度（0.0 到 1.0，驱动着色器 `uOverdrive`）。
  final double overdriveIntensity;

  /// 受击或完美格挡瞬时闪光强度（0.0 到 1.0，驱动着色器 `uHitFlash`）。
  final double hitFlashIntensity;

  /// 当前是否处于 Channel 0 主旋律回响连携加分窗口内。
  final bool melodyEchoActive;

  /// 开局倒计时剩余毫秒数。
  final double countdownRemainingMs;

  /// 玩家与同伴快照。
  final CombatPlayerEntity player;

  /// 场上存活敌人与首领只读列表。
  final List<CombatEnemyEntity> enemies;

  /// 场上飞行弹道只读列表。
  final List<CombatProjectile> projectiles;

  /// 场上活跃低音攻击预警射线只读列表。
  final List<ActiveTelegraph> telegraphs;

  /// 场上活跃和声圣坛只读列表。
  final List<ActiveHarmonyShrine> shrines;

  /// 场上活跃判定飘字只读列表。
  final List<FloatingJudgmentPopup> popups;

  /// 场上活跃灵宠爆发波纹特效只读列表。
  final List<SynergyWaveEffect> synergyWaves;

  /// 本局当前生效的叠加词条属性快照。
  final CombatRunModifiers activeModifiers;

  /// 当前三选一共鸣卡暂停界面的 3 张候选卡（非选卡阶段为空列表）。
  final List<ResonanceCard> draftChoices;

  /// 本局已选中的共鸣卡历史列表。
  final List<ResonanceCard> draftedCards;

  /// 本局已执行的节拍打击次数。
  final int strikeCount;

  /// 本局已执行的节拍冲刺次数。
  final int dashCount;

  /// 本局已达成的完美格挡次数。
  final int parryCount;

  /// 本局已释放的灵宠共鸣爆发次数。
  final int synergyBurstCount;

  /// 渐进新手试炼目标是否已达成。
  final bool guidedGoalCompleted;

  /// 当前画布应叠加的透明呼吸手势引导提示类型。
  final GuidedGestureHintType activeGestureHint;

  /// 最近一次近战扇形音刃挥斩中心弧度角。
  final double? lastSlashAngle;

  /// 最近一次近战扇形音刃挥斩剩余可见毫秒数。
  final double lastSlashRemainingMs;

  /// 战斗结束时的结算摘要（未结束时为空值）。
  final CombatResultSummary? resultSummary;

  /// 计算当前曲目总体推进进度比例（0.0 到 1.0）。
  double get stageProgress {
    if (songDurationMs <= 0.0) {
      return 0.0;
    }
    return (songTimeMs / songDurationMs).clamp(0.0, 1.0);
  }

  /// 查找场上当前存活的首领单位，无首领时返回空值。
  CombatEnemyEntity? get activeBoss {
    for (final CombatEnemyEntity enemy in enemies) {
      if (enemy.isBoss && enemy.isAlive) {
        return enemy;
      }
    }
    return null;
  }

  /// 生成当前时间偏差的可读英文徽标文本（如 `PERFECT -4 ms`、`EARLY -32 ms`、`LATE +28 ms`）。
  String get timingReadoutText {
    final BeatJudgment? judgment = lastJudgment;
    if (judgment == null) {
      return 'SYNC READY  0 ms';
    }
    final int roundedMs = lastTimingErrorMs.round();
    final String signedMs =
        roundedMs >= 0 ? '+$roundedMs ms' : '$roundedMs ms';
    if (judgment == BeatJudgment.perfect) {
      return 'PERFECT $signedMs';
    }
    final String direction = roundedMs < 0 ? 'EARLY' : 'LATE';
    return '${judgment.label} · $direction $signedMs';
  }
}

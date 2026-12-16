import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import '../../../core/core.dart';

/// 庇护所遗物元素套装枚举。
///
/// 【职责说明】定义日耀、余烬、潮汐与星穹四大元素遗物套装及其英文展示标识与共鸣词条描述。
/// 【设计模式】享元值对象枚举（Flyweight Value Enum）。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），统一承载套装名称与二件套/四件套共鸣说明。
enum RelicElement {
  /// 日耀元素套装：强化主旋律攻击倍率与连携充能。
  solar(
    'solar',
    'Solar',
    'Solar 2pc: +10% Attack & +12% Synergy Charge',
    'Solar 4pc: +18% Attack & +15ms Parry Window',
  ),

  /// 余烬元素套装：强化重拍攻击爆发与冷却周转。
  ember(
    'ember',
    'Ember',
    'Ember 2pc: +12% Attack & -6% Cooldown',
    'Ember 4pc: +20% Attack & +1 Extra Dash Charge',
  ),

  /// 潮汐元素套装：强化护盾容量与格挡宽容窗口。
  tide(
    'tide',
    'Tide',
    'Tide 2pc: +24 Max Shield & +16ms Parry Window',
    'Tide 4pc: +48 Max Shield & -8% Cooldown',
  ),

  /// 星穹元素套装：强化连携能量获取、冲刺机动与全能共鸣。
  astral(
    'astral',
    'Astral',
    'Astral 2pc: +18% Synergy Charge & -6% Cooldown',
    'Astral 4pc: +30% Synergy Charge & +1 Extra Dash Charge',
  );

  /// 构造遗物元素枚举项。
  const RelicElement(
    this.id,
    this.displayName,
    this.twoPieceBonusLabel,
    this.fourPieceBonusLabel,
  );

  /// 元素持久化稳定标识符。
  final String id;

  /// 面向玩家的英文套装名称。
  final String displayName;

  /// 二件套激活时的英文共鸣说明。
  final String twoPieceBonusLabel;

  /// 四件套激活时的英文共鸣说明。
  final String fourPieceBonusLabel;

  /// 根据持久化标识反查元素类型，未匹配时回退至日耀套装。
  static RelicElement fromId(String? raw) {
    for (final RelicElement item in RelicElement.values) {
      if (item.id == raw) {
        return item;
      }
    }
    return RelicElement.solar;
  }
}

/// 庇护所烘焙食材枚举。
///
/// 【职责说明】定义料理厨房用于烘焙六种招牌灵宠点心的四种基础音律食材。
/// 【设计模式】值对象枚举（Value Enum）。
/// 【设计原则】单一职责原则（SRP），将食材标识与英文展示文案集中维护。
enum SanctuaryIngredient {
  /// 日穗麦粉：用于烘焙酥脆节拍塔与守卫饼干。
  sungrain('sungrain', 'Sungrain Flour'),

  /// 谐音露珠：用于调配共鸣甘露与和声花蜜。
  dewdrop('dewdrop', 'Harmonic Dew'),

  /// 余烬浆果：用于提炼护盾莓果与锻炉香料。
  cinderberry('cinderberry', 'Cinder Berry'),

  /// 星尘蜜露：用于凝练高阶星辉神馔。
  stardust('stardust', 'Astral Honey');

  /// 构造烘焙食材枚举项。
  const SanctuaryIngredient(this.id, this.displayName);

  /// 食材持久化键名。
  final String id;

  /// 面向玩家的英文食材名称。
  final String displayName;

  /// 根据键名解析食材枚举，未知键返回空值。
  static SanctuaryIngredient? tryFromId(String? raw) {
    for (final SanctuaryIngredient item in SanctuaryIngredient.values) {
      if (item.id == raw) {
        return item;
      }
    }
    return null;
  }
}

/// 庇护所抽屉与仪式浮层页签枚举。
///
/// 【职责说明】标识庇护所主界面当前展开的交互抽屉或全屏进化仪式浮层状态，支持预览注入与测试直达。
/// 【设计模式】有限视图状态值对象（View State Enum）。
/// 【设计原则】接口隔离原则（ISP），解耦主舞台渲染与浮层抽屉路由切换。
enum SanctuaryOverlayTab {
  /// 不展开任何抽屉，完整展示活体合奏舞台。
  none('none', 'Stage'),

  /// 展开料理烘焙与投喂厨房抽屉。
  treats('treats', 'Treat Bakery'),

  /// 展开六节点星图分支天赋树抽屉。
  traits('traits', 'Trait Tree'),

  /// 展开十六枚元素遗物锻造与镶嵌抽屉。
  relics('relics', 'Relic Forge'),

  /// 展开三阶进化庆典仪式全屏浮层。
  evolution('evolution', 'Ascension');

  /// 构造浮层页签枚举项。
  const SanctuaryOverlayTab(this.id, this.displayName);

  /// 页签英文标识符。
  final String id;

  /// 页签面向玩家的英文标题。
  final String displayName;
}

/// 料理烘焙配方与投喂收益定义。
///
/// 【职责说明】描述单种庇护所料理的英文名称、食材配方、基础经验/亲密度/快乐度收益及喜好加成换算规则。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），集中封装 +35% 喜好料理增益计算。
@immutable
class TreatDefinition {
  /// 构造不可变料理定义。
  const TreatDefinition({
    required this.id,
    required this.name,
    required this.description,
    required this.recipe,
    required this.xpGain,
    required this.affectionGain,
    required this.happinessGain,
    required this.inducedMood,
  });

  /// 喜好料理固定增益倍率（+35%）。
  static const double favoriteBonusMultiplier = 1.35;

  /// 料理唯一稳定标识符。
  final String id;

  /// 料理面向玩家的英文名称。
  final String name;

  /// 料理面向玩家的英文风味说明。
  final String description;

  /// 烘焙一份该料理所需的食材与数量映射。
  final Map<SanctuaryIngredient, int> recipe;

  /// 基础投喂经验值收益。
  final int xpGain;

  /// 基础投喂亲密度收益。
  final int affectionGain;

  /// 基础投喂快乐度收益。
  final int happinessGain;

  /// 投喂该料理后引导灵宠偏向的情绪状态。
  final KinMood inducedMood;

  /// 计算考虑灵宠喜好加成（+35%）后的实际经验收益。
  int resolveXpGain({required bool isFavorite}) {
    if (!isFavorite) {
      return xpGain;
    }
    return (xpGain * favoriteBonusMultiplier).round();
  }

  /// 计算考虑灵宠喜好加成（+35%）后的实际快乐度收益。
  int resolveHappinessGain({required bool isFavorite}) {
    if (!isFavorite) {
      return happinessGain;
    }
    return (happinessGain * favoriteBonusMultiplier).round();
  }
}

/// 灵宠分支天赋树节点定义。
///
/// 【职责说明】定义每只灵宠 6 节点分支星图中的单个天赋属性、前置节点依赖、星图归一化坐标及战斗/合奏加成。
/// 【设计模式】有向无环图节点值对象（DAG Node Value Object）。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），使星图连线绘制器与属性汇总器共享同一拓扑数据源。
@immutable
class TraitNodeDefinition {
  /// 构造不可变天赋节点定义。
  const TraitNodeDefinition({
    required this.id,
    required this.species,
    required this.title,
    required this.description,
    required this.branchName,
    required this.shardCost,
    required this.prerequisiteIds,
    required this.normalizedX,
    required this.normalizedY,
    this.attackBonus = 0.0,
    this.parryWindowBonusMs = 0.0,
    this.maxShieldBonus = 0,
    this.cooldownReduction = 0.0,
    this.synergyGainBonus = 0.0,
    this.extraDashCharges = 0,
    this.isKeystone = false,
  });

  /// 天赋节点全局唯一标识符。
  final String id;

  /// 该天赋归属的音律灵宠种族。
  final KinSpecies species;

  /// 面向玩家的英文天赋名称。
  final String title;

  /// 面向玩家的英文增益描述。
  final String description;

  /// 所属星图分支英文标签（Origin / Cadence Branch / Bastion Branch / Apex Keystone）。
  final String branchName;

  /// 激活该节点需要消耗的共鸣碎片数量。
  final int shardCost;

  /// 激活该节点前必须全部已解锁的前置节点 ID 列表。
  final List<String> prerequisiteIds;

  /// 星图画布上的横向归一化坐标（0.0 到 1.0）。
  final double normalizedX;

  /// 星图画布上的纵向归一化坐标（0.0 到 1.0）。
  final double normalizedY;

  /// 提供的攻击倍率增量（例如 0.06 表示 +6%）。
  final double attackBonus;

  /// 提供的完美格挡窗口延长毫秒数。
  final double parryWindowBonusMs;

  /// 提供的最大护盾值固定加成。
  final int maxShieldBonus;

  /// 提供的技能冷却缩减比例（例如 0.05 表示冷却缩短 5%）。
  final double cooldownReduction;

  /// 提供的连携能量充能效率加成。
  final double synergyGainBonus;

  /// 提供的额外冲刺充能次数。
  final int extraDashCharges;

  /// 是否为双分支汇聚的终极核心节点。
  final bool isKeystone;
}

/// 元素遗物定义。
///
/// 【职责说明】刻画 16 枚可锻造与镶嵌的元素遗物属性、锻造碎片成本及单件基础词条收益。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），隔离静态遗物图鉴配置与动态穿戴槽位状态。
@immutable
class RelicDefinition {
  /// 构造不可变元素遗物定义。
  const RelicDefinition({
    required this.id,
    required this.name,
    required this.element,
    required this.slotTitle,
    required this.description,
    required this.forgeCostShards,
    this.attackBonus = 0.0,
    this.parryWindowBonusMs = 0.0,
    this.maxShieldBonus = 0,
    this.cooldownReduction = 0.0,
    this.synergyGainBonus = 0.0,
  });

  /// 同元素本命共鸣加成倍率（+35% 单件属性放大）。
  static const double favoriteElementMultiplier = 1.35;

  /// 遗物全局唯一英文标识符。
  final String id;

  /// 面向玩家的英文遗物名称。
  final String name;

  /// 遗物所属的四大元素套装。
  final RelicElement element;

  /// 遗物造型部位英文副标题（如 Crest、Chime、Core、Plume）。
  final String slotTitle;

  /// 面向玩家的英文词条摘要描述。
  final String description;

  /// 锻造该遗物所需的共鸣碎片成本。
  final int forgeCostShards;

  /// 基础攻击倍率增量。
  final double attackBonus;

  /// 基础格挡判定窗加成毫秒数。
  final double parryWindowBonusMs;

  /// 基础最大护盾容量加成。
  final int maxShieldBonus;

  /// 基础冷却缩减比例。
  final double cooldownReduction;

  /// 基础连携充能倍率加成。
  final double synergyGainBonus;
}

/// 庇护所料理、天赋与遗物静态图鉴目录。
///
/// 【职责说明】集中提供 6 种料理、4×6 共 24 个分支天赋节点与 4×4 共 16 枚元素遗物的只读注册表及索引查询方法。
/// 【设计模式】注册表模式（Registry）与享元目录（Flyweight Catalog）。
/// 【设计原则】单一职责原则（SRP）与迪米特法则（LoD），供命令、控制器与界面层按 ID 零分配检索。
abstract final class SanctuaryCatalog {
  /// 每只灵宠允许装备的最大遗物槽位数。
  static const int maxRelicSlotsPerKin = 3;

  /// 灵宠最高成长等级上限。
  static const int maxCompanionLevel = 30;

  /// 六种招牌庇护所料理只读清单。
  static const List<TreatDefinition> treats = <TreatDefinition>[
    TreatDefinition(
      id: 'tempo_tart',
      name: 'Tempo Tart',
      description: 'Crisp sungrain pastry baked to an upbeat 4/4 pulse.',
      recipe: <SanctuaryIngredient, int>{
        SanctuaryIngredient.sungrain: 2,
        SanctuaryIngredient.cinderberry: 1,
      },
      xpGain: 60,
      affectionGain: 6,
      happinessGain: 12,
      inducedMood: KinMood.playful,
    ),
    TreatDefinition(
      id: 'resonance_dew',
      name: 'Resonance Dew',
      description: 'Chilled tidal nectar that steadies breath and flute pitch.',
      recipe: <SanctuaryIngredient, int>{
        SanctuaryIngredient.dewdrop: 2,
        SanctuaryIngredient.stardust: 1,
      },
      xpGain: 80,
      affectionGain: 8,
      happinessGain: 14,
      inducedMood: KinMood.harmonious,
    ),
    TreatDefinition(
      id: 'guard_biscuit',
      name: 'Guard Biscuit',
      description: 'Spiced forge biscuit tempered over steady downbeats.',
      recipe: <SanctuaryIngredient, int>{
        SanctuaryIngredient.sungrain: 2,
        SanctuaryIngredient.cinderberry: 2,
      },
      xpGain: 85,
      affectionGain: 7,
      happinessGain: 14,
      inducedMood: KinMood.focused,
    ),
    TreatDefinition(
      id: 'aegis_berry',
      name: 'Aegis Berry',
      description: 'Glazed crimson berry bursting with crisp parry clarity.',
      recipe: <SanctuaryIngredient, int>{
        SanctuaryIngredient.cinderberry: 2,
        SanctuaryIngredient.dewdrop: 2,
      },
      xpGain: 100,
      affectionGain: 9,
      happinessGain: 16,
      inducedMood: KinMood.focused,
    ),
    TreatDefinition(
      id: 'harmony_nectar',
      name: 'Harmony Nectar',
      description: 'Luminous choir syrup distilled from four-part chords.',
      recipe: <SanctuaryIngredient, int>{
        SanctuaryIngredient.dewdrop: 2,
        SanctuaryIngredient.stardust: 2,
      },
      xpGain: 130,
      affectionGain: 12,
      happinessGain: 20,
      inducedMood: KinMood.harmonious,
    ),
    TreatDefinition(
      id: 'starlight_ambrosia',
      name: 'Starlight Ambrosia',
      description: 'Celestial conservatory feast crafted for rapid ascension.',
      recipe: <SanctuaryIngredient, int>{
        SanctuaryIngredient.sungrain: 1,
        SanctuaryIngredient.dewdrop: 2,
        SanctuaryIngredient.cinderberry: 1,
        SanctuaryIngredient.stardust: 3,
      },
      xpGain: 220,
      affectionGain: 16,
      happinessGain: 26,
      inducedMood: KinMood.harmonious,
    ),
  ];

  /// 十六枚元素遗物只读清单（Solar / Ember / Tide / Astral 各 4 枚）。
  static const List<RelicDefinition> relics = <RelicDefinition>[
    // Solar Set (4)
    RelicDefinition(
      id: 'solar_dawn_pick',
      name: 'Dawnlight Plectrum',
      element: RelicElement.solar,
      slotTitle: 'Crest',
      description: '+7% Attack & +5% Synergy Charge',
      forgeCostShards: 45,
      attackBonus: 0.07,
      synergyGainBonus: 0.05,
    ),
    RelicDefinition(
      id: 'solar_sunburst_bridge',
      name: 'Sunburst Harp Bridge',
      element: RelicElement.solar,
      slotTitle: 'Core',
      description: '+9% Attack & +6ms Parry Window',
      forgeCostShards: 60,
      attackBonus: 0.09,
      parryWindowBonusMs: 6.0,
    ),
    RelicDefinition(
      id: 'solar_aureole_plume',
      name: 'Aureole Wing Plume',
      element: RelicElement.solar,
      slotTitle: 'Plume',
      description: '+6% Attack, +12 Shield & -4% Cooldown',
      forgeCostShards: 65,
      attackBonus: 0.06,
      maxShieldBonus: 12,
      cooldownReduction: 0.04,
    ),
    RelicDefinition(
      id: 'solar_zenith_diadem',
      name: 'Zenith Crown Diadem',
      element: RelicElement.solar,
      slotTitle: 'Crown',
      description: '+11% Attack & +10% Synergy Charge',
      forgeCostShards: 85,
      attackBonus: 0.11,
      synergyGainBonus: 0.10,
    ),
    // Ember Set (4)
    RelicDefinition(
      id: 'ember_anvil_mallet',
      name: 'Anvil Spark Mallet',
      element: RelicElement.ember,
      slotTitle: 'Crest',
      description: '+8% Attack & -3% Cooldown',
      forgeCostShards: 45,
      attackBonus: 0.08,
      cooldownReduction: 0.03,
    ),
    RelicDefinition(
      id: 'ember_cinder_skin',
      name: 'Cinderhide Drumhead',
      element: RelicElement.ember,
      slotTitle: 'Core',
      description: '+18 Max Shield & +7% Attack',
      forgeCostShards: 60,
      attackBonus: 0.07,
      maxShieldBonus: 18,
    ),
    RelicDefinition(
      id: 'ember_molten_hoop',
      name: 'Molten Brass Hoop',
      element: RelicElement.ember,
      slotTitle: 'Ring',
      description: '+9% Attack & -5% Cooldown',
      forgeCostShards: 70,
      attackBonus: 0.09,
      cooldownReduction: 0.05,
    ),
    RelicDefinition(
      id: 'ember_thunder_torc',
      name: 'Thunderforge Torc',
      element: RelicElement.ember,
      slotTitle: 'Crown',
      description: '+12% Attack & +8ms Parry Window',
      forgeCostShards: 85,
      attackBonus: 0.12,
      parryWindowBonusMs: 8.0,
    ),
    // Tide Set (4)
    RelicDefinition(
      id: 'tide_coral_reed',
      name: 'Coral Whisper Reed',
      element: RelicElement.tide,
      slotTitle: 'Crest',
      description: '+10ms Parry Window & +14 Max Shield',
      forgeCostShards: 45,
      parryWindowBonusMs: 10.0,
      maxShieldBonus: 14,
    ),
    RelicDefinition(
      id: 'tide_pearl_valve',
      name: 'Abyssal Pearl Valve',
      element: RelicElement.tide,
      slotTitle: 'Core',
      description: '+22 Max Shield & -4% Cooldown',
      forgeCostShards: 60,
      maxShieldBonus: 22,
      cooldownReduction: 0.04,
    ),
    RelicDefinition(
      id: 'tide_foam_fin',
      name: 'Seafoam Crest Fin',
      element: RelicElement.tide,
      slotTitle: 'Plume',
      description: '+12ms Parry Window & +8% Synergy Charge',
      forgeCostShards: 65,
      parryWindowBonusMs: 12.0,
      synergyGainBonus: 0.08,
    ),
    RelicDefinition(
      id: 'tide_leviathan_shell',
      name: 'Leviathan Echo Conch',
      element: RelicElement.tide,
      slotTitle: 'Crown',
      description: '+28 Max Shield & +14ms Parry Window',
      forgeCostShards: 85,
      maxShieldBonus: 28,
      parryWindowBonusMs: 14.0,
    ),
    // Astral Set (4)
    RelicDefinition(
      id: 'astral_prism_fork',
      name: 'Prism Tuning Fork',
      element: RelicElement.astral,
      slotTitle: 'Crest',
      description: '+10% Synergy Charge & -4% Cooldown',
      forgeCostShards: 50,
      synergyGainBonus: 0.10,
      cooldownReduction: 0.04,
    ),
    RelicDefinition(
      id: 'astral_nebula_bell',
      name: 'Nebula Resonance Bell',
      element: RelicElement.astral,
      slotTitle: 'Core',
      description: '+12% Synergy Charge & +8ms Parry Window',
      forgeCostShards: 60,
      synergyGainBonus: 0.12,
      parryWindowBonusMs: 8.0,
    ),
    RelicDefinition(
      id: 'astral_eclipse_pendulum',
      name: 'Eclipse Pendulum',
      element: RelicElement.astral,
      slotTitle: 'Ring',
      description: '-6% Cooldown & +6% Attack',
      forgeCostShards: 70,
      attackBonus: 0.06,
      cooldownReduction: 0.06,
    ),
    RelicDefinition(
      id: 'astral_starlight_astrolabe',
      name: 'Starlight Astrolabe',
      element: RelicElement.astral,
      slotTitle: 'Crown',
      description: '+16% Synergy Charge, +16 Shield & -5% Cooldown',
      forgeCostShards: 90,
      synergyGainBonus: 0.16,
      maxShieldBonus: 16,
      cooldownReduction: 0.05,
    ),
  ];

  /// 二十四个分支天赋节点只读清单（每只灵宠 6 节点：1 起点 + 左分支 2 节点 + 右分支 2 节点 + 1 终极节点）。
  static const List<TraitNodeDefinition> traits = <TraitNodeDefinition>[
    // Lyra (Solar Harp) - 6 Nodes
    TraitNodeDefinition(
      id: 'lyra_origin_chord',
      species: KinSpecies.lyra,
      title: 'Sunlit Tuning',
      description: '+5% Attack & unlocks dual harmonic branches.',
      branchName: 'Origin',
      shardCost: 35,
      prerequisiteIds: <String>[],
      normalizedX: 0.50,
      normalizedY: 0.89,
      attackBonus: 0.05,
    ),
    TraitNodeDefinition(
      id: 'lyra_cadence_overtone',
      species: KinSpecies.lyra,
      title: 'Golden Overtone',
      description: '+8% Attack on melodic harp phrases.',
      branchName: 'Cadence Path',
      shardCost: 55,
      prerequisiteIds: <String>['lyra_origin_chord'],
      normalizedX: 0.18,
      normalizedY: 0.63,
      attackBonus: 0.08,
    ),
    TraitNodeDefinition(
      id: 'lyra_cadence_flare',
      species: KinSpecies.lyra,
      title: 'Radiant Arpeggio',
      description: '+10% Attack & +12% Synergy Charge.',
      branchName: 'Cadence Path',
      shardCost: 80,
      prerequisiteIds: <String>['lyra_cadence_overtone'],
      normalizedX: 0.18,
      normalizedY: 0.36,
      attackBonus: 0.10,
      synergyGainBonus: 0.12,
    ),
    TraitNodeDefinition(
      id: 'lyra_bastion_grace',
      species: KinSpecies.lyra,
      title: 'Velvet Glissando',
      description: '+10ms Parry Window & +12 Max Shield.',
      branchName: 'Bastion Path',
      shardCost: 55,
      prerequisiteIds: <String>['lyra_origin_chord'],
      normalizedX: 0.82,
      normalizedY: 0.63,
      parryWindowBonusMs: 10.0,
      maxShieldBonus: 12,
    ),
    TraitNodeDefinition(
      id: 'lyra_bastion_halo',
      species: KinSpecies.lyra,
      title: 'Dawnfeather Ward',
      description: '+20 Max Shield & -6% Cooldown.',
      branchName: 'Bastion Path',
      shardCost: 80,
      prerequisiteIds: <String>['lyra_bastion_grace'],
      normalizedX: 0.82,
      normalizedY: 0.36,
      maxShieldBonus: 20,
      cooldownReduction: 0.06,
    ),
    TraitNodeDefinition(
      id: 'lyra_apex_crescendo',
      species: KinSpecies.lyra,
      title: 'Solar Crescendo',
      description: '+14% Attack, +15% Synergy & +1 Extra Dash Charge.',
      branchName: 'Apex Keystone',
      shardCost: 120,
      prerequisiteIds: <String>['lyra_cadence_flare', 'lyra_bastion_halo'],
      normalizedX: 0.50,
      normalizedY: 0.11,
      attackBonus: 0.14,
      synergyGainBonus: 0.15,
      extraDashCharges: 1,
      isKeystone: true,
    ),

    // Taiko (Ember Drum) - 6 Nodes
    TraitNodeDefinition(
      id: 'taiko_origin_pulse',
      species: KinSpecies.taiko,
      title: 'Forge Downbeat',
      description: '+6% Attack & steadies heavy percussion.',
      branchName: 'Origin',
      shardCost: 35,
      prerequisiteIds: <String>[],
      normalizedX: 0.50,
      normalizedY: 0.89,
      attackBonus: 0.06,
    ),
    TraitNodeDefinition(
      id: 'taiko_cadence_tremor',
      species: KinSpecies.taiko,
      title: 'Molten Rimshot',
      description: '+9% Attack & -4% Cooldown.',
      branchName: 'Cadence Path',
      shardCost: 55,
      prerequisiteIds: <String>['taiko_origin_pulse'],
      normalizedX: 0.18,
      normalizedY: 0.63,
      attackBonus: 0.09,
      cooldownReduction: 0.04,
    ),
    TraitNodeDefinition(
      id: 'taiko_cadence_eruption',
      species: KinSpecies.taiko,
      title: 'Volcanic Roll',
      description: '+12% Attack & +10% Synergy Charge.',
      branchName: 'Cadence Path',
      shardCost: 80,
      prerequisiteIds: <String>['taiko_cadence_tremor'],
      normalizedX: 0.18,
      normalizedY: 0.36,
      attackBonus: 0.12,
      synergyGainBonus: 0.10,
    ),
    TraitNodeDefinition(
      id: 'taiko_bastion_iron',
      species: KinSpecies.taiko,
      title: 'Copper Kettleplate',
      description: '+18 Max Shield & +8ms Parry Window.',
      branchName: 'Bastion Path',
      shardCost: 55,
      prerequisiteIds: <String>['taiko_origin_pulse'],
      normalizedX: 0.82,
      normalizedY: 0.63,
      maxShieldBonus: 18,
      parryWindowBonusMs: 8.0,
    ),
    TraitNodeDefinition(
      id: 'taiko_bastion_bellows',
      species: KinSpecies.taiko,
      title: 'Bellows Bulwark',
      description: '+26 Max Shield & -5% Cooldown.',
      branchName: 'Bastion Path',
      shardCost: 80,
      prerequisiteIds: <String>['taiko_bastion_iron'],
      normalizedX: 0.82,
      normalizedY: 0.36,
      maxShieldBonus: 26,
      cooldownReduction: 0.05,
    ),
    TraitNodeDefinition(
      id: 'taiko_apex_quake',
      species: KinSpecies.taiko,
      title: 'Ember Quake',
      description: '+16% Attack, +24 Shield & +1 Extra Dash Charge.',
      branchName: 'Apex Keystone',
      shardCost: 120,
      prerequisiteIds: <String>[
        'taiko_cadence_eruption',
        'taiko_bastion_bellows',
      ],
      normalizedX: 0.50,
      normalizedY: 0.11,
      attackBonus: 0.16,
      maxShieldBonus: 24,
      extraDashCharges: 1,
      isKeystone: true,
    ),

    // Vesper (Tide Flute) - 6 Nodes
    TraitNodeDefinition(
      id: 'vesper_origin_breath',
      species: KinSpecies.vesper,
      title: 'Tidal Embouchure',
      description: '+8ms Parry Window & +10 Max Shield.',
      branchName: 'Origin',
      shardCost: 35,
      prerequisiteIds: <String>[],
      normalizedX: 0.50,
      normalizedY: 0.89,
      parryWindowBonusMs: 8.0,
      maxShieldBonus: 10,
    ),
    TraitNodeDefinition(
      id: 'vesper_cadence_jet',
      species: KinSpecies.vesper,
      title: 'Riptide Trill',
      description: '+7% Attack & -5% Cooldown.',
      branchName: 'Cadence Path',
      shardCost: 55,
      prerequisiteIds: <String>['vesper_origin_breath'],
      normalizedX: 0.18,
      normalizedY: 0.63,
      attackBonus: 0.07,
      cooldownReduction: 0.05,
    ),
    TraitNodeDefinition(
      id: 'vesper_cadence_surge',
      species: KinSpecies.vesper,
      title: 'Maelstrom Cadence',
      description: '+10% Attack & +14% Synergy Charge.',
      branchName: 'Cadence Path',
      shardCost: 80,
      prerequisiteIds: <String>['vesper_cadence_jet'],
      normalizedX: 0.18,
      normalizedY: 0.36,
      attackBonus: 0.10,
      synergyGainBonus: 0.14,
    ),
    TraitNodeDefinition(
      id: 'vesper_bastion_mist',
      species: KinSpecies.vesper,
      title: 'Seafoam Veil',
      description: '+14ms Parry Window & +16 Max Shield.',
      branchName: 'Bastion Path',
      shardCost: 55,
      prerequisiteIds: <String>['vesper_origin_breath'],
      normalizedX: 0.82,
      normalizedY: 0.63,
      parryWindowBonusMs: 14.0,
      maxShieldBonus: 16,
    ),
    TraitNodeDefinition(
      id: 'vesper_bastion_reef',
      species: KinSpecies.vesper,
      title: 'Coral Counterpoint',
      description: '+28 Max Shield & +12ms Parry Window.',
      branchName: 'Bastion Path',
      shardCost: 80,
      prerequisiteIds: <String>['vesper_bastion_mist'],
      normalizedX: 0.82,
      normalizedY: 0.36,
      maxShieldBonus: 28,
      parryWindowBonusMs: 12.0,
    ),
    TraitNodeDefinition(
      id: 'vesper_apex_sanctuary',
      species: KinSpecies.vesper,
      title: 'Tide Sanctuary',
      description: '+36 Shield, +16ms Parry Window & +1 Extra Dash Charge.',
      branchName: 'Apex Keystone',
      shardCost: 120,
      prerequisiteIds: <String>[
        'vesper_cadence_surge',
        'vesper_bastion_reef',
      ],
      normalizedX: 0.50,
      normalizedY: 0.11,
      maxShieldBonus: 36,
      parryWindowBonusMs: 16.0,
      extraDashCharges: 1,
      isKeystone: true,
    ),

    // Chime (Astral Carillon) - 6 Nodes
    TraitNodeDefinition(
      id: 'chime_origin_spark',
      species: KinSpecies.chime,
      title: 'Starbell Resonance',
      description: '+8% Synergy Charge & -3% Cooldown.',
      branchName: 'Origin',
      shardCost: 35,
      prerequisiteIds: <String>[],
      normalizedX: 0.50,
      normalizedY: 0.89,
      synergyGainBonus: 0.08,
      cooldownReduction: 0.03,
    ),
    TraitNodeDefinition(
      id: 'chime_cadence_comet',
      species: KinSpecies.chime,
      title: 'Comet Staccato',
      description: '+8% Attack & +10% Synergy Charge.',
      branchName: 'Cadence Path',
      shardCost: 55,
      prerequisiteIds: <String>['chime_origin_spark'],
      normalizedX: 0.18,
      normalizedY: 0.63,
      attackBonus: 0.08,
      synergyGainBonus: 0.10,
    ),
    TraitNodeDefinition(
      id: 'chime_cadence_supernova',
      species: KinSpecies.chime,
      title: 'Supernova Peal',
      description: '+11% Attack & -7% Cooldown.',
      branchName: 'Cadence Path',
      shardCost: 80,
      prerequisiteIds: <String>['chime_cadence_comet'],
      normalizedX: 0.18,
      normalizedY: 0.36,
      attackBonus: 0.11,
      cooldownReduction: 0.07,
    ),
    TraitNodeDefinition(
      id: 'chime_bastion_orbit',
      species: KinSpecies.chime,
      title: 'Celestial Orbit',
      description: '+10ms Parry Window & +14% Synergy Charge.',
      branchName: 'Bastion Path',
      shardCost: 55,
      prerequisiteIds: <String>['chime_origin_spark'],
      normalizedX: 0.82,
      normalizedY: 0.63,
      parryWindowBonusMs: 10.0,
      synergyGainBonus: 0.14,
    ),
    TraitNodeDefinition(
      id: 'chime_bastion_prism',
      species: KinSpecies.chime,
      title: 'Prism Lattice',
      description: '+22 Max Shield & -6% Cooldown.',
      branchName: 'Bastion Path',
      shardCost: 80,
      prerequisiteIds: <String>['chime_bastion_orbit'],
      normalizedX: 0.82,
      normalizedY: 0.36,
      maxShieldBonus: 22,
      cooldownReduction: 0.06,
    ),
    TraitNodeDefinition(
      id: 'chime_apex_barrage',
      species: KinSpecies.chime,
      title: 'Astral Barrage',
      description: '+22% Synergy Charge, -8% Cooldown & +1 Extra Dash Charge.',
      branchName: 'Apex Keystone',
      shardCost: 120,
      prerequisiteIds: <String>[
        'chime_cadence_supernova',
        'chime_bastion_prism',
      ],
      normalizedX: 0.50,
      normalizedY: 0.11,
      synergyGainBonus: 0.22,
      cooldownReduction: 0.08,
      extraDashCharges: 1,
      isKeystone: true,
    ),
  ];

  /// 查询指定种族孵化解锁所需的共鸣碎片成本。
  static int hatchCostFor(KinSpecies species) {
    return switch (species) {
      KinSpecies.lyra => 40,
      KinSpecies.taiko => 80,
      KinSpecies.vesper => 100,
      KinSpecies.chime => 120,
    };
  }

  /// 查询指定种族天生的最爱料理 ID。
  static String favoriteTreatFor(KinSpecies species) {
    return switch (species) {
      KinSpecies.lyra => 'harmony_nectar',
      KinSpecies.taiko => 'guard_biscuit',
      KinSpecies.vesper => 'resonance_dew',
      KinSpecies.chime => 'starlight_ambrosia',
    };
  }

  /// 查询指定种族天生的本命元素遗物套装。
  static RelicElement favoriteElementFor(KinSpecies species) {
    return switch (species) {
      KinSpecies.lyra => RelicElement.solar,
      KinSpecies.taiko => RelicElement.ember,
      KinSpecies.vesper => RelicElement.tide,
      KinSpecies.chime => RelicElement.astral,
    };
  }

  /// 计算从指定当前等级升至下一等级所需的经验值阈值。
  static int xpForNextLevel(int level) {
    final int safeLevel = level.clamp(1, maxCompanionLevel);
    return 100 + (safeLevel - 1) * 25;
  }

  /// 按 ID 查找料理定义，不存在时返回空值。
  static TreatDefinition? findTreat(String id) {
    for (final TreatDefinition item in treats) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  /// 按 ID 查找元素遗物定义，不存在时返回空值。
  static RelicDefinition? findRelic(String id) {
    for (final RelicDefinition item in relics) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  /// 按元素套装筛选对应的 4 枚遗物列表。
  static List<RelicDefinition> relicsForElement(RelicElement element) {
    return relics
        .where((RelicDefinition item) => item.element == element)
        .toList(growable: false);
  }

  /// 按 ID 查找天赋节点定义，不存在时返回空值。
  static TraitNodeDefinition? findTrait(String id) {
    for (final TraitNodeDefinition item in traits) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  /// 获取指定灵宠专属的 6 节点分支天赋列表。
  static List<TraitNodeDefinition> traitsForSpecies(KinSpecies species) {
    return traits
        .where((TraitNodeDefinition node) => node.species == species)
        .toList(growable: false);
  }
}

/// 单只音律灵宠的完整养成与合奏状态快照。
///
/// 【职责说明】保存灵宠的解锁状态、自定义昵称、等级经验、亲密度、快乐度、实时情绪、已激活天赋、最多 3 槽遗物及合奏静音开关。
/// 【设计模式】不可变实体快照值对象（Immutable Entity Snapshot）。
/// 【设计原则】单一职责原则（SRP）与防御式边界钳位，保证等级、亲密度、快乐度与遗物槽位始终合法。
@immutable
class KinCompanionState {
  /// 构造单只音律灵宠状态快照并执行数值区间保护。
  KinCompanionState({
    required this.species,
    String? customName,
    required this.unlocked,
    int level = 1,
    int xp = 0,
    int affection = 20,
    int happiness = 70,
    this.mood = KinMood.harmonious,
    List<String> unlockedTraitIds = const <String>[],
    List<String> equippedRelicIds = const <String>[],
    this.mutedInEnsemble = false,
    String? favoriteTreatId,
    RelicElement? favoriteRelicElement,
  })  : customName = (customName == null || customName.trim().isEmpty)
            ? species.displayName
            : customName.trim(),
        level = level.clamp(1, SanctuaryCatalog.maxCompanionLevel),
        xp = math.max(0, xp),
        affection = affection.clamp(0, 100),
        happiness = happiness.clamp(0, 100),
        unlockedTraitIds = List<String>.unmodifiable(unlockedTraitIds),
        equippedRelicIds = List<String>.unmodifiable(
          equippedRelicIds.take(SanctuaryCatalog.maxRelicSlotsPerKin),
        ),
        favoriteTreatId =
            favoriteTreatId ?? SanctuaryCatalog.favoriteTreatFor(species),
        favoriteRelicElement = favoriteRelicElement ??
            SanctuaryCatalog.favoriteElementFor(species);

  /// 构建指定种族的出厂初始状态。
  factory KinCompanionState.initial(
    KinSpecies species, {
    required bool unlocked,
  }) {
    return KinCompanionState(
      species: species,
      customName: species.displayName,
      unlocked: unlocked,
      level: 1,
      xp: 0,
      affection: unlocked ? 24 : 0,
      happiness: unlocked ? 72 : 50,
      mood: unlocked ? KinMood.harmonious : KinMood.restless,
    );
  }

  /// 灵宠固有种族标识。
  final KinSpecies species;

  /// 玩家赋予的英文昵称（默认回退为种族英文名）。
  final String customName;

  /// 是否已完成孵蛋唤醒解锁。
  final bool unlocked;

  /// 当前成长等级（1 到 30）。
  final int level;

  /// 当前等级内已累积的经验值。
  final int xp;

  /// 当前亲密度（0 到 100）。
  final int affection;

  /// 当前快乐度（0 到 100）。
  final int happiness;

  /// 当前实时情绪枚举。
  final KinMood mood;

  /// 已解锁的天赋节点 ID 只读列表。
  final List<String> unlockedTraitIds;

  /// 已镶嵌的元素遗物 ID 只读列表（最多 3 枚）。
  final List<String> equippedRelicIds;

  /// 在庇护所活体合奏混音器中是否被手动静音。
  final bool mutedInEnsemble;

  /// 该灵宠偏好的最爱料理 ID（享受 +35% XP 与快乐度加成）。
  final String favoriteTreatId;

  /// 该灵宠契合的本命元素套装（同元素镶嵌触发本命共鸣加成）。
  final RelicElement favoriteRelicElement;

  /// 根据当前等级实时派生三阶进化形态（Lv1 Hatchling / Lv10 Resonant / Lv20 Ascended）。
  KinEvolutionTier get evolutionTier => KinEvolutionTier.fromLevel(level);

  /// 当前等级升至下一级所需经验上限。
  int get nextLevelXp => SanctuaryCatalog.xpForNextLevel(level);

  /// 当前等级经验条归一化进度（满级时恒为 1.0）。
  double get levelProgress {
    if (level >= SanctuaryCatalog.maxCompanionLevel) {
      return 1.0;
    }
    return (xp / nextLevelXp).clamp(0.0, 1.0);
  }

  /// 统计当前镶嵌遗物中与本命元素一致的遗物枚数。
  int get favoriteElementEquippedCount {
    int count = 0;
    for (final String relicId in equippedRelicIds) {
      final RelicDefinition? def = SanctuaryCatalog.findRelic(relicId);
      if (def != null && def.element == favoriteRelicElement) {
        count += 1;
      }
    }
    return count;
  }

  /// 当前灵宠是否触发了同元素本命遗物共鸣（至少镶嵌 1 枚本命元素遗物）。
  bool get hasFavoriteElementResonance => favoriteElementEquippedCount > 0;

  /// 累加给定经验值并自动结算连续升级，返回更新后的灵宠快照。
  KinCompanionState gainExperience({
    required int addedXp,
    required int addedAffection,
    required int addedHappiness,
    required KinMood nextMood,
  }) {
    int nextLevel = level;
    int nextXp = xp + math.max(0, addedXp);
    while (nextLevel < SanctuaryCatalog.maxCompanionLevel) {
      final int threshold = SanctuaryCatalog.xpForNextLevel(nextLevel);
      if (nextXp < threshold) {
        break;
      }
      nextXp -= threshold;
      nextLevel += 1;
    }
    if (nextLevel >= SanctuaryCatalog.maxCompanionLevel) {
      nextXp = 0;
    }

    return copyWith(
      level: nextLevel,
      xp: nextXp,
      affection: (affection + addedAffection).clamp(0, 100),
      happiness: (happiness + addedHappiness).clamp(0, 100),
      mood: nextMood,
    );
  }

  /// 复制并修改指定字段，返回新的不可变灵宠状态。
  KinCompanionState copyWith({
    String? customName,
    bool? unlocked,
    int? level,
    int? xp,
    int? affection,
    int? happiness,
    KinMood? mood,
    List<String>? unlockedTraitIds,
    List<String>? equippedRelicIds,
    bool? mutedInEnsemble,
    String? favoriteTreatId,
    RelicElement? favoriteRelicElement,
  }) {
    return KinCompanionState(
      species: species,
      customName: customName ?? this.customName,
      unlocked: unlocked ?? this.unlocked,
      level: level ?? this.level,
      xp: xp ?? this.xp,
      affection: affection ?? this.affection,
      happiness: happiness ?? this.happiness,
      mood: mood ?? this.mood,
      unlockedTraitIds: unlockedTraitIds ?? this.unlockedTraitIds,
      equippedRelicIds: equippedRelicIds ?? this.equippedRelicIds,
      mutedInEnsemble: mutedInEnsemble ?? this.mutedInEnsemble,
      favoriteTreatId: favoriteTreatId ?? this.favoriteTreatId,
      favoriteRelicElement: favoriteRelicElement ?? this.favoriteRelicElement,
    );
  }

  /// 将灵宠状态序列化为 JSON 映射。
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'species': species.id,
      'customName': customName,
      'unlocked': unlocked,
      'level': level,
      'xp': xp,
      'affection': affection,
      'happiness': happiness,
      'mood': mood.id,
      'unlockedTraitIds': unlockedTraitIds,
      'equippedRelicIds': equippedRelicIds,
      'mutedInEnsemble': mutedInEnsemble,
      'favoriteTreatId': favoriteTreatId,
      'favoriteRelicElement': favoriteRelicElement.id,
    };
  }

  /// 从 JSON 映射安全反序列化灵宠状态，损坏或未知字段优先保留 `fallbackSpecies` 默认值。
  static KinCompanionState fromJson(Map<String, Object?> json, {
    required KinSpecies fallbackSpecies,
  }) {
    KinSpecies resolvedSpecies = fallbackSpecies;
    final Object? rawSpecies = json['species'];
    if (rawSpecies is String) {
      for (final KinSpecies candidate in KinSpecies.values) {
        if (candidate.id == rawSpecies) {
          resolvedSpecies = candidate;
          break;
        }
      }
    }

    final Object? rawName = json['customName'];
    final Object? rawUnlocked = json['unlocked'];
    final Object? rawLevel = json['level'];
    final Object? rawXp = json['xp'];
    final Object? rawAffection = json['affection'];
    final Object? rawHappiness = json['happiness'];
    final Object? rawMood = json['mood'];
    final Object? rawTraits = json['unlockedTraitIds'];
    final Object? rawRelics = json['equippedRelicIds'];
    final Object? rawMuted = json['mutedInEnsemble'];
    final Object? rawFavTreat = json['favoriteTreatId'];
    final Object? rawFavElem = json['favoriteRelicElement'];

    KinMood resolvedMood = KinMood.harmonious;
    if (rawMood is String) {
      for (final KinMood candidate in KinMood.values) {
        if (candidate.id == rawMood) {
          resolvedMood = candidate;
          break;
        }
      }
    }

    final List<String> parsedTraits = <String>[];
    if (rawTraits is List<Object?>) {
      for (final Object? entry in rawTraits) {
        if (entry is String) {
          final TraitNodeDefinition? def = SanctuaryCatalog.findTrait(entry);
          if (def != null &&
              def.species == resolvedSpecies &&
              !parsedTraits.contains(entry)) {
            parsedTraits.add(entry);
          }
        }
      }
    }

    final List<String> parsedRelics = <String>[];
    if (rawRelics is List<Object?>) {
      for (final Object? entry in rawRelics) {
        if (entry is String && SanctuaryCatalog.findRelic(entry) != null) {
          if (!parsedRelics.contains(entry) &&
              parsedRelics.length < SanctuaryCatalog.maxRelicSlotsPerKin) {
            parsedRelics.add(entry);
          }
        }
      }
    }

    return KinCompanionState(
      species: resolvedSpecies,
      customName: rawName is String ? rawName : resolvedSpecies.displayName,
      unlocked: rawUnlocked is bool
          ? rawUnlocked
          : resolvedSpecies == KinSpecies.lyra,
      level: rawLevel is num ? rawLevel.round() : 1,
      xp: rawXp is num ? rawXp.round() : 0,
      affection: rawAffection is num ? rawAffection.round() : 24,
      happiness: rawHappiness is num ? rawHappiness.round() : 72,
      mood: resolvedMood,
      unlockedTraitIds: parsedTraits,
      equippedRelicIds: parsedRelics,
      mutedInEnsemble: rawMuted is bool ? rawMuted : false,
      favoriteTreatId: rawFavTreat is String &&
              SanctuaryCatalog.findTreat(rawFavTreat) != null
          ? rawFavTreat
          : SanctuaryCatalog.favoriteTreatFor(resolvedSpecies),
      favoriteRelicElement: rawFavElem is String
          ? RelicElement.fromId(rawFavElem)
          : SanctuaryCatalog.favoriteElementFor(resolvedSpecies),
    );
  }
}

/// 三阶进化庆典仪式展示快照。
///
/// 【职责说明】承载灵宠跨越 Lv 10（Resonant）或 Lv 20（Ascended）时的前后形态对比与新解锁增益摘要，驱动全屏仪式浮层。
/// 【设计模式】不可变传输值对象（Immutable DTO / Snapshot）。
/// 【设计原则】单一职责原则（SRP），将一次性庆典展示数据与持久存档解耦。
@immutable
class EvolutionCeremonySnapshot {
  /// 构造进化庆典快照。
  const EvolutionCeremonySnapshot({
    required this.species,
    required this.companionName,
    required this.fromTier,
    required this.toTier,
    required this.reachedLevel,
  });

  /// 完成进化的灵宠种族。
  final KinSpecies species;

  /// 完成进化的灵宠当前昵称。
  final String companionName;

  /// 进化前的形态阶段。
  final KinEvolutionTier fromTier;

  /// 进化后的新形态阶段。
  final KinEvolutionTier toTier;

  /// 达成进化时的等级。
  final int reachedLevel;

  /// 面向玩家的英文形态升华标题。
  String get headline => '$companionName Ascended to ${toTier.displayName}!';

  /// 面向玩家的英文进化奖励摘要描述。
  String get rewardSummary {
    return switch (toTier) {
      KinEvolutionTier.hatchling => 'Awakened first sanctuary voice stem.',
      KinEvolutionTier.resonant =>
        'Unlocked Resonant plumage, richer stem harmonics & +12% Base Attack.',
      KinEvolutionTier.ascended =>
        'Unlocked Ascended halo, celestial choir aura, +25% Base Attack & +12ms Parry.',
    };
  }
}

/// 抚摸互动瞬态粒子模型。
///
/// 【职责说明】表示玩家在台座上抚摸灵宠时迸发的爱心或音符微粒位置、速度与生命周期进度。
/// 【设计模式】不可变轻量粒子值对象（Particle Value Object）。
/// 【设计原则】单一职责原则（SRP），仅供舞台 120Hz `CustomPainter` 无分配或低开销渲染。
@immutable
class PettingSparkParticle {
  /// 构造抚摸迸发微粒。
  const PettingSparkParticle({
    required this.position,
    required this.velocity,
    required this.progress,
    required this.isHeart,
  });

  /// 相对台座中心局部坐标（逻辑像素）。
  final Offset position;

  /// 每秒位移速度矢量（逻辑像素/秒）。
  final Offset velocity;

  /// 归一化生命周期进度（0.0 新生成 -> 1.0 消散）。
  final double progress;

  /// 为真时绘制羁绊爱心，为假时绘制八分音符。
  final bool isHeart;
}

/// 导出给战斗系统的纯值对象伙伴与庇护所增益汇总。
///
/// 【职责说明】汇总出战灵宠的等级进化加成、6 节点分支天赋、3 槽元素遗物、本命元素共鸣及全队 2/4 件套共鸣，不导入任何战斗模块代码。
/// 【设计模式】不可变值对象（Immutable Value Object）与跨界防腐层契约（Anti-Corruption Contract）。
/// 【设计原则】依赖倒置原则（DIP）与迪米特法则（LoD），让上层编排器可直接组装出战数值而不产生特性间双向耦合。
@immutable
class SanctuaryCombatBonus {
  /// 构造不可变战斗增益快照。
  SanctuaryCombatBonus({
    required this.activeSpecies,
    required this.companionLevel,
    required this.evolutionTier,
    required this.attackMultiplier,
    required this.parryWindowBonusMs,
    required this.maxShieldBonus,
    required this.cooldownScale,
    required this.synergyGainMultiplier,
    required this.extraDashCharges,
    required List<String> activeSetSynergies,
    List<String> activeSetSynergyKeys = const <String>[],
    required this.favoriteElementResonanceCount,
  })  : activeSetSynergies = List<String>.unmodifiable(activeSetSynergies),
        activeSetSynergyKeys = List<String>.unmodifiable(activeSetSynergyKeys);

  /// 当前主出战灵宠种族。
  final KinSpecies activeSpecies;

  /// 主出战灵宠等级。
  final int companionLevel;

  /// 主出战灵宠进化阶段。
  final KinEvolutionTier evolutionTier;

  /// 综合攻击力倍率（基准 1.0）。
  final double attackMultiplier;

  /// 综合完美格挡判定窗口延长毫秒数（基准 0.0）。
  final double parryWindowBonusMs;

  /// 综合最大护盾容量加成（基准 0）。
  final int maxShieldBonus;

  /// 综合技能冷却时间缩放系数（基准 1.0，数值越小冷却越快，下限 0.55）。
  final double cooldownScale;

  /// 综合连携爆发充能效率倍率（基准 1.0，含情绪共鸣倍率）。
  final double synergyGainMultiplier;

  /// 综合额外冲刺充能次数（基准 0）。
  final int extraDashCharges;

  /// 当前已激活的全部套装共鸣与本命元素共鸣人类可读英文描述列表。
  final List<String> activeSetSynergies;

  /// 当前已激活的元素套装机器可读标准短键列表（如 `solar_2`、`solar_4`）。
  final List<String> activeSetSynergyKeys;

  /// 主出战灵宠身上触发本命元素共鸣的遗物数量。
  final int favoriteElementResonanceCount;
}

/// 面向跨模块装配的庇护所出战增益导出别名（避免与战斗模块同名冲突）。
///
/// 【职责说明】为上层壳层提供无命名冲突的 `SanctuaryLoadoutExport` 语义别名，零成本复用 `SanctuaryCombatBonus`。
/// 【设计模式】类型别名适配器（Type Alias Adapter）。
/// 【设计原则】开闭原则（OCP）与接口隔离原则（ISP），消除跨特性导入时的同名符号歧义。
typedef SanctuaryLoadoutExport = SanctuaryCombatBonus;

/// 庇护所聚合根完整持久化与运行时状态。
///
/// 【职责说明】统一管理 4 位音律灵宠状态、当前选中出战灵宠、共鸣碎片余额、食材库存、料理库存、已锻造遗物集合及合奏独奏通道。
/// 【设计模式】不可变聚合根（Immutable Aggregate Root）。
/// 【设计原则】单一职责原则（SRP）与单一数据源原则（SSOT），支持全量 JSON 持久化、损坏回退与纯函数战斗增益推导。
@immutable
class SanctuaryState {
  /// 构造不可变庇护所聚合根状态。
  SanctuaryState({
    required Map<KinSpecies, KinCompanionState> companions,
    this.selectedSpecies = KinSpecies.lyra,
    int resonanceShards = 180,
    required Map<SanctuaryIngredient, int> ingredientInventory,
    required Map<String, int> treatInventory,
    required Set<String> forgedRelicIds,
    this.soloSpecies,
    this.pendingCeremony,
  })  : companions = Map<KinSpecies, KinCompanionState>.unmodifiable(
          companions,
        ),
        resonanceShards = math.max(0, resonanceShards),
        ingredientInventory = Map<SanctuaryIngredient, int>.unmodifiable(
          ingredientInventory,
        ),
        treatInventory = Map<String, int>.unmodifiable(treatInventory),
        forgedRelicIds = Set<String>.unmodifiable(forgedRelicIds);

  /// 构建新存档默认庇护所状态（Lyra 默认已唤醒，其余三宠处于待孵蛋形态，附带初始食材与入门遗物）。
  factory SanctuaryState.initial({bool unlockAllForPreview = false}) {
    final Map<KinSpecies, KinCompanionState> defaultCompanions =
        <KinSpecies, KinCompanionState>{
      for (final KinSpecies species in KinSpecies.values)
        species: KinCompanionState.initial(
          species,
          unlocked: unlockAllForPreview || species == KinSpecies.lyra,
        ),
    };

    return SanctuaryState(
      companions: defaultCompanions,
      selectedSpecies: KinSpecies.lyra,
      resonanceShards: 220,
      ingredientInventory: const <SanctuaryIngredient, int>{
        SanctuaryIngredient.sungrain: 6,
        SanctuaryIngredient.dewdrop: 6,
        SanctuaryIngredient.cinderberry: 5,
        SanctuaryIngredient.stardust: 5,
      },
      treatInventory: const <String, int>{
        'tempo_tart': 2,
        'resonance_dew': 1,
        'guard_biscuit': 1,
        'aegis_berry': 0,
        'harmony_nectar': 1,
        'starlight_ambrosia': 0,
      },
      forgedRelicIds: const <String>{
        'solar_dawn_pick',
        'solar_sunburst_bridge',
        'ember_anvil_mallet',
        'tide_coral_reed',
        'astral_prism_fork',
      },
    );
  }

  /// 持久化到 `ILocalVault` 时使用的固定存储键名。
  static const String vaultStorageKey = 'sanctuary_state';

  /// 四位音律灵宠的完整状态映射表。
  final Map<KinSpecies, KinCompanionState> companions;

  /// 当前聚焦查看与默认出战的灵宠种族。
  final KinSpecies selectedSpecies;

  /// 当前持有的共鸣碎片数量（用于孵蛋、解锁天赋与锻造遗物）。
  final int resonanceShards;

  /// 厨房四种基础烘焙食材库存映射。
  final Map<SanctuaryIngredient, int> ingredientInventory;

  /// 已烘焙完成的六种料理库存数量映射。
  final Map<String, int> treatInventory;

  /// 已在遗物熔炉中锻造解锁的遗物 ID 集合。
  final Set<String> forgedRelicIds;

  /// 当前在合奏混音器中开启独奏（Solo）的灵宠种族，为空表示全乐团合奏。
  final KinSpecies? soloSpecies;

  /// 当前待展示的三阶进化庆典仪式快照，为空表示无挂起仪式。
  final EvolutionCeremonySnapshot? pendingCeremony;

  /// 获取当前聚焦灵宠的状态快照。
  KinCompanionState get selectedCompanion =>
      companions[selectedSpecies] ??
      KinCompanionState.initial(selectedSpecies, unlocked: true);

  /// 获取指定种族的灵宠状态快照。
  KinCompanionState companionOf(KinSpecies species) =>
      companions[species] ??
      KinCompanionState.initial(
        species,
        unlocked: species == KinSpecies.lyra,
      );

  /// 查询指定料理的当前库存份数。
  int treatCount(String treatId) => treatInventory[treatId] ?? 0;

  /// 查询指定烘焙食材的当前库存数量。
  int ingredientCount(SanctuaryIngredient ingredient) =>
      ingredientInventory[ingredient] ?? 0;

  /// 判断当前食材库存是否足以烘焙一份指定料理。
  bool canBakeTreat(TreatDefinition treat) {
    for (final MapEntry<SanctuaryIngredient, int> req in treat.recipe.entries) {
      if (ingredientCount(req.key) < req.value) {
        return false;
      }
    }
    return true;
  }

  /// 查询某枚遗物当前被哪只灵宠装备，未被任何灵宠装备时返回空值。
  KinSpecies? ownerOfRelic(String relicId) {
    for (final KinSpecies species in KinSpecies.values) {
      final KinCompanionState kin = companionOf(species);
      if (kin.equippedRelicIds.contains(relicId)) {
        return species;
      }
    }
    return null;
  }

  /// 统计全庇护所已解锁灵宠当前镶嵌的各元素套装总件数。
  Map<RelicElement, int> countEquippedElementsAcrossChoir({
    KinSpecies? focusSpecies,
  }) {
    final Map<RelicElement, int> counts = <RelicElement, int>{
      for (final RelicElement elem in RelicElement.values) elem: 0,
    };
    final Set<String> visitedRelics = <String>{};
    for (final KinSpecies species in KinSpecies.values) {
      final KinCompanionState kin = companionOf(species);
      if (!kin.unlocked && species != focusSpecies) {
        continue;
      }
      for (final String relicId in kin.equippedRelicIds) {
        if (!visitedRelics.add(relicId)) {
          continue;
        }
        final RelicDefinition? def = SanctuaryCatalog.findRelic(relicId);
        if (def != null) {
          counts[def.element] = (counts[def.element] ?? 0) + 1;
        }
      }
    }
    return counts;
  }

  /// 计算指定主出战灵宠（缺省为当前聚焦灵宠）的完整战斗与套装共鸣增益。
  SanctuaryCombatBonus computeCombatBonus({KinSpecies? primarySpecies}) {
    final KinSpecies targetSpecies = primarySpecies ?? selectedSpecies;
    final KinCompanionState kin = companionOf(targetSpecies);
    final KinEvolutionTier tier = kin.evolutionTier;

    double attackMult = 1.0 + (kin.level - 1) * 0.015;
    double parryMs = 0.0;
    int shieldBonus = 0;
    double cooldownRed = 0.0;
    double synergyMult = kin.mood.resonanceMultiplier;
    int extraDashes = 0;
    final List<String> activeSynergies = <String>[];
    final List<String> activeSynergyKeys = <String>[];

    // 1. 进化阶段固有升华加成
    if (tier == KinEvolutionTier.resonant) {
      attackMult += 0.12;
    } else if (tier == KinEvolutionTier.ascended) {
      attackMult += 0.25;
      parryMs += 12.0;
    }

    // 2. 已激活的 6 节点分支天赋树加成
    for (final String traitId in kin.unlockedTraitIds) {
      final TraitNodeDefinition? node = SanctuaryCatalog.findTrait(traitId);
      if (node == null) {
        continue;
      }
      attackMult += node.attackBonus;
      parryMs += node.parryWindowBonusMs;
      shieldBonus += node.maxShieldBonus;
      cooldownRed += node.cooldownReduction;
      synergyMult += node.synergyGainBonus;
      extraDashes += node.extraDashCharges;
    }

    // 3. 主出战灵宠已镶嵌遗物单件词条（同元素本命遗物享受 +35% 词条共鸣放大）
    int favResonanceCount = 0;
    for (final String relicId in kin.equippedRelicIds) {
      final RelicDefinition? relic = SanctuaryCatalog.findRelic(relicId);
      if (relic == null) {
        continue;
      }
      final bool isFavElem = relic.element == kin.favoriteRelicElement;
      final double scale =
          isFavElem ? RelicDefinition.favoriteElementMultiplier : 1.0;
      if (isFavElem) {
        favResonanceCount += 1;
      }
      attackMult += relic.attackBonus * scale;
      parryMs += relic.parryWindowBonusMs * scale;
      shieldBonus += (relic.maxShieldBonus * scale).round();
      cooldownRed += relic.cooldownReduction * scale;
      synergyMult += relic.synergyGainBonus * scale;
    }

    if (favResonanceCount > 0) {
      activeSynergies.add(
        '${kin.species.displayName} Favorite Element Resonance (${kin.favoriteRelicElement.displayName} x$favResonanceCount)',
      );
    }

    // 4. 合唱团全队 2 件套与 4 件套元素遗物套装共鸣
    final Map<RelicElement, int> setCounts = countEquippedElementsAcrossChoir(
      focusSpecies: targetSpecies,
    );
    for (final RelicElement elem in RelicElement.values) {
      final int count = setCounts[elem] ?? 0;
      if (count >= 2) {
        activeSynergies.add(elem.twoPieceBonusLabel);
        activeSynergyKeys.add('${elem.id}_2');
        switch (elem) {
          case RelicElement.solar:
            attackMult += 0.10;
            synergyMult += 0.12;
          case RelicElement.ember:
            attackMult += 0.12;
            cooldownRed += 0.06;
          case RelicElement.tide:
            shieldBonus += 24;
            parryMs += 16.0;
          case RelicElement.astral:
            synergyMult += 0.18;
            cooldownRed += 0.06;
        }
      }
      if (count >= 4) {
        activeSynergies.add(elem.fourPieceBonusLabel);
        activeSynergyKeys.add('${elem.id}_4');
        switch (elem) {
          case RelicElement.solar:
            attackMult += 0.18;
            parryMs += 15.0;
          case RelicElement.ember:
            attackMult += 0.20;
            extraDashes += 1;
          case RelicElement.tide:
            shieldBonus += 48;
            cooldownRed += 0.08;
          case RelicElement.astral:
            synergyMult += 0.30;
            extraDashes += 1;
        }
      }
    }

    final double resolvedCooldownScale = (1.0 - cooldownRed).clamp(0.55, 1.0);

    return SanctuaryCombatBonus(
      activeSpecies: targetSpecies,
      companionLevel: kin.level,
      evolutionTier: tier,
      attackMultiplier: double.parse(attackMult.toStringAsFixed(4)),
      parryWindowBonusMs: double.parse(parryMs.toStringAsFixed(2)),
      maxShieldBonus: shieldBonus,
      cooldownScale: double.parse(resolvedCooldownScale.toStringAsFixed(4)),
      synergyGainMultiplier: double.parse(synergyMult.toStringAsFixed(4)),
      extraDashCharges: extraDashes,
      activeSetSynergies: activeSynergies,
      activeSetSynergyKeys: activeSynergyKeys,
      favoriteElementResonanceCount: favResonanceCount,
    );
  }

  /// 复制并按需替换聚合根字段（支持显式清空 `soloSpecies` 与 `pendingCeremony`）。
  SanctuaryState copyWith({
    Map<KinSpecies, KinCompanionState>? companions,
    KinSpecies? selectedSpecies,
    int? resonanceShards,
    Map<SanctuaryIngredient, int>? ingredientInventory,
    Map<String, int>? treatInventory,
    Set<String>? forgedRelicIds,
    KinSpecies? soloSpecies,
    bool clearSoloSpecies = false,
    EvolutionCeremonySnapshot? pendingCeremony,
    bool clearPendingCeremony = false,
  }) {
    return SanctuaryState(
      companions: companions ?? this.companions,
      selectedSpecies: selectedSpecies ?? this.selectedSpecies,
      resonanceShards: resonanceShards ?? this.resonanceShards,
      ingredientInventory: ingredientInventory ?? this.ingredientInventory,
      treatInventory: treatInventory ?? this.treatInventory,
      forgedRelicIds: forgedRelicIds ?? this.forgedRelicIds,
      soloSpecies: clearSoloSpecies ? null : (soloSpecies ?? this.soloSpecies),
      pendingCeremony: clearPendingCeremony
          ? null
          : (pendingCeremony ?? this.pendingCeremony),
    );
  }

  /// 替换单只灵宠快照并返回新的聚合根状态。
  SanctuaryState withCompanion(KinCompanionState updated) {
    final Map<KinSpecies, KinCompanionState> nextMap =
        Map<KinSpecies, KinCompanionState>.from(companions);
    nextMap[updated.species] = updated;
    return copyWith(companions: nextMap);
  }

  /// 将完整庇护所聚合状态序列化为可写入 `ILocalVault` 的 JSON 映射。
  Map<String, Object?> toJson() {
    final Map<String, Object?> companionsJson = <String, Object?>{
      for (final KinSpecies species in KinSpecies.values)
        species.id: companionOf(species).toJson(),
    };
    final Map<String, Object?> ingredientsJson = <String, Object?>{
      for (final SanctuaryIngredient ing in SanctuaryIngredient.values)
        ing.id: ingredientCount(ing),
    };
    final Map<String, Object?> treatsJson = <String, Object?>{
      for (final TreatDefinition treat in SanctuaryCatalog.treats)
        treat.id: treatCount(treat.id),
    };
    return <String, Object?>{
      'selectedSpecies': selectedSpecies.id,
      'resonanceShards': resonanceShards,
      'soloSpecies': soloSpecies?.id,
      'companions': companionsJson,
      'ingredientInventory': ingredientsJson,
      'treatInventory': treatsJson,
      'forgedRelicIds': forgedRelicIds.toList(growable: false),
    };
  }

  /// 从 `ILocalVault` 读取到的 JSON 映射安全反序列化庇护所状态，异常字段回退默认初始状态。
  static SanctuaryState fromJson(Map<String, Object?> json) {
    final SanctuaryState fallback = SanctuaryState.initial();
    if (json.isEmpty) {
      return fallback;
    }

    final Map<KinSpecies, KinCompanionState> parsedCompanions =
        <KinSpecies, KinCompanionState>{};
    final Object? rawCompanions = json['companions'];
    final Map<String, Object?> companionsMap =
        rawCompanions is Map<String, Object?>
            ? rawCompanions
            : (rawCompanions is Map
                ? Map<String, Object?>.from(rawCompanions)
                : const <String, Object?>{});

    for (final KinSpecies species in KinSpecies.values) {
      final Object? rawEntry = companionsMap[species.id];
      if (rawEntry is Map<String, Object?>) {
        parsedCompanions[species] = KinCompanionState.fromJson(
          rawEntry,
          fallbackSpecies: species,
        );
      } else if (rawEntry is Map) {
        parsedCompanions[species] = KinCompanionState.fromJson(
          Map<String, Object?>.from(rawEntry),
          fallbackSpecies: species,
        );
      } else {
        parsedCompanions[species] = fallback.companionOf(species);
      }
    }

    final Map<SanctuaryIngredient, int> parsedIngredients =
        <SanctuaryIngredient, int>{
      for (final SanctuaryIngredient ing in SanctuaryIngredient.values)
        ing: fallback.ingredientCount(ing),
    };
    final Object? rawIngredients = json['ingredientInventory'];
    if (rawIngredients is Map) {
      final Map<String, Object?> ingMap =
          Map<String, Object?>.from(rawIngredients);
      for (final SanctuaryIngredient ing in SanctuaryIngredient.values) {
        final Object? count = ingMap[ing.id];
        if (count is num) {
          parsedIngredients[ing] = math.max(0, count.round());
        }
      }
    }

    final Map<String, int> parsedTreats = <String, int>{
      for (final TreatDefinition t in SanctuaryCatalog.treats)
        t.id: fallback.treatCount(t.id),
    };
    final Object? rawTreats = json['treatInventory'];
    if (rawTreats is Map) {
      final Map<String, Object?> treatMap =
          Map<String, Object?>.from(rawTreats);
      for (final TreatDefinition t in SanctuaryCatalog.treats) {
        final Object? count = treatMap[t.id];
        if (count is num) {
          parsedTreats[t.id] = math.max(0, count.round());
        }
      }
    }

    final Set<String> parsedForged = <String>{};
    final Object? rawForged = json['forgedRelicIds'];
    if (rawForged is List) {
      for (final Object? id in rawForged) {
        if (id is String && SanctuaryCatalog.findRelic(id) != null) {
          parsedForged.add(id);
        }
      }
    } else {
      parsedForged.addAll(fallback.forgedRelicIds);
    }

    final Object? rawSelected = json['selectedSpecies'];
    final KinSpecies selected = rawSelected is String
        ? KinSpecies.fromId(rawSelected)
        : KinSpecies.lyra;

    final Object? rawShards = json['resonanceShards'];
    final int shards = rawShards is num
        ? math.max(0, rawShards.round())
        : fallback.resonanceShards;

    KinSpecies? solo;
    final Object? rawSolo = json['soloSpecies'];
    if (rawSolo is String && rawSolo.isNotEmpty) {
      for (final KinSpecies s in KinSpecies.values) {
        if (s.id == rawSolo) {
          solo = s;
          break;
        }
      }
    }

    return SanctuaryState(
      companions: parsedCompanions,
      selectedSpecies: selected,
      resonanceShards: shards,
      ingredientInventory: parsedIngredients,
      treatInventory: parsedTreats,
      forgedRelicIds: parsedForged,
      soloSpecies: solo,
    );
  }
}

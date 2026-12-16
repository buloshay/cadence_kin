import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../core/core.dart';
import '../../combat/combat.dart';
import '../../sanctuary/sanctuary.dart';

/// 四幕星图战役章节枚举。
///
/// 【职责说明】定义 Cadence Kin 四大音乐生态幕次的章节编号、罗马数字短标、英文主标题与节奏机制摘要。
/// 【设计模式】享元值对象枚举（Flyweight Value Enum）。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），统一维护各幕次的展示文案与节拍区间元数据。
enum CampaignAct {
  /// 第一幕：回声草甸（96–108 BPM，温暖原声打击乐与基础攻击预兆）。
  act1(
    1,
    'Act I',
    'Meadow of Echoes',
    'Warm acoustic percussion & introductory telegraphs (96–108 BPM)',
  ),

  /// 第二幕：发条熔炉（112–124 BPM，铜管华尔兹 3/4 拍、护盾钟摆与切分三连音）。
  act2(
    2,
    'Act II',
    'Clockwork Foundry',
    'Brass waltzes, shielded bells & syncopated triples (112–124 BPM)',
  ),

  /// 第三幕：深渊珊瑚礁（128–142 BPM，6/8 潮汐扫掠、多阶段风暴与幻影分裂）。
  act3(
    3,
    'Act III',
    'Abyssal Coral Reef',
    '6/8 tidal sweeps, multi-phase storms & phantom splits (128–142 BPM)',
  ),

  /// 第四幕：星穹音乐厅（146–164 BPM，5/4 奇变拍号与高强度终章交响）。
  act4(
    4,
    'Act IV',
    'Astral Conservatory',
    '5/4 odd meters & blistering overdrive finales (146–164 BPM)',
  );

  /// 构造战役章节枚举常量。
  const CampaignAct(
    this.actNumber,
    this.romanLabel,
    this.title,
    this.description,
  );

  /// 幕次数字编号（1..4）。
  final int actNumber;

  /// 紧凑罗马数字章节短标签（如 `Act I`）。
  final String romanLabel;

  /// 面向玩家的英文幕次主标题。
  final String title;

  /// 面向玩家的英文节奏特色与 BPM 范围描述。
  final String description;

  /// 根据幕次数字（1..4）安全反查章节枚举，越界时自动钳位。
  static CampaignAct fromNumber(int number) {
    final int clamped = number.clamp(1, 4);
    for (final CampaignAct act in CampaignAct.values) {
      if (act.actNumber == clamped) {
        return act;
      }
    }
    return CampaignAct.act1;
  }
}

/// 单个战役曲目关卡的静态规格定义。
///
/// 【职责说明】完整承载单首真实 SMF Type-1 曲目关卡的标识符、序号、所属幕次、MIDI 资源路径、BPM、拍号、首领配置与掉落奖励。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP）与单一数据源原则（SSOT），与 `assets/midi/manifest.json` 严格一一对应。
@immutable
class CampaignStageSpec {
  /// 构造不可变战役关卡静态规格。
  const CampaignStageSpec({
    required this.stageId,
    required this.stageIndex,
    required this.actNumber,
    required this.title,
    required this.midiAssetPath,
    required this.bpm,
    required this.timeSignature,
    required this.isBoss,
    this.bossArchetype,
    required this.allowedRegularArchetypes,
    required this.difficultyMultiplier,
    required this.phaseCount,
    required this.firstClearShards,
    required this.repeatClearShards,
    required this.featuredDropIngredient,
    required this.flavorSubtitle,
  });

  /// 关卡全局唯一英文标识符（与 MIDI 文件名主干一致，如 `01_sunlit_glade`）。
  final String stageId;

  /// 战役全局递增序号（1..20）。
  final int stageIndex;

  /// 所属战役幕次编号（1..4）。
  final int actNumber;

  /// 面向玩家的英文曲目主标题。
  final String title;

  /// 对应的打包 MIDI 资源完整路径（`assets/midi/<filename>`）。
  final String midiAssetPath;

  /// 曲目基准节拍速度（每分钟拍数，96..164）。
  final int bpm;

  /// 曲目拍号字符串（`4/4`、`3/4`、`6/8` 或 `5/4`）。
  final String timeSignature;

  /// 是否为幕末首领决战关卡（第 5、10、15、20 关）。
  final bool isBoss;

  /// 首领关卡绑定的首领行为原型，常规关卡为空。
  final EnemyArchetype? bossArchetype;

  /// 本关允许按节拍刷新的常规敌人原型列表。
  final List<EnemyArchetype> allowedRegularArchetypes;

  /// 本关基准敌人血量与伤害难度倍率。
  final double difficultyMultiplier;

  /// 曲目编排阶段总数（常规关卡为 1，首领关卡为 2 或 3）。
  final int phaseCount;

  /// 首次通关一次性奖励的共鸣碎片数量。
  final int firstClearShards;

  /// 重复通关单次基础奖励的共鸣碎片数量。
  final int repeatClearShards;

  /// 本关主要掉落的庇护所烘焙食材类型。
  final SanctuaryIngredient featuredDropIngredient;

  /// 面向玩家的英文意境副标题与战术提示。
  final String flavorSubtitle;

  /// 获取所属章节枚举对象。
  CampaignAct get act => CampaignAct.fromNumber(actNumber);

  /// 判断当前关卡是否为非 4/4 的特殊拍号曲目（如 `3/4`、`6/8`、`5/4`）。
  bool get isOddMeter => timeSignature != '4/4';

  /// 获取格式化两位序号标签（如 `01`、`07`、`20`）。
  String get formattedIndex => stageIndex.toString().padLeft(2, '0');
}

/// 二十首真实 MIDI 战役曲目静态注册表目录。
///
/// 【职责说明】集中维护四幕共 20 首战役关卡的静态元数据，并提供按幕次筛选、按 ID 查询与下一关拓扑推导辅助方法。
/// 【设计模式】注册表模式（Registry）与享元目录（Flyweight Catalog）。
/// 【设计原则】单一职责原则（SRP）与迪米特法则（LoD），令星图界面、控制器与无尽安可共享唯一曲库真相。
abstract final class CampaignCatalog {
  /// 首关固定标识符（冷启动与存档恢复时恒保持解锁）。
  static const String firstStageId = '01_sunlit_glade';

  /// 单关最高星级上限。
  static const int maxStarsPerStage = 3;

  /// 二十关全满星总星数上限（20 × 3 = 60）。
  static const int totalPossibleStars = 60;

  /// 全部 20 首战役关卡静态只读清单，严格对齐 `assets/midi/manifest.json`。
  static const List<CampaignStageSpec> stages = <CampaignStageSpec>[
    // Act 1 — Meadow of Echoes (Stages 1..5, 96..108 BPM)
    CampaignStageSpec(
      stageId: '01_sunlit_glade',
      stageIndex: 1,
      actNumber: 1,
      title: 'Sunlit Glade',
      midiAssetPath: 'assets/midi/01_sunlit_glade.mid',
      bpm: 96,
      timeSignature: '4/4',
      isBoss: false,
      allowedRegularArchetypes: <EnemyArchetype>[
        EnemyArchetype.pulseWisp,
        EnemyArchetype.tempoCharger,
      ],
      difficultyMultiplier: 0.90,
      phaseCount: 1,
      firstClearShards: 35,
      repeatClearShards: 12,
      featuredDropIngredient: SanctuaryIngredient.sungrain,
      flavorSubtitle: 'Dappled harp chords guide your opening downbeat strikes.',
    ),
    CampaignStageSpec(
      stageId: '02_dewdrop_march',
      stageIndex: 2,
      actNumber: 1,
      title: 'Dewdrop March',
      midiAssetPath: 'assets/midi/02_dewdrop_march.mid',
      bpm: 100,
      timeSignature: '4/4',
      isBoss: false,
      allowedRegularArchetypes: <EnemyArchetype>[
        EnemyArchetype.pulseWisp,
        EnemyArchetype.tempoCharger,
      ],
      difficultyMultiplier: 0.95,
      phaseCount: 1,
      firstClearShards: 38,
      repeatClearShards: 13,
      featuredDropIngredient: SanctuaryIngredient.dewdrop,
      flavorSubtitle: 'Crisp marching snares introduce brisk charger dashes.',
    ),
    CampaignStageSpec(
      stageId: '03_clover_breeze',
      stageIndex: 3,
      actNumber: 1,
      title: 'Clover Breeze',
      midiAssetPath: 'assets/midi/03_clover_breeze.mid',
      bpm: 104,
      timeSignature: '4/4',
      isBoss: false,
      allowedRegularArchetypes: <EnemyArchetype>[
        EnemyArchetype.pulseWisp,
        EnemyArchetype.tempoCharger,
        EnemyArchetype.chordTurret,
      ],
      difficultyMultiplier: 1.00,
      phaseCount: 1,
      firstClearShards: 42,
      repeatClearShards: 14,
      featuredDropIngredient: SanctuaryIngredient.sungrain,
      flavorSubtitle: 'Triad turrets weave crossfire arcs over swaying clovers.',
    ),
    CampaignStageSpec(
      stageId: '04_lantern_path',
      stageIndex: 4,
      actNumber: 1,
      title: 'Lantern Path',
      midiAssetPath: 'assets/midi/04_lantern_path.mid',
      bpm: 106,
      timeSignature: '4/4',
      isBoss: false,
      allowedRegularArchetypes: <EnemyArchetype>[
        EnemyArchetype.pulseWisp,
        EnemyArchetype.tempoCharger,
        EnemyArchetype.chordTurret,
      ],
      difficultyMultiplier: 1.05,
      phaseCount: 1,
      firstClearShards: 45,
      repeatClearShards: 15,
      featuredDropIngredient: SanctuaryIngredient.dewdrop,
      flavorSubtitle: 'Firefly lanterns illuminate twin-lane rhythm ambushes.',
    ),
    CampaignStageSpec(
      stageId: '05_boss_briar_metronome',
      stageIndex: 5,
      actNumber: 1,
      title: 'Briar Metronome',
      midiAssetPath: 'assets/midi/05_boss_briar_metronome.mid',
      bpm: 108,
      timeSignature: '4/4',
      isBoss: true,
      bossArchetype: EnemyArchetype.briarMetronome,
      allowedRegularArchetypes: <EnemyArchetype>[
        EnemyArchetype.pulseWisp,
        EnemyArchetype.chordTurret,
      ],
      difficultyMultiplier: 1.12,
      phaseCount: 2,
      firstClearShards: 75,
      repeatClearShards: 24,
      featuredDropIngredient: SanctuaryIngredient.sungrain,
      flavorSubtitle: 'Two-phase thorn pendulum demanding crisp downbeat parries.',
    ),

    // Act 2 — Clockwork Foundry (Stages 6..10, 112..124 BPM, includes 3/4 Waltz)
    CampaignStageSpec(
      stageId: '06_anvil_spark',
      stageIndex: 6,
      actNumber: 2,
      title: 'Anvil Spark',
      midiAssetPath: 'assets/midi/06_anvil_spark.mid',
      bpm: 112,
      timeSignature: '4/4',
      isBoss: false,
      allowedRegularArchetypes: <EnemyArchetype>[
        EnemyArchetype.tempoCharger,
        EnemyArchetype.chordTurret,
        EnemyArchetype.aegisBell,
      ],
      difficultyMultiplier: 1.16,
      phaseCount: 1,
      firstClearShards: 48,
      repeatClearShards: 16,
      featuredDropIngredient: SanctuaryIngredient.cinderberry,
      flavorSubtitle: 'Forged Aegis Bells ring out until cracked by heavy parries.',
    ),
    CampaignStageSpec(
      stageId: '07_copper_waltz',
      stageIndex: 7,
      actNumber: 2,
      title: 'Copper Waltz',
      midiAssetPath: 'assets/midi/07_copper_waltz.mid',
      bpm: 116,
      timeSignature: '3/4',
      isBoss: false,
      allowedRegularArchetypes: <EnemyArchetype>[
        EnemyArchetype.pulseWisp,
        EnemyArchetype.chordTurret,
        EnemyArchetype.aegisBell,
      ],
      difficultyMultiplier: 1.20,
      phaseCount: 1,
      firstClearShards: 52,
      repeatClearShards: 18,
      featuredDropIngredient: SanctuaryIngredient.cinderberry,
      flavorSubtitle: 'Sweeping 3/4 brass triplets reward poised three-count footwork.',
    ),
    CampaignStageSpec(
      stageId: '08_bellows_rush',
      stageIndex: 8,
      actNumber: 2,
      title: 'Bellows Rush',
      midiAssetPath: 'assets/midi/08_bellows_rush.mid',
      bpm: 120,
      timeSignature: '4/4',
      isBoss: false,
      allowedRegularArchetypes: <EnemyArchetype>[
        EnemyArchetype.tempoCharger,
        EnemyArchetype.aegisBell,
        EnemyArchetype.splitPhantom,
      ],
      difficultyMultiplier: 1.24,
      phaseCount: 1,
      firstClearShards: 55,
      repeatClearShards: 18,
      featuredDropIngredient: SanctuaryIngredient.sungrain,
      flavorSubtitle: 'Steam pistons accelerate flanking chargers across the grate.',
    ),
    CampaignStageSpec(
      stageId: '09_molten_arpeggio',
      stageIndex: 9,
      actNumber: 2,
      title: 'Molten Arpeggio',
      midiAssetPath: 'assets/midi/09_molten_arpeggio.mid',
      bpm: 122,
      timeSignature: '4/4',
      isBoss: false,
      allowedRegularArchetypes: <EnemyArchetype>[
        EnemyArchetype.chordTurret,
        EnemyArchetype.aegisBell,
        EnemyArchetype.splitPhantom,
      ],
      difficultyMultiplier: 1.28,
      phaseCount: 1,
      firstClearShards: 58,
      repeatClearShards: 19,
      featuredDropIngredient: SanctuaryIngredient.cinderberry,
      flavorSubtitle: 'Cascading scale volleys spiral out from crucible turrets.',
    ),
    CampaignStageSpec(
      stageId: '10_boss_clockwork_bell',
      stageIndex: 10,
      actNumber: 2,
      title: 'Clockwork Bell',
      midiAssetPath: 'assets/midi/10_boss_clockwork_bell.mid',
      bpm: 124,
      timeSignature: '4/4',
      isBoss: true,
      bossArchetype: EnemyArchetype.clockworkBell,
      allowedRegularArchetypes: <EnemyArchetype>[
        EnemyArchetype.tempoCharger,
        EnemyArchetype.aegisBell,
      ],
      difficultyMultiplier: 1.35,
      phaseCount: 2,
      firstClearShards: 90,
      repeatClearShards: 28,
      featuredDropIngredient: SanctuaryIngredient.cinderberry,
      flavorSubtitle: 'Armored cathedral carillon unleashing shockwave chimes.',
    ),

    // Act 3 — Abyssal Coral Reef (Stages 11..15, 128..142 BPM, includes 6/8 Compound)
    CampaignStageSpec(
      stageId: '11_coral_prelude',
      stageIndex: 11,
      actNumber: 3,
      title: 'Coral Prelude',
      midiAssetPath: 'assets/midi/11_coral_prelude.mid',
      bpm: 128,
      timeSignature: '4/4',
      isBoss: false,
      allowedRegularArchetypes: <EnemyArchetype>[
        EnemyArchetype.pulseWisp,
        EnemyArchetype.chordTurret,
        EnemyArchetype.splitPhantom,
      ],
      difficultyMultiplier: 1.38,
      phaseCount: 1,
      firstClearShards: 62,
      repeatClearShards: 20,
      featuredDropIngredient: SanctuaryIngredient.dewdrop,
      flavorSubtitle: 'Bioluminescent reefs echo with bifurcating phantom choirs.',
    ),
    CampaignStageSpec(
      stageId: '12_abyssal_tide',
      stageIndex: 12,
      actNumber: 3,
      title: 'Abyssal Tide',
      midiAssetPath: 'assets/midi/12_abyssal_tide.mid',
      bpm: 132,
      timeSignature: '6/8',
      isBoss: false,
      allowedRegularArchetypes: <EnemyArchetype>[
        EnemyArchetype.tempoCharger,
        EnemyArchetype.aegisBell,
        EnemyArchetype.splitPhantom,
      ],
      difficultyMultiplier: 1.42,
      phaseCount: 1,
      firstClearShards: 66,
      repeatClearShards: 22,
      featuredDropIngredient: SanctuaryIngredient.dewdrop,
      flavorSubtitle: 'Rolling 6/8 compound swells surge in dual dotted-beat crests.',
    ),
    CampaignStageSpec(
      stageId: '13_pearl_staccato',
      stageIndex: 13,
      actNumber: 3,
      title: 'Pearl Staccato',
      midiAssetPath: 'assets/midi/13_pearl_staccato.mid',
      bpm: 136,
      timeSignature: '4/4',
      isBoss: false,
      allowedRegularArchetypes: <EnemyArchetype>[
        EnemyArchetype.chordTurret,
        EnemyArchetype.aegisBell,
        EnemyArchetype.splitPhantom,
      ],
      difficultyMultiplier: 1.46,
      phaseCount: 1,
      firstClearShards: 68,
      repeatClearShards: 22,
      featuredDropIngredient: SanctuaryIngredient.stardust,
      flavorSubtitle: 'Pinpoint woodwind staccatos test rapid dash repositioning.',
    ),
    CampaignStageSpec(
      stageId: '14_maelstrom_fugue',
      stageIndex: 14,
      actNumber: 3,
      title: 'Maelstrom Fugue',
      midiAssetPath: 'assets/midi/14_maelstrom_fugue.mid',
      bpm: 140,
      timeSignature: '4/4',
      isBoss: false,
      allowedRegularArchetypes: EnemyArchetype.regularArchetypes,
      difficultyMultiplier: 1.52,
      phaseCount: 1,
      firstClearShards: 72,
      repeatClearShards: 24,
      featuredDropIngredient: SanctuaryIngredient.dewdrop,
      flavorSubtitle: 'Interlocking contrapuntal currents converge toward the vortex.',
    ),
    CampaignStageSpec(
      stageId: '15_boss_leviathan_organ',
      stageIndex: 15,
      actNumber: 3,
      title: 'Leviathan Organ',
      midiAssetPath: 'assets/midi/15_boss_leviathan_organ.mid',
      bpm: 142,
      timeSignature: '4/4',
      isBoss: true,
      bossArchetype: EnemyArchetype.leviathanOrgan,
      allowedRegularArchetypes: <EnemyArchetype>[
        EnemyArchetype.chordTurret,
        EnemyArchetype.aegisBell,
        EnemyArchetype.splitPhantom,
      ],
      difficultyMultiplier: 1.60,
      phaseCount: 3,
      firstClearShards: 110,
      repeatClearShards: 34,
      featuredDropIngredient: SanctuaryIngredient.dewdrop,
      flavorSubtitle: 'Three-phase abyssal pipe organ commanding tidal resonance.',
    ),

    // Act 4 — Astral Conservatory (Stages 16..20, 146..164 BPM, includes 5/4 Odd Meter)
    CampaignStageSpec(
      stageId: '16_starlight_sprint',
      stageIndex: 16,
      actNumber: 4,
      title: 'Starlight Sprint',
      midiAssetPath: 'assets/midi/16_starlight_sprint.mid',
      bpm: 146,
      timeSignature: '4/4',
      isBoss: false,
      allowedRegularArchetypes: EnemyArchetype.regularArchetypes,
      difficultyMultiplier: 1.64,
      phaseCount: 1,
      firstClearShards: 76,
      repeatClearShards: 25,
      featuredDropIngredient: SanctuaryIngredient.stardust,
      flavorSubtitle: 'Comet trails ignite high-velocity astral skirmishes.',
    ),
    CampaignStageSpec(
      stageId: '17_eclipse_bolero',
      stageIndex: 17,
      actNumber: 4,
      title: 'Eclipse Bolero',
      midiAssetPath: 'assets/midi/17_eclipse_bolero.mid',
      bpm: 150,
      timeSignature: '5/4',
      isBoss: false,
      allowedRegularArchetypes: <EnemyArchetype>[
        EnemyArchetype.tempoCharger,
        EnemyArchetype.chordTurret,
        EnemyArchetype.aegisBell,
        EnemyArchetype.splitPhantom,
      ],
      difficultyMultiplier: 1.70,
      phaseCount: 1,
      firstClearShards: 82,
      repeatClearShards: 27,
      featuredDropIngredient: SanctuaryIngredient.stardust,
      flavorSubtitle: 'Asymmetric 5/4 lunar ostinato built on 3+2 rhythmic groupings.',
    ),
    CampaignStageSpec(
      stageId: '18_prism_cascade',
      stageIndex: 18,
      actNumber: 4,
      title: 'Prism Cascade',
      midiAssetPath: 'assets/midi/18_prism_cascade.mid',
      bpm: 154,
      timeSignature: '4/4',
      isBoss: false,
      allowedRegularArchetypes: EnemyArchetype.regularArchetypes,
      difficultyMultiplier: 1.76,
      phaseCount: 1,
      firstClearShards: 86,
      repeatClearShards: 28,
      featuredDropIngredient: SanctuaryIngredient.stardust,
      flavorSubtitle: 'Refracted crystalline beams demand fearless parry chains.',
    ),
    CampaignStageSpec(
      stageId: '19_supernova_toccata',
      stageIndex: 19,
      actNumber: 4,
      title: 'Supernova Toccata',
      midiAssetPath: 'assets/midi/19_supernova_toccata.mid',
      bpm: 158,
      timeSignature: '4/4',
      isBoss: false,
      allowedRegularArchetypes: EnemyArchetype.regularArchetypes,
      difficultyMultiplier: 1.82,
      phaseCount: 1,
      firstClearShards: 92,
      repeatClearShards: 30,
      featuredDropIngredient: SanctuaryIngredient.stardust,
      flavorSubtitle: 'Virtuosic celestial arpeggios before the grand podium.',
    ),
    CampaignStageSpec(
      stageId: '20_boss_silent_maestro',
      stageIndex: 20,
      actNumber: 4,
      title: 'Silent Maestro',
      midiAssetPath: 'assets/midi/20_boss_silent_maestro.mid',
      bpm: 164,
      timeSignature: '4/4',
      isBoss: true,
      bossArchetype: EnemyArchetype.silentMaestro,
      allowedRegularArchetypes: EnemyArchetype.regularArchetypes,
      difficultyMultiplier: 1.92,
      phaseCount: 3,
      firstClearShards: 140,
      repeatClearShards: 42,
      featuredDropIngredient: SanctuaryIngredient.stardust,
      flavorSubtitle: 'Three-phase conservatory finale conducting silence and storm.',
    ),
  ];

  /// 筛选指定幕次（1..4）下的全部 5 首战役关卡只读列表。
  static List<CampaignStageSpec> stagesForAct(int act) {
    final int clampedAct = act.clamp(1, 4);
    return stages
        .where((CampaignStageSpec s) => s.actNumber == clampedAct)
        .toList(growable: false);
  }

  /// 按关卡标识符或带 `.mid` 后缀文件名查找关卡定义，未匹配时返回空值。
  static CampaignStageSpec? findById(String id) {
    final String normalized = id.trim().endsWith('.mid')
        ? id.trim().substring(0, id.trim().length - 4)
        : id.trim();
    for (final CampaignStageSpec spec in stages) {
      if (spec.stageId == normalized) {
        return spec;
      }
    }
    return null;
  }

  /// 按关卡标识符查找关卡，未匹配时安全回退至第一幕首关。
  static CampaignStageSpec stageByIdOrFirst(String id) {
    return findById(id) ?? stages.first;
  }

  /// 查找指定关卡在顺序星图中的下一关，已达第 20 关或未知关卡时返回空值。
  static CampaignStageSpec? nextStageAfter(String stageId) {
    final CampaignStageSpec? current = findById(stageId);
    if (current == null) {
      return null;
    }
    for (final CampaignStageSpec candidate in stages) {
      if (candidate.stageIndex == current.stageIndex + 1) {
        return candidate;
      }
    }
    return null;
  }
}

/// 单首战役关卡的持久化进度记录。
///
/// 【职责说明】保存单个关卡的解锁状态、通关标记、历史最高星级（0..3）、最高分数、最高精准率及累计通关次数。
/// 【设计模式】不可变实体快照值对象（Immutable Entity Snapshot）。
/// 【设计原则】单一职责原则（SRP）与防御式数值钳位，保证星级与精准率始终处于合法区间。
@immutable
class StageProgressRecord {
  /// 构造单关进度记录并执行边界保护。
  const StageProgressRecord({
    required this.stageId,
    required this.unlocked,
    this.cleared = false,
    int bestStars = 0,
    int bestScore = 0,
    double bestAccuracyRatio = 0.0,
    int clearCount = 0,
  })  : bestStars = bestStars < 0 ? 0 : (bestStars > 3 ? 3 : bestStars),
        bestScore = bestScore < 0 ? 0 : bestScore,
        bestAccuracyRatio = bestAccuracyRatio < 0.0
            ? 0.0
            : (bestAccuracyRatio > 1.0 ? 1.0 : bestAccuracyRatio),
        clearCount = clearCount < 0 ? 0 : clearCount;

  /// 构建指定关卡的默认出厂记录。
  factory StageProgressRecord.initial(
    String stageId, {
    required bool unlocked,
  }) {
    return StageProgressRecord(
      stageId: stageId,
      unlocked: unlocked,
    );
  }

  /// 关联关卡唯一标识符。
  final String stageId;

  /// 该关卡是否已在星图中解锁可挑战。
  final bool unlocked;

  /// 该关卡是否至少达成过一次胜利通关。
  final bool cleared;

  /// 历史最佳星级评价（0 到 3）。
  final int bestStars;

  /// 历史最高结算总分。
  final int bestScore;

  /// 历史最佳节拍精准率（0.0 到 1.0）。
  final double bestAccuracyRatio;

  /// 累计胜利通关总次数。
  final int clearCount;

  /// 复制并按需替换指定进度字段。
  StageProgressRecord copyWith({
    bool? unlocked,
    bool? cleared,
    int? bestStars,
    int? bestScore,
    double? bestAccuracyRatio,
    int? clearCount,
  }) {
    return StageProgressRecord(
      stageId: stageId,
      unlocked: unlocked ?? this.unlocked,
      cleared: cleared ?? this.cleared,
      bestStars: bestStars ?? this.bestStars,
      bestScore: bestScore ?? this.bestScore,
      bestAccuracyRatio: bestAccuracyRatio ?? this.bestAccuracyRatio,
      clearCount: clearCount ?? this.clearCount,
    );
  }

  /// 将单关进度序列化为 JSON 映射。
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'stageId': stageId,
      'unlocked': unlocked,
      'cleared': cleared,
      'bestStars': bestStars,
      'bestScore': bestScore,
      'bestAccuracyRatio': bestAccuracyRatio,
      'clearCount': clearCount,
    };
  }

  /// 从 JSON 映射安全反序列化单关进度记录。
  static StageProgressRecord fromJson(Map<String, Object?> json, {
    required String fallbackStageId,
    required bool forceUnlocked,
  }) {
    final Object? rawUnlocked = json['unlocked'];
    final Object? rawCleared = json['cleared'];
    final Object? rawStars = json['bestStars'];
    final Object? rawScore = json['bestScore'];
    final Object? rawAcc = json['bestAccuracyRatio'];
    final Object? rawClears = json['clearCount'];

    final bool clearedFlag = rawCleared is bool ? rawCleared : false;
    final bool unlockedFlag = forceUnlocked ||
        clearedFlag ||
        (rawUnlocked is bool ? rawUnlocked : false);

    return StageProgressRecord(
      stageId: fallbackStageId,
      unlocked: unlockedFlag,
      cleared: clearedFlag,
      bestStars: rawStars is num ? rawStars.round().clamp(0, 3) : 0,
      bestScore: rawScore is num ? math.max(0, rawScore.round()) : 0,
      bestAccuracyRatio:
          rawAcc is num ? rawAcc.toDouble().clamp(0.0, 1.0) : 0.0,
      clearCount: rawClears is num ? math.max(0, rawClears.round()) : 0,
    );
  }
}

/// 每日谐音试炼（Daily Harmonic Trial）确定性规格快照。
///
/// 【职责说明】基于自然日键名确定性轮换试炼曲目、词缀描述、目标分数与额外碎片悬赏，并追踪当日领奖状态。
/// 【设计模式】不可变值对象（Immutable Value Object）与确定性种子工厂。
/// 【设计原则】单一职责原则（SRP），离线无服务端亦可按日期稳定生成全球一致的每日试炼。
@immutable
class DailyHarmonicTrialSpec {
  /// 构造不可变每日谐音试炼快照。
  const DailyHarmonicTrialSpec({
    required this.dateKey,
    required this.stageId,
    required this.deterministicSeed,
    required this.modifierTitle,
    required this.targetScore,
    required this.bonusShards,
    this.completedToday = false,
    this.bestTodayScore = 0,
  });

  /// 按给定日期确定性派生当日试炼规格。
  factory DailyHarmonicTrialSpec.forDate(
    DateTime date, {
    bool completedToday = false,
    int bestTodayScore = 0,
  }) {
    final String y = date.year.toString().padLeft(4, '0');
    final String m = date.month.toString().padLeft(2, '0');
    final String d = date.day.toString().padLeft(2, '0');
    final String key = '$y-$m-$d';

    final int dayOrdinal = date.year * 372 + date.month * 31 + date.day;
    final int seed = (dayOrdinal * 2654435761) & 0x7fffffff;
    final int stageIdx = dayOrdinal % CampaignCatalog.stages.length;
    final CampaignStageSpec spec = CampaignCatalog.stages[stageIdx];
    final String modifier = _modifiers[dayOrdinal % _modifiers.length];
    final int target = 2400 + spec.stageIndex * 220 + (spec.isBoss ? 600 : 0);
    final int shards = 45 + spec.actNumber * 10 + (spec.isBoss ? 15 : 0);

    return DailyHarmonicTrialSpec(
      dateKey: key,
      stageId: spec.stageId,
      deterministicSeed: seed == 0 ? 20261216 : seed,
      modifierTitle: modifier,
      targetScore: target,
      bonusShards: shards,
      completedToday: completedToday,
      bestTodayScore: math.max(0, bestTodayScore),
    );
  }

  /// 每日试炼轮换词缀英文描述池。
  static const List<String> _modifiers = <String>[
    'Harmonic Overdrive: +15% Synergy Charge on Perfect hits',
    'Aegis Counterpoint: Downbeat Parries emit resonant shockwaves',
    'Crisp Metronome: Tightened beat focus with bonus combo score',
    'Starlight Tempo: Elevated enemy cadence with rich shard yield',
  ];

  /// 自然日唯一键（格式 `YYYY-MM-DD`）。
  final String dateKey;

  /// 当日轮换命中的战役曲目 ID。
  final String stageId;

  /// 供战斗编排器使用的确定性随机种子。
  final int deterministicSeed;

  /// 面向玩家的英文当日试炼词缀标题。
  final String modifierTitle;

  /// 达成满额试炼表现的参考目标分数。
  final int targetScore;

  /// 当日首次通关试炼可领取的额外共鸣碎片奖励。
  final int bonusShards;

  /// 当日是否已通关并领取过试炼额外碎片。
  final bool completedToday;

  /// 当日试炼最佳得分记录。
  final int bestTodayScore;

  /// 反查当日试炼对应的完整关卡规格。
  CampaignStageSpec get stageSpec =>
      CampaignCatalog.stageByIdOrFirst(stageId);

  /// 复制并更新当日试炼完成度字段。
  DailyHarmonicTrialSpec copyWith({
    String? dateKey,
    String? stageId,
    int? deterministicSeed,
    String? modifierTitle,
    int? targetScore,
    int? bonusShards,
    bool? completedToday,
    int? bestTodayScore,
  }) {
    return DailyHarmonicTrialSpec(
      dateKey: dateKey ?? this.dateKey,
      stageId: stageId ?? this.stageId,
      deterministicSeed: deterministicSeed ?? this.deterministicSeed,
      modifierTitle: modifierTitle ?? this.modifierTitle,
      targetScore: targetScore ?? this.targetScore,
      bonusShards: bonusShards ?? this.bonusShards,
      completedToday: completedToday ?? this.completedToday,
      bestTodayScore: bestTodayScore ?? this.bestTodayScore,
    );
  }

  /// 将每日试炼状态序列化为 JSON 映射。
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'dateKey': dateKey,
      'stageId': stageId,
      'deterministicSeed': deterministicSeed,
      'modifierTitle': modifierTitle,
      'targetScore': targetScore,
      'bonusShards': bonusShards,
      'completedToday': completedToday,
      'bestTodayScore': bestTodayScore,
    };
  }

  /// 从 JSON 映射恢复每日试炼状态；若跨天则自动刷新为 `referenceDate` 当日试炼。
  static DailyHarmonicTrialSpec fromJson(Map<String, Object?> json, {
    DateTime? referenceDate,
  }) {
    final DateTime now = referenceDate ?? DateTime.now();
    final DailyHarmonicTrialSpec fresh = DailyHarmonicTrialSpec.forDate(now);
    final Object? rawDateKey = json['dateKey'];
    if (rawDateKey is! String || rawDateKey != fresh.dateKey) {
      return fresh;
    }

    final Object? rawStageId = json['stageId'];
    final String validStageId =
        rawStageId is String && CampaignCatalog.findById(rawStageId) != null
            ? rawStageId
            : fresh.stageId;
    final Object? rawSeed = json['deterministicSeed'];
    final Object? rawModifier = json['modifierTitle'];
    final Object? rawTarget = json['targetScore'];
    final Object? rawBonus = json['bonusShards'];
    final Object? rawCompleted = json['completedToday'];
    final Object? rawBest = json['bestTodayScore'];

    return DailyHarmonicTrialSpec(
      dateKey: fresh.dateKey,
      stageId: validStageId,
      deterministicSeed:
          rawSeed is num ? math.max(1, rawSeed.round()) : fresh.deterministicSeed,
      modifierTitle: rawModifier is String && rawModifier.isNotEmpty
          ? rawModifier
          : fresh.modifierTitle,
      targetScore: rawTarget is num
          ? math.max(500, rawTarget.round())
          : fresh.targetScore,
      bonusShards:
          rawBonus is num ? math.max(0, rawBonus.round()) : fresh.bonusShards,
      completedToday: rawCompleted is bool ? rawCompleted : false,
      bestTodayScore: rawBest is num ? math.max(0, rawBest.round()) : 0,
    );
  }
}

/// 无尽安可挑战（Endless Encore）生涯纪录与混音选曲快照。
///
/// 【职责说明】记录玩家在无尽安可波次挑战中的最高波次、最高得分、最高连击、累计完成场次与当前选定的混音曲目。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），将高重玩度终局挑战状态与主线星图进度解耦。
@immutable
class EncoreRunState {
  /// 构造无尽安可挑战状态快照。
  const EncoreRunState({
    int bestWave = 0,
    int bestScore = 0,
    int bestCombo = 0,
    int totalRunsCompleted = 0,
    this.selectedRemixStageId = CampaignCatalog.firstStageId,
  })  : bestWave = bestWave < 0 ? 0 : bestWave,
        bestScore = bestScore < 0 ? 0 : bestScore,
        bestCombo = bestCombo < 0 ? 0 : bestCombo,
        totalRunsCompleted = totalRunsCompleted < 0 ? 0 : totalRunsCompleted;

  /// 历史抵达的最高安可波次。
  final int bestWave;

  /// 无尽安可历史最高单局总分。
  final int bestScore;

  /// 无尽安可历史最高单局连击数。
  final int bestCombo;

  /// 累计结算完成的无尽安可总场次。
  final int totalRunsCompleted;

  /// 当前在混音台中选定的背景 MIDI 关卡 ID。
  final String selectedRemixStageId;

  /// 获取当前选定混音曲目的完整静态关卡规格。
  CampaignStageSpec get selectedRemixStage =>
      CampaignCatalog.stageByIdOrFirst(selectedRemixStageId);

  /// 复制并按需更新无尽安可状态字段。
  EncoreRunState copyWith({
    int? bestWave,
    int? bestScore,
    int? bestCombo,
    int? totalRunsCompleted,
    String? selectedRemixStageId,
  }) {
    return EncoreRunState(
      bestWave: bestWave ?? this.bestWave,
      bestScore: bestScore ?? this.bestScore,
      bestCombo: bestCombo ?? this.bestCombo,
      totalRunsCompleted: totalRunsCompleted ?? this.totalRunsCompleted,
      selectedRemixStageId: selectedRemixStageId ?? this.selectedRemixStageId,
    );
  }

  /// 将无尽安可状态序列化为 JSON 映射。
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'bestWave': bestWave,
      'bestScore': bestScore,
      'bestCombo': bestCombo,
      'totalRunsCompleted': totalRunsCompleted,
      'selectedRemixStageId': selectedRemixStageId,
    };
  }

  /// 从 JSON 映射安全反序列化无尽安可状态。
  static EncoreRunState fromJson(Map<String, Object?> json) {
    final Object? rawWave = json['bestWave'];
    final Object? rawScore = json['bestScore'];
    final Object? rawCombo = json['bestCombo'];
    final Object? rawRuns = json['totalRunsCompleted'];
    final Object? rawRemix = json['selectedRemixStageId'];

    final String validRemixId =
        rawRemix is String && CampaignCatalog.findById(rawRemix) != null
            ? rawRemix
            : CampaignCatalog.firstStageId;

    return EncoreRunState(
      bestWave: rawWave is num ? math.max(0, rawWave.round()) : 0,
      bestScore: rawScore is num ? math.max(0, rawScore.round()) : 0,
      bestCombo: rawCombo is num ? math.max(0, rawCombo.round()) : 0,
      totalRunsCompleted: rawRuns is num ? math.max(0, rawRuns.round()) : 0,
      selectedRemixStageId: validRemixId,
    );
  }
}

/// 单局战役、每日试炼或无尽安可结算奖励发放凭证。
///
/// 【职责说明】封装战斗结束后的胜负结果、本局星级、首通标识、实发共鸣碎片数与幕次匹配食材掉落明细。
/// 【设计模式】不可变传输值对象（Immutable DTO / Grant Receipt）。
/// 【设计原则】单一职责原则（SRP）与迪米特法则（LoD），供上层编排器直接把战利品注入庇护所库存。
@immutable
class StageRewardGrant {
  /// 构造不可变关卡奖励发放凭证。
  StageRewardGrant({
    required this.stageId,
    required this.victory,
    required int starsEarned,
    required this.isFirstClear,
    required int shardsAwarded,
    required Map<SanctuaryIngredient, int> ingredientsAwarded,
  })  : starsEarned = starsEarned.clamp(0, 3),
        shardsAwarded = math.max(0, shardsAwarded),
        ingredientsAwarded = Map<SanctuaryIngredient, int>.unmodifiable(
          ingredientsAwarded,
        );

  /// 结算所属关卡标识符。
  final String stageId;

  /// 本局是否达成胜利通关。
  final bool victory;

  /// 本局获得的星级评价（0..3）。
  final int starsEarned;

  /// 本局是否为该关卡首次胜利通关。
  final bool isFirstClear;

  /// 本局总计发放的共鸣碎片数量（含首通/复刷/每日试炼/安可波次奖励）。
  final int shardsAwarded;

  /// 本局发放的庇护所烘焙食材及数量只读映射。
  final Map<SanctuaryIngredient, int> ingredientsAwarded;
}

/// 战役星图、战前变速练习室与无尽安可聚合根状态。
///
/// 【职责说明】统一管理 20 关星图进度字典、当前聚焦幕次与关卡、练习倍速（0.75x..1.15x）、每日谐音试炼、无尽安可纪录及星穹曲包状态。
/// 【设计模式】不可变聚合根（Immutable Aggregate Root）。
/// 【设计原则】单一职责原则（SRP）与单一数据源原则（SSOT），支持全量 JSON 持久化且恒保障首关 `01_sunlit_glade` 处于解锁态。
@immutable
class CampaignState {
  /// 构造不可变战役聚合根状态并强制校验首关解锁不变量。
  CampaignState({
    required Map<String, StageProgressRecord> records,
    int selectedAct = 1,
    String selectedStageId = CampaignCatalog.firstStageId,
    double practiceTempoScale = 1.0,
    required this.dailyTrial,
    this.encore = const EncoreRunState(),
    this.astralPackUnlocked = false,
  })  : records = _normalizeRecords(records),
        selectedAct = selectedAct.clamp(1, 4),
        selectedStageId = CampaignCatalog.findById(selectedStageId) != null
            ? CampaignCatalog.stageByIdOrFirst(selectedStageId).stageId
            : CampaignCatalog.firstStageId,
        practiceTempoScale = practiceTempoScale.clamp(
          AudioLatencyProfile.minTempoScale,
          AudioLatencyProfile.maxTempoScale,
        );

  /// 构建新玩家初始战役聚合状态（仅首关 `01_sunlit_glade` 解锁，练习速度 1.0x）。
  factory CampaignState.initial({DateTime? referenceDate}) {
    final DateTime now = referenceDate ?? DateTime.now();
    return CampaignState(
      records: const <String, StageProgressRecord>{},
      selectedAct: 1,
      selectedStageId: CampaignCatalog.firstStageId,
      practiceTempoScale: 1.0,
      dailyTrial: DailyHarmonicTrialSpec.forDate(now),
      encore: const EncoreRunState(),
      astralPackUnlocked: false,
    );
  }

  /// 持久化到 `ILocalVault` 的固定存储键名。
  static const String vaultStorageKey = 'cadence_kin.campaign.v1';

  /// 二十关进度记录只读映射表（按 `stageId` 索引）。
  final Map<String, StageProgressRecord> records;

  /// 当前星图页选中的幕次编号（1..4）。
  final int selectedAct;

  /// 当前星图战前准备抽屉聚焦的关卡 ID。
  final String selectedStageId;

  /// 战前练习室设定的曲目播放倍速（0.75x 到 1.15x）。
  final double practiceTempoScale;

  /// 当日谐音试炼规格与完成状态快照。
  final DailyHarmonicTrialSpec dailyTrial;

  /// 无尽安可挑战最高纪录与混音选曲快照。
  final EncoreRunState encore;

  /// 星穹加演扩展曲包（Astral Conservatory Encore Pack）是否已解锁。
  final bool astralPackUnlocked;

  /// 二十关累计已获得的星级总数（0..60）。
  int get totalStarsEarned {
    int sum = 0;
    for (final CampaignStageSpec spec in CampaignCatalog.stages) {
      sum += records[spec.stageId]?.bestStars ?? 0;
    }
    return sum;
  }

  /// 战役星图可获取的最大总星数上限（固定 60 星）。
  int get maxPossibleStars => CampaignCatalog.totalPossibleStars;

  /// 已达成至少一次胜利通关的关卡总数（0..20）。
  int get clearedStageCount {
    int count = 0;
    for (final CampaignStageSpec spec in CampaignCatalog.stages) {
      if (records[spec.stageId]?.cleared ?? false) {
        count += 1;
      }
    }
    return count;
  }

  /// 当前已在星图中解锁的关卡总数（1..20）。
  int get unlockedStageCount {
    int count = 0;
    for (final CampaignStageSpec spec in CampaignCatalog.stages) {
      if (records[spec.stageId]?.unlocked ?? false) {
        count += 1;
      }
    }
    return count;
  }

  /// 获取当前聚焦关卡的完整静态规格。
  CampaignStageSpec get selectedStage =>
      CampaignCatalog.stageByIdOrFirst(selectedStageId);

  /// 查询指定关卡的进度记录，未命中时回退安全初始记录。
  StageProgressRecord recordFor(String stageId) {
    final CampaignStageSpec spec = CampaignCatalog.stageByIdOrFirst(stageId);
    return records[spec.stageId] ??
        StageProgressRecord.initial(
          spec.stageId,
          unlocked: spec.stageId == CampaignCatalog.firstStageId,
        );
  }

  /// 判断指定关卡在主线星图中是否已解锁。
  bool isStageUnlocked(String stageId) => recordFor(stageId).unlocked;

  /// 统计指定幕次（1..4）当前已获得的总星数（0..15）。
  int starsForAct(int actNumber) {
    int sum = 0;
    for (final CampaignStageSpec spec in CampaignCatalog.stagesForAct(actNumber)) {
      sum += recordFor(spec.stageId).bestStars;
    }
    return sum;
  }

  /// 获取无尽安可混音台当前可供挑选的全部已解锁曲目（含星穹曲包特权解锁曲目）。
  List<CampaignStageSpec> get unlockedEncoreStages {
    return CampaignCatalog.stages
        .where(
          (CampaignStageSpec spec) =>
              isStageUnlocked(spec.stageId) ||
              (astralPackUnlocked && spec.actNumber == 4),
        )
        .toList(growable: false);
  }

  /// 归一化 20 关进度映射，补齐缺失关卡并强制首关 `01_sunlit_glade` 永远保持解锁。
  static Map<String, StageProgressRecord> _normalizeRecords(Map<String, StageProgressRecord> input) {
    final Map<String, StageProgressRecord> normalized =
        <String, StageProgressRecord>{};
    for (final CampaignStageSpec spec in CampaignCatalog.stages) {
      final bool isFirst = spec.stageId == CampaignCatalog.firstStageId;
      final StageProgressRecord? existing = input[spec.stageId];
      if (existing == null) {
        normalized[spec.stageId] = StageProgressRecord.initial(
          spec.stageId,
          unlocked: isFirst,
        );
      } else {
        normalized[spec.stageId] = isFirst && !existing.unlocked
            ? existing.copyWith(unlocked: true)
            : existing;
      }
    }
    return Map<String, StageProgressRecord>.unmodifiable(normalized);
  }

  /// 复制并按需替换战役聚合根字段。
  CampaignState copyWith({
    Map<String, StageProgressRecord>? records,
    int? selectedAct,
    String? selectedStageId,
    double? practiceTempoScale,
    DailyHarmonicTrialSpec? dailyTrial,
    EncoreRunState? encore,
    bool? astralPackUnlocked,
  }) {
    return CampaignState(
      records: records ?? this.records,
      selectedAct: selectedAct ?? this.selectedAct,
      selectedStageId: selectedStageId ?? this.selectedStageId,
      practiceTempoScale: practiceTempoScale ?? this.practiceTempoScale,
      dailyTrial: dailyTrial ?? this.dailyTrial,
      encore: encore ?? this.encore,
      astralPackUnlocked: astralPackUnlocked ?? this.astralPackUnlocked,
    );
  }

  /// 将完整战役聚合状态序列化为可持久化至 `ILocalVault` 的 JSON 映射。
  Map<String, Object?> toJson() {
    final Map<String, Object?> recordsJson = <String, Object?>{
      for (final CampaignStageSpec spec in CampaignCatalog.stages)
        spec.stageId: recordFor(spec.stageId).toJson(),
    };
    return <String, Object?>{
      'selectedAct': selectedAct,
      'selectedStageId': selectedStageId,
      'practiceTempoScale':
          double.parse(practiceTempoScale.toStringAsFixed(3)),
      'astralPackUnlocked': astralPackUnlocked,
      'records': recordsJson,
      'dailyTrial': dailyTrial.toJson(),
      'encore': encore.toJson(),
    };
  }

  /// 从 `ILocalVault` JSON 映射安全反序列化战役状态，任何缺失或损坏字段均优雅降级并保持首关解锁。
  static CampaignState fromJson(Map<String, Object?> json, {
    DateTime? referenceDate,
  }) {
    final CampaignState fallback =
        CampaignState.initial(referenceDate: referenceDate);
    if (json.isEmpty) {
      return fallback;
    }

    final Map<String, StageProgressRecord> parsedRecords =
        <String, StageProgressRecord>{};
    final Object? rawRecords = json['records'];
    final Map<String, Object?> recordsMap = rawRecords is Map<String, Object?>
        ? rawRecords
        : (rawRecords is Map
            ? Map<String, Object?>.from(rawRecords)
            : const <String, Object?>{});

    for (final CampaignStageSpec spec in CampaignCatalog.stages) {
      final bool isFirst = spec.stageId == CampaignCatalog.firstStageId;
      final Object? entry = recordsMap[spec.stageId];
      if (entry is Map<String, Object?>) {
        parsedRecords[spec.stageId] = StageProgressRecord.fromJson(
          entry,
          fallbackStageId: spec.stageId,
          forceUnlocked: isFirst,
        );
      } else if (entry is Map) {
        parsedRecords[spec.stageId] = StageProgressRecord.fromJson(
          Map<String, Object?>.from(entry),
          fallbackStageId: spec.stageId,
          forceUnlocked: isFirst,
        );
      } else {
        parsedRecords[spec.stageId] = StageProgressRecord.initial(
          spec.stageId,
          unlocked: isFirst,
        );
      }
    }

    final Object? rawAct = json['selectedAct'];
    final Object? rawStage = json['selectedStageId'];
    final Object? rawTempo = json['practiceTempoScale'];
    final Object? rawAstral = json['astralPackUnlocked'];
    final Object? rawDaily = json['dailyTrial'];
    final Object? rawEncore = json['encore'];

    final DailyHarmonicTrialSpec parsedDaily = rawDaily is Map<String, Object?>
        ? DailyHarmonicTrialSpec.fromJson(
            rawDaily,
            referenceDate: referenceDate,
          )
        : (rawDaily is Map
            ? DailyHarmonicTrialSpec.fromJson(
                Map<String, Object?>.from(rawDaily),
                referenceDate: referenceDate,
              )
            : fallback.dailyTrial);

    final EncoreRunState parsedEncore = rawEncore is Map<String, Object?>
        ? EncoreRunState.fromJson(rawEncore)
        : (rawEncore is Map
            ? EncoreRunState.fromJson(Map<String, Object?>.from(rawEncore))
            : fallback.encore);

    final String validStageId =
        rawStage is String && CampaignCatalog.findById(rawStage) != null
            ? rawStage
            : fallback.selectedStageId;
    final int resolvedAct = rawAct is num
        ? rawAct.round().clamp(1, 4)
        : CampaignCatalog.stageByIdOrFirst(validStageId).actNumber;
    final double resolvedTempo = rawTempo is num
        ? rawTempo.toDouble().clamp(
              AudioLatencyProfile.minTempoScale,
              AudioLatencyProfile.maxTempoScale,
            )
        : 1.0;

    return CampaignState(
      records: parsedRecords,
      selectedAct: resolvedAct,
      selectedStageId: validStageId,
      practiceTempoScale: resolvedTempo,
      dailyTrial: parsedDaily,
      encore: parsedEncore,
      astralPackUnlocked: rawAstral is bool ? rawAstral : false,
    );
  }
}

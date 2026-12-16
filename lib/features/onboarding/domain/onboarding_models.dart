import 'package:flutter/foundation.dart';

import '../../../core/core.dart';
import '../../../design_system/design_system.dart';
import '../../combat/combat.dart';

/// 四层渐进新手引导阶段标识枚举。
///
/// 【职责说明】定义从零表单孵蛋唤醒、四段渐进可玩试炼、声画延迟校准实验室到引导完成的完整阶段序列及元数据。
/// 【设计模式】状态标识值对象枚举（State Identifier Value Object）。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），集中维护阶段序号、英文标题与曲目资源路径映射。
enum OnboardingStageId {
  /// 第 0 步：76 BPM 零表单心跳孵蛋唤醒仪式。
  awakening(
    stepIndex: 0,
    id: 'awakening',
    title: 'Egg Awakening',
    subtitle: 'Three heartbeats awaken your first Kin.',
    midiAssetPath: 'assets/midi/00a_first_heartbeat.mid',
  ),

  /// 第 1 步：试炼 00a 节拍打击教学（76 BPM）。
  trial00a(
    stepIndex: 1,
    id: 'trial_00a',
    title: 'First Heartbeat',
    subtitle: 'Land three Beat Strikes in rhythm with Lyra.',
    midiAssetPath: 'assets/midi/00a_first_heartbeat.mid',
  ),

  /// 第 2 步：试炼 00b 节拍冲刺闪避教学（82 BPM）。
  trial00b(
    stepIndex: 2,
    id: 'trial_00b',
    title: 'Echo Step',
    subtitle: 'Slip across incoming telegraph beams with two Pulse Dashes.',
    midiAssetPath: 'assets/midi/00b_echo_step.mid',
  ),

  /// 第 3 步：试炼 00c 完美格挡反制教学（88 BPM）。
  trial00c(
    stepIndex: 3,
    id: 'trial_00c',
    title: 'Counter Chime',
    subtitle: 'Deflect two attacks at the golden impact flash.',
    midiAssetPath: 'assets/midi/00c_counter_chime.mid',
  ),

  /// 第 4 步：试炼 00d 破壳二重奏迷你首领与共鸣爆发（92 BPM）。
  trial00d(
    stepIndex: 4,
    id: 'trial_00d',
    title: 'Hatching Duet',
    subtitle: 'Unleash Solar Crescendo against the Hatching Duet.',
    midiAssetPath: 'assets/midi/00d_hatching_duet.mid',
  ),

  /// 第 5 步：8 次踩拍声画延迟校准实验室（-120ms ~ +120ms）。
  calibration(
    stepIndex: 5,
    id: 'calibration',
    title: 'Latency Calibration Lab',
    subtitle: 'Align audio and visual downbeats to your device.',
    midiAssetPath: null,
  ),

  /// 第 6 步：渐进引导全部完成，进入庇护所与战役主循环。
  completed(
    stepIndex: 6,
    id: 'completed',
    title: 'Conservatory Unlocked',
    subtitle: 'Your choir resonates inside the Sanctuary.',
    midiAssetPath: null,
  );

  /// 构造引导阶段标识枚举项。
  const OnboardingStageId({
    required this.stepIndex,
    required this.id,
    required this.title,
    required this.subtitle,
    required this.midiAssetPath,
  });

  /// 阶段顺序索引（0 到 6）。
  final int stepIndex;

  /// 持久化与领域事件使用的稳定英文阶段标识。
  final String id;

  /// 面向玩家的英文阶段标题。
  final String title;

  /// 面向玩家的简短英文阶段导言。
  final String subtitle;

  /// 阶段关联的 SMF MIDI 曲目资产路径，无专属曲目时为空值。
  final String? midiAssetPath;

  /// 判断当前阶段是否属于四段可玩微试炼之一。
  bool get isGuidedTrial {
    return this == OnboardingStageId.trial00a ||
        this == OnboardingStageId.trial00b ||
        this == OnboardingStageId.trial00c ||
        this == OnboardingStageId.trial00d;
  }

  /// 获取顺次推进的下一个引导阶段，已在终态时返回空值。
  OnboardingStageId? get nextStage {
    return switch (this) {
      OnboardingStageId.awakening => OnboardingStageId.trial00a,
      OnboardingStageId.trial00a => OnboardingStageId.trial00b,
      OnboardingStageId.trial00b => OnboardingStageId.trial00c,
      OnboardingStageId.trial00c => OnboardingStageId.trial00d,
      OnboardingStageId.trial00d => OnboardingStageId.calibration,
      OnboardingStageId.calibration => OnboardingStageId.completed,
      OnboardingStageId.completed => null,
    };
  }

  /// 根据持久化字符串或枚举名安全解析阶段枚举，未知值默认回退至 `awakening`。
  static OnboardingStageId fromId(String? raw) {
    if (raw == null || raw.isEmpty) {
      return OnboardingStageId.awakening;
    }
    for (final OnboardingStageId item in OnboardingStageId.values) {
      if (item.id == raw || item.name == raw) {
        return item;
      }
    }
    return OnboardingStageId.awakening;
  }

  /// 尝试根据字符串精确匹配阶段枚举，不匹配时返回空值。
  static OnboardingStageId? tryFromId(String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    for (final OnboardingStageId item in OnboardingStageId.values) {
      if (item.id == raw || item.name == raw) {
        return item;
      }
    }
    return null;
  }
}

/// 四段渐进可玩微试炼配置枚举（`00a` 到 `00d`）。
///
/// 【职责说明】封装前四首教学曲目的 BPM、动作目标门槛、首领/敌人刷新池与 `CombatStageConfig` 装配规则。
/// 【设计模式】享元规格枚举（Flyweight Specification Enum）。
/// 【设计原则】单一职责原则（SRP）与接口隔离原则（ISP），零侵入复用 `CombatScreen` 与 `GuidedTrialGoal`。
enum OnboardingTrialId {
  /// 试炼 1/4：`00a_first_heartbeat.mid`（76 BPM，3 次节拍打击）。
  pulseStrike(
    stage: OnboardingStageId.trial00a,
    trialNumber: 1,
    id: '00a_first_heartbeat',
    title: 'First Heartbeat',
    mechanicLabel: 'Beat Strike',
    instruction: 'Strike 3 times on the beat to attune Solar Harp bolts.',
    midiAssetPath: 'assets/midi/00a_first_heartbeat.mid',
    bpm: 76,
    targetStrikes: 3,
    targetDashes: 0,
    targetParries: 0,
    targetSynergyBursts: 0,
    bossArchetype: null,
    regularEnemies: <EnemyArchetype>[EnemyArchetype.pulseWisp],
  ),

  /// 试炼 2/4：`00b_echo_step.mid`（82 BPM，2 次节拍冲刺）。
  echoStep(
    stage: OnboardingStageId.trial00b,
    trialNumber: 2,
    id: '00b_echo_step',
    title: 'Echo Step',
    mechanicLabel: 'Pulse Dash',
    instruction: 'Flick or press Dash twice to evade crimson telegraph lines.',
    midiAssetPath: 'assets/midi/00b_echo_step.mid',
    bpm: 82,
    targetStrikes: 0,
    targetDashes: 2,
    targetParries: 0,
    targetSynergyBursts: 0,
    bossArchetype: null,
    regularEnemies: <EnemyArchetype>[
      EnemyArchetype.pulseWisp,
      EnemyArchetype.tempoCharger,
    ],
  ),

  /// 试炼 3/4：`00c_counter_chime.mid`（88 BPM，2 次完美格挡）。
  counterChime(
    stage: OnboardingStageId.trial00c,
    trialNumber: 3,
    id: '00c_counter_chime',
    title: 'Counter Chime',
    mechanicLabel: 'Perfect Parry',
    instruction: 'Tap Parry at the golden flash twice to shatter shields.',
    midiAssetPath: 'assets/midi/00c_counter_chime.mid',
    bpm: 88,
    targetStrikes: 0,
    targetDashes: 0,
    targetParries: 2,
    targetSynergyBursts: 0,
    bossArchetype: null,
    regularEnemies: <EnemyArchetype>[
      EnemyArchetype.aegisBell,
      EnemyArchetype.chordTurret,
    ],
  ),

  /// 试炼 4/4：`00d_hatching_duet.mid`（92 BPM，破壳二重奏首领与 1 次灵宠共鸣爆发）。
  hatchingDuet(
    stage: OnboardingStageId.trial00d,
    trialNumber: 4,
    id: '00d_hatching_duet',
    title: 'Hatching Duet',
    mechanicLabel: 'Synergy Burst',
    instruction: 'Build resonance and unleash 1 Solar Crescendo burst.',
    midiAssetPath: 'assets/midi/00d_hatching_duet.mid',
    bpm: 92,
    targetStrikes: 0,
    targetDashes: 0,
    targetParries: 0,
    targetSynergyBursts: 1,
    bossArchetype: EnemyArchetype.hatchingDuet,
    regularEnemies: <EnemyArchetype>[EnemyArchetype.pulseWisp],
  );

  /// 构造渐进微试炼枚举项。
  const OnboardingTrialId({
    required this.stage,
    required this.trialNumber,
    required this.id,
    required this.title,
    required this.mechanicLabel,
    required this.instruction,
    required this.midiAssetPath,
    required this.bpm,
    required this.targetStrikes,
    required this.targetDashes,
    required this.targetParries,
    required this.targetSynergyBursts,
    required this.bossArchetype,
    required this.regularEnemies,
  });

  /// 对应的引导主状态机阶段。
  final OnboardingStageId stage;

  /// 试炼顺序编号（1 到 4）。
  final int trialNumber;

  /// 试炼关卡稳定英文标识。
  final String id;

  /// 面向玩家的英文曲目与试炼标题。
  final String title;

  /// 当前试炼聚焦的核心机制英文短标签。
  final String mechanicLabel;

  /// 顶部精炼英文操作指引文案。
  final String instruction;

  /// 绑定的真实 SMF Type-1 `.mid` 曲目路径。
  final String midiAssetPath;

  /// 试炼曲目基准每分钟拍数（BPM）。
  final int bpm;

  /// 完成本试炼所需的节拍打击次数。
  final int targetStrikes;

  /// 完成本试炼所需的节拍冲刺次数。
  final int targetDashes;

  /// 完成本试炼所需的完美格挡次数。
  final int targetParries;

  /// 完成本试炼所需的灵宠共鸣爆发次数。
  final int targetSynergyBursts;

  /// 可选试炼迷你首领原型（仅 `00d` 配置 `EnemyArchetype.hatchingDuet`）。
  final EnemyArchetype? bossArchetype;

  /// 本试炼允许刷新的常规音律敌人池。
  final List<EnemyArchetype> regularEnemies;

  /// 生成注入战斗引擎的 `GuidedTrialGoal` 目标契约。
  GuidedTrialGoal buildGuidedGoal() {
    return GuidedTrialGoal(
      targetStrikes: targetStrikes,
      targetDashes: targetDashes,
      targetParries: targetParries,
      targetSynergyBursts: targetSynergyBursts,
      title: title,
      subtitle: instruction,
      autoCompleteVictoryOnGoal: true,
    );
  }

  /// 生成针对新手体验调优（宽容拍窗、快速爆发充能、关闭选卡打断）的 `CombatStageConfig`。
  CombatStageConfig buildStageConfig({CombatCompanionLoadout? companion}) {
    final bool isBurstTrial = this == OnboardingTrialId.hatchingDuet;
    final CombatCompanionLoadout resolvedCompanion = companion ??
        CombatCompanionLoadout(
          species: KinSpecies.lyra,
          evolutionTier: KinEvolutionTier.hatchling,
          mood: KinMood.harmonious,
          level: 1,
          baseMaxHp: 160,
          baseAttack: 28,
          shieldBonus: 24,
          synergyChargeMultiplier: isBurstTrial ? 2.4 : 1.35,
          timingWindowBonusMs: 18.0,
        );

    return CombatStageConfig(
      stageId: 'onboarding_$id',
      stageTitle: title,
      actNumber: 0,
      companion: resolvedCompanion,
      bossArchetype: bossArchetype,
      allowedRegularArchetypes: regularEnemies,
      enableResonanceDraft: false,
      guidedTrialGoal: buildGuidedGoal(),
      hesitationThresholdSec: 3.0,
      difficultyMultiplier: 0.68,
      maxConcurrentRegularEnemies: isBurstTrial ? 2 : 3,
      randomSeed: 202600 + trialNumber,
    );
  }

  /// 根据引导阶段反查对应的可玩试炼枚举，非试炼阶段返回空值。
  static OnboardingTrialId? tryFromStage(OnboardingStageId stage) {
    for (final OnboardingTrialId trial in OnboardingTrialId.values) {
      if (trial.stage == stage) {
        return trial;
      }
    }
    return null;
  }
}

/// 战术与养成图鉴词条不可变模型（Field Codex Entry）。
///
/// 【职责说明】承载第 4 层兜底图鉴实验室中单个核心机制主题的分类、标题、摘要、进阶技巧与关键数值徽标。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），将静态机制文档数据结构化以支持即时分类与关键词检索。
@immutable
class CodexEntry {
  /// 构造单条图鉴机制词条。
  const CodexEntry({
    required this.id,
    required this.category,
    required this.title,
    required this.summary,
    required this.mechanicsTip,
    required this.keyStatLabel,
    this.icon = KinIconGlyph.info,
  });

  /// 词条稳定英文唯一标识符。
  final String id;

  /// 词条所属英文分类（`Combat` 或 `Sanctuary`）。
  final String category;

  /// 词条英文标题。
  final String title;

  /// 核心机制英文概览说明。
  final String summary;

  /// 高阶实战或养成英文技巧提示。
  final String mechanicsTip;

  /// 右上角关键数值参考英文徽标文案。
  final String keyStatLabel;

  /// 词条前置自绘几何图标（严格取自 20 项 `KinIconGlyph`）。
  final KinIconGlyph icon;
}

/// 官方内置 6 大战术与养成图鉴目录（Field Codex Catalog）。
///
/// 【职责说明】集中维护覆盖节拍判定窗口、冲刺闪避、完美格挡、三选一共鸣与爆发、庇护所合唱进化及元素遗物套装的 6 篇英文词条。
/// 【设计模式】享元目录注册表（Flyweight Catalog）。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），统一提供分类切片与大小写不敏感检索。
abstract final class CodexCatalog {
  /// 图鉴顶部分段切换器使用的标准英文分类列表。
  static const List<String> categories = <String>[
    'All',
    'Combat',
    'Sanctuary',
  ];

  /// 图鉴快捷检索关键词英文标签列表。
  static const List<String> quickTags = <String>[
    'All Topics',
    'PERFECT',
    'Parry',
    'Synergy',
    'Evolution',
    'Relics',
  ];

  /// 全部 6 篇结构化英文核心机制图鉴词条。
  static const List<CodexEntry> entries = <CodexEntry>[
    CodexEntry(
      id: 'beat_windows',
      category: 'Combat',
      title: 'Beat Windows & Cadence',
      summary:
          'Watch the Converging Beat Bar meet the center diamond. Striking in sync grants PERFECT (1.5x) or GREAT (1.15x) multipliers and sustains your combo.',
      mechanicsTip:
          'Enable Cadence Assist (+45 ms window) or run the 8-Tap Latency Calibration Lab whenever switching between speakers and wireless earbuds.',
      keyStatLabel: 'PERFECT 1.5x · +/-45 ms',
      icon: KinIconGlyph.musicNote,
    ),
    CodexEntry(
      id: 'dash_evade',
      category: 'Combat',
      title: 'Pulse Dash & Telegraph Evade',
      summary:
          'Crimson bassline beams telegraph enemy strikes ahead of the downbeat. Flick the hybrid pad or press Dash to phase through hazards unharmed.',
      mechanicsTip:
          'Dashing across an active telegraph beam grants bonus Synergy gauge charge and extends invulnerability frames on a PERFECT beat.',
      keyStatLabel: '280+ ms i-Frames · +20% Gauge',
      icon: KinIconGlyph.play,
    ),
    CodexEntry(
      id: 'perfect_parry',
      category: 'Combat',
      title: 'Perfect Parry & Shield Break',
      summary:
          'When a telegraph beam flashes gold near impact, tap Parry to reflect heavy damage back at the attacker and instantly shatter Rhythm Shields.',
      mechanicsTip:
          'Aegis Bells and Clockwork Bell take reduced chip damage until a Perfect Parry, Shieldbreaker Mallet, or Ember 2pc bonus cracks their armor.',
      keyStatLabel: '2.65x Reflect · Shatters Shield',
      icon: KinIconGlyph.shield,
    ),
    CodexEntry(
      id: 'synergy_draft',
      category: 'Combat',
      title: 'Resonance Draft & Synergy Burst',
      summary:
          'At 35% and 70% track progress, battle pauses cleanly for a 3-Card Resonance Draft. Fill your companion gauge to unleash their signature Synergy Burst.',
      mechanicsTip:
          'Toggle Auto-Fever on the combat deck if you prefer automatic ultimate activation the instant your Kin reaches 100% resonance.',
      keyStatLabel: '12 Draft Cards · 4 Kin Bursts',
      icon: KinIconGlyph.sparkle,
    ),
    CodexEntry(
      id: 'sanctuary_choir',
      category: 'Sanctuary',
      title: 'Sanctuary Choir, Treats & Evolution',
      summary:
          'Every hatched Kin performs a real live MIDI instrument stem in the Sanctuary mixer. Stroke companions to lift mood and bake 6 treats in the Kitchen.',
      mechanicsTip:
          'Feeding a companion their Favorite Treat grants +35% XP and Happiness, accelerating evolution to Resonant (Lv 10) and Ascended (Lv 20).',
      keyStatLabel: '4 Live Stems · Lv 10 / Lv 20',
      icon: KinIconGlyph.sanctuary,
    ),
    CodexEntry(
      id: 'relic_sets',
      category: 'Sanctuary',
      title: 'Elemental Relics & 2pc/4pc Synergies',
      summary:
          'Forge 16 Elemental Relics across Solar, Ember, Tide, and Astral sets, then socket up to 3 relics and 6 constellation traits per Kin.',
      mechanicsTip:
          'Matching 2-piece or 4-piece Elemental Relics unlocks set bonuses such as Solar strike amplification, Ember shield-break, and Tide starting shields.',
      keyStatLabel: '16 Relics · 2pc & 4pc Sets',
      icon: KinIconGlyph.heart,
    ),
  ];

  /// 按分类名称与可选英文关键词过滤图鉴词条列表。
  static List<CodexEntry> filter({
    String category = 'All',
    String query = '',
  }) {
    final String normalizedCategory = category.trim().toLowerCase();
    final String normalizedQuery = query.trim().toLowerCase();
    final bool matchAllCategories =
        normalizedCategory.isEmpty || normalizedCategory == 'all';
    final bool matchAllQueries =
        normalizedQuery.isEmpty || normalizedQuery == 'all topics';

    return entries.where((CodexEntry entry) {
      if (!matchAllCategories &&
          entry.category.toLowerCase() != normalizedCategory) {
        return false;
      }
      if (matchAllQueries) {
        return true;
      }
      return entry.title.toLowerCase().contains(normalizedQuery) ||
          entry.summary.toLowerCase().contains(normalizedQuery) ||
          entry.mechanicsTip.toLowerCase().contains(normalizedQuery) ||
          entry.keyStatLabel.toLowerCase().contains(normalizedQuery);
    }).toList(growable: false);
  }
}

/// 四层渐进新手引导聚合状态模型。
///
/// 【职责说明】不可变保存当前引导阶段、孵蛋心跳轻点次数、已完成阶段集合、8 次延迟校准采样、校准偏移毫秒与庇护所微教练标记。
/// 【设计模式】不可变聚合根值对象（Immutable Aggregate State）。
/// 【设计原则】单一职责原则（SRP）与防御式边界钳位，支持向 `ILocalVault` 安全序列化与损坏容错恢复。
@immutable
class OnboardingState {
  /// 写入 `ILocalVault` 使用的稳定存储键名。
  static const String vaultStorageKey = 'cadence_kin.onboarding.v1';

  /// 唤醒首只灵宠蛋所需的心跳节拍点击次数。
  static const int requiredAwakeningTaps = 3;

  /// 延迟校准实验室触发截尾均值锁定的标准采样拍数。
  static const int targetCalibrationSamples = 8;

  /// 构造不可变新手引导状态快照，自动对数值区间与集合不可变性执行防御约束。
  OnboardingState({
    this.stage = OnboardingStageId.awakening,
    int awakeningTaps = 0,
    Set<OnboardingStageId> completedStages = const <OnboardingStageId>{},
    List<int> calibrationTapsMs = const <int>[],
    int calibratedOffsetMs = 0,
    this.hasSeenSanctuaryCoachmark = false,
    this.hasSkippedOnboarding = false,
    this.completedAtIso,
  })  : awakeningTaps = awakeningTaps.clamp(0, requiredAwakeningTaps),
        completedStages = Set<OnboardingStageId>.unmodifiable(completedStages),
        calibrationTapsMs = List<int>.unmodifiable(
          calibrationTapsMs.map(
            (int sample) => sample.clamp(
              AudioLatencyProfile.minOffsetMs,
              AudioLatencyProfile.maxOffsetMs,
            ),
          ),
        ),
        calibratedOffsetMs = calibratedOffsetMs.clamp(
          AudioLatencyProfile.minOffsetMs,
          AudioLatencyProfile.maxOffsetMs,
        );

  /// 创建全新冷启动默认引导状态（从第 0 步孵蛋唤醒起步）。
  factory OnboardingState.initial() => OnboardingState();

  /// 当前所处的引导阶段。
  final OnboardingStageId stage;

  /// 第 1 层孵蛋唤醒仪式已完成的节拍点击次数（0 到 3）。
  final int awakeningTaps;

  /// 已完成（非跳过）的引导阶段只读集合。
  final Set<OnboardingStageId> completedStages;

  /// 延迟校准实验室最近采集的拍点毫秒误差样本列表（每项钳位在 -120..+120）。
  final List<int> calibrationTapsMs;

  /// 当前生效的声画延迟校准偏移毫秒数（范围 -120 到 +120）。
  final int calibratedOffsetMs;

  /// 玩家首次进入庇护所时是否已阅读并关闭过微教练聚光引导气泡。
  final bool hasSeenSanctuaryCoachmark;

  /// 玩家是否通过跳过按钮直接跳过了新手引导流程。
  final bool hasSkippedOnboarding;

  /// 引导进入 `completed` 终态时的 ISO-8601 时间戳字符串，未完成时为空值。
  final String? completedAtIso;

  /// 当前新手引导主流程是否已完成。
  bool get isCompleted => stage == OnboardingStageId.completed;

  /// 当前已采集的延迟校准点击样本数量。
  int get calibrationSampleCount => calibrationTapsMs.length;

  /// 当前是否已收集满 8 次标准延迟校准样本。
  bool get hasFullCalibrationSamples =>
      calibrationTapsMs.length >= targetCalibrationSamples;

  /// 当前若处于四段试炼阶段则返回对应 `OnboardingTrialId`，否则返回空值。
  OnboardingTrialId? get activeTrial => OnboardingTrialId.tryFromStage(stage);

  /// 进入庇护所后是否应当弹出首次语境微教练聚光引导。
  bool get shouldShowSanctuaryCoachmark =>
      isCompleted && !hasSeenSanctuaryCoachmark;

  /// 计算当前引导总体推进比例（0.0 到 1.0）。
  double get progressRatio {
    if (isCompleted) {
      return 1.0;
    }
    final double subStep = stage == OnboardingStageId.awakening
        ? (awakeningTaps / requiredAwakeningTaps) * 0.9
        : 0.0;
    return ((stage.stepIndex + subStep) / OnboardingStageId.completed.stepIndex)
        .clamp(0.0, 1.0);
  }

  /// 复制并按需更新指定引导状态字段。
  OnboardingState copyWith({
    OnboardingStageId? stage,
    int? awakeningTaps,
    Set<OnboardingStageId>? completedStages,
    List<int>? calibrationTapsMs,
    int? calibratedOffsetMs,
    bool? hasSeenSanctuaryCoachmark,
    bool? hasSkippedOnboarding,
    String? completedAtIso,
    bool clearCompletedAtIso = false,
  }) {
    return OnboardingState(
      stage: stage ?? this.stage,
      awakeningTaps: awakeningTaps ?? this.awakeningTaps,
      completedStages: completedStages ?? this.completedStages,
      calibrationTapsMs: calibrationTapsMs ?? this.calibrationTapsMs,
      calibratedOffsetMs: calibratedOffsetMs ?? this.calibratedOffsetMs,
      hasSeenSanctuaryCoachmark:
          hasSeenSanctuaryCoachmark ?? this.hasSeenSanctuaryCoachmark,
      hasSkippedOnboarding: hasSkippedOnboarding ?? this.hasSkippedOnboarding,
      completedAtIso:
          clearCompletedAtIso ? null : (completedAtIso ?? this.completedAtIso),
    );
  }

  /// 将引导聚合状态序列化为可存入 `ILocalVault` 的 JSON 映射。
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'stage': stage.id,
      'awakeningTaps': awakeningTaps,
      'completedStages': completedStages
          .map<String>((OnboardingStageId s) => s.id)
          .toList(growable: false),
      'calibrationTapsMs': calibrationTapsMs,
      'calibratedOffsetMs': calibratedOffsetMs,
      'hasSeenSanctuaryCoachmark': hasSeenSanctuaryCoachmark,
      'hasSkippedOnboarding': hasSkippedOnboarding,
      'completedAtIso': completedAtIso,
    };
  }

  /// 从 JSON 映射防御式恢复引导状态，字段缺失或异常时安全回退默认值。
  static OnboardingState fromJson(Map<String, Object?> json) {
    final Object? rawStage = json['stage'];
    final Object? rawTaps = json['awakeningTaps'];
    final Object? rawCompleted = json['completedStages'];
    final Object? rawSamples = json['calibrationTapsMs'];
    final Object? rawOffset = json['calibratedOffsetMs'];
    final Object? rawCoachmark = json['hasSeenSanctuaryCoachmark'];
    final Object? rawSkipped = json['hasSkippedOnboarding'];
    final Object? rawCompletedAt = json['completedAtIso'];

    final Set<OnboardingStageId> parsedCompleted = <OnboardingStageId>{};
    if (rawCompleted is List<Object?>) {
      for (final Object? item in rawCompleted) {
        if (item is String) {
          final OnboardingStageId? matched = OnboardingStageId.tryFromId(item);
          if (matched != null) {
            parsedCompleted.add(matched);
          }
        }
      }
    }

    final List<int> parsedSamples = <int>[];
    if (rawSamples is List<Object?>) {
      for (final Object? sample in rawSamples) {
        if (sample is num && sample.isFinite) {
          parsedSamples.add(sample.round());
        }
      }
    }

    return OnboardingState(
      stage: rawStage is String
          ? OnboardingStageId.fromId(rawStage)
          : OnboardingStageId.awakening,
      awakeningTaps:
          rawTaps is num && rawTaps.isFinite ? rawTaps.round() : 0,
      completedStages: parsedCompleted,
      calibrationTapsMs: parsedSamples,
      calibratedOffsetMs:
          rawOffset is num && rawOffset.isFinite ? rawOffset.round() : 0,
      hasSeenSanctuaryCoachmark:
          rawCoachmark is bool ? rawCoachmark : false,
      hasSkippedOnboarding: rawSkipped is bool ? rawSkipped : false,
      completedAtIso:
          rawCompletedAt is String && rawCompletedAt.isNotEmpty
              ? rawCompletedAt
              : null,
    );
  }
}

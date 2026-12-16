import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/core.dart';
import '../../combat/combat.dart';
import '../../sanctuary/sanctuary.dart';
import 'campaign_models.dart';

/// 四幕星图战役、战前变速练习室、套装防双算桥接与无尽安可领域控制器。
///
/// 【职责说明】管理 20 首真实 MIDI 战役关卡的进度持久化、幕次/关卡聚焦、练习倍速（0.75x..1.15x）同步、
/// 庇护所至战斗模块的零双算套装增益桥接，以及主线/每日试炼/无尽安可战斗结算发奖。
/// 【设计模式】状态机控制器（StateNotifier）与防腐层适配器（Anti-Corruption Adapter）。
/// 【设计原则】单一职责原则（SRP）、依赖倒置原则（DIP）与迪米特法则（LoD），仅通过 `ILocalVault` 与函数回调交互。
class CampaignController extends StateNotifier<CampaignState> {
  /// 构造战役领域控制器；冷启动默认仅解锁首关 `01_sunlit_glade`，绝不自动注入预览种子。
  CampaignController({
    ILocalVault? vault,
    AudioLatencyProfile Function()? readLatencyProfile,
    void Function(AudioLatencyProfile nextProfile)? writeLatencyProfile,
    void Function(StageRewardGrant grant)? onRewardGranted,
    CampaignState? initialState,
    DateTime? referenceDate,
  })  : _vault = vault ?? InMemoryLocalVault(),
        _readLatencyProfile = readLatencyProfile,
        _writeLatencyProfile = writeLatencyProfile,
        _onRewardGranted = onRewardGranted,
        _referenceDate = referenceDate,
        super(
          initialState ??
              CampaignState.initial(referenceDate: referenceDate),
        );

  /// 本地键值存档仓库抽象依赖。
  final ILocalVault _vault;

  /// 读取当前全局声画延迟与倍速配置的回调。
  final AudioLatencyProfile Function()? _readLatencyProfile;

  /// 回写更新后全局声画延迟与倍速配置的回调。
  final void Function(AudioLatencyProfile nextProfile)? _writeLatencyProfile;

  /// 可选战利品发放通知钩子，供上层壳层同步碎片与食材到庇护所。
  final void Function(StageRewardGrant grant)? _onRewardGranted;

  /// 可选固定参考日期（用于离线确定性每日试炼测试）。
  final DateTime? _referenceDate;

  /// 从 `ILocalVault` 异步加载已保存的战役进度，并同步练习倍速到全局配置。
  Future<void> hydrateFromVault() async {
    final Map<String, Object?> raw = await _vault.readJson(
      CampaignState.vaultStorageKey,
      fallback: const <String, Object?>{},
    );
    if (!mounted) {
      return;
    }
    if (raw.isNotEmpty) {
      state = CampaignState.fromJson(raw, referenceDate: _referenceDate);
    }
    _syncTempoToLatencyProfile(state.practiceTempoScale);
  }

  /// 将当前战役聚合状态完整写入 `ILocalVault`。
  Future<void> persistToVault() async {
    await _vault.writeJson(CampaignState.vaultStorageKey, state.toJson());
  }

  /// 切换当前选中的战役幕次（1..4），并自动聚焦该幕首个已解锁关卡（若全未解锁则聚焦该幕首关）。
  void selectAct(int act) {
    final int clampedAct = act.clamp(1, 4);
    final List<CampaignStageSpec> actStages =
        CampaignCatalog.stagesForAct(clampedAct);
    CampaignStageSpec? firstUnlocked;
    for (final CampaignStageSpec candidate in actStages) {
      if (state.isStageUnlocked(candidate.stageId)) {
        firstUnlocked = candidate;
        break;
      }
    }
    final CampaignStageSpec resolvedStage = firstUnlocked ?? actStages.first;
    state = state.copyWith(
      selectedAct: clampedAct,
      selectedStageId: resolvedStage.stageId,
    );
    unawaited(persistToVault());
  }

  /// 聚焦星图中的指定战役关卡，并同步切换到该关卡所属幕次。
  void selectStage(String stageId) {
    final CampaignStageSpec? spec = CampaignCatalog.findById(stageId);
    if (spec == null) {
      return;
    }
    state = state.copyWith(
      selectedAct: spec.actNumber,
      selectedStageId: spec.stageId,
    );
    unawaited(persistToVault());
  }

  /// 更新无尽安可混音台选定的背景 MIDI 曲目（仅允许选择已解锁关卡或已激活星穹曲包曲目）。
  bool selectEncoreRemixStage(String stageId) {
    final CampaignStageSpec? spec = CampaignCatalog.findById(stageId);
    if (spec == null) {
      return false;
    }
    final bool allowed = state.unlockedEncoreStages.any(
      (CampaignStageSpec item) => item.stageId == spec.stageId,
    );
    if (!allowed) {
      return false;
    }
    state = state.copyWith(
      encore: state.encore.copyWith(selectedRemixStageId: spec.stageId),
    );
    unawaited(persistToVault());
    return true;
  }

  /// 设置战前练习室曲目倍速（安全钳位至 0.75x..1.15x），并同步写入 `AudioLatencyProfile.tempoScale`。
  void setPracticeTempoScale(double scale) {
    final double clamped = scale.clamp(
      AudioLatencyProfile.minTempoScale,
      AudioLatencyProfile.maxTempoScale,
    );
    final double normalized = double.parse(clamped.toStringAsFixed(2));
    state = state.copyWith(practiceTempoScale: normalized);
    _syncTempoToLatencyProfile(normalized);
    unawaited(persistToVault());
  }

  /// 更新星穹加演扩展曲包（Astral Conservatory Encore Pack）解锁状态并持久化。
  void setAstralPackUnlocked(bool unlocked) {
    if (state.astralPackUnlocked == unlocked) {
      return;
    }
    state = state.copyWith(astralPackUnlocked: unlocked);
    unawaited(persistToVault());
  }

  /// 构建进入战斗引擎所需的 `CombatStageConfig`，严格剥离庇护所侧已折叠的 2/4 件套数值以消除重复计算。
  CombatStageConfig buildStageConfig({
    String? stageId,
    SanctuaryCombatBonus? sanctuaryBonus,
    SanctuaryState? sanctuaryState,
    KinMood? companionMood,
    List<String>? equippedRelicIds,
    bool autoSynergy = false,
    bool isDailyTrial = false,
    bool isEncore = false,
    int encoreWave = 1,
    int? randomSeed,
  }) {
    final CampaignStageSpec spec = _resolveTargetStageSpec(
      stageId: stageId,
      isDailyTrial: isDailyTrial,
      isEncore: isEncore,
    );
    final SanctuaryCombatBonus bonus = sanctuaryBonus ??
        sanctuaryState?.computeCombatBonus() ??
        SanctuaryState.initial().computeCombatBonus();
    final KinMood resolvedMood = companionMood ??
        sanctuaryState?.companionOf(bonus.activeSpecies).mood ??
        KinMood.harmonious;
    final List<String> resolvedRelics = equippedRelicIds ??
        sanctuaryState?.companionOf(bonus.activeSpecies).equippedRelicIds ??
        const <String>[];

    final CombatCompanionLoadout loadout = _bridgeBonusToLoadout(
      bonus: bonus,
      mood: resolvedMood,
      equippedRelicIds: resolvedRelics,
      autoSynergy: autoSynergy,
    );

    final int safeWave = math.max(1, encoreWave);
    double effectiveDifficulty = spec.difficultyMultiplier;
    if (isDailyTrial) {
      effectiveDifficulty *= 1.08;
    }
    if (isEncore) {
      effectiveDifficulty *= 1.10 + (safeWave - 1) * 0.12;
    }

    EnemyArchetype? resolvedBoss = spec.isBoss ? spec.bossArchetype : null;
    if (isEncore && resolvedBoss == null && safeWave % 5 == 0) {
      resolvedBoss =
          CampaignCatalog.stagesForAct(spec.actNumber).last.bossArchetype;
    }

    final int resolvedSeed = randomSeed ??
        (isDailyTrial
            ? state.dailyTrial.deterministicSeed
            : (20261200 + spec.stageIndex * 97 + (isEncore ? safeWave * 31 : 0)));
    final int maxRegular = math.min(
      8,
      math.max(4, 4 + spec.actNumber + (isEncore ? math.min(2, safeWave ~/ 2) : 0)),
    );

    return CombatStageConfig(
      stageId: spec.stageId,
      stageTitle: spec.title,
      actNumber: spec.actNumber,
      companion: loadout,
      bossArchetype: resolvedBoss,
      allowedRegularArchetypes: spec.allowedRegularArchetypes,
      difficultyMultiplier:
          double.parse(effectiveDifficulty.toStringAsFixed(4)),
      maxConcurrentRegularEnemies: maxRegular,
      randomSeed: resolvedSeed,
    );
  }

  /// 结算主线战役、每日谐音试炼或无尽安可战果，发放首通/复刷奖励、顺序解锁下一关并立即持久化。
  StageRewardGrant recordBattleResult({
    required String stageId,
    required CombatResultSummary summary,
    bool isDailyTrial = false,
    bool isEncore = false,
    int encoreWave = 1,
  }) {
    final CampaignStageSpec spec = CampaignCatalog.stageByIdOrFirst(stageId);
    final StageProgressRecord previousRecord = state.recordFor(spec.stageId);
    final bool victory = summary.victory;
    final int earnedStars = victory ? summary.starsEarned.clamp(1, 3) : 0;
    final bool isFirstClear = victory && !isEncore && !previousRecord.cleared;

    int shardsAwarded = 0;
    final Map<SanctuaryIngredient, int> ingredientsAwarded =
        <SanctuaryIngredient, int>{};

    if (victory) {
      if (isEncore) {
        final int safeWave = math.max(1, encoreWave);
        shardsAwarded = spec.repeatClearShards + safeWave * 10;
        ingredientsAwarded[spec.featuredDropIngredient] =
            1 + (safeWave ~/ 3);
      } else {
        shardsAwarded =
            isFirstClear ? spec.firstClearShards : spec.repeatClearShards;
        final int primaryQty = isFirstClear ? (spec.isBoss ? 3 : 2) : 1;
        ingredientsAwarded[spec.featuredDropIngredient] = primaryQty;
        if (isFirstClear && spec.isBoss) {
          final SanctuaryIngredient bonusIng =
              _secondaryActIngredient(spec.actNumber);
          ingredientsAwarded[bonusIng] =
              (ingredientsAwarded[bonusIng] ?? 0) + 1;
        }
      }
    } else if (isEncore && encoreWave > 1) {
      shardsAwarded = (encoreWave - 1) * 6;
    }

    final Map<String, StageProgressRecord> nextRecords =
        Map<String, StageProgressRecord>.from(state.records);
    if (victory && !isEncore) {
      final int updatedBestStars =
          math.max(previousRecord.bestStars, earnedStars);
      nextRecords[spec.stageId] = previousRecord.copyWith(
        unlocked: true,
        cleared: true,
        bestStars: updatedBestStars,
        bestScore: math.max(previousRecord.bestScore, summary.score),
        bestAccuracyRatio: math.max(
          previousRecord.bestAccuracyRatio,
          summary.accuracyRatio,
        ),
        clearCount: previousRecord.clearCount + 1,
      );

      final CampaignStageSpec? nextSpec =
          CampaignCatalog.nextStageAfter(spec.stageId);
      if (nextSpec != null) {
        final StageProgressRecord nextPrev = state.recordFor(nextSpec.stageId);
        nextRecords[nextSpec.stageId] = nextPrev.copyWith(unlocked: true);
      }
    }

    DailyHarmonicTrialSpec nextDaily = state.dailyTrial;
    if (isDailyTrial) {
      final int bestDailyScore =
          math.max(nextDaily.bestTodayScore, summary.score);
      if (victory && !nextDaily.completedToday) {
        shardsAwarded += nextDaily.bonusShards;
        nextDaily = nextDaily.copyWith(
          completedToday: true,
          bestTodayScore: bestDailyScore,
        );
      } else {
        nextDaily = nextDaily.copyWith(bestTodayScore: bestDailyScore);
      }
    }

    EncoreRunState nextEncore = state.encore;
    if (isEncore) {
      final int safeWave = math.max(1, encoreWave);
      nextEncore = nextEncore.copyWith(
        bestWave: math.max(nextEncore.bestWave, safeWave),
        bestScore: math.max(nextEncore.bestScore, summary.score),
        bestCombo: math.max(nextEncore.bestCombo, summary.maxCombo),
        totalRunsCompleted: nextEncore.totalRunsCompleted + 1,
      );
    }

    state = state.copyWith(
      records: nextRecords,
      dailyTrial: nextDaily,
      encore: nextEncore,
    );
    unawaited(persistToVault());

    final StageRewardGrant grant = StageRewardGrant(
      stageId: spec.stageId,
      victory: victory,
      starsEarned: earnedStars,
      isFirstClear: isFirstClear,
      shardsAwarded: shardsAwarded,
      ingredientsAwarded: ingredientsAwarded,
    );
    _onRewardGranted?.call(grant);
    return grant;
  }

  /// 仅供测试与演示截图使用的星图预置种子方法（解锁前三幕并填充星级，冷启动绝不自动调用）。
  @visibleForTesting
  void previewSeedAtlas() {
    final Map<String, StageProgressRecord> seeded =
        Map<String, StageProgressRecord>.from(state.records);
    for (final CampaignStageSpec spec in CampaignCatalog.stages) {
      if (spec.actNumber <= 3) {
        final bool isAct3Boss = spec.stageIndex == 15;
        final int stars = isAct3Boss
            ? 0
            : (spec.actNumber == 1
                ? 3
                : (spec.stageIndex.isEven ? 3 : 2));
        seeded[spec.stageId] = StageProgressRecord(
          stageId: spec.stageId,
          unlocked: true,
          cleared: !isAct3Boss,
          bestStars: stars,
          bestScore: isAct3Boss ? 0 : 3200 + spec.stageIndex * 260,
          bestAccuracyRatio: isAct3Boss ? 0.0 : 0.91,
          clearCount: isAct3Boss ? 0 : 1,
        );
      }
    }
    state = state.copyWith(
      records: seeded,
      selectedAct: 3,
      selectedStageId: '12_abyssal_tide',
      encore: state.encore.copyWith(
        bestWave: 7,
        bestScore: 14850,
        bestCombo: 94,
        totalRunsCompleted: 4,
        selectedRemixStageId: '12_abyssal_tide',
      ),
    );
    unawaited(persistToVault());
  }

  /// 将庇护所导出的 `SanctuaryCombatBonus` 精确转换为 `CombatCompanionLoadout`，消除 2/4 件套重复叠加。
  CombatCompanionLoadout _bridgeBonusToLoadout({
    required SanctuaryCombatBonus bonus,
    required KinMood mood,
    required List<String> equippedRelicIds,
    required bool autoSynergy,
  }) {
    double attackRatio = bonus.attackMultiplier - 1.0;
    int shieldBonus = bonus.maxShieldBonus;
    double timingBonusMs = bonus.parryWindowBonusMs;
    double cdReduction = 1.0 - bonus.cooldownScale;
    double synergyDelta =
        bonus.synergyGainMultiplier - mood.resonanceMultiplier;

    for (final String rawKey in bonus.activeSetSynergyKeys) {
      switch (rawKey.trim().toLowerCase()) {
        case 'solar_2':
          attackRatio -= 0.10;
          synergyDelta -= 0.12;
        case 'solar_4':
          attackRatio -= 0.18;
          timingBonusMs -= 15.0;
        case 'ember_2':
          attackRatio -= 0.12;
          cdReduction -= 0.06;
        case 'ember_4':
          attackRatio -= 0.20;
        case 'tide_2':
          shieldBonus -= 24;
          timingBonusMs -= 16.0;
        case 'tide_4':
          shieldBonus -= 48;
          cdReduction -= 0.08;
        case 'astral_2':
          synergyDelta -= 0.18;
          cdReduction -= 0.06;
        case 'astral_4':
          synergyDelta -= 0.30;
      }
    }

    final double clampedAttackRatio = math.max(0.0, attackRatio);
    final int clampedShieldBonus = math.max(0, shieldBonus);
    final double clampedTimingBonusMs = math.max(0.0, timingBonusMs);
    final double clampedCdReduction = cdReduction.clamp(0.0, 0.45);
    final double unboostedSynergy = mood.resonanceMultiplier + synergyDelta;
    final double clampedSynergyMultiplier = math.max(
      0.6,
      unboostedSynergy / mood.resonanceMultiplier,
    );

    return CombatCompanionLoadout(
      species: bonus.activeSpecies,
      evolutionTier: bonus.evolutionTier,
      mood: mood,
      level: bonus.companionLevel,
      attackBonusRatio: double.parse(clampedAttackRatio.toStringAsFixed(6)),
      shieldBonus: clampedShieldBonus,
      synergyChargeMultiplier:
          double.parse(clampedSynergyMultiplier.toStringAsFixed(6)),
      timingWindowBonusMs:
          double.parse(clampedTimingBonusMs.toStringAsFixed(4)),
      dashCooldownReductionRatio:
          double.parse(clampedCdReduction.toStringAsFixed(6)),
      autoSynergy: autoSynergy,
      equippedRelicIds: equippedRelicIds,
      activeSetSynergies: bonus.activeSetSynergyKeys,
    );
  }

  /// 根据入参优先级解析目标关卡静态规格。
  CampaignStageSpec _resolveTargetStageSpec({
    required String? stageId,
    required bool isDailyTrial,
    required bool isEncore,
  }) {
    if (stageId != null && stageId.trim().isNotEmpty) {
      return CampaignCatalog.stageByIdOrFirst(stageId);
    }
    if (isDailyTrial) {
      return state.dailyTrial.stageSpec;
    }
    if (isEncore) {
      return state.encore.selectedRemixStage;
    }
    return state.selectedStage;
  }

  /// 根据幕次编号推导首领首通额外赠送的副食材类型。
  SanctuaryIngredient _secondaryActIngredient(int actNumber) {
    return switch (actNumber) {
      1 => SanctuaryIngredient.dewdrop,
      2 => SanctuaryIngredient.sungrain,
      3 => SanctuaryIngredient.stardust,
      _ => SanctuaryIngredient.cinderberry,
    };
  }

  /// 将战役练习倍速同步写回全局 `AudioLatencyProfile`。
  void _syncTempoToLatencyProfile(double tempoScale) {
    final void Function(AudioLatencyProfile)? writer = _writeLatencyProfile;
    if (writer == null) {
      return;
    }
    final AudioLatencyProfile current =
        _readLatencyProfile?.call() ?? AudioLatencyProfile.defaults;
    if ((current.tempoScale - tempoScale).abs() < 0.0005) {
      return;
    }
    writer(current.copyWith(tempoScale: tempoScale));
  }
}

/// 战役领域控制器 Riverpod 依赖装配工厂。
class _CampaignProviderWiring {
  /// 私有构造器，禁止外部实例化内部装配类。
  const _CampaignProviderWiring._();

  /// 构建绑定本地持久化仓库与全局延迟倍速状态读写器的 `CampaignController`。
  static CampaignController buildController(Ref ref) {
    final ILocalVault vault = ref.watch(localVaultProvider);
    return CampaignController(
      vault: vault,
      readLatencyProfile: () => ref.read(audioLatencyProfileProvider),
      writeLatencyProfile: (AudioLatencyProfile nextProfile) {
        ref.read(audioLatencyProfileProvider.notifier).state = nextProfile;
      },
    );
  }
}

/// 提供四幕战役星图、战前变速练习与无尽安可状态的全局 Riverpod Provider。
final StateNotifierProvider<CampaignController, CampaignState>
    campaignControllerProvider =
    StateNotifierProvider<CampaignController, CampaignState>(
  _CampaignProviderWiring.buildController,
);

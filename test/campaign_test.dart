import 'dart:convert';
import 'dart:io';

import 'package:cadence_kin/core/core.dart';
import 'package:cadence_kin/design_system/design_system.dart';
import 'package:cadence_kin/features/campaign/campaign.dart';
import 'package:cadence_kin/features/combat/combat.dart';
import 'package:cadence_kin/features/sanctuary/sanctuary.dart';
import 'package:cadence_kin/sensory_engine/sensory_engine.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _CampaignWidgetHarness {
  _CampaignWidgetHarness({
    CampaignState? initialCampaignState,
    SanctuaryState? initialSanctuaryState,
    DateTime? referenceDate,
  })  : vault = InMemoryLocalVault(),
        eventBus = StreamDomainEventBus(),
        commandHistory = CommandHistoryStack(),
        sensoryBridge = FakeSensoryBridge() {
    playbackController = MidiPlaybackController(
      eventBus: eventBus,
      sensoryBridge: sensoryBridge,
    );
    sanctuaryController = SanctuaryController(
      vault: vault,
      eventBus: eventBus,
      commandHistory: commandHistory,
      playbackController: playbackController,
      sensoryBridge: sensoryBridge,
      readLatencyProfile: () => latencyProfile,
      initialState: initialSanctuaryState,
    );
    campaignController = CampaignController(
      vault: vault,
      readLatencyProfile: () => latencyProfile,
      writeLatencyProfile: (AudioLatencyProfile next) {
        latencyProfile = next;
      },
      initialState: initialCampaignState,
      referenceDate: referenceDate ?? DateTime(2026, 12, 16),
    );
  }

  final InMemoryLocalVault vault;
  final StreamDomainEventBus eventBus;
  final CommandHistoryStack commandHistory;
  final FakeSensoryBridge sensoryBridge;
  AudioLatencyProfile latencyProfile = AudioLatencyProfile.defaults;
  late final MidiPlaybackController playbackController;
  late final SanctuaryController sanctuaryController;
  late final CampaignController campaignController;

  Future<void> dispose() async {
    if (campaignController.mounted) {
      campaignController.dispose();
    }
    if (sanctuaryController.mounted) {
      sanctuaryController.dispose();
    }
    await playbackController.stop();
    await eventBus.dispose();
  }
}

Widget _wrapCampaignSurface({
  required _CampaignWidgetHarness harness,
  required KinThemeData theme,
  required Size viewport,
  required Widget child,
}) {
  return ProviderScope(
    overrides: <Override>[
      localVaultProvider.overrideWithValue(harness.vault),
      domainEventBusProvider.overrideWithValue(harness.eventBus),
      commandHistoryProvider.overrideWithValue(harness.commandHistory),
      nativeSensoryBridgeProvider.overrideWithValue(harness.sensoryBridge),
      midiPlaybackControllerProvider
          .overrideWithValue(harness.playbackController),
      sanctuaryControllerProvider.overrideWith(
        (Ref ref) => harness.sanctuaryController,
      ),
      campaignControllerProvider.overrideWith(
        (Ref ref) => harness.campaignController,
      ),
    ],
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: MediaQueryData(size: viewport),
        child: KinThemeScope(
          theme: theme,
          child: SizedBox(
            width: viewport.width,
            height: viewport.height,
            child: child,
          ),
        ),
      ),
    ),
  );
}

CombatResultSummary _buildSummary({
  required String stageId,
  bool victory = true,
  int score = 4200,
  int starsEarned = 3,
  int maxCombo = 48,
  int perfectCount = 36,
  int greatCount = 4,
  int offBeatCount = 0,
  int missCount = 0,
}) {
  return CombatResultSummary(
    stageId: stageId,
    victory: victory,
    score: score,
    starsEarned: starsEarned,
    maxCombo: maxCombo,
    perfectCount: perfectCount,
    greatCount: greatCount,
    offBeatCount: offBeatCount,
    missCount: missCount,
    parryCount: 6,
    dashEvadeCount: 5,
    enemiesDefeated: 18,
    synergyBurstCount: 2,
    draftedCards: const <ResonanceCard>[],
    elapsedSongMs: 42000.0,
  );
}

void main() {
  group('Wave 4B Suite 1 — 20-Track CampaignCatalog & MIDI Manifest Parity', () {
    test(
      'catalog contains 20 stages across Acts 1..4 with monotonic BPM 96->164, odd meters, bosses & manifest parity',
      () {
        expect(CampaignCatalog.stages.length, 20);
        expect(CampaignFeatureManifest.stageCount, 20);
        expect(CampaignFeatureManifest.maxTotalStars, 60);

        for (int act = 1; act <= 4; act++) {
          final List<CampaignStageSpec> actStages =
              CampaignCatalog.stagesForAct(act);
          expect(actStages.length, 5, reason: 'Act $act must have 5 stages');
          expect(actStages.last.isBoss, isTrue);
        }

        expect(CampaignCatalog.stages.first.bpm, 96);
        expect(CampaignCatalog.stages.last.bpm, 164);

        for (int i = 0; i < CampaignCatalog.stages.length; i++) {
          final CampaignStageSpec current = CampaignCatalog.stages[i];
          expect(current.stageIndex, i + 1);
          if (i > 0) {
            final CampaignStageSpec prev = CampaignCatalog.stages[i - 1];
            expect(
              current.bpm,
              greaterThan(prev.bpm),
              reason:
                  'Stage ${current.stageId} (${current.bpm}) must exceed ${prev.stageId} (${prev.bpm})',
            );
          }
          expect(File(current.midiAssetPath).existsSync(), isTrue);
        }

        // Odd meters: 3/4, 6/8, 5/4
        final CampaignStageSpec copperWaltz =
            CampaignCatalog.findById('07_copper_waltz')!;
        final CampaignStageSpec abyssalTide =
            CampaignCatalog.findById('12_abyssal_tide')!;
        final CampaignStageSpec eclipseBolero =
            CampaignCatalog.findById('17_eclipse_bolero')!;
        expect(copperWaltz.timeSignature, '3/4');
        expect(copperWaltz.isOddMeter, isTrue);
        expect(abyssalTide.timeSignature, '6/8');
        expect(abyssalTide.isOddMeter, isTrue);
        expect(eclipseBolero.timeSignature, '5/4');
        expect(eclipseBolero.isOddMeter, isTrue);

        final List<CampaignStageSpec> oddStages = CampaignCatalog.stages
            .where((CampaignStageSpec s) => s.isOddMeter)
            .toList();
        expect(oddStages.length, 3);

        // 4 Act Bosses
        expect(
          CampaignCatalog.findById('05_boss_briar_metronome')!.bossArchetype,
          EnemyArchetype.briarMetronome,
        );
        expect(
          CampaignCatalog.findById('10_boss_clockwork_bell')!.bossArchetype,
          EnemyArchetype.clockworkBell,
        );
        expect(
          CampaignCatalog.findById('15_boss_leviathan_organ')!.bossArchetype,
          EnemyArchetype.leviathanOrgan,
        );
        expect(
          CampaignCatalog.findById('20_boss_silent_maestro')!.bossArchetype,
          EnemyArchetype.silentMaestro,
        );

        // Verify 1:1 parity against assets/midi/manifest.json
        final String manifestRaw =
            File('assets/midi/manifest.json').readAsStringSync();
        final List<Object?> decoded =
            jsonDecode(manifestRaw) as List<Object?>;
        final List<Map<String, Object?>> campaignManifestEntries = <Map<String, Object?>>[];
        for (final Object? entry in decoded) {
          final Map<String, Object?> map =
              Map<String, Object?>.from(entry! as Map<Object?, Object?>);
          final int actNum = (map['act']! as num).round();
          if (actNum >= 1) {
            campaignManifestEntries.add(map);
          }
        }
        expect(campaignManifestEntries.length, 20);

        for (int i = 0; i < 20; i++) {
          final Map<String, Object?> m = campaignManifestEntries[i];
          final CampaignStageSpec spec = CampaignCatalog.stages[i];
          expect(spec.midiAssetPath, 'assets/midi/${m['filename']}');
          expect(spec.title, m['title']);
          expect(spec.actNumber, (m['act']! as num).round());
          expect(spec.bpm, (m['bpm']! as num).round());
          expect(spec.timeSignature, m['timeSignature']);
          expect(spec.isBoss, m['boss']);
          expect(spec.phaseCount, (m['phases']! as num).round());
        }
      },
    );
  });

  group('Wave 4B Suite 2 — Anti-Double-Counting Set-Synergy Bridge', () {
    test(
      'buildStageConfig subtracts folded Sanctuary set increments across solar_2, tide_2, and tide_4 so CombatRunModifiers applies each bonus once',
      () {
        final CampaignController controller = CampaignController(
          referenceDate: DateTime(2026, 12, 16),
        );
        addTearDown(controller.dispose);

        // 1. solar_2 active on Lyra
        SanctuaryState solarSanctuary = SanctuaryState.initial();
        final KinCompanionState lyraSolar = solarSanctuary
            .companionOf(KinSpecies.lyra)
            .copyWith(
              equippedRelicIds: const <String>[
                'solar_dawn_pick',
                'solar_sunburst_bridge',
              ],
            );
        solarSanctuary = solarSanctuary.withCompanion(lyraSolar);
        final SanctuaryCombatBonus solarBonus =
            solarSanctuary.computeCombatBonus(primarySpecies: KinSpecies.lyra);
        expect(solarBonus.activeSetSynergyKeys, contains('solar_2'));

        final CombatStageConfig solarCfg = controller.buildStageConfig(
          stageId: '01_sunlit_glade',
          sanctuaryState: solarSanctuary,
          sanctuaryBonus: solarBonus,
        );
        final CombatRunModifiers solarMods =
            CombatRunModifiers.fromLoadout(solarCfg.companion);

        // Sanctuary folded +0.10 attack and +0.12 synergy into solarBonus;
        // loadout flat fields must have those stripped so solarMods applies solar_2 once.
        expect(
          solarCfg.companion.attackBonusRatio,
          closeTo(solarBonus.attackMultiplier - 1.0 - 0.10, 1e-5),
        );
        expect(solarMods.damageMultiplier, closeTo(1.12, 1e-5));
        expect(
          solarCfg.companion.effectiveSynergyRate,
          closeTo(solarBonus.synergyGainMultiplier - 0.12, 1e-4),
        );
        expect(
          solarMods.synergyGainMultiplier,
          closeTo((solarBonus.synergyGainMultiplier - 0.12) * 1.12, 1e-4),
        );

        // 2. tide_2 active on Vesper
        SanctuaryState tide2Sanctuary =
            SanctuaryState.initial(unlockAllForPreview: true);
        final KinCompanionState vesperTide2 = tide2Sanctuary
            .companionOf(KinSpecies.vesper)
            .copyWith(
              equippedRelicIds: const <String>[
                'tide_coral_reed',
                'tide_pearl_valve',
              ],
            );
        tide2Sanctuary = tide2Sanctuary
            .withCompanion(vesperTide2)
            .copyWith(selectedSpecies: KinSpecies.vesper);
        final SanctuaryCombatBonus tide2Bonus =
            tide2Sanctuary.computeCombatBonus(primarySpecies: KinSpecies.vesper);
        expect(tide2Bonus.activeSetSynergyKeys, equals(<String>['tide_2']));

        final CombatStageConfig tide2Cfg = controller.buildStageConfig(
          stageId: '12_abyssal_tide',
          sanctuaryState: tide2Sanctuary,
          sanctuaryBonus: tide2Bonus,
        );
        final CombatRunModifiers tide2Mods =
            CombatRunModifiers.fromLoadout(tide2Cfg.companion);

        expect(
          tide2Cfg.companion.shieldBonus + tide2Mods.startingShieldBonus,
          equals(tide2Bonus.maxShieldBonus),
        );
        expect(
          tide2Mods.timingWindowBonusMs,
          closeTo(tide2Bonus.parryWindowBonusMs, 1e-4),
        );

        // 3. tide_2 + tide_4 active across choir (3 Tide on Vesper + 1 Tide on Lyra)
        final KinCompanionState vesperTide3 = vesperTide2.copyWith(
          equippedRelicIds: const <String>[
            'tide_coral_reed',
            'tide_pearl_valve',
            'tide_foam_fin',
          ],
        );
        final KinCompanionState lyraTide1 = tide2Sanctuary
            .companionOf(KinSpecies.lyra)
            .copyWith(
              equippedRelicIds: const <String>['tide_leviathan_shell'],
            );
        final SanctuaryState tide4Sanctuary = tide2Sanctuary
            .withCompanion(vesperTide3)
            .withCompanion(lyraTide1);
        final SanctuaryCombatBonus tide4Bonus =
            tide4Sanctuary.computeCombatBonus(primarySpecies: KinSpecies.vesper);
        expect(
          tide4Bonus.activeSetSynergyKeys,
          containsAll(<String>['tide_2', 'tide_4']),
        );

        final CombatStageConfig tide4Cfg = controller.buildStageConfig(
          stageId: '15_boss_leviathan_organ',
          sanctuaryState: tide4Sanctuary,
          sanctuaryBonus: tide4Bonus,
        );
        final CombatRunModifiers tide4Mods =
            CombatRunModifiers.fromLoadout(tide4Cfg.companion);

        expect(tide4Cfg.bossArchetype, EnemyArchetype.leviathanOrgan);
        expect(
          tide4Cfg.companion.shieldBonus + tide4Mods.startingShieldBonus,
          equals(tide4Bonus.maxShieldBonus),
        );
        expect(
          tide4Mods.timingWindowBonusMs,
          closeTo(tide4Bonus.parryWindowBonusMs, 1e-4),
        );
        expect(
          tide4Mods.dashCooldownReductionRatio,
          closeTo(1.0 - tide4Bonus.cooldownScale, 1e-4),
        );

        // Verify Solar 4pc, Ember 2pc/4pc, and Astral 2pc/4pc anti-double-counting cleanly
        final SanctuaryState initial = SanctuaryState.initial();
        final List<RelicDefinition> solarRelics = SanctuaryCatalog.relicsForElement(
          RelicElement.solar,
        );
        final SanctuaryState solar4Sanctuary = initial.copyWith(
          forgedRelicIds: <String>{
            ...initial.forgedRelicIds,
            for (final RelicDefinition r in solarRelics) r.id,
          },
        ).withCompanion(
          initial.companionOf(KinSpecies.lyra).copyWith(
            equippedRelicIds: <String>[solarRelics[0].id, solarRelics[1].id],
          ),
        ).withCompanion(
          KinCompanionState.initial(KinSpecies.taiko, unlocked: true).copyWith(
            equippedRelicIds: <String>[solarRelics[2].id, solarRelics[3].id],
          ),
        );
        final SanctuaryCombatBonus solar4Bonus =
            solar4Sanctuary.computeCombatBonus(primarySpecies: KinSpecies.lyra);
        expect(
          solar4Bonus.activeSetSynergyKeys,
          containsAll(<String>['solar_2', 'solar_4']),
        );
        final CombatStageConfig solar4Cfg = controller.buildStageConfig(
          stageId: '05_boss_briar_metronome',
          sanctuaryState: solar4Sanctuary,
          sanctuaryBonus: solar4Bonus,
        );
        final CombatRunModifiers solar4Mods =
            CombatRunModifiers.fromLoadout(solar4Cfg.companion);
        expect(solar4Cfg.companion.attackBonusRatio, lessThan(0.50));
        expect(
          solar4Mods.damageMultiplier,
          closeTo(1.0 + 0.12 + 0.18, 1e-4),
        );

        final List<RelicDefinition> emberRelics = SanctuaryCatalog.relicsForElement(
          RelicElement.ember,
        );
        final SanctuaryState ember4Sanctuary = initial.copyWith(
          forgedRelicIds: <String>{
            ...initial.forgedRelicIds,
            for (final RelicDefinition r in emberRelics) r.id,
          },
        ).withCompanion(
          initial.companionOf(KinSpecies.lyra).copyWith(
            equippedRelicIds: <String>[emberRelics[0].id, emberRelics[1].id],
          ),
        ).withCompanion(
          KinCompanionState.initial(KinSpecies.taiko, unlocked: true).copyWith(
            equippedRelicIds: <String>[emberRelics[2].id, emberRelics[3].id],
          ),
        );
        final SanctuaryCombatBonus ember4Bonus =
            ember4Sanctuary.computeCombatBonus(primarySpecies: KinSpecies.lyra);
        final CombatStageConfig ember4Cfg = controller.buildStageConfig(
          stageId: '10_boss_clockwork_bell',
          sanctuaryState: ember4Sanctuary,
          sanctuaryBonus: ember4Bonus,
        );
        final CombatRunModifiers ember4Mods =
            CombatRunModifiers.fromLoadout(ember4Cfg.companion);
        expect(ember4Mods.shieldBreaker, isTrue);
        expect(ember4Mods.dashInvulnBonusMs, equals(80));
        expect(ember4Mods.damageMultiplier, closeTo(1.32, 1e-4));

        final List<RelicDefinition> astralRelics =
            SanctuaryCatalog.relicsForElement(RelicElement.astral);
        final SanctuaryState astral4Sanctuary = initial.copyWith(
          forgedRelicIds: <String>{
            ...initial.forgedRelicIds,
            for (final RelicDefinition r in astralRelics) r.id,
          },
        ).withCompanion(
          initial.companionOf(KinSpecies.lyra).copyWith(
            equippedRelicIds: <String>[astralRelics[0].id, astralRelics[1].id],
          ),
        ).withCompanion(
          KinCompanionState.initial(KinSpecies.taiko, unlocked: true).copyWith(
            equippedRelicIds: <String>[astralRelics[2].id, astralRelics[3].id],
          ),
        );
        final SanctuaryCombatBonus astral4Bonus =
            astral4Sanctuary.computeCombatBonus(primarySpecies: KinSpecies.lyra);
        final CombatStageConfig astral4Cfg = controller.buildStageConfig(
          stageId: '20_boss_silent_maestro',
          sanctuaryState: astral4Sanctuary,
          sanctuaryBonus: astral4Bonus,
        );
        final CombatRunModifiers astral4Mods =
            CombatRunModifiers.fromLoadout(astral4Cfg.companion);
        expect(astral4Mods.dashInvulnBonusMs, equals(80));
        expect(astral4Mods.dashCooldownReductionRatio, closeTo(1.0 - astral4Bonus.cooldownScale, 1e-4));
      },
    );
  });

  group('Wave 4B Suite 3 — Progression, Rewards, Daily Trial, Encore & Vault', () {
    test(
      'grants first-clear once, retains higher repeat stars, unlocks stages 1->20 sequentially, updates Daily/Encore & persists via ILocalVault',
      () async {
        final InMemoryLocalVault vault = InMemoryLocalVault();
        AudioLatencyProfile latency = AudioLatencyProfile.defaults;
        final DateTime fixedDate = DateTime(2026, 12, 16);

        final CampaignController controller = CampaignController(
          vault: vault,
          readLatencyProfile: () => latency,
          writeLatencyProfile: (AudioLatencyProfile next) {
            latency = next;
          },
          referenceDate: fixedDate,
        );
        addTearDown(controller.dispose);

        // Cold start invariants
        expect(controller.state.unlockedStageCount, 1);
        expect(controller.state.clearedStageCount, 0);
        expect(controller.state.totalStarsEarned, 0);
        expect(controller.state.maxPossibleStars, 60);
        expect(controller.state.isStageUnlocked('01_sunlit_glade'), isTrue);
        expect(controller.state.isStageUnlocked('02_dewdrop_march'), isFalse);

        // Practice tempo clamping & AudioLatencyProfile sync
        controller.setPracticeTempoScale(0.50);
        expect(controller.state.practiceTempoScale, 0.75);
        expect(latency.tempoScale, 0.75);
        controller.setPracticeTempoScale(1.40);
        expect(controller.state.practiceTempoScale, 1.15);
        expect(latency.tempoScale, 1.15);

        // First clear on Stage 1 with 2 stars
        final CampaignStageSpec stage1 =
            CampaignCatalog.findById('01_sunlit_glade')!;
        final StageRewardGrant firstGrant = controller.recordBattleResult(
          stageId: stage1.stageId,
          summary: _buildSummary(
            stageId: stage1.stageId,
            starsEarned: 2,
            score: 3600,
          ),
        );
        expect(firstGrant.isFirstClear, isTrue);
        expect(firstGrant.shardsAwarded, stage1.firstClearShards);
        expect(
          firstGrant.ingredientsAwarded[SanctuaryIngredient.sungrain],
          greaterThanOrEqualTo(2),
        );
        expect(controller.state.isStageUnlocked('02_dewdrop_march'), isTrue);
        expect(controller.state.totalStarsEarned, 2);

        // Repeat clear with lower stars (1 star) keeps bestStars = 2 and awards repeat shards
        final StageRewardGrant lowerRepeatGrant = controller.recordBattleResult(
          stageId: stage1.stageId,
          summary: _buildSummary(
            stageId: stage1.stageId,
            starsEarned: 1,
            score: 2100,
          ),
        );
        expect(lowerRepeatGrant.isFirstClear, isFalse);
        expect(lowerRepeatGrant.shardsAwarded, stage1.repeatClearShards);
        expect(controller.state.recordFor(stage1.stageId).bestStars, 2);
        expect(controller.state.totalStarsEarned, 2);

        // Repeat clear with higher stars (3 stars) upgrades bestStars to 3
        controller.recordBattleResult(
          stageId: stage1.stageId,
          summary: _buildSummary(
            stageId: stage1.stageId,
            starsEarned: 3,
            score: 5200,
          ),
        );
        expect(controller.state.recordFor(stage1.stageId).bestStars, 3);
        expect(controller.state.totalStarsEarned, 3);

        // Sequential progression across remaining stages 2 -> 20
        for (int idx = 1; idx < CampaignCatalog.stages.length; idx++) {
          final CampaignStageSpec spec = CampaignCatalog.stages[idx];
          expect(
            controller.state.isStageUnlocked(spec.stageId),
            isTrue,
            reason: 'Stage ${spec.stageId} should be unlocked after Stage $idx',
          );
          final StageRewardGrant grant = controller.recordBattleResult(
            stageId: spec.stageId,
            summary: _buildSummary(
              stageId: spec.stageId,
              starsEarned: 3,
              score: 4000 + idx * 250,
            ),
          );
          expect(grant.isFirstClear, isTrue);
        }
        expect(controller.state.clearedStageCount, 20);
        expect(controller.state.unlockedStageCount, 20);
        expect(controller.state.totalStarsEarned, 60);

        // Daily Harmonic Trial bonus shards awarded once per day
        final DailyHarmonicTrialSpec dailyBefore = controller.state.dailyTrial;
        expect(dailyBefore.completedToday, isFalse);
        final StageRewardGrant dailyGrant1 = controller.recordBattleResult(
          stageId: dailyBefore.stageId,
          isDailyTrial: true,
          summary: _buildSummary(stageId: dailyBefore.stageId, score: 6800),
        );
        expect(controller.state.dailyTrial.completedToday, isTrue);
        expect(
          dailyGrant1.shardsAwarded,
          greaterThanOrEqualTo(dailyBefore.bonusShards),
        );
        final StageRewardGrant dailyGrant2 = controller.recordBattleResult(
          stageId: dailyBefore.stageId,
          isDailyTrial: true,
          summary: _buildSummary(stageId: dailyBefore.stageId, score: 7100),
        );
        expect(
          dailyGrant2.shardsAwarded,
          lessThan(dailyGrant1.shardsAwarded),
        );

        // Endless Encore wave scaling & high-score persistence
        expect(
          controller.selectEncoreRemixStage('20_boss_silent_maestro'),
          isTrue,
        );
        final CombatStageConfig encoreCfg = controller.buildStageConfig(
          isEncore: true,
          encoreWave: 4,
        );
        expect(
          encoreCfg.difficultyMultiplier,
          greaterThan(
            CampaignCatalog.findById('20_boss_silent_maestro')!
                .difficultyMultiplier,
          ),
        );
        controller.recordBattleResult(
          stageId: '20_boss_silent_maestro',
          isEncore: true,
          encoreWave: 6,
          summary: _buildSummary(
            stageId: '20_boss_silent_maestro',
            score: 18400,
            maxCombo: 112,
          ),
        );
        expect(controller.state.encore.bestWave, 6);
        expect(controller.state.encore.bestScore, 18400);
        expect(controller.state.encore.bestCombo, 112);
        expect(controller.state.encore.totalRunsCompleted, 1);

        controller.setAstralPackUnlocked(true);
        await controller.persistToVault();

        // Hydrate into fresh controller from ILocalVault
        AudioLatencyProfile hydratedLatency = AudioLatencyProfile.defaults;
        final CampaignController restored = CampaignController(
          vault: vault,
          readLatencyProfile: () => hydratedLatency,
          writeLatencyProfile: (AudioLatencyProfile next) {
            hydratedLatency = next;
          },
          referenceDate: fixedDate,
        );
        addTearDown(restored.dispose);
        await restored.hydrateFromVault();

        expect(restored.state.totalStarsEarned, 60);
        expect(restored.state.clearedStageCount, 20);
        expect(restored.state.practiceTempoScale, 1.15);
        expect(hydratedLatency.tempoScale, 1.15);
        expect(restored.state.dailyTrial.completedToday, isTrue);
        expect(restored.state.encore.bestWave, 6);
        expect(restored.state.astralPackUnlocked, isTrue);
      },
    );
  });

  group('Wave 4B Suite 4 — Multi-Viewport & Dual-Theme Widget Verification', () {
    const List<Size> viewports = <Size>[
      Size(390.0, 844.0),
      Size(820.0, 1180.0),
    ];
    final List<KinThemeData> themes = <KinThemeData>[
      const TwilightConservatoryFactory().buildTheme(),
      const SunlitMeadowFactory().buildTheme(),
    ];

    for (final Size viewport in viewports) {
      for (final KinThemeData theme in themes) {
        testWidgets(
          'CampaignAtlasScreen renders all 4 Acts, odd-meter/Boss badges & Pre-Stage Practice Lab on ${viewport.width.round()}x${viewport.height.round()} (${theme.name}) with zero overflow',
          (WidgetTester tester) async {
            await tester.binding.setSurfaceSize(viewport);
            addTearDown(() => tester.binding.setSurfaceSize(null));

            final _CampaignWidgetHarness harness = _CampaignWidgetHarness();
            addTearDown(harness.dispose);
            harness.campaignController.previewSeedAtlas();

            CampaignStageSpec? launchedStage;
            CombatStageConfig? launchedConfig;
            double? launchedTempo;
            bool launchedDaily = false;

            await tester.pumpWidget(
              _wrapCampaignSurface(
                harness: harness,
                theme: theme,
                viewport: viewport,
                child: CampaignAtlasScreen(
                  onLaunchStage: (
                    CampaignStageSpec stage,
                    CombatStageConfig config,
                    double tempo,
                    bool isDaily,
                    bool isEncore,
                    int wave,
                  ) {
                    launchedStage = stage;
                    launchedConfig = config;
                    launchedTempo = tempo;
                    launchedDaily = isDaily;
                  },
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Switch across all 4 Acts and verify odd-meter & Boss badges
            for (final (String label, String expectedTitle) in <(String, String)>[
              ('Act I', 'Sunlit Glade'),
              ('Act II', 'Copper Waltz'),
              ('Act III', 'Abyssal Tide'),
              ('Act IV', 'Eclipse Bolero'),
            ]) {
              await tester.tap(find.text(label));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              expect(find.textContaining(expectedTitle), findsWidgets);
            }

            // Return to Act I so Stage 1 is unlocked and ready to launch
            await tester.tap(find.text('Act I'));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            if (viewport.width < 760.0) {
              // Open expandable bottom KinModalSheet drawer on 390x844 iPhone
              await tester.tap(
                find.byKey(const Key('campaign_open_practice_sheet_btn')),
              );
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              expect(
                find.byKey(const Key('campaign_mobile_practice_sheet')),
                findsOneWidget,
              );
            }

            // Select 0.75x Practice speed preset and launch Battle
            final Finder slowChip = find.text('0.75x Practice');
            await tester.ensureVisible(slowChip);
            await tester.tap(slowChip);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(harness.campaignController.state.practiceTempoScale, 0.75);

            final Finder battleBtn =
                find.byKey(const Key('campaign_launch_battle_btn'));
            expect(battleBtn, findsOneWidget);
            await tester.ensureVisible(battleBtn);
            await tester.tap(battleBtn);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            expect(launchedStage?.stageId, '01_sunlit_glade');
            expect(launchedConfig?.stageId, '01_sunlit_glade');
            expect(launchedTempo, 0.75);
            expect(launchedDaily, isFalse);
          },
        );

        testWidgets(
          'EncoreHubScreen renders Endless Encore remix picker, Daily Trial & Readiness Tools on ${viewport.width.round()}x${viewport.height.round()} (${theme.name}) with zero overflow',
          (WidgetTester tester) async {
            await tester.binding.setSurfaceSize(viewport);
            addTearDown(() => tester.binding.setSurfaceSize(null));

            final _CampaignWidgetHarness harness = _CampaignWidgetHarness();
            addTearDown(harness.dispose);
            harness.campaignController.setAstralPackUnlocked(true);

            bool encoreLaunched = false;
            bool dailyLaunched = false;
            bool codexOpened = false;
            bool calibrationOpened = false;
            CampaignStageSpec? remixStageLaunched;

            await tester.pumpWidget(
              _wrapCampaignSurface(
                harness: harness,
                theme: theme,
                viewport: viewport,
                child: EncoreHubScreen(
                  onLaunchStage: (
                    CampaignStageSpec stage,
                    CombatStageConfig config,
                    double tempo,
                    bool isDaily,
                    bool isEncore,
                    int wave,
                  ) {
                    if (isEncore) {
                      encoreLaunched = true;
                      remixStageLaunched = stage;
                    }
                    if (isDaily) {
                      dailyLaunched = true;
                    }
                  },
                  onOpenCodex: () {
                    codexOpened = true;
                  },
                  onOpenCalibration: () {
                    calibrationOpened = true;
                  },
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Pick 20_boss_silent_maestro via Astral Pack remix option and start Encore
            final Finder maestroOption = find.byKey(
              const Key('encore_remix_track_20_boss_silent_maestro'),
            );
            await tester.ensureVisible(maestroOption);
            await tester.tap(maestroOption);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            final Finder startEncoreBtn =
                find.byKey(const Key('encore_start_btn'));
            await tester.ensureVisible(startEncoreBtn);
            await tester.tap(startEncoreBtn);
            await tester.pumpAndSettle();
            expect(encoreLaunched, isTrue);
            expect(remixStageLaunched?.stageId, '20_boss_silent_maestro');

            final Finder dailyBtn =
                find.byKey(const Key('encore_play_daily_trial_btn'));
            await tester.ensureVisible(dailyBtn);
            await tester.tap(dailyBtn);
            await tester.pumpAndSettle();
            expect(dailyLaunched, isTrue);

            final Finder codexBtn =
                find.byKey(const Key('encore_open_codex_btn'));
            await tester.ensureVisible(codexBtn);
            await tester.tap(codexBtn);
            await tester.pumpAndSettle();
            expect(codexOpened, isTrue);

            final Finder calBtn =
                find.byKey(const Key('encore_open_calibration_btn'));
            await tester.ensureVisible(calBtn);
            await tester.tap(calBtn);
            await tester.pumpAndSettle();
            expect(calibrationOpened, isTrue);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });
}

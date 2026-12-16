import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cadence_kin/core/core.dart';
import 'package:cadence_kin/design_system/design_system.dart';
import 'package:cadence_kin/features/combat/combat.dart';
import 'package:cadence_kin/sensory_engine/sensory_engine.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

MidiSongData _loadDiskMidi(String filename) {
  final File file = File('assets/midi/$filename');
  expect(file.existsSync(), isTrue, reason: 'Expected MIDI asset $filename on disk');
  final Uint8List bytes = file.readAsBytesSync();
  return const SmfMidiParser().parse(bytes);
}

Widget _wrapCombatTestApp({
  required KinThemeData theme,
  required Widget child,
}) {
  return ProviderScope(
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: KinThemeScope(
        theme: theme,
        child: child,
      ),
    ),
  );
}

void main() {
  group('Deterministic 120Hz CombatEngineController & Beat Actions', () {
    test(
      'advances deterministically at 120Hz on 01_sunlit_glade.mid and publishes Strike, Dash, and Parry events',
      () async {
        final MidiSongData sunlit = _loadDiskMidi('01_sunlit_glade.mid');
        final StreamDomainEventBus bus = StreamDomainEventBus();
        final FakeSensoryBridge bridge = FakeSensoryBridge();

        final List<BeatTickEvent> beatEvents = <BeatTickEvent>[];
        final List<CombatStrikeEvent> strikeEvents = <CombatStrikeEvent>[];
        final List<DashEvadeEvent> dashEvents = <DashEvadeEvent>[];
        final List<ParrySuccessEvent> parryEvents = <ParrySuccessEvent>[];

        final StreamSubscription<BeatTickEvent> subBeat =
            bus.on<BeatTickEvent>().listen(beatEvents.add);
        final StreamSubscription<CombatStrikeEvent> subStrike =
            bus.on<CombatStrikeEvent>().listen(strikeEvents.add);
        final StreamSubscription<DashEvadeEvent> subDash =
            bus.on<DashEvadeEvent>().listen(dashEvents.add);
        final StreamSubscription<ParrySuccessEvent> subParry =
            bus.on<ParrySuccessEvent>().listen(parryEvents.add);

        final CombatEngineController controller = CombatEngineController(
          song: sunlit,
          eventBus: bus,
          sensoryBridge: bridge,
          initialControlScheme: ControlScheme.twinThumbAction,
          config: const CombatStageConfig(
            stageId: '01_sunlit_glade',
            stageTitle: 'Sunlit Glade',
            enableResonanceDraft: false,
            randomSeed: 777,
          ),
          countdownDurationMs: 300.0,
        );

        expect(controller.currentPhase, equals(CombatPhaseId.countdown));

        // Step across 300ms countdown at 120Hz (8.333ms)
        for (int i = 0; i < 40; i++) {
          controller.tick(8.3333);
        }
        expect(controller.currentPhase, equals(CombatPhaseId.active));

        // On beat 0 start (error ~ 0ms), Beat Strike evaluates PERFECT
        final BeatJudgment strikeJudgment = controller.performStrike();
        expect(strikeJudgment, equals(BeatJudgment.perfect));
        expect(strikeEvents, hasLength(1));
        expect(strikeEvents.first.judgment, equals(BeatJudgment.perfect));
        expect(strikeEvents.first.comboCount, equals(1));
        expect(controller.snapshot.projectiles, isNotEmpty);

        // Step 120 frames (~1.0s) at 120Hz and verify BeatTickEvent stream
        for (int i = 0; i < 120; i++) {
          controller.tick(8.3333);
        }
        expect(beatEvents, isNotEmpty);

        // Inject an imminent TelegraphCue and execute Beat Dash across it
        final double nowSongMs = controller.snapshot.songTimeMs;
        controller.injectTelegraph(
          TelegraphCue(
            id: 'test_dash_telegraph',
            tick: 480,
            impactTimeMs: nowSongMs + 120.0,
            leadTimeMs: 480.0,
            angleRadians: 0.0,
            pitch: 36,
            velocity: 110,
            intensity: 0.9,
            isHeavy: true,
          ),
          origin: const Offset(0.8, 0.0),
        );
        controller.setMoveIntent(const Offset(0.0, -1.0));
        final bool dashed = controller.performDash();
        expect(dashed, isTrue);
        expect(controller.snapshot.player.isInvulnerable, isTrue);
        expect(dashEvents, hasLength(1));
        expect(dashEvents.first.invulnerableMs, greaterThanOrEqualTo(280));

        // Inject an Aegis Bell with shield and an imminent TelegraphCue, then Perfect Parry
        final CombatEnemyEntity shieldedBell = controller.spawnEnemy(
          EnemyArchetype.aegisBell,
          position: const Offset(0.0, -0.25),
        );
        expect(shieldedBell.hasShield, isTrue);

        final double parrySongMs = controller.snapshot.songTimeMs;
        controller.injectTelegraph(
          TelegraphCue(
            id: 'test_parry_telegraph',
            tick: 960,
            impactTimeMs: parrySongMs + 25.0,
            leadTimeMs: 450.0,
            angleRadians: 1.57,
            pitch: 38,
            velocity: 112,
            intensity: 0.95,
            isHeavy: true,
          ),
        );
        final bool parried = controller.performParry();
        expect(parried, isTrue);
        expect(parryEvents, hasLength(1));
        expect(parryEvents.first.reflectedDamage, greaterThan(0));

        // Verify Aegis Bell's Rhythm Shield was shattered by the parry counter
        final CombatEnemyEntity? updatedBell = controller.snapshot.enemies
            .where((CombatEnemyEntity e) => e.id == shieldedBell.id)
            .firstOrNull;
        if (updatedBell != null) {
          expect(updatedBell.hasShield, isFalse);
        }

        await subBeat.cancel();
        await subStrike.cancel();
        await subDash.cancel();
        await subParry.cancel();
        controller.dispose();
        await bus.dispose();
      },
    );

    test('produces identical deterministic state across twin runs on 07_copper_waltz.mid', () {
      final MidiSongData waltz = _loadDiskMidi('07_copper_waltz.mid');

      CombatArenaSnapshot runSimulation() {
        final CombatEngineController ctrl = CombatEngineController(
          song: waltz,
          skipCountdown: true,
          config: const CombatStageConfig(
            stageId: '07_copper_waltz',
            stageTitle: 'Copper Waltz',
            enableResonanceDraft: false,
            randomSeed: 2026,
          ),
        );
        for (int frame = 0; frame < 180; frame++) {
          if (frame == 30) {
            ctrl.setMoveIntent(const Offset(0.6, -0.4));
          }
          if (frame == 60) {
            ctrl.performStrike();
          }
          ctrl.tick(8.3333);
        }
        final CombatArenaSnapshot snap = ctrl.snapshot;
        ctrl.dispose();
        return snap;
      }

      final CombatArenaSnapshot first = runSimulation();
      final CombatArenaSnapshot second = runSimulation();

      expect(second.songTimeMs, closeTo(first.songTimeMs, 1e-6));
      expect(second.player.position, equals(first.player.position));
      expect(second.score, equals(first.score));
      expect(second.enemies.length, equals(first.enemies.length));
    });
  });

  group('5 Regular Enemy Strategies & Multi-Phase Boss MIDI Marker Transitions', () {
    test(
      'verifies AegisBell shield mitigation, SplitPhantom non-recursive split, TempoCharger lunge, and ChordTurret triad fan',
      () {
        final MidiSongData waltz = _loadDiskMidi('07_copper_waltz.mid');
        final EnemyBehaviorRegistry registry = EnemyBehaviorRegistry();

        // 1. AegisBell mitigates non-shieldbreaking hits and shatters on shield-breaking strike
        final CombatEnemyEntity bell = CombatEnemyEntity(
          id: 'bell_1',
          archetype: EnemyArchetype.aegisBell,
          position: const Offset(0.0, -0.4),
          hp: 100,
          maxHp: 100,
          shieldHp: 50,
          maxShieldHp: 50,
        );
        final IEnemyBehaviorStrategy bellStrategy =
            registry.resolve(EnemyArchetype.aegisBell);
        final int mitigatedDmg = bellStrategy.applyIncomingDamage(
          enemy: bell,
          rawDamage: 40,
          breaksShield: false,
        );
        expect(mitigatedDmg, lessThan(40));
        expect(bell.hasShield, isTrue);

        final int breakDmg = bellStrategy.applyIncomingDamage(
          enemy: bell,
          rawDamage: 40,
          breaksShield: true,
        );
        expect(breakDmg, equals(40));
        expect(bell.hasShield, isFalse);

        // 2. SplitPhantom splits into 2 micro-phantoms on parent death, 0 on child death
        final CombatEnemyEntity parentPhantom = CombatEnemyEntity(
          id: 'phantom_parent',
          archetype: EnemyArchetype.splitPhantom,
          position: const Offset(0.2, -0.2),
          hp: 0,
          maxHp: 64,
        );
        int childCounter = 0;
        final EnemyStepContext stepCtx = EnemyStepContext(
          dtMs: 16.0,
          elapsedSec: 1.0,
          beatPhase: 0.1,
          bpm: 120.0,
          isDownbeatWindow: true,
          playerPosition: Offset.zero,
          difficultyMultiplier: 1.0,
          chillSlowRatio: 0.0,
          nextProjectileId: () => 'orb_${++childCounter}',
          nextChildEnemyId: () => 'phantom_child_${++childCounter}',
        );
        final IEnemyBehaviorStrategy splitStrategy =
            registry.resolve(EnemyArchetype.splitPhantom);
        final List<CombatEnemyEntity> children = splitStrategy.onDefeated(
          defeated: parentPhantom,
          context: stepCtx,
        );
        expect(children, hasLength(2));
        expect(children.first.isSplitChild, isTrue);

        children.first.hp = 0;
        final List<CombatEnemyEntity> grandChildren = splitStrategy.onDefeated(
          defeated: children.first,
          context: stepCtx,
        );
        expect(grandChildren, isEmpty);

        // 3. ChordTurret fires 3-orb triad chord burst when cooldown expires
        final CombatEnemyEntity turret = CombatEnemyEntity(
          id: 'turret_1',
          archetype: EnemyArchetype.chordTurret,
          position: const Offset(0.0, -0.68),
          hp: 68,
          maxHp: 68,
          intentCooldownMs: 5.0,
        );
        registry
            .resolve(EnemyArchetype.chordTurret)
            .updateEnemy(enemy: turret, context: stepCtx);
        expect(stepCtx.spawnedProjectiles.length, equals(3));

        // 4. TempoCharger locks charge vector during windup then dashes
        final CombatEnemyEntity charger = CombatEnemyEntity(
          id: 'charger_1',
          archetype: EnemyArchetype.tempoCharger,
          position: const Offset(0.0, -0.6),
          hp: 78,
          maxHp: 78,
          intentCooldownMs: 4.0,
        );
        final IEnemyBehaviorStrategy chargerStrategy =
            registry.resolve(EnemyArchetype.tempoCharger);
        chargerStrategy.updateEnemy(enemy: charger, context: stepCtx);
        expect(charger.chargeWindupMs, greaterThan(0.0));
        expect(charger.lockedChargeVector.distance, closeTo(1.0, 1e-3));

        // Run controller with all 5 regular archetypes
        final CombatEngineController ctrl = CombatEngineController(
          song: waltz,
          skipCountdown: true,
          config: const CombatStageConfig(
            enableResonanceDraft: false,
            allowedRegularArchetypes: EnemyArchetype.regularArchetypes,
          ),
        );
        for (final EnemyArchetype type in EnemyArchetype.regularArchetypes) {
          ctrl.spawnEnemy(type);
        }
        for (int i = 0; i < 60; i++) {
          ctrl.tick(16.6667);
        }
        expect(ctrl.snapshot.enemies, isNotEmpty);
        ctrl.dispose();
      },
    );

    test(
      'transitions Silent Maestro across PHASE_1 -> PHASE_2 -> OVERDRIVE on 20_boss_silent_maestro.mid',
      () async {
        final MidiSongData maestroSong =
            _loadDiskMidi('20_boss_silent_maestro.mid');
        final StreamDomainEventBus bus = StreamDomainEventBus();
        final List<BossPhaseShiftEvent> phaseEvents = <BossPhaseShiftEvent>[];
        final StreamSubscription<BossPhaseShiftEvent> sub =
            bus.on<BossPhaseShiftEvent>().listen(phaseEvents.add);

        final CombatEngineController controller = CombatEngineController(
          song: maestroSong,
          eventBus: bus,
          skipCountdown: true,
          initialControlScheme: ControlScheme.twinThumbAction,
          config: const CombatStageConfig(
            stageId: '20_boss_silent_maestro',
            stageTitle: 'Silent Maestro',
            actNumber: 4,
            bossArchetype: EnemyArchetype.silentMaestro,
            allowedRegularArchetypes: <EnemyArchetype>[],
            enableResonanceDraft: false,
            companion: CombatCompanionLoadout(
              level: 20,
              evolutionTier: KinEvolutionTier.ascended,
              baseMaxHp: 9999,
            ),
          ),
        );

        expect(controller.snapshot.activeBoss, isNotNull);
        expect(controller.snapshot.activeBoss!.phaseIndex, equals(1));

        // Advance past the entire song timeline so PHASE_2 and OVERDRIVE markers fire
        final double totalMs = controller.choreography.totalDurationMs;
        double advanced = 0.0;
        while (advanced < totalMs * 0.92) {
          controller.tick(16.6667);
          advanced += 16.6667;
        }

        final List<String> labels =
            phaseEvents.map((BossPhaseShiftEvent e) => e.phaseLabel).toList();
        expect(labels, containsAllInOrder(<String>['PHASE_2', 'OVERDRIVE']));
        expect(controller.snapshot.activeBoss!.phaseIndex, equals(3));
        expect(controller.snapshot.activeBoss!.phaseLabel, equals('OVERDRIVE'));
        expect(controller.snapshot.overdriveIntensity, closeTo(1.0, 1e-3));
        expect(
          controller.phaseMachine.transitionHistory,
          contains(CombatPhaseId.bossShift.stateKey),
        );

        await sub.cancel();
        controller.dispose();
        await bus.dispose();
      },
    );
  });

  group('In-Run 3-Card Resonance Draft & 4 Companion Synergy Bursts', () {
    test(
      'pauses at 35% and 70% milestones for 3-Card Resonance Draft and stacks modifiers',
      () {
        expect(ResonanceCardCatalog.allCards, hasLength(12));

        final MidiSongData sunlit = _loadDiskMidi('01_sunlit_glade.mid');
        final CombatEngineController controller = CombatEngineController(
          song: sunlit,
          skipCountdown: true,
          config: const CombatStageConfig(
            enableResonanceDraft: true,
            draftMilestones: <double>[0.35, 0.70],
            companion: CombatCompanionLoadout(baseMaxHp: 5000),
          ),
        );

        // Advance until first 35% milestone pauses the engine
        int guard = 0;
        while (controller.currentPhase != CombatPhaseId.draftPause &&
            guard < 5000) {
          controller.tick(16.6667);
          guard += 1;
        }
        expect(controller.currentPhase, equals(CombatPhaseId.draftPause));
        expect(controller.snapshot.draftChoices, hasLength(3));

        // Verify all 3 drawn cards are distinct and simulation freezes while in draftPause
        final Set<String> distinctIds = controller.snapshot.draftChoices
            .map((ResonanceCard c) => c.id)
            .toSet();
        expect(distinctIds, hasLength(3));

        final double pausedSongMs = controller.snapshot.songTimeMs;
        controller.tick(100.0);
        expect(controller.snapshot.songTimeMs, equals(pausedSongMs));

        // Apply Twin Strings explicitly to verify deterministic modifier stacking
        final ResonanceCard twinStrings =
            ResonanceCardCatalog.findById('twin_strings');
        expect(controller.selectResonanceCard(twinStrings), isTrue);
        expect(controller.currentPhase, equals(CombatPhaseId.active));
        expect(controller.activeModifiers.projectileCount, equals(2));
        expect(controller.snapshot.draftedCards, contains(twinStrings));

        // Continue until second 70% milestone triggers
        guard = 0;
        while (controller.currentPhase != CombatPhaseId.draftPause &&
            guard < 5000) {
          controller.tick(16.6667);
          guard += 1;
        }
        expect(controller.currentPhase, equals(CombatPhaseId.draftPause));
        expect(controller.selectDraftCard(1), isTrue);
        expect(controller.snapshot.draftedCards, hasLength(2));

        controller.dispose();
      },
    );

    test(
      'executes all 4 Kin ISynergyBurstStrategy ultimates (manual & Auto-Fever)',
      () {
        final MidiSongData sunlit = _loadDiskMidi('01_sunlit_glade.mid');

        // 1. Lyra: Solar Crescendo slashes all active enemies
        final CombatEngineController lyraCtrl = CombatEngineController(
          song: sunlit,
          skipCountdown: true,
          config: const CombatStageConfig(
            enableResonanceDraft: false,
            companion: CombatCompanionLoadout(species: KinSpecies.lyra, level: 10),
          ),
        );
        lyraCtrl.fillSynergyGauge(1.0);
        final SynergyBurstOutcome? lyraOut = lyraCtrl.triggerSynergyBurst();
        expect(lyraOut, isNotNull);
        expect(lyraOut!.skillName, equals('Solar Crescendo'));
        expect(lyraOut.totalDamageDealt, greaterThan(0));
        lyraCtrl.dispose();

        // 2. Taiko: Ember Quake shatters AegisBell Rhythm Shield and knocks back
        final CombatEngineController taikoCtrl = CombatEngineController(
          song: sunlit,
          skipCountdown: true,
          config: const CombatStageConfig(
            enableResonanceDraft: false,
            allowedRegularArchetypes: <EnemyArchetype>[],
            companion: CombatCompanionLoadout(species: KinSpecies.taiko, level: 10),
          ),
        );
        final CombatEnemyEntity bell = taikoCtrl.spawnEnemy(
          EnemyArchetype.aegisBell,
          position: const Offset(0.0, -0.20),
        );
        expect(bell.hasShield, isTrue);
        taikoCtrl.fillSynergyGauge(1.0);
        final SynergyBurstOutcome? taikoOut = taikoCtrl.triggerSynergyBurst();
        expect(taikoOut, isNotNull);
        expect(taikoOut!.skillName, equals('Ember Quake'));
        expect(taikoOut.shieldsBroken, greaterThanOrEqualTo(1));
        taikoCtrl.dispose();

        // 3. Vesper: Tide Sanctuary heals HP, cleanses enemy projectiles, and freezes enemies
        final CombatEngineController vesperCtrl = CombatEngineController(
          song: sunlit,
          skipCountdown: true,
          config: const CombatStageConfig(
            enableResonanceDraft: false,
            bossArchetype: EnemyArchetype.clockworkBell,
            allowedRegularArchetypes: <EnemyArchetype>[],
            companion: CombatCompanionLoadout(species: KinSpecies.vesper, level: 12),
          ),
        );
        // Step so boss spawns hostile projectiles
        for (int i = 0; i < 100; i++) {
          vesperCtrl.tick(16.6667);
        }
        vesperCtrl.fillSynergyGauge(1.0);
        final SynergyBurstOutcome? vesperOut = vesperCtrl.triggerSynergyBurst();
        expect(vesperOut, isNotNull);
        expect(vesperOut!.skillName, equals('Tide Sanctuary'));
        expect(vesperOut.frozenEnemies, greaterThanOrEqualTo(1));
        expect(
          vesperCtrl.snapshot.projectiles
              .where((CombatProjectile p) => !p.fromPlayer),
          isEmpty,
        );
        expect(vesperCtrl.snapshot.activeBoss!.isFrozen, isTrue);
        vesperCtrl.dispose();

        // 4. Chime with Auto-Fever (`autoSynergy: true`): automatically fires 8 homing bolts at full gauge
        final CombatEngineController chimeCtrl = CombatEngineController(
          song: sunlit,
          skipCountdown: true,
          config: const CombatStageConfig(
            enableResonanceDraft: false,
            bossArchetype: EnemyArchetype.briarMetronome,
            allowedRegularArchetypes: <EnemyArchetype>[],
            companion: CombatCompanionLoadout(
              species: KinSpecies.chime,
              level: 15,
              autoSynergy: true,
            ),
          ),
        );
        expect(chimeCtrl.snapshot.synergyBurstCount, equals(0));
        chimeCtrl.fillSynergyGauge(1.0);
        // Auto-Fever immediately consumed gauge and launched 8 homing starlight bolts
        expect(chimeCtrl.snapshot.synergyBurstCount, equals(1));
        expect(chimeCtrl.snapshot.player.synergyGauge, closeTo(0.0, 1e-5));
        final int homingCount = chimeCtrl.snapshot.projectiles
            .where((CombatProjectile p) => p.fromPlayer && p.homing)
            .length;
        expect(homingCount, equals(ChimeAstralBarrageStrategy.barrageBoltCount));
        chimeCtrl.dispose();
      },
    );
  });

  group('Guided Trial Hook & CombatScreen Dual-Theme / Dual-Scheme Widget Tests', () {
    test('shows gentle hesitation gesture hint after threshold and fires onGuidedGoalReached', () {
      final MidiSongData duetSong = _loadDiskMidi('00d_hatching_duet.mid');
      int goalCallbacks = 0;

      final CombatEngineController ctrl = CombatEngineController(
        song: duetSong,
        skipCountdown: true,
        initialControlScheme: ControlScheme.twinThumbAction,
        onGuidedGoalReached: () => goalCallbacks++,
        config: const CombatStageConfig(
          enableResonanceDraft: false,
          hesitationThresholdSec: 2.0,
          guidedTrialGoal: GuidedTrialGoal(
            targetStrikes: 2,
            targetDashes: 1,
          ),
        ),
      );

      expect(ctrl.snapshot.activeGestureHint, equals(GuidedGestureHintType.none));
      // Advance 2.2s with zero player input -> breathing strike gesture hint appears
      for (int i = 0; i < 140; i++) {
        ctrl.tick(16.0);
      }
      expect(
        ctrl.snapshot.activeGestureHint,
        equals(GuidedGestureHintType.tapBeatStrike),
      );

      // Immediate player action hides the gesture hint
      ctrl.performStrike();
      expect(ctrl.snapshot.activeGestureHint, equals(GuidedGestureHintType.none));

      ctrl.performStrike();
      ctrl.performDash();
      expect(ctrl.snapshot.guidedGoalCompleted, isTrue);
      expect(goalCallbacks, equals(1));
      ctrl.dispose();
    });

    testWidgets(
      'renders CombatScreen without overflow on iPhone (390x844) & iPad (820x1180) across One-Thumb/Twin-Thumb and Dark/Light themes',
      (WidgetTester tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final MidiSongData sunlit = _loadDiskMidi('01_sunlit_glade.mid');
        final KinThemeData darkTheme =
            const TwilightConservatoryFactory().buildTheme();
        final KinThemeData lightTheme =
            const SunlitMeadowFactory().buildTheme();

        // 1. iPhone 390x844 · Dark Theme · Twin-Thumb Action + preview simulation hook
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(390.0, 844.0);

        await tester.pumpWidget(
          _wrapCombatTestApp(
            theme: darkTheme,
            child: CombatScreen(
              song: sunlit,
              controlScheme: ControlScheme.twinThumbAction,
              autoSimulatePreviewMs: 1200.0,
              enableTicker: false,
              loadShaderAsset: false,
              config: const CombatStageConfig(
                stageTitle: 'Sunlit Glade',
                bossArchetype: EnemyArchetype.briarMetronome,
                enableResonanceDraft: false,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        // Verify all action buttons meet >= 48x48dp touch target floor
        for (final String label in const <String>[
          'STRIKE',
          'DASH',
          'PARRY',
          'BURST',
          'AUTO OFF',
        ]) {
          final Finder btn = find.text(label);
          expect(btn, findsOneWidget);
          final Finder orb = find.ancestor(
            of: btn,
            matching: find.byType(CombatActionOrbButton),
          );
          final Size orbSize = tester.getSize(orb);
          expect(orbSize.width, greaterThanOrEqualTo(48.0));
          expect(orbSize.height, greaterThanOrEqualTo(48.0));
        }

        // Trigger combat actions & pause overlay interactions
        await tester.tap(find.text('STRIKE'));
        await tester.pump();
        await tester.tap(find.text('DASH'));
        await tester.pump();
        await tester.tap(find.text('AUTO OFF'));
        await tester.pump();
        expect(find.text('AUTO ON'), findsOneWidget);

        await tester.tap(find.bySemanticsLabel('Pause Combat'));
        await tester.pump();
        expect(find.text('COMBAT PAUSED'), findsOneWidget);
        await tester.tap(find.text('Resume Stage'));
        await tester.pump();
        expect(find.text('COMBAT PAUSED'), findsNothing);
        expect(tester.takeException(), isNull);

        // 2. iPad 820x1180 · Light Theme · One-Thumb Hybrid + 3-Card Resonance Draft Overlay
        tester.view.physicalSize = const Size(820.0, 1180.0);
        final CombatEngineController draftController = CombatEngineController(
          song: sunlit,
          skipCountdown: true,
          initialControlScheme: ControlScheme.oneThumbHybrid,
          config: const CombatStageConfig(
            stageTitle: 'Sunlit Glade Tablet',
            draftMilestones: <double>[0.10],
            companion: CombatCompanionLoadout(
              species: KinSpecies.vesper,
              evolutionTier: KinEvolutionTier.resonant,
              baseMaxHp: 2000,
            ),
          ),
        );
        while (draftController.currentPhase != CombatPhaseId.draftPause) {
          draftController.tick(16.6667);
        }

        await tester.pumpWidget(
          _wrapCombatTestApp(
            theme: lightTheme,
            child: CombatScreen(
              controller: draftController,
              enableTicker: false,
              loadShaderAsset: false,
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('CHOOSE A RESONANCE CARD'), findsOneWidget);

        // Select the first Resonance Card via 'Attune' button
        await tester.tap(find.text('Attune').first);
        await tester.pump();
        expect(draftController.currentPhase, equals(CombatPhaseId.active));
        expect(find.text('CHOOSE A RESONANCE CARD'), findsNothing);
        expect(tester.takeException(), isNull);

        draftController.dispose();
        expect(CombatFeatureManifest.describe()['resonanceCardCount'], equals(12));
      },
    );
  });

  group('Gauntlet Critic #2 Regressions (Loop Auto-Strike, Lethal Strike Score, Point-Blank Beam, Tide Set)', () {
    test(
      'keeps One-Thumb Hybrid auto-strike active and retains OVERDRIVE phase label after Boss MIDI loop wrap (Loop 0 -> Loop 1)',
      () {
        final MidiSongData maestroSong =
            _loadDiskMidi('20_boss_silent_maestro.mid');
        final CombatEngineController controller = CombatEngineController(
          song: maestroSong,
          skipCountdown: true,
          initialControlScheme: ControlScheme.oneThumbHybrid,
          config: const CombatStageConfig(
            stageId: '20_boss_loop_regression',
            stageTitle: 'Silent Maestro Loop',
            bossArchetype: EnemyArchetype.silentMaestro,
            allowedRegularArchetypes: <EnemyArchetype>[],
            enableResonanceDraft: false,
            difficultyMultiplier: 50.0,
            companion: CombatCompanionLoadout(
              baseMaxHp: 99999,
              baseAttack: 8,
            ),
          ),
        );

        // Advance until playback wraps from Loop 0 into Loop 1
        int safetySteps = 0;
        while (controller.playbackController.loopCount < 1 &&
            safetySteps < 20000) {
          controller.tick(16.6667);
          safetySteps += 1;
        }
        expect(controller.playbackController.loopCount, equals(1));
        expect(controller.snapshot.phaseBannerText, equals('OVERDRIVE'));
        expect(controller.snapshot.activeBoss!.phaseLabel, equals('OVERDRIVE'));

        final int strikesAtLoopWrap = controller.snapshot.strikeCount;
        expect(strikesAtLoopWrap, greaterThan(0));

        // Step 2.5 seconds inside Loop 1 with stationary player (One-Thumb Hybrid)
        for (int i = 0; i < 150; i++) {
          controller.tick(16.6667);
        }

        expect(
          controller.snapshot.strikeCount,
          greaterThan(strikesAtLoopWrap),
          reason: 'One-Thumb Auto-Strike must continue firing after loopCount wraps',
        );
        expect(controller.snapshot.phaseBannerText, equals('OVERDRIVE'));
        controller.dispose();
      },
    );

    test(
      'reaps Boss scoreValue and enemiesDefeated when killed directly by performStrike() and heals on 4th Perfect via performParry()',
      () {
        final MidiSongData sunlit = _loadDiskMidi('01_sunlit_glade.mid');
        final CombatEngineController lethalCtrl = CombatEngineController(
          song: sunlit,
          skipCountdown: true,
          initialControlScheme: ControlScheme.twinThumbAction,
          config: const CombatStageConfig(
            stageId: 'boss_lethal_strike',
            bossArchetype: EnemyArchetype.briarMetronome,
            allowedRegularArchetypes: <EnemyArchetype>[],
            enableResonanceDraft: false,
            companion: CombatCompanionLoadout(
              level: 20,
              evolutionTier: KinEvolutionTier.ascended,
              baseAttack: 2500,
            ),
          ),
        );

        // Walk player within melee reach of Briar Metronome at (0.0, -0.44)
        lethalCtrl.setMoveIntent(const Offset(0.0, -1.0));
        for (int i = 0; i < 30; i++) {
          lethalCtrl.tick(16.0);
        }
        lethalCtrl.setMoveIntent(Offset.zero);

        lethalCtrl.performStrike(aimDirection: const Offset(0.0, -1.0));
        expect(lethalCtrl.currentPhase, equals(CombatPhaseId.victory));
        expect(lethalCtrl.snapshot.resultSummary, isNotNull);
        expect(lethalCtrl.snapshot.resultSummary!.victory, isTrue);
        expect(lethalCtrl.snapshot.resultSummary!.enemiesDefeated, equals(1));
        expect(
          lethalCtrl.snapshot.resultSummary!.score,
          greaterThanOrEqualTo(EnemyArchetype.briarMetronome.scoreValue),
        );
        lethalCtrl.dispose();

        // Verify Perfect Parry contributes to and triggers Perfect Mend (every 4th Perfect)
        final CombatEngineController mendCtrl = CombatEngineController(
          song: sunlit,
          skipCountdown: true,
          initialControlScheme: ControlScheme.twinThumbAction,
          config: const CombatStageConfig(
            draftMilestones: <double>[0.01],
            allowedRegularArchetypes: <EnemyArchetype>[],
            companion: CombatCompanionLoadout(baseMaxHp: 200),
          ),
        );
        while (mendCtrl.currentPhase != CombatPhaseId.draftPause) {
          mendCtrl.tick(16.0);
        }
        mendCtrl.selectResonanceCard(
          ResonanceCardCatalog.findById('perfect_mend'),
        );

        // Spawn an enemy orb to damage player first so HP is below maxHp
        mendCtrl.spawnEnemy(
          EnemyArchetype.tempoCharger,
          position: mendCtrl.snapshot.player.position,
        );
        mendCtrl.tick(16.0);
        final int damagedHp = mendCtrl.snapshot.player.hp;
        expect(damagedHp, lessThan(mendCtrl.snapshot.player.maxHp));

        // Align near exact beat point so 3 Strikes + 1 Parry reach 4th Perfect
        while ((mendCtrl.playbackController.currentBeatSnapshot
                        ?.nearestBeatErrorMs ??
                    0.0)
                .abs() >
            12.0) {
          mendCtrl.tick(4.0);
        }
        expect(mendCtrl.performStrike(), equals(BeatJudgment.perfect));
        expect(mendCtrl.performStrike(), equals(BeatJudgment.perfect));
        expect(mendCtrl.performStrike(), equals(BeatJudgment.perfect));

        final double songNow = mendCtrl.snapshot.songTimeMs;
        mendCtrl.injectTelegraph(
          TelegraphCue(
            id: 'mend_parry_cue',
            tick: 960,
            impactTimeMs: songNow + 10.0,
            leadTimeMs: 420.0,
            angleRadians: 1.57,
            pitch: 36,
            velocity: 108,
            intensity: 0.9,
            isHeavy: true,
          ),
        );
        expect(mendCtrl.performParry(), isTrue);
        expect(mendCtrl.snapshot.player.hp, equals(damagedHp + 10));
        mendCtrl.dispose();
      },
    );

    test(
      'aligns through-arena telegraph beam collision and dash crossing when player stands point-blank (< 0.08) to Boss',
      () {
        final MidiSongData sunlit = _loadDiskMidi('01_sunlit_glade.mid');
        final MidiSongData noAmbientTelegraphSong = MidiSongData(
          format: sunlit.format,
          ticksPerQuarterNote: sunlit.ticksPerQuarterNote,
          title: sunlit.title,
          totalTicks: sunlit.totalTicks,
          tracks: sunlit.tracks,
          notes: sunlit.notes.where((MidiNote n) => n.channel == 0).toList(),
          tempoEvents: sunlit.tempoEvents,
          timeSignatures: sunlit.timeSignatures,
          markers: sunlit.markers,
          programChanges: sunlit.programChanges,
        );
        final CombatEngineController ctrl = CombatEngineController(
          song: noAmbientTelegraphSong,
          skipCountdown: true,
          initialControlScheme: ControlScheme.twinThumbAction,
          config: const CombatStageConfig(
            enableResonanceDraft: false,
            allowedRegularArchetypes: <EnemyArchetype>[],
            companion: CombatCompanionLoadout(baseMaxHp: 500),
          ),
        );

        // Move player to (0.0, -0.39), within 0.05 (< 0.08) of Boss origin (0.0, -0.44)
        ctrl.setMoveIntent(const Offset(0.0, -1.0));
        for (int i = 0; i < 32; i++) {
          ctrl.tick(16.0);
        }
        ctrl.setMoveIntent(Offset.zero);
        const Offset bossOrigin = Offset(0.0, -0.44);
        expect(
          (ctrl.snapshot.player.position - bossOrigin).distance,
          lessThan(0.08),
        );

        // 1. Inject point-blank telegraph aiming down (+Y), then walk down along ray and Dash across it
        final double t1 = ctrl.snapshot.songTimeMs;
        final ActiveTelegraph dashBeam = ctrl.injectTelegraph(
          TelegraphCue(
            id: 'point_blank_dash_beam',
            tick: 480,
            impactTimeMs: t1 + 500.0,
            leadTimeMs: 600.0,
            angleRadians: 1.570796,
            pitch: 36,
            velocity: 110,
            intensity: 0.9,
            isHeavy: true,
          ),
          origin: bossOrigin,
        );
        expect((dashBeam.beamEndPoint - bossOrigin).distance, closeTo(2.0, 1e-3));

        // Walk to (+0.15, +0.05) — far past targetPoint (-0.39) — then dash left (-X) across x=0 beam
        ctrl.setMoveIntent(const Offset(0.35, 1.0));
        for (int i = 0; i < 28; i++) {
          ctrl.tick(16.0);
        }
        ctrl.setMoveIntent(Offset.zero);
        expect(ctrl.performDash(direction: const Offset(-1.0, 0.0)), isTrue);
        expect(dashBeam.evadedByDash, isTrue);

        // Wait for i-frames to expire, walk near boss again (< 0.08), inject beam, and walk down ray to verify hit
        for (int i = 0; i < 50; i++) {
          ctrl.tick(16.0);
        }
        // Position player back close to bossOrigin
        while ((ctrl.snapshot.player.position - const Offset(0.0, -0.39)).distance >
            0.03) {
          final Offset dir =
              const Offset(0.0, -0.39) - ctrl.snapshot.player.position;
          ctrl.setMoveIntent(dir / dir.distance);
          ctrl.tick(16.0);
        }
        ctrl.setMoveIntent(Offset.zero);
        expect(
          (ctrl.snapshot.player.position - bossOrigin).distance,
          lessThan(0.08),
        );

        final double t2 = ctrl.snapshot.songTimeMs;
        final ActiveTelegraph hitBeam = ctrl.injectTelegraph(
          TelegraphCue(
            id: 'point_blank_hit_beam',
            tick: 960,
            impactTimeMs: t2 + 560.0,
            leadTimeMs: 640.0,
            angleRadians: 1.570796,
            pitch: 36,
            velocity: 112,
            intensity: 0.95,
            isHeavy: true,
          ),
          origin: bossOrigin,
        );

        // Walk along the actual extended beam ray past targetPoint (~0.05 -> >0.20 from Boss)
        ctrl.setMoveIntent(hitBeam.beamDirection);
        for (int i = 0; i < 18; i++) {
          ctrl.tick(16.0);
        }
        ctrl.setMoveIntent(Offset.zero);
        expect(
          (ctrl.snapshot.player.position - bossOrigin).distance,
          greaterThan(0.20),
        );
        final int poolBefore =
            ctrl.snapshot.player.hp + ctrl.snapshot.player.shield;

        // Advance past i-frame decay (>380ms) and impactTimeMs (560ms) -> extended 2.0-length beam hits player
        for (int i = 0; i < 24; i++) {
          ctrl.tick(16.0);
        }
        expect(hitBeam.impactResolved, isTrue);
        expect(
          ctrl.snapshot.player.hp + ctrl.snapshot.player.shield,
          lessThan(poolBefore),
        );
        ctrl.dispose();
      },
    );

    test(
      'applies case-insensitive tide_2 and tide_4 set synergies in CombatRunModifiers.fromLoadout and player initial shield',
      () {
        const CombatCompanionLoadout tide2Loadout = CombatCompanionLoadout(
          shieldBonus: 10,
          activeSetSynergies: <String>['TIDE_2'],
        );
        final CombatRunModifiers mods2 =
            CombatRunModifiers.fromLoadout(tide2Loadout);
        expect(mods2.startingShieldBonus, equals(24));
        expect(mods2.timingWindowBonusMs, closeTo(16.0, 1e-5));

        const CombatCompanionLoadout tide4Loadout = CombatCompanionLoadout(
          shieldBonus: 10,
          activeSetSynergies: <String>[
            'Tide 2pc: +24 Max Shield & +16ms Parry Window',
            'tide_4',
          ],
        );
        final CombatRunModifiers mods4 =
            CombatRunModifiers.fromLoadout(tide4Loadout);
        expect(mods4.startingShieldBonus, equals(72));
        expect(mods4.timingWindowBonusMs, closeTo(16.0, 1e-5));
        expect(mods4.dashCooldownReductionRatio, closeTo(0.08, 1e-5));

        final MidiSongData sunlit = _loadDiskMidi('01_sunlit_glade.mid');
        final CombatEngineController ctrl = CombatEngineController(
          song: sunlit,
          skipCountdown: true,
          config: const CombatStageConfig(
            companion: tide4Loadout,
            enableResonanceDraft: false,
          ),
        );
        expect(ctrl.snapshot.player.shield, equals(82));
        expect(ctrl.snapshot.player.maxShield, greaterThanOrEqualTo(192));
        ctrl.dispose();
      },
    );

    test(
      'triggers Perfect Mend on 4th PERFECT Dash, guards post-Auto-Fever/telegraph terminal state, and preserves Boss banner across pause',
      () {
        final MidiSongData sunlit = _loadDiskMidi('01_sunlit_glade.mid');
        final MidiSongData noAmbientSong = MidiSongData(
          format: sunlit.format,
          ticksPerQuarterNote: sunlit.ticksPerQuarterNote,
          title: sunlit.title,
          totalTicks: sunlit.totalTicks,
          tracks: sunlit.tracks,
          notes: sunlit.notes.where((MidiNote n) => n.channel == 0).toList(),
          tempoEvents: sunlit.tempoEvents,
          timeSignatures: sunlit.timeSignatures,
          markers: sunlit.markers,
          programChanges: sunlit.programChanges,
        );

        // 1. 4th PERFECT on performDash() triggers Perfect Mend + Auto-Fever dash stops post-terminal events
        final StreamDomainEventBus bus = StreamDomainEventBus();
        final List<DashEvadeEvent> dashEvents = <DashEvadeEvent>[];
        final StreamSubscription<DashEvadeEvent> sub =
            bus.on<DashEvadeEvent>().listen(dashEvents.add);
        addTearDown(sub.cancel);
        addTearDown(bus.dispose);

        final CombatEngineController dashCtrl = CombatEngineController(
          song: noAmbientSong,
          eventBus: bus,
          skipCountdown: true,
          initialControlScheme: ControlScheme.twinThumbAction,
          config: const CombatStageConfig(
            draftMilestones: <double>[0.01],
            allowedRegularArchetypes: <EnemyArchetype>[],
            companion: CombatCompanionLoadout(baseMaxHp: 200),
          ),
        );
        while (dashCtrl.currentPhase != CombatPhaseId.draftPause) {
          dashCtrl.tick(16.0);
        }
        dashCtrl.selectResonanceCard(
          ResonanceCardCatalog.findById('perfect_mend'),
        );
        dashCtrl.spawnEnemy(
          EnemyArchetype.tempoCharger,
          position: dashCtrl.snapshot.player.position,
        );
        dashCtrl.tick(16.0);
        final int damagedHp = dashCtrl.snapshot.player.hp;
        expect(damagedHp, lessThan(200));

        while ((dashCtrl.playbackController.currentBeatSnapshot
                        ?.nearestBeatErrorMs ??
                    0.0)
                .abs() >
            12.0) {
          dashCtrl.tick(4.0);
        }
        expect(dashCtrl.performStrike(), equals(BeatJudgment.perfect));
        expect(dashCtrl.performStrike(), equals(BeatJudgment.perfect));
        expect(dashCtrl.performStrike(), equals(BeatJudgment.perfect));
        expect(dashCtrl.performDash(), isTrue);
        expect(dashCtrl.snapshot.comboCount, equals(4));
        expect(dashCtrl.snapshot.lastJudgment, equals(BeatJudgment.perfect));
        expect(dashCtrl.snapshot.player.hp, equals(damagedHp + 10));
        dashCtrl.dispose();

        // 1b. Auto-Fever Dash killing the auto-spawned Boss stops post-terminal events
        final CombatEngineController autoFeverDashCtrl = CombatEngineController(
          song: noAmbientSong,
          eventBus: bus,
          skipCountdown: true,
          initialControlScheme: ControlScheme.twinThumbAction,
          config: const CombatStageConfig(
            bossArchetype: EnemyArchetype.briarMetronome,
            enableResonanceDraft: false,
            allowedRegularArchetypes: <EnemyArchetype>[],
            companion: CombatCompanionLoadout(
              baseAttack: 2500,
              autoSynergy: true,
            ),
          ),
        );
        autoFeverDashCtrl.fillSynergyGauge(0.95);
        dashEvents.clear();
        expect(autoFeverDashCtrl.currentPhase, equals(CombatPhaseId.active));
        expect(autoFeverDashCtrl.performDash(), isTrue);
        expect(autoFeverDashCtrl.currentPhase, equals(CombatPhaseId.victory));
        expect(dashEvents, isEmpty);
        autoFeverDashCtrl.dispose();

        // 2. Boss OVERDRIVE banner survives pauseCombat -> resumeCombat
        final MidiSongData maestro = _loadDiskMidi('20_boss_silent_maestro.mid');
        final CombatEngineController bossCtrl = CombatEngineController(
          song: maestro,
          skipCountdown: true,
          initialControlScheme: ControlScheme.twinThumbAction,
          config: const CombatStageConfig(
            bossArchetype: EnemyArchetype.silentMaestro,
            enableResonanceDraft: false,
            companion: CombatCompanionLoadout(baseMaxHp: 2000),
          ),
        );
        int guard = 0;
        while (!bossCtrl.snapshot.phaseBannerText
                .toUpperCase()
                .contains('OVERDRIVE') &&
            guard < 6000) {
          bossCtrl.tick(16.0);
          guard++;
        }
        expect(
          bossCtrl.snapshot.phaseBannerText.toUpperCase(),
          contains('OVERDRIVE'),
        );
        bossCtrl.pauseCombat();
        expect(bossCtrl.currentPhase, equals(CombatPhaseId.paused));
        bossCtrl.resumeCombat();
        expect(
          bossCtrl.snapshot.phaseBannerText.toUpperCase(),
          contains('OVERDRIVE'),
        );
        bossCtrl.dispose();

        // 3. selectResonanceCard preserves Boss PHASE 2 / OVERDRIVE banner
        final CombatEngineController draftBannerCtrl = CombatEngineController(
          song: maestro,
          skipCountdown: true,
          initialControlScheme: ControlScheme.twinThumbAction,
          config: const CombatStageConfig(
            bossArchetype: EnemyArchetype.silentMaestro,
            draftMilestones: <double>[0.45],
            companion: CombatCompanionLoadout(baseMaxHp: 2000),
          ),
        );
        int draftGuard = 0;
        while (draftBannerCtrl.currentPhase != CombatPhaseId.draftPause &&
            draftGuard < 6000) {
          draftBannerCtrl.tick(16.0);
          draftGuard++;
        }
        expect(draftBannerCtrl.currentPhase, equals(CombatPhaseId.draftPause));
        expect(
          draftBannerCtrl.selectResonanceCard(
            draftBannerCtrl.snapshot.draftChoices.first,
          ),
          isTrue,
        );
        expect(
          draftBannerCtrl.snapshot.phaseBannerText.toUpperCase(),
          anyOf(contains('PHASE'), contains('OVERDRIVE')),
        );
        draftBannerCtrl.dispose();

        // 4. Fatal telegraph genuinely stops intra-step execution inside _stepArena
        final CombatEngineController lethalCtrl = CombatEngineController(
          song: noAmbientSong,
          skipCountdown: true,
          config: const CombatStageConfig(
            enableResonanceDraft: true,
            draftMilestones: <double>[0.0001],
            allowedRegularArchetypes: <EnemyArchetype>[
              EnemyArchetype.tempoCharger,
            ],
            companion: CombatCompanionLoadout(baseMaxHp: 10),
          ),
        );
        final CombatEnemyEntity charger = lethalCtrl.spawnEnemy(
          EnemyArchetype.tempoCharger,
          position: const Offset(0.55, 0.55),
        );
        final Offset enemyStartPos = charger.position;
        final double t0 = lethalCtrl.snapshot.songTimeMs;
        lethalCtrl.injectTelegraph(
          TelegraphCue(
            id: 'lethal_step_stop',
            tick: 240,
            impactTimeMs: t0 + 5.0,
            leadTimeMs: 300.0,
            angleRadians: 0.0,
            pitch: 36,
            velocity: 120,
            intensity: 1.0,
            isHeavy: true,
          ),
          origin: const Offset(0.5, 0.0),
        );
        // Second simultaneous telegraph must not emit a duplicate popup after player dies
        lethalCtrl.injectTelegraph(
          TelegraphCue(
            id: 'lethal_step_stop_2',
            tick: 241,
            impactTimeMs: t0 + 5.0,
            leadTimeMs: 300.0,
            angleRadians: 1.57,
            pitch: 38,
            velocity: 120,
            intensity: 1.0,
            isHeavy: true,
          ),
          origin: const Offset(0.0, 0.5),
        );
        lethalCtrl.tick(8.0);
        expect(lethalCtrl.currentPhase, equals(CombatPhaseId.defeat));
        expect(lethalCtrl.snapshot.resultSummary?.victory, isFalse);
        expect(lethalCtrl.snapshot.popups, hasLength(1));
        // _stepEnemies & _checkDraftMilestones did NOT run after fatal telegraph in _syncTelegraphCues
        expect(charger.position, equals(enemyStartPos));
        expect(lethalCtrl.snapshot.draftChoices, isEmpty);
        lethalCtrl.dispose();

        // 5. Lethal melee-contact parry with multiple enemies does not throw ConcurrentModificationError
        final CombatEngineController meleeParryCtrl = CombatEngineController(
          song: noAmbientSong,
          skipCountdown: true,
          initialControlScheme: ControlScheme.twinThumbAction,
          config: const CombatStageConfig(
            enableResonanceDraft: false,
            allowedRegularArchetypes: <EnemyArchetype>[],
            companion: CombatCompanionLoadout(baseAttack: 200),
          ),
        );
        meleeParryCtrl.spawnEnemy(
          EnemyArchetype.pulseWisp,
          position: meleeParryCtrl.snapshot.player.position,
        );
        meleeParryCtrl.spawnEnemy(
          EnemyArchetype.tempoCharger,
          position: const Offset(0.6, 0.6),
        );
        // performParry() with no active telegraph/orb returns false while arming parryWindowRemainingMs
        expect(meleeParryCtrl.performParry(), isFalse);
        expect(meleeParryCtrl.snapshot.player.isParryActive, isTrue);
        expect(() => meleeParryCtrl.tick(8.0), returnsNormally);
        expect(meleeParryCtrl.snapshot.enemies, hasLength(1));
        expect(meleeParryCtrl.snapshot.score, greaterThan(0));
        meleeParryCtrl.dispose();

        // 6. Projectile parry inside _stepProjectiles triggering Vesper Auto-Fever does not throw RangeError
        final CombatEngineController vesperProjCtrl = CombatEngineController(
          song: noAmbientSong,
          skipCountdown: true,
          initialControlScheme: ControlScheme.twinThumbAction,
          config: const CombatStageConfig(
            enableResonanceDraft: false,
            allowedRegularArchetypes: <EnemyArchetype>[],
            companion: CombatCompanionLoadout(
              species: KinSpecies.vesper,
              timingWindowBonusMs: 90.0,
              autoSynergy: true,
            ),
          ),
        );
        vesperProjCtrl.spawnEnemy(
          EnemyArchetype.chordTurret,
          position: const Offset(0.32, 0.0),
        );
        vesperProjCtrl.spawnEnemy(
          EnemyArchetype.chordTurret,
          position: const Offset(0.82, 0.82),
        );
        // Step first until both turrets emit multiple enemy orbs in flight
        for (int f = 0; f < 90; f++) {
          vesperProjCtrl.tick(8.0);
          final int enemyOrbCount = vesperProjCtrl.snapshot.projectiles
              .where((CombatProjectile p) => !p.fromPlayer)
              .length;
          if (enemyOrbCount >= 2) {
            break;
          }
        }
        expect(
          vesperProjCtrl.snapshot.projectiles
              .where((CombatProjectile p) => !p.fromPlayer)
              .length,
          greaterThanOrEqualTo(2),
        );

        // Now fire a player bolt (away from turrets) and fill synergy just shy of 1.0 before any burst
        vesperProjCtrl.performStrike(aimDirection: const Offset(-1.0, 0.0));
        final double remainingGauge =
            0.90 - vesperProjCtrl.snapshot.player.synergyGauge;
        if (remainingGauge > 0.0) {
          vesperProjCtrl.fillSynergyGauge(remainingGauge);
        }
        expect(vesperProjCtrl.snapshot.synergyBurstCount, equals(0));
        expect(
          vesperProjCtrl.snapshot.projectiles
              .where((CombatProjectile p) => p.fromPlayer),
          isNotEmpty,
        );

        // Walk toward the closest incoming orb & arm Parry when outside 0.24 so impact hits inside _stepProjectiles
        vesperProjCtrl.setMoveIntent(const Offset(1.0, 0.0));
        for (int f = 0; f < 160; f++) {
          final List<CombatProjectile> enemyOrbs = vesperProjCtrl
              .snapshot.projectiles
              .where((CombatProjectile p) => !p.fromPlayer)
              .toList()
            ..sort(
              (CombatProjectile a, CombatProjectile b) =>
                  (a.position - vesperProjCtrl.snapshot.player.position)
                      .distance
                      .compareTo(
                        (b.position - vesperProjCtrl.snapshot.player.position)
                            .distance,
                      ),
            );
          final double nearestDist = enemyOrbs.isEmpty
              ? 9.0
              : (enemyOrbs.first.position -
                      vesperProjCtrl.snapshot.player.position)
                  .distance;
          if (!vesperProjCtrl.snapshot.player.isParryActive &&
              nearestDist > 0.245 &&
              nearestDist <= 0.30) {
            vesperProjCtrl.performParry();
          }
          expect(() => vesperProjCtrl.tick(8.0), returnsNormally);
          if (vesperProjCtrl.snapshot.synergyBurstCount > 0) {
            break;
          }
        }
        expect(vesperProjCtrl.snapshot.parryCount, greaterThanOrEqualTo(1));
        expect(vesperProjCtrl.snapshot.synergyBurstCount, equals(1));
        expect(
          vesperProjCtrl.snapshot.projectiles
              .where((CombatProjectile p) => !p.fromPlayer),
          isEmpty,
        );
        expect(
          vesperProjCtrl.snapshot.projectiles
              .where((CombatProjectile p) => p.fromPlayer),
          isNotEmpty,
        );
        vesperProjCtrl.dispose();
      },
    );
  });
}

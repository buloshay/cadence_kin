import 'dart:async';

import 'package:cadence_kin/core/core.dart';
import 'package:cadence_kin/design_system/design_system.dart';
import 'package:cadence_kin/features/profile_store/profile_store.dart';
import 'package:cadence_kin/sensory_engine/sensory_engine.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void _assertAllInteractiveTargetsAtLeast48dp(WidgetTester tester) {
  for (final Element element in find.byType(KinButton).evaluate()) {
    final RenderBox? box = element.renderObject as RenderBox?;
    if (box != null && box.hasSize) {
      expect(
        box.size.width,
        greaterThanOrEqualTo(48.0),
        reason: 'KinButton width ${box.size.width} < 48dp',
      );
      expect(
        box.size.height,
        greaterThanOrEqualTo(48.0),
        reason: 'KinButton height ${box.size.height} < 48dp',
      );
    }
  }
  for (final Element element in find.byType(KinIconButton).evaluate()) {
    final RenderBox? box = element.renderObject as RenderBox?;
    if (box != null && box.hasSize) {
      expect(box.size.width, greaterThanOrEqualTo(48.0));
      expect(box.size.height, greaterThanOrEqualTo(48.0));
    }
  }
  for (final Element element in find.byType(KinSegmentedBar).evaluate()) {
    final RenderBox? box = element.renderObject as RenderBox?;
    if (box != null && box.hasSize) {
      expect(box.size.height, greaterThanOrEqualTo(48.0));
    }
  }
  for (final Element element in find.byType(KinSlider).evaluate()) {
    final RenderBox? box = element.renderObject as RenderBox?;
    if (box != null && box.hasSize) {
      expect(box.size.width, greaterThanOrEqualTo(48.0));
      expect(box.size.height, greaterThanOrEqualTo(48.0));
    }
  }
}

void main() {
  group('Wave 4C — 18 Global Achievements & Local Vault Persistence', () {
    test(
      'unlocks all 18 achievements via domain events & milestones, emits AchievementUnlockedEvent once each, claims shards idempotently, and round-trips ILocalVault',
      () async {
        final InMemoryLocalVault vault = InMemoryLocalVault();
        final StreamDomainEventBus eventBus = StreamDomainEventBus();
        final SimulatedBillingBridge billing = SimulatedBillingBridge();
        final List<AchievementUnlockedEvent> unlockedEvents =
            <AchievementUnlockedEvent>[];
        final List<int> shardGrants = <int>[];

        final StreamSubscription<AchievementUnlockedEvent> sub = eventBus
            .on<AchievementUnlockedEvent>()
            .listen(unlockedEvents.add);
        addTearDown(() async {
          await sub.cancel();
          await eventBus.dispose();
        });

        expect(AchievementCatalog.definitions.length, 18);
        expect(ProfileStoreFeatureManifest.totalAchievements, 18);

        final ProfileStoreController controller = ProfileStoreController(
          vault: vault,
          eventBus: eventBus,
          billingBridge: billing,
          onShardsGranted: shardGrants.add,
          clock: () => DateTime.utc(2026, 12, 16, 10, 0),
        );
        addTearDown(controller.dispose);

        // 1..3: first_strike, perfect_25, perfect_150 (+ extra events to prove single-emission)
        for (int i = 0; i < 155; i++) {
          eventBus.publish(
            CombatStrikeEvent(
              timestampMs: 100 + i,
              judgment: BeatJudgment.perfect,
              damage: 45,
              comboCount: i + 1,
              timingDeltaMs: 3.0,
            ),
          );
        }

        // 4..5: parry_5, parry_40
        for (int i = 0; i < 42; i++) {
          eventBus.publish(
            ParrySuccessEvent(
              timestampMs: 500 + i,
              reflectedDamage: 90,
              timingDeltaMs: -4.0,
              synergyGain: 0.15,
            ),
          );
        }

        // 6: dash_15
        for (int i = 0; i < 16; i++) {
          eventBus.publish(
            DashEvadeEvent(
              timestampMs: 700 + i,
              judgment: BeatJudgment.great,
              invulnerableMs: 180,
              angleRadians: 0.5,
            ),
          );
        }

        // 7: boss_phases_4
        for (int i = 0; i < 5; i++) {
          eventBus.publish(
            BossPhaseShiftEvent(
              timestampMs: 900 + i,
              bossId: 'clockwork_bell',
              phaseLabel: 'PHASE_2',
              phaseIndex: 2,
              bpm: 132.0,
            ),
          );
        }

        // 11: pet_10
        for (int i = 0; i < 11; i++) {
          eventBus.publish(
            KinPettedEvent(
              timestampMs: 1100 + i,
              species: KinSpecies.lyra,
              strokeVelocity: 240.0,
              affectionGain: 6,
            ),
          );
        }

        // 12..13: feed_5, feed_20
        for (int i = 0; i < 21; i++) {
          eventBus.publish(
            KinFedEvent(
              timestampMs: 1300 + i,
              species: KinSpecies.taiko,
              treatId: 'tempo_tart',
              xpGain: 45,
              moodAfter: KinMood.harmonious,
            ),
          );
        }

        // 14..15: evolve_resonant, evolve_ascended
        eventBus.publish(
          const KinEvolvedEvent(
            timestampMs: 1600,
            species: KinSpecies.vesper,
            fromTier: KinEvolutionTier.hatchling,
            toTier: KinEvolutionTier.resonant,
            level: 10,
          ),
        );
        eventBus.publish(
          const KinEvolvedEvent(
            timestampMs: 1650,
            species: KinSpecies.vesper,
            fromTier: KinEvolutionTier.resonant,
            toTier: KinEvolutionTier.ascended,
            level: 20,
          ),
        );

        // 16: onboarding_grad (publish twice to assert single unlock broadcast)
        eventBus.publish(
          const OnboardingStepCompletedEvent(
            timestampMs: 1700,
            stepId: 'graduation',
            stepIndex: 3,
            skipped: false,
          ),
        );
        eventBus.publish(
          const OnboardingStepCompletedEvent(
            timestampMs: 1710,
            stepId: 'graduation',
            stepIndex: 3,
            skipped: false,
          ),
        );

        // 8..10 & 17: stage_clear_1, stage_clear_10, stage_stars_30, encore_wave_3
        controller.recordCampaignMilestones(
          clearedStages: 10,
          totalStars: 30,
          bestEncoreWave: 3,
        );
        controller.recordCampaignMilestones(
          clearedStages: 12,
          totalStars: 36,
          bestEncoreWave: 5,
        );

        // 18: founder_supporter via store purchase
        final PurchaseOutcome purchaseOutcome = await controller.purchaseProduct(
          BillingProductCatalog.founderPass,
        );
        expect(purchaseOutcome.isSuccess, isTrue);
        await Future<void>.delayed(Duration.zero);

        expect(controller.state.unlockedCount, 18);
        expect(controller.state.claimableCount, 18);
        expect(unlockedEvents.length, 18);

        final Set<String> emittedIds = unlockedEvents
            .map((AchievementUnlockedEvent e) => e.achievementId)
            .toSet();
        expect(emittedIds.length, 18);

        // Claim every unlocked achievement once and verify duplicate claim is rejected
        int expectedRewardSum = 0;
        for (final AchievementDefinition def
            in AchievementCatalog.definitions) {
          expectedRewardSum += def.rewardShards;
          expect(controller.claimAchievementReward(def.id), isTrue);
          expect(controller.claimAchievementReward(def.id), isFalse);
        }

        expect(
          shardGrants.fold<int>(0, (int a, int b) => a + b),
          expectedRewardSum,
        );
        expect(controller.state.claimableCount, 0);
        expect(controller.state.claimedCount, 18);

        // Rehydrate a fresh controller from the same ILocalVault
        final ProfileStoreController reloaded = ProfileStoreController(
          vault: vault,
          eventBus: eventBus,
          billingBridge: billing,
        );
        addTearDown(reloaded.dispose);
        await reloaded.hydrateFromVault();

        expect(reloaded.state.hasFounderPass, isTrue);
        expect(reloaded.state.unlockedCount, 18);
        expect(reloaded.state.claimedCount, 18);
      },
    );

    test(
      'does NOT unlock onboarding_grad on intermediate awakening tap events, only on completion/graduation',
      () async {
        final InMemoryLocalVault vault = InMemoryLocalVault();
        final StreamDomainEventBus bus = StreamDomainEventBus();
        final SimulatedBillingBridge billing = SimulatedBillingBridge();
        addTearDown(bus.dispose);

        final ProfileStoreController ctrl = ProfileStoreController(
          vault: vault,
          eventBus: bus,
          billingBridge: billing,
        );
        addTearDown(ctrl.dispose);

        bus.publish(
          const OnboardingStepCompletedEvent(
            timestampMs: 100,
            stepId: 'awakening',
            stepIndex: 0,
            skipped: false,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(
          ctrl.state.progressFor(AchievementCatalog.onboardingGrad).unlocked,
          isFalse,
        );

        bus.publish(
          const OnboardingStepCompletedEvent(
            timestampMs: 200,
            stepId: 'calibration',
            stepIndex: 5,
            skipped: false,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(
          ctrl.state.progressFor(AchievementCatalog.onboardingGrad).unlocked,
          isTrue,
        );
      },
    );
  });

  group('Wave 4C — Global IAP Billing Bridge (StoreKit 2 / Play Billing 7)', () {
    test(
      'queries 4 global products, delivers founderPass & shardsPouch (+250 shards), handles cancel/offline fallback, and restores astralMelodyPack',
      () async {
        final InMemoryLocalVault vault = InMemoryLocalVault();
        final StreamDomainEventBus eventBus = StreamDomainEventBus();
        final SimulatedBillingBridge billing = SimulatedBillingBridge();
        final List<int> grantedShards = <int>[];
        final List<bool> astralChanges = <bool>[];

        addTearDown(eventBus.dispose);

        final ProfileStoreController controller = ProfileStoreController(
          vault: vault,
          eventBus: eventBus,
          billingBridge: billing,
          onShardsGranted: grantedShards.add,
          onAstralPackChanged: astralChanges.add,
        );
        addTearDown(controller.dispose);

        await controller.loadStoreCatalog();
        expect(controller.state.storeAvailable, isTrue);
        expect(controller.state.products.length, 4);

        // Purchase Founder's Pass + Shards Pouch (+250) + Shards Vault (+1200)
        final PurchaseOutcome founderRes = await controller.purchaseProduct(
          BillingProductCatalog.founderPass,
        );
        expect(founderRes.status, PurchaseStatus.purchased);
        expect(controller.state.hasFounderPass, isTrue);

        final PurchaseOutcome pouchRes = await controller.purchaseProduct(
          BillingProductCatalog.shardsPouch,
        );
        expect(pouchRes.status, PurchaseStatus.purchased);
        expect(grantedShards, <int>[250]);
        expect(controller.state.consumablePurchaseCount, 1);

        final PurchaseOutcome vaultRes = await controller.purchaseProduct(
          BillingProductCatalog.shardsVault,
        );
        expect(vaultRes.status, PurchaseStatus.purchased);
        expect(grantedShards, <int>[250, 1200]);
        expect(controller.state.consumablePurchaseCount, 2);

        // User cancellation path
        billing.nextPurchaseStatus = PurchaseStatus.cancelled;
        final PurchaseOutcome cancelRes = await controller.purchaseProduct(
          BillingProductCatalog.shardsPouch,
        );
        expect(cancelRes.status, PurchaseStatus.cancelled);
        expect(grantedShards, <int>[250, 1200]);
        expect(
          controller.state.lastBillingNotice,
          contains('cancelled'),
        );

        // Store offline / unavailable fallback path
        billing.storeAvailable = false;
        await controller.loadStoreCatalog();
        expect(controller.state.storeAvailable, isFalse);
        expect(controller.state.products, isEmpty);

        final PurchaseOutcome offlineBuy = await controller.purchaseProduct(
          BillingProductCatalog.shardsPouch,
        );
        expect(offlineBuy.status, PurchaseStatus.unavailable);
        expect(controller.state.storeAvailable, isFalse);

        final PurchaseOutcome offlineRestore =
            await controller.restorePurchases();
        expect(offlineRestore.status, PurchaseStatus.unavailable);

        // Reconnect store and restore seeded Astral Melody Pack
        billing.storeAvailable = true;
        billing.nextPurchaseStatus = PurchaseStatus.purchased;
        billing.seedOwnedNonConsumables(<String>[
          BillingProductCatalog.astralMelodyPack,
        ]);

        final PurchaseOutcome restoreRes = await controller.restorePurchases();
        expect(restoreRes.status, PurchaseStatus.restored);
        expect(
          restoreRes.restoredProductIds,
          contains(BillingProductCatalog.astralMelodyPack),
        );
        expect(controller.state.hasAstralMelodyPack, isTrue);
        expect(astralChanges, <bool>[true]);
        expect(controller.state.lastBillingNotice, 'Purchases restored.');
      },
    );
  });

  group('Wave 4C — Responsive VaultStoreScreen across Viewports & Polarities', () {
    const List<(String, Size)> viewports = <(String, Size)>[
      ('iPhone 390x844', Size(390.0, 844.0)),
      ('iPad 820x1180', Size(820.0, 1180.0)),
    ];

    for (final (String viewportName, Size logicalSize) in viewports) {
      for (final ThemeModeId initialTheme in ThemeModeId.values) {
        testWidgets(
          'renders Store, Achievements & Settings cleanly on $viewportName in ${initialTheme.displayName} with >=48dp hit areas and zero overflow',
          (WidgetTester tester) async {
            tester.view.devicePixelRatio = 1.0;
            tester.view.physicalSize = logicalSize;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
            });

            final InMemoryLocalVault vault = InMemoryLocalVault();
            final StreamDomainEventBus eventBus = StreamDomainEventBus();
            final SimulatedBillingBridge billing = SimulatedBillingBridge(
              initialOwnedNonConsumables: const <String>[
                BillingProductCatalog.astralMelodyPack,
              ],
            );
            final List<int> grantedShards = <int>[];
            int calibrationTaps = 0;
            int codexTaps = 0;
            int replayTaps = 0;

            addTearDown(eventBus.dispose);

            final ProviderContainer container = ProviderContainer(
              overrides: <Override>[
                localVaultProvider.overrideWithValue(vault),
                domainEventBusProvider.overrideWithValue(eventBus),
                nativeBillingBridgeProvider.overrideWithValue(billing),
                profileShardsGrantedCallbackProvider.overrideWithValue(
                  grantedShards.add,
                ),
                themeModeProvider.overrideWith((Ref ref) => initialTheme),
              ],
            );
            addTearDown(container.dispose);

            await tester.pumpWidget(
              UncontrolledProviderScope(
                container: container,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: VaultStoreScreen(
                    onOpenCalibration: () => calibrationTaps++,
                    onOpenCodex: () => codexTaps++,
                    onReplayOnboarding: () => replayTaps++,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // 1. Store Tab: Restore Purchases visible + purchase Shards Pouch (+250)
            final Finder restoreFinder = find.byKey(
              const Key('store_restore_purchases_btn'),
            );
            expect(restoreFinder, findsOneWidget);
            _assertAllInteractiveTargetsAtLeast48dp(tester);

            await tester.tap(restoreFinder);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              container
                  .read(profileStoreControllerProvider)
                  .hasAstralMelodyPack,
              isTrue,
            );

            final Finder buyPouchFinder = find.byKey(
              const Key('store_buy_${BillingProductCatalog.shardsPouch}'),
            );
            await tester.ensureVisible(buyPouchFinder);
            await tester.pumpAndSettle();
            await tester.tap(buyPouchFinder);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(grantedShards, contains(250));

            // 2. Achievements Tab: unlock First Resonant Note via EventBus and tap Claim
            eventBus.publish(
              const CombatStrikeEvent(
                timestampMs: 2000,
                judgment: BeatJudgment.perfect,
                damage: 50,
                comboCount: 1,
                timingDeltaMs: 1.0,
              ),
            );
            await tester.pumpAndSettle();

            await tester.tap(find.text('Achievements'));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            _assertAllInteractiveTargetsAtLeast48dp(tester);

            final Finder claimFirstStrike = find.byKey(
              const Key('achievement_claim_first_strike'),
            );
            await tester.ensureVisible(claimFirstStrike);
            await tester.pumpAndSettle();
            await tester.tap(claimFirstStrike);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(grantedShards, contains(40));
            expect(
              find.byKey(const Key('achievement_claimed_first_strike')),
              findsOneWidget,
            );

            // 3. Settings Tab: live Theme & Control Scheme switches + accessibility & callbacks
            await tester.tap(find.text('Settings'));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            _assertAllInteractiveTargetsAtLeast48dp(tester);

            final ThemeModeId oppositeTheme =
                initialTheme == ThemeModeId.twilightConservatory
                    ? ThemeModeId.sunlitMeadow
                    : ThemeModeId.twilightConservatory;
            final Key targetThemeBtnKey =
                oppositeTheme == ThemeModeId.sunlitMeadow
                    ? const Key('settings_theme_sunlit')
                    : const Key('settings_theme_twilight');

            await tester.ensureVisible(find.byKey(targetThemeBtnKey));
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(targetThemeBtnKey));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(container.read(themeModeProvider), oppositeTheme);

            final Finder twinThumbBtn = find.byKey(
              const Key('settings_scheme_twin_thumb'),
            );
            await tester.ensureVisible(twinThumbBtn);
            await tester.pumpAndSettle();
            await tester.tap(twinThumbBtn);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              container.read(controlSchemeProvider),
              ControlScheme.twinThumbAction,
            );

            final Finder cadenceAssistBtn = find.byKey(
              const Key('settings_toggle_cadence_assist'),
            );
            await tester.ensureVisible(cadenceAssistBtn);
            await tester.pumpAndSettle();
            await tester.tap(cadenceAssistBtn);
            await tester.pumpAndSettle();
            expect(
              container.read(audioLatencyProfileProvider).cadenceAssist,
              isTrue,
            );

            final Finder volumeSlider = find.byKey(
              const Key('settings_master_volume_slider'),
            );
            await tester.ensureVisible(volumeSlider);
            await tester.pumpAndSettle();
            await tester.drag(volumeSlider, const Offset(-60.0, 0.0));
            await tester.pumpAndSettle();
            expect(
              container.read(audioLatencyProfileProvider).masterVolume,
              lessThan(0.85),
            );

            final Finder calibrationBtn = find.byKey(
              const Key('settings_open_calibration_btn'),
            );
            await tester.ensureVisible(calibrationBtn);
            await tester.pumpAndSettle();
            await tester.tap(calibrationBtn);
            await tester.pumpAndSettle();
            expect(calibrationTaps, 1);

            final Finder codexBtn = find.byKey(
              const Key('settings_open_codex_btn'),
            );
            await tester.ensureVisible(codexBtn);
            await tester.pumpAndSettle();
            await tester.tap(codexBtn);
            await tester.pumpAndSettle();
            expect(codexTaps, 1);

            final Finder replayBtn = find.byKey(
              const Key('settings_replay_onboarding_btn'),
            );
            await tester.ensureVisible(replayBtn);
            await tester.pumpAndSettle();
            await tester.tap(replayBtn);
            await tester.pumpAndSettle();
            expect(replayTaps, 1);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });
}

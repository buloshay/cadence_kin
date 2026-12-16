import 'package:cadence_kin/app.dart';
import 'package:cadence_kin/core/core.dart';
import 'package:cadence_kin/design_system/design_system.dart';
import 'package:cadence_kin/features/campaign/campaign.dart';
import 'package:cadence_kin/features/combat/combat.dart';
import 'package:cadence_kin/features/onboarding/onboarding.dart';
import 'package:cadence_kin/features/profile_store/profile_store.dart';
import 'package:cadence_kin/features/sanctuary/sanctuary.dart';
import 'package:cadence_kin/sensory_engine/sensory_engine.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _AppTestHarness {
  _AppTestHarness()
      : vault = InMemoryLocalVault(),
        eventBus = StreamDomainEventBus(),
        commandHistory = CommandHistoryStack(),
        sensoryBridge = FakeSensoryBridge(),
        billingBridge = SimulatedBillingBridge();

  final InMemoryLocalVault vault;
  final StreamDomainEventBus eventBus;
  final CommandHistoryStack commandHistory;
  final FakeSensoryBridge sensoryBridge;
  final SimulatedBillingBridge billingBridge;

  Widget buildRootApp({String? captureRouteOverride}) {
    return ProviderScope(
      overrides: buildCadenceAppOverrides(
        vault: vault,
        sensoryBridge: sensoryBridge,
        billingBridge: billingBridge,
        eventBus: eventBus,
        commandHistory: commandHistory,
      ),
      child: CadenceKinApp(
        captureRouteOverride: captureRouteOverride,
        enableLiveTickers: false,
      ),
    );
  }

  Future<void> dispose() async {
    await eventBus.dispose();
  }
}

Future<void> _configureViewport(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  await tester.binding.setSurfaceSize(size);
  addTearDown(() async {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    await tester.binding.setSurfaceSize(null);
  });
}

Finder _navDockTab(String label) {
  return find.descendant(
    of: find.byKey(const Key('cadence_root_nav_dock')),
    matching: find.text(label),
  );
}

CombatResultSummary _buildVictorySummary(String stageId) {
  return CombatResultSummary(
    stageId: stageId,
    victory: true,
    score: 5400,
    starsEarned: 3,
    maxCombo: 42,
    perfectCount: 34,
    greatCount: 6,
    offBeatCount: 1,
    missCount: 0,
    parryCount: 5,
    dashEvadeCount: 6,
    enemiesDefeated: 16,
    synergyBurstCount: 2,
    draftedCards: const <ResonanceCard>[],
    elapsedSongMs: 36000.0,
  );
}

void main() {
  const Size iphoneViewport = Size(390.0, 844.0);
  const Size ipadViewport = Size(820.0, 1180.0);

  group('Wave 4D Suite 1 — Cold-Start Onboarding, Spotlight & 4-Tab Shell', () {
    testWidgets(
      'boots fresh InMemoryLocalVault into AwakeningScreen, skips into 4-Tab Shell + Layer-4 CoachmarkSpotlight, persists dismissal & navigates tabs',
      (WidgetTester tester) async {
        await _configureViewport(tester, iphoneViewport);
        final _AppTestHarness harness = _AppTestHarness();
        addTearDown(harness.dispose);

        expect(
          CadenceAppComposition.describe()['captureRouteCount'],
          equals(10),
        );

        await tester.pumpWidget(harness.buildRootApp());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // True cold-start: AwakeningScreen mounted, zero preview seeding
        expect(find.byType(AwakeningScreen), findsOneWidget);
        expect(find.byKey(const Key('cadence_root_nav_dock')), findsNothing);

        final ProviderContainer container = ProviderScope.containerOf(
          tester.element(find.byType(CadenceKinApp)),
          listen: false,
        );
        expect(
          container.read(onboardingControllerProvider).stage,
          equals(OnboardingStageId.awakening),
        );
        expect(
          container.read(campaignControllerProvider).unlockedStageCount,
          equals(1),
        );

        // Tap Skip on AwakeningScreen -> transitions to 4-Tab Shell + Sanctuary CoachmarkSpotlight
        await tester.tap(
          find.byKey(const ValueKey<String>('onboarding_skip_btn')),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(find.byKey(const Key('cadence_root_nav_dock')), findsOneWidget);
        expect(find.byType(SanctuaryScreen), findsOneWidget);
        expect(
          find.byKey(const Key('sanctuary_first_arrival_coachmark')),
          findsOneWidget,
        );

        // Skip must NOT prematurely unlock onboarding graduation toast
        final Finder toastFinder = find.byKey(
          const Key('global_achievement_toast_banner'),
        );
        expect(toastFinder, findsNothing);

        // Publish a combat strike to unlock first-strike global toast and dismiss it
        harness.eventBus.publish(
          const CombatStrikeEvent(
            timestampMs: 900,
            judgment: BeatJudgment.perfect,
            damage: 40,
            comboCount: 1,
            timingDeltaMs: 2.0,
          ),
        );
        await tester.pumpAndSettle();
        expect(toastFinder, findsOneWidget);
        final KinToastBanner toastWidget =
            tester.widget<KinToastBanner>(toastFinder);
        toastWidget.onDismiss?.call();
        await tester.pumpAndSettle();
        expect(toastFinder, findsNothing);

        // Dismiss Layer-4 CoachmarkSpotlight ('Got It') and verify persisted flag
        await tester.tap(find.text('Got It'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const Key('sanctuary_first_arrival_coachmark')),
          findsNothing,
        );
        expect(
          container.read(onboardingControllerProvider).hasSeenSanctuaryCoachmark,
          isTrue,
        );

        final Map<String, Object?> persistedOnboarding =
            await harness.vault.readJson(
          OnboardingState.vaultStorageKey,
          fallback: const <String, Object?>{},
        );
        expect(persistedOnboarding['hasSeenSanctuaryCoachmark'], isTrue);

        // Navigate across Campaign -> Encore (+ open/close Field Codex) -> Vault -> Sanctuary
        await tester.tap(_navDockTab('Campaign'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(CampaignAtlasScreen), findsOneWidget);

        await tester.tap(_navDockTab('Encore'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(EncoreHubScreen), findsOneWidget);

        final Finder openCodexBtn =
            find.byKey(const Key('encore_open_codex_btn'));
        await tester.ensureVisible(openCodexBtn);
        await tester.tap(openCodexBtn);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('root_field_codex_modal')), findsOneWidget);

        await tester.tap(find.bySemanticsLabel('Close'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('root_field_codex_modal')), findsNothing);

        await tester.tap(_navDockTab('Vault'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(VaultStoreScreen), findsOneWidget);

        await tester.tap(_navDockTab('Sanctuary'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(SanctuaryScreen), findsOneWidget);
      },
    );
  });

  group('Wave 4D Suite 2 — Live Theme Hot-Switch & Combat/Store Bridges', () {
    testWidgets(
      'hot-switches Sunlit Meadow polarity across root shell and bridges Combat victory + Store purchases into Sanctuary & Campaign',
      (WidgetTester tester) async {
        await _configureViewport(tester, iphoneViewport);
        final _AppTestHarness harness = _AppTestHarness();
        addTearDown(harness.dispose);

        await tester.pumpWidget(harness.buildRootApp());
        await tester.pumpAndSettle();

        // Complete onboarding, dismiss toast & dismiss Sanctuary spotlight
        await tester.tap(
          find.byKey(const ValueKey<String>('onboarding_skip_btn')),
        );
        await tester.pumpAndSettle();
        final Finder initialToast = find.byKey(
          const Key('global_achievement_toast_banner'),
        );
        if (initialToast.evaluate().isNotEmpty) {
          tester.widget<KinToastBanner>(initialToast).onDismiss?.call();
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('Got It'));
        await tester.pumpAndSettle();

        final ProviderContainer container = ProviderScope.containerOf(
          tester.element(find.byType(CadenceKinApp)),
          listen: false,
        );

        final Color darkCanvas = const TwilightConservatoryFactory()
            .buildTheme()
            .colors
            .canvas;
        final Color lightCanvas = const SunlitMeadowFactory()
            .buildTheme()
            .colors
            .canvas;

        expect(
          tester
              .widget<ColoredBox>(
                find.byKey(const Key('cadence_root_canvas_backdrop')),
              )
              .color,
          equals(darkCanvas),
        );

        // Navigate to Vault -> Settings -> toggle Sunlit Meadow light polarity
        await tester.tap(_navDockTab('Vault'));
        await tester.pumpAndSettle();

        // Test store shard pouch & astral pack cross-feature callbacks first
        final int shardsBeforePurchase =
            container.read(sanctuaryControllerProvider).resonanceShards;
        final Finder buyPouchBtn = find.byKey(
          const Key('store_buy_com.cadencekin.app.shards_pouch'),
        );
        await tester.ensureVisible(buyPouchBtn);
        await tester.tap(buyPouchBtn);
        await tester.pumpAndSettle();
        expect(
          container.read(sanctuaryControllerProvider).resonanceShards,
          equals(shardsBeforePurchase + StoreCatalogSpec.shardsPouchGrant),
        );

        final Finder buyAstralBtn = find.byKey(
          const Key('store_buy_com.cadencekin.app.astral_melody_pack'),
        );
        await tester.ensureVisible(buyAstralBtn);
        await tester.tap(buyAstralBtn);
        await tester.pumpAndSettle();
        expect(
          container.read(campaignControllerProvider).astralPackUnlocked,
          isTrue,
        );

        // Switch to Settings section inside Vault
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('vault_section_segmented_bar')),
            matching: find.text('Settings'),
          ),
        );
        await tester.pumpAndSettle();

        final Finder sunlitBtn =
            find.byKey(const Key('settings_theme_sunlit'));
        await tester.ensureVisible(sunlitBtn);
        await tester.tap(sunlitBtn);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(
          container.read(themeModeProvider),
          equals(ThemeModeId.sunlitMeadow),
        );
        expect(
          tester
              .widget<ColoredBox>(
                find.byKey(const Key('cadence_root_canvas_backdrop')),
              )
              .color,
          equals(lightCanvas),
        );

        // Navigate to Campaign, set 0.75x Practice tempo, and launch Stage 1 battle
        await tester.tap(_navDockTab('Campaign'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final Finder slowChip = find.text('0.75x Practice');
        await tester.ensureVisible(slowChip);
        await tester.tap(slowChip);
        await tester.pumpAndSettle();

        final int shardsBeforeBattle =
            container.read(sanctuaryControllerProvider).resonanceShards;
        final int sungrainBeforeBattle = container
            .read(sanctuaryControllerProvider)
            .ingredientCount(SanctuaryIngredient.sungrain);
        final int starsBeforeBattle =
            container.read(campaignControllerProvider).totalStarsEarned;

        final Finder battleBtn =
            find.byKey(const Key('campaign_launch_battle_btn'));
        await tester.ensureVisible(battleBtn);
        await tester.tap(battleBtn);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Full-screen CombatScreen mounted with 0.75x practice tempo
        expect(find.byType(CombatScreen), findsOneWidget);
        expect(find.byKey(const Key('cadence_root_nav_dock')), findsNothing);
        expect(
          container.read(audioLatencyProfileProvider).tempoScale,
          closeTo(0.75, 0.001),
        );

        // Complete battle with synthetic 3-star victory summary
        final CombatScreen activeCombat =
            tester.widget<CombatScreen>(find.byType(CombatScreen));
        activeCombat.onCombatFinished!(
          _buildVictorySummary('01_sunlit_glade'),
        );
        await tester.pumpAndSettle();

        expect(
          container.read(sanctuaryControllerProvider).resonanceShards,
          equals(shardsBeforeBattle + 35),
        );
        expect(
          container
              .read(sanctuaryControllerProvider)
              .ingredientCount(SanctuaryIngredient.sungrain),
          greaterThan(sungrainBeforeBattle),
        );
        expect(
          container.read(campaignControllerProvider).totalStarsEarned,
          equals(starsBeforeBattle + 3),
        );
        expect(
          container
              .read(campaignControllerProvider)
              .isStageUnlocked('02_dewdrop_march'),
          isTrue,
        );
        expect(
          container
              .read(profileStoreControllerProvider)
              .progressFor(AchievementCatalog.stageClear1)
              .unlocked,
          isTrue,
        );

        // Exit battle -> restores 4-Tab Shell and resets global tempoScale to 1.0x
        activeCombat.onExitRequested!();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('cadence_root_nav_dock')), findsOneWidget);
        expect(
          container.read(audioLatencyProfileProvider).tempoScale,
          closeTo(1.0, 0.001),
        );
      },
    );

    testWidgets(
      'allocates fresh settlement IDs on Replay, preserves calibrated offset/controls across Vault remounts, and advances Endless Encore through Wave 3+',
      (WidgetTester tester) async {
        await _configureViewport(tester, iphoneViewport);
        final _AppTestHarness harness = _AppTestHarness();
        addTearDown(harness.dispose);

        await tester.pumpWidget(harness.buildRootApp());
        await tester.pumpAndSettle();

        // Skip onboarding & dismiss spotlight
        await tester.tap(find.byKey(const Key('onboarding_skip_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Got It'));
        await tester.pumpAndSettle();

        final ProviderContainer container = ProviderScope.containerOf(
          tester.element(find.byType(CadenceKinApp)),
          listen: false,
        );

        // 1. Apply +32ms latency offset & Twin-Thumb controls outside Vault, enter Campaign, lose once -> Replay -> Win
        container.read(audioLatencyProfileProvider.notifier).state = container
            .read(audioLatencyProfileProvider)
            .copyWith(offsetMs: 32);
        container.read(controlSchemeProvider.notifier).state =
            ControlScheme.twinThumbAction;
        await tester.pumpAndSettle();

        await tester.tap(_navDockTab('Campaign'));
        await tester.pumpAndSettle();

        final int initialShards =
            container.read(sanctuaryControllerProvider).resonanceShards;

        final Finder battleBtn =
            find.byKey(const Key('campaign_launch_battle_btn'));
        await tester.ensureVisible(battleBtn);
        await tester.tap(battleBtn);
        await tester.pumpAndSettle();

        final CombatScreen firstAttempt =
            tester.widget<CombatScreen>(find.byType(CombatScreen));
        // Defeat on attempt 1 -> Stage 2 stays locked, shards unchanged
        firstAttempt.onCombatFinished!(
          const CombatResultSummary(
            stageId: '01_sunlit_glade',
            victory: false,
            score: 400,
            starsEarned: 0,
            maxCombo: 4,
            perfectCount: 2,
            greatCount: 2,
            offBeatCount: 3,
            missCount: 6,
            parryCount: 0,
            dashEvadeCount: 1,
            enemiesDefeated: 2,
            synergyBurstCount: 0,
            draftedCards: <ResonanceCard>[],
            elapsedSongMs: 12000.0,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          container
              .read(campaignControllerProvider)
              .isStageUnlocked('02_dewdrop_march'),
          isFalse,
        );

        // Trigger Replay callback cleanly -> win on Attempt 2 -> Stage 2 unlocks & shards granted!
        firstAttempt.onReplayRequested!();
        firstAttempt.onCombatFinished!(
          _buildVictorySummary('01_sunlit_glade'),
        );
        await tester.pumpAndSettle();
        expect(
          container
              .read(campaignControllerProvider)
              .isStageUnlocked('02_dewdrop_march'),
          isTrue,
        );
        expect(
          container.read(sanctuaryControllerProvider).resonanceShards,
          equals(initialShards + 35),
        );

        firstAttempt.onExitRequested!();
        await tester.pumpAndSettle();

        // Remounting Vault tab MUST preserve +32ms latency offset & Twin-Thumb control scheme
        await tester.tap(_navDockTab('Vault'));
        await tester.pumpAndSettle();
        expect(container.read(audioLatencyProfileProvider).offsetMs, equals(32));
        expect(
          container.read(controlSchemeProvider),
          equals(ControlScheme.twinThumbAction),
        );

        // 2. Navigate to Encore Hub & push Continuous Encore Wave 1 -> Wave 2 -> Wave 3 unlocking encore_wave_3
        final Finder toastIfAny = find.byKey(
          const Key('global_achievement_toast_banner'),
        );
        if (toastIfAny.evaluate().isNotEmpty) {
          tester.widget<KinToastBanner>(toastIfAny).onDismiss?.call();
          await tester.pumpAndSettle();
        }
        await tester.tap(_navDockTab('Encore'));
        await tester.pumpAndSettle();

        final Finder startEncoreBtn =
            find.byKey(const Key('encore_start_btn'));
        await tester.ensureVisible(startEncoreBtn);
        await tester.pumpAndSettle();
        await tester.tap(startEncoreBtn);
        await tester.pumpAndSettle();

        for (int wave = 1; wave <= 3; wave++) {
          expect(find.byType(CombatScreen), findsOneWidget);
          final CombatScreen encoreCombat =
              tester.widget<CombatScreen>(find.byType(CombatScreen));
          encoreCombat.onCombatFinished!(
            _buildVictorySummary('01_sunlit_glade'),
          );
          await tester.pumpAndSettle();
          encoreCombat.onExitRequested!();
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('encore_next_wave_overlay')),
            findsOneWidget,
          );
          if (wave < 3) {
            await tester.tap(find.byKey(const Key('encore_advance_wave_btn')));
            await tester.pumpAndSettle();
          } else {
            await tester.tap(find.byKey(const Key('encore_finish_run_btn')));
            await tester.pumpAndSettle();
          }
        }

        expect(
          container.read(campaignControllerProvider).encore.bestWave,
          equals(3),
        );
        expect(
          container
              .read(profileStoreControllerProvider)
              .progressFor(AchievementCatalog.encoreWave3)
              .unlocked,
          isTrue,
        );
      },
    );
  });

  group('Wave 4D Suite 3 — All 10 Capture Routes Matrix (iPhone & iPad)', () {
    for (final CadenceCaptureRoute route in CadenceCaptureRoute.values) {
      testWidgets(
        'renders capture route "${route.routeKey}" on 390x844 iPhone with zero exceptions',
        (WidgetTester tester) async {
          await _configureViewport(tester, iphoneViewport);
          final _AppTestHarness harness = _AppTestHarness();
          addTearDown(harness.dispose);

          await tester.pumpWidget(
            harness.buildRootApp(captureRouteOverride: route.routeKey),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final ProviderContainer container = ProviderScope.containerOf(
            tester.element(find.byType(CadenceKinApp)),
            listen: false,
          );

          switch (route) {
            case CadenceCaptureRoute.awakening:
              expect(find.byType(AwakeningScreen), findsOneWidget);
            case CadenceCaptureRoute.guidedTrial:
              expect(find.byType(GuidedTrialFlowScreen), findsOneWidget);
              expect(find.byType(CombatScreen), findsOneWidget);
            case CadenceCaptureRoute.sanctuaryDark:
              expect(find.byType(SanctuaryScreen), findsOneWidget);
              expect(
                container.read(themeModeProvider),
                equals(ThemeModeId.twilightConservatory),
              );
              expect(
                container
                    .read(sanctuaryControllerProvider)
                    .companionOf(KinSpecies.lyra)
                    .evolutionTier,
                equals(KinEvolutionTier.ascended),
              );
            case CadenceCaptureRoute.sanctuaryLight:
              expect(find.byType(SanctuaryScreen), findsOneWidget);
              expect(
                container.read(themeModeProvider),
                equals(ThemeModeId.sunlitMeadow),
              );
            case CadenceCaptureRoute.sanctuaryEvolutionRelics:
              expect(find.byType(SanctuaryScreen), findsOneWidget);
              expect(find.text('Elemental Relic Forge'), findsOneWidget);
            case CadenceCaptureRoute.campaignAtlasDark:
              expect(find.byType(CampaignAtlasScreen), findsOneWidget);
              expect(
                container.read(campaignControllerProvider).clearedStageCount,
                greaterThanOrEqualTo(10),
              );
            case CadenceCaptureRoute.liveCombatArena:
              expect(find.byType(CombatScreen), findsOneWidget);
              final CombatScreen arenaScreen =
                  tester.widget<CombatScreen>(find.byType(CombatScreen));
              expect(arenaScreen.config.stageId, equals('01_sunlit_glade'));
              expect(arenaScreen.autoSimulatePreviewMs, equals(4200.0));
            case CadenceCaptureRoute.bossPhaseAction:
              expect(find.byType(CombatScreen), findsOneWidget);
              final CombatScreen bossScreen =
                  tester.widget<CombatScreen>(find.byType(CombatScreen));
              expect(
                bossScreen.config.bossArchetype,
                equals(EnemyArchetype.clockworkBell),
              );
              expect(bossScreen.autoSimulatePreviewMs, equals(4600.0));
              expect(find.text('HARMONY RESTORED'), findsNothing);
              expect(find.text('DISSONANCE'), findsNothing);
              expect(find.text('Clockwork Bell'), findsWidgets);
            case CadenceCaptureRoute.encoreAndCodex:
              expect(find.byType(EncoreHubScreen), findsOneWidget);
              expect(
                container.read(campaignControllerProvider).encore.bestWave,
                equals(6),
              );
              expect(
                container.read(campaignControllerProvider).encore.bestScore,
                equals(18400),
              );
            case CadenceCaptureRoute.vaultStoreSettings:
              expect(find.byType(VaultStoreScreen), findsOneWidget);
              expect(
                container.read(profileStoreControllerProvider).claimableCount,
                equals(5),
              );
              expect(
                container.read(profileStoreControllerProvider).products.length,
                equals(4),
              );
          }
        },
      );
    }

    const List<CadenceCaptureRoute> ipadRoutes = <CadenceCaptureRoute>[
      CadenceCaptureRoute.sanctuaryDark,
      CadenceCaptureRoute.sanctuaryEvolutionRelics,
      CadenceCaptureRoute.campaignAtlasDark,
      CadenceCaptureRoute.liveCombatArena,
      CadenceCaptureRoute.bossPhaseAction,
      CadenceCaptureRoute.vaultStoreSettings,
    ];

    for (final CadenceCaptureRoute route in ipadRoutes) {
      testWidgets(
        'renders capture route "${route.routeKey}" on 820x1180 iPad adaptive layout with zero exceptions',
        (WidgetTester tester) async {
          await _configureViewport(tester, ipadViewport);
          final _AppTestHarness harness = _AppTestHarness();
          addTearDown(harness.dispose);

          await tester.pumpWidget(
            harness.buildRootApp(captureRouteOverride: route.routeKey),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}

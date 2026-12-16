import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cadence_kin/core/core.dart';
import 'package:cadence_kin/design_system/design_system.dart';
import 'package:cadence_kin/features/onboarding/onboarding.dart';
import 'package:cadence_kin/sensory_engine/sensory_engine.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _OnboardingTestHarness {
  _OnboardingTestHarness({
    OnboardingState? initialState,
    AudioLatencyProfile? initialLatency,
  })  : vault = InMemoryLocalVault(),
        eventBus = StreamDomainEventBus(),
        sensoryBridge = FakeSensoryBridge(),
        latencyProfile = initialLatency ?? AudioLatencyProfile.defaults {
    playbackController = MidiPlaybackController(
      eventBus: eventBus,
      sensoryBridge: sensoryBridge,
      latencyProfile: latencyProfile,
    );
    controller = OnboardingController(
      vault: vault,
      eventBus: eventBus,
      playbackController: playbackController,
      sensoryBridge: sensoryBridge,
      readLatencyProfile: () => latencyProfile,
      writeLatencyProfile: (AudioLatencyProfile next) {
        latencyProfile = next;
      },
      initialState: initialState,
    );
  }

  final InMemoryLocalVault vault;
  final StreamDomainEventBus eventBus;
  final FakeSensoryBridge sensoryBridge;
  AudioLatencyProfile latencyProfile;
  late final MidiPlaybackController playbackController;
  late final OnboardingController controller;

  Future<void> dispose() async {
    if (controller.mounted) {
      controller.dispose();
    }
    await playbackController.stop();
    await eventBus.dispose();
  }
}

Widget _wrapViewport({
  required KinThemeData theme,
  required Size viewport,
  required Widget child,
  _OnboardingTestHarness? harness,
}) {
  final Widget coreTree = Directionality(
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
  );

  if (harness == null) {
    return coreTree;
  }

  return ProviderScope(
    overrides: <Override>[
      localVaultProvider.overrideWithValue(harness.vault),
      domainEventBusProvider.overrideWithValue(harness.eventBus),
      nativeSensoryBridgeProvider.overrideWithValue(harness.sensoryBridge),
      midiPlaybackControllerProvider
          .overrideWithValue(harness.playbackController),
      onboardingControllerProvider.overrideWith(
        (Ref ref) => harness.controller,
      ),
    ],
    child: coreTree,
  );
}

MidiSongData _loadRealMidi(String assetPath) {
  final Uint8List bytes = File(assetPath).readAsBytesSync();
  return const SmfMidiParser().parse(bytes);
}

void main() {
  group('1. OnboardingStateMachine Transitions, Events & Skip', () {
    test(
      'transitions sequentially awakening -> trial00a..00d -> calibration -> completed and emits OnboardingStepCompletedEvent',
      () async {
        final _OnboardingTestHarness harness = _OnboardingTestHarness();
        addTearDown(harness.dispose);

        final List<OnboardingStepCompletedEvent> emitted =
            <OnboardingStepCompletedEvent>[];
        final StreamSubscription<OnboardingStepCompletedEvent> sub = harness
            .eventBus
            .on<OnboardingStepCompletedEvent>()
            .listen(emitted.add);
        addTearDown(sub.cancel);

        expect(harness.controller.state.stage, OnboardingStageId.awakening);
        expect(harness.controller.state.isCompleted, isFalse);

        // 3 次心跳点击推进 awakening -> trial00a
        expect(harness.controller.tapAwakeningEgg(), isTrue);
        expect(harness.controller.tapAwakeningEgg(), isTrue);
        expect(harness.controller.state.stage, OnboardingStageId.awakening);
        expect(harness.controller.tapAwakeningEgg(), isTrue);
        expect(harness.controller.state.stage, OnboardingStageId.trial00a);

        // 依次完成 4 场试炼 -> calibration
        harness.controller.advanceCurrentTrial();
        expect(harness.controller.state.stage, OnboardingStageId.trial00b);

        harness.controller.advanceCurrentTrial();
        expect(harness.controller.state.stage, OnboardingStageId.trial00c);

        harness.controller.advanceCurrentTrial();
        expect(harness.controller.state.stage, OnboardingStageId.trial00d);

        harness.controller.advanceCurrentTrial();
        expect(harness.controller.state.stage, OnboardingStageId.calibration);

        // 完成校准 -> completed
        harness.controller.completeCalibration();
        expect(harness.controller.state.stage, OnboardingStageId.completed);
        expect(harness.controller.state.isCompleted, isTrue);
        expect(harness.controller.state.progressRatio, 1.0);
        expect(harness.controller.state.completedAtIso, isNotNull);

        await Future<void>.delayed(Duration.zero);
        expect(emitted.length, 6);
        expect(
          emitted.map((OnboardingStepCompletedEvent e) => e.stepId).toList(),
          equals(<String>[
            'awakening',
            'trial_00a',
            'trial_00b',
            'trial_00c',
            'trial_00d',
            'calibration',
          ]),
        );
        expect(
          emitted.every((OnboardingStepCompletedEvent e) => !e.skipped),
          isTrue,
        );
      },
    );

    test(
      'skipOnboarding transitions straight to completed with skipped=true and restartOnboarding preserves calibration offset',
      () async {
        final _OnboardingTestHarness harness = _OnboardingTestHarness();
        addTearDown(harness.dispose);

        final List<OnboardingStepCompletedEvent> emitted =
            <OnboardingStepCompletedEvent>[];
        final StreamSubscription<OnboardingStepCompletedEvent> sub = harness
            .eventBus
            .on<OnboardingStepCompletedEvent>()
            .listen(emitted.add);
        addTearDown(sub.cancel);

        harness.controller.jumpToStage(OnboardingStageId.trial00b);
        harness.controller.setManualCalibrationOffset(18);
        harness.controller.skipOnboarding();

        await Future<void>.delayed(Duration.zero);
        expect(harness.controller.state.isCompleted, isTrue);
        expect(harness.controller.state.hasSkippedOnboarding, isTrue);
        expect(emitted.length, 1);
        expect(emitted.single.stepId, 'trial_00b');
        expect(emitted.single.skipped, isTrue);

        harness.controller.restartOnboarding();
        expect(harness.controller.state.stage, OnboardingStageId.awakening);
        expect(harness.controller.state.awakeningTaps, 0);
        expect(harness.controller.state.hasSkippedOnboarding, isFalse);
        expect(harness.controller.state.calibratedOffsetMs, 18);
      },
    );
  });

  group('2. Awakening Haptics, Sanctuary Coachmark & ILocalVault Persistence', () {
    test(
      '3 rhythmic tapAwakeningEgg taps trigger beatPulse haptics when enabled and round-trip cleanly through ILocalVault',
      () async {
        final _OnboardingTestHarness harness = _OnboardingTestHarness();
        addTearDown(harness.dispose);

        expect(harness.controller.tapAwakeningEgg(), isTrue);
        expect(harness.controller.state.awakeningTaps, 1);
        expect(harness.controller.tapAwakeningEgg(), isTrue);
        expect(harness.controller.state.awakeningTaps, 2);
        expect(harness.controller.tapAwakeningEgg(), isTrue);
        expect(harness.controller.state.awakeningTaps, 3);
        expect(harness.controller.state.stage, OnboardingStageId.trial00a);
        // 离开 awakening 后的多余点击安全返回 false
        expect(harness.controller.tapAwakeningEgg(), isFalse);

        expect(harness.sensoryBridge.haptics.length, 3);
        expect(
          harness.sensoryBridge.haptics.every(
            (RecordedHapticCall c) => c.pattern == HapticPatternId.beatPulse,
          ),
          isTrue,
        );

        harness.controller.setManualCalibrationOffset(-22);
        harness.controller.skipOnboarding();
        expect(harness.controller.state.shouldShowSanctuaryCoachmark, isTrue);
        harness.controller.markSanctuaryCoachmarkSeen();
        expect(harness.controller.state.hasSeenSanctuaryCoachmark, isTrue);
        expect(harness.controller.state.shouldShowSanctuaryCoachmark, isFalse);

        await harness.controller.persistToVault();

        // 在全新控制器实例上从同一个 ILocalVault 恢复状态
        final StreamDomainEventBus bus2 = StreamDomainEventBus();
        AudioLatencyProfile restoredProfile = AudioLatencyProfile.defaults;
        final OnboardingController restored = OnboardingController(
          vault: harness.vault,
          eventBus: bus2,
          readLatencyProfile: () => restoredProfile,
          writeLatencyProfile: (AudioLatencyProfile next) {
            restoredProfile = next;
          },
        );
        addTearDown(() async {
          restored.dispose();
          await bus2.dispose();
        });

        await restored.hydrateFromVault();
        expect(restored.state.stage, OnboardingStageId.completed);
        expect(restored.state.awakeningTaps, 3);
        expect(restored.state.calibratedOffsetMs, -22);
        expect(restored.state.hasSeenSanctuaryCoachmark, isTrue);
        expect(restored.state.hasSkippedOnboarding, isTrue);
        expect(restoredProfile.offsetMs, -22);

        // 验证 hapticsEnabled == false 时零震动调用
        final _OnboardingTestHarness silentHarness = _OnboardingTestHarness(
          initialLatency: AudioLatencyProfile(hapticsEnabled: false),
        );
        addTearDown(silentHarness.dispose);
        silentHarness.controller.tapAwakeningEgg();
        expect(silentHarness.sensoryBridge.haptics, isEmpty);
      },
    );
  });

  group('3. 8-Tap Trimmed-Mean Latency Calibration & AudioLatencyProfile Sync', () {
    test(
      '8-tap calibration drops extreme min/max outliers, clamps -120..+120ms, and syncs audioLatencyProfileProvider',
      () {
        final ProviderContainer container = ProviderContainer(
          overrides: <Override>[
            localVaultProvider.overrideWithValue(InMemoryLocalVault()),
            nativeSensoryBridgeProvider.overrideWithValue(FakeSensoryBridge()),
          ],
        );
        addTearDown(container.dispose);

        final OnboardingController controller =
            container.read(onboardingControllerProvider.notifier);

        // 注入含极端高低噪点（-240ms -> 钳位 -120ms，+250ms -> 钳位 +120ms）的 8 次采样
        // 排序后：[-120, 22, 23, 24, 24, 25, 26, 120]
        // 剔除最小 -120 与最大 120 后，中间 6 项均值 = (22+23+24+24+25+26)/6 = 24ms
        const List<double> rawSamples = <double>[
          -240.0,
          22.0,
          26.0,
          24.0,
          25.0,
          23.0,
          24.0,
          250.0,
        ];
        for (int i = 0; i < rawSamples.length; i++) {
          controller.recordCalibrationTap(rawSamples[i]);
          if (i < 7) {
            expect(container.read(audioLatencyProfileProvider).offsetMs, 0);
          }
        }

        final OnboardingState stateAfter8 =
            container.read(onboardingControllerProvider);
        expect(stateAfter8.calibrationSampleCount, 8);
        expect(stateAfter8.calibratedOffsetMs, 24);
        expect(container.read(audioLatencyProfileProvider).offsetMs, 24);

        // 手动滑块越界钳位与一键重置校验
        controller.setManualCalibrationOffset(-185);
        expect(
          container.read(onboardingControllerProvider).calibratedOffsetMs,
          -120,
        );
        expect(container.read(audioLatencyProfileProvider).offsetMs, -120);

        controller.setManualCalibrationOffset(190);
        expect(
          container.read(onboardingControllerProvider).calibratedOffsetMs,
          120,
        );
        expect(container.read(audioLatencyProfileProvider).offsetMs, 120);

        controller.resetCalibration();
        expect(
          container.read(onboardingControllerProvider).calibrationSampleCount,
          0,
        );
        expect(
          container.read(onboardingControllerProvider).calibratedOffsetMs,
          0,
        );
        expect(container.read(audioLatencyProfileProvider).offsetMs, 0);
      },
    );
  });

  group('4. Dual-Theme & Responsive iPhone (390x844) / iPad (820x1180) Widget Rendering', () {
    const List<Size> targetViewports = <Size>[
      Size(390.0, 844.0),
      Size(820.0, 1180.0),
    ];

    testWidgets(
      'AwakeningScreen renders cleanly across 390x844 & 820x1180 in Dark/Light themes and advances after 3 egg taps',
      (WidgetTester tester) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final List<KinThemeData> themes = <KinThemeData>[
          const TwilightConservatoryFactory().buildTheme(),
          const SunlitMeadowFactory().buildTheme(),
        ];

        for (final Size viewport in targetViewports) {
          await tester.binding.setSurfaceSize(viewport);
          for (final KinThemeData theme in themes) {
            final _OnboardingTestHarness harness = _OnboardingTestHarness();
            addTearDown(harness.dispose);
            bool completedCallbackFired = false;

            await tester.pumpWidget(
              _wrapViewport(
                theme: theme,
                viewport: viewport,
                harness: harness,
                child: AwakeningScreen(
                  controller: harness.controller,
                  enableLiveTicker: false,
                  onCompleted: () => completedCallbackFired = true,
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.text('Three heartbeats awaken your first Kin.'),
              findsOneWidget,
            );
            expect(find.byKey(const Key('awakening_pip_0')), findsOneWidget);
            expect(find.byKey(const Key('awakening_pip_1')), findsOneWidget);
            expect(find.byKey(const Key('awakening_pip_2')), findsOneWidget);

            for (final Element el in find.byType(KinButton).evaluate()) {
              expect(el.size!.width, greaterThanOrEqualTo(48.0));
              expect(el.size!.height, greaterThanOrEqualTo(48.0));
            }

            await tester.tap(find.byKey(const Key('awakening_egg_tap')));
            await tester.pump();
            await tester.tap(find.byKey(const Key('awakening_egg_tap')));
            await tester.pump();
            await tester.tap(find.byKey(const Key('awakening_egg_tap')));
            await tester.pumpAndSettle();

            expect(
              harness.controller.state.stage,
              OnboardingStageId.trial00a,
            );
            expect(completedCallbackFired, isTrue);
            expect(tester.takeException(), isNull);
          }
        }
      },
    );

    testWidgets(
      'GuidedTrialFlowScreen renders all 4 trials (00a..00d) on 390x844 & 820x1180 across Dark/Light themes with zero overflow',
      (WidgetTester tester) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final KinThemeData dark =
            const TwilightConservatoryFactory().buildTheme();
        final KinThemeData light = const SunlitMeadowFactory().buildTheme();

        final Map<OnboardingTrialId, MidiSongData> trialSongs =
            <OnboardingTrialId, MidiSongData>{
          for (final OnboardingTrialId trial in OnboardingTrialId.values)
            trial: _loadRealMidi(trial.midiAssetPath),
        };

        for (final Size viewport in targetViewports) {
          await tester.binding.setSurfaceSize(viewport);
          for (final OnboardingTrialId trial in OnboardingTrialId.values) {
            for (final KinThemeData theme in <KinThemeData>[dark, light]) {
              final _OnboardingTestHarness harness = _OnboardingTestHarness(
                initialState: OnboardingState(stage: trial.stage),
              );
              addTearDown(harness.dispose);

              await tester.pumpWidget(
                _wrapViewport(
                  theme: theme,
                  viewport: viewport,
                  harness: harness,
                  child: GuidedTrialFlowScreen(
                    controller: harness.controller,
                    trialOverride: trial,
                    songOverride: trialSongs[trial],
                    enableLiveTicker: false,
                    autoSimulatePreviewMs: 420.0,
                  ),
                ),
              );
              await tester.pumpAndSettle();
              expect(
                tester.takeException(),
                isNull,
                reason:
                    'GuidedTrialFlowScreen overflowed on ${trial.id} at $viewport (${theme.name})',
              );
              expect(find.text('${trial.trialNumber}/4'), findsOneWidget);
              expect(find.text('${trial.bpm} BPM'), findsWidgets);
              expect(find.byKey(const Key('trial_skip_btn')), findsOneWidget);
            }
          }
        }
      },
    );

    testWidgets(
      'CalibrationLabScreen & FieldCodexPanel render cleanly across 390x844 & 820x1180 in Dark/Light themes and handle interactions',
      (WidgetTester tester) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final List<KinThemeData> themes = <KinThemeData>[
          const TwilightConservatoryFactory().buildTheme(),
          const SunlitMeadowFactory().buildTheme(),
        ];

        for (final Size viewport in targetViewports) {
          await tester.binding.setSurfaceSize(viewport);
          for (final KinThemeData theme in themes) {
            final _OnboardingTestHarness harness = _OnboardingTestHarness(
              initialState:
                  OnboardingState(stage: OnboardingStageId.calibration),
            );
            addTearDown(harness.dispose);
            bool calibrationDone = false;

            await tester.pumpWidget(
              _wrapViewport(
                theme: theme,
                viewport: viewport,
                harness: harness,
                child: CalibrationLabScreen(
                  controller: harness.controller,
                  enableLiveTicker: false,
                  simulatedTapOffsetMs: 16.0,
                  onComplete: () => calibrationDone = true,
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            for (int i = 0; i < 8; i++) {
              await tester.tap(find.byKey(const Key('calibration_tap_btn')));
              await tester.pump();
            }
            expect(harness.controller.state.calibratedOffsetMs, 16);
            expect(harness.latencyProfile.offsetMs, 16);
            expect(
              find.byKey(const Key('calibration_offset_badge')),
              findsOneWidget,
            );

            await tester.tap(find.byKey(const Key('calibration_confirm_btn')));
            await tester.pumpAndSettle();
            expect(calibrationDone, isTrue);
            expect(harness.controller.state.isCompleted, isTrue);
            expect(tester.takeException(), isNull);

            // 验证 FieldCodexPanel（Modal 形态与分类筛选 + Close 按钮）
            bool codexClosed = false;
            await tester.pumpWidget(
              _wrapViewport(
                theme: theme,
                viewport: viewport,
                child: FieldCodexPanel(
                  asModalSheet: true,
                  onClose: () => codexClosed = true,
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(find.text('Beat Windows & Cadence'), findsOneWidget);
            expect(
              find.text('Elemental Relics & 2pc/4pc Synergies'),
              findsOneWidget,
            );

            await tester.tap(find.text('Sanctuary'));
            await tester.pumpAndSettle();
            expect(
              find.text('Sanctuary Choir, Treats & Evolution'),
              findsOneWidget,
            );
            expect(find.text('Beat Windows & Cadence'), findsNothing);

            await tester.tap(find.bySemanticsLabel('Close'));
            await tester.pumpAndSettle();
            expect(codexClosed, isTrue);
            expect(tester.takeException(), isNull);
          }
        }
      },
    );
  });
}

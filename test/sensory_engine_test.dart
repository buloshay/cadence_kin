import 'dart:async';
import 'dart:io';

import 'package:cadence_kin/core/core.dart';
import 'package:cadence_kin/sensory_engine/sensory_engine.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _CustomCrystalOrganStrategy implements ISensoryMaterialStrategy {
  const _CustomCrystalOrganStrategy();

  @override
  String get timbreId => 'crystal_organ';

  @override
  String get displayName => 'Crystal Organ';

  @override
  int get midiChannel => 4;

  @override
  KinSpecies? get boundSpecies => null;

  @override
  int get signaturePitch => 60;

  @override
  double get hapticSharpness => 0.72;

  @override
  double get hapticIntensity => 0.77;

  @override
  int get attackMs => 18;

  @override
  int get decayMs => 480;

  @override
  SensoryImpactDescriptor describeImpact(double normalizedForce) {
    final double clamped = normalizedForce.clamp(0.0, 1.0);
    return SensoryImpactDescriptor(
      timbreId: timbreId,
      midiChannel: midiChannel,
      clampedForce: clamped,
      effectiveIntensity: (hapticIntensity * clamped).clamp(0.0, 1.0),
      effectiveSharpness: hapticSharpness,
      envelopeDurationMs: attackMs + decayMs,
      recommendedPitch: signaturePitch,
      recommendedVelocity: (40 + clamped * 80).round().clamp(1, 127),
      summary: 'Crystal Organ custom harmonic swell',
    );
  }
}

Uint8List _readRealMidiBytes(String filename) {
  final File file = File('assets/midi/$filename');
  expect(file.existsSync(), isTrue, reason: 'Missing MIDI asset: $filename');
  return file.readAsBytesSync();
}

MidiSongData _parseRealMidiAsset(SmfMidiParser parser, String filename) {
  return parser.parse(_readRealMidiBytes(filename));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const SmfMidiParser midiParser = SmfMidiParser();

  group('SensoryMaterialStrategy & SensoryMaterialRegistry', () {
    test('validates all 5 built-in timbre strategies and force descriptors', () {
      final SensoryMaterialRegistry registry = SensoryMaterialRegistry();

      expect(registry.strategies.length, equals(5));
      expect(
        registry.registeredTimbreIds,
        containsAll(<String>[
          'solar_harp',
          'tide_flute',
          'astral_carillon',
          'ember_drum',
          'percussion',
        ]),
      );

      expect(
        registry.resolveForSpecies(KinSpecies.lyra).timbreId,
        equals('solar_harp'),
      );
      expect(
        registry.resolveForSpecies(KinSpecies.vesper).timbreId,
        equals('tide_flute'),
      );
      expect(
        registry.resolveForSpecies(KinSpecies.chime).timbreId,
        equals('astral_carillon'),
      );
      expect(
        registry.resolveForSpecies(KinSpecies.taiko).timbreId,
        equals('ember_drum'),
      );

      expect(registry.resolveForChannel(0).timbreId, equals('solar_harp'));
      expect(registry.resolveForChannel(1).timbreId, equals('tide_flute'));
      expect(registry.resolveForChannel(2).timbreId, equals('astral_carillon'));
      expect(registry.resolveForChannel(3).timbreId, equals('ember_drum'));
      expect(registry.resolveForChannel(9).timbreId, equals('percussion'));

      for (final ISensoryMaterialStrategy strategy in registry.strategies) {
        expect(strategy.hapticSharpness, inInclusiveRange(0.0, 1.0));
        expect(strategy.hapticIntensity, inInclusiveRange(0.0, 1.0));
        expect(strategy.attackMs, greaterThan(0));
        expect(strategy.decayMs, greaterThan(0));

        final SensoryImpactDescriptor gentle = strategy.describeImpact(-0.5);
        final SensoryImpactDescriptor strong = strategy.describeImpact(1.8);
        expect(gentle.clampedForce, equals(0.0));
        expect(strong.clampedForce, equals(1.0));
        expect(
          strong.effectiveIntensity,
          greaterThan(gentle.effectiveIntensity),
        );
        expect(
          strong.recommendedVelocity,
          greaterThan(gentle.recommendedVelocity),
        );
        expect(
          strong.envelopeDurationMs,
          greaterThanOrEqualTo(gentle.envelopeDurationMs),
        );
      }
    });

    test('supports Open-Closed Principle registration and safe fallback', () {
      final SensoryMaterialRegistry registry = SensoryMaterialRegistry();
      expect(registry.tryResolveByTimbreId('crystal_organ'), isNull);
      expect(registry.resolveForChannel(14).timbreId, equals('solar_harp'));

      registry.register(const _CustomCrystalOrganStrategy());
      expect(
        registry.tryResolveByTimbreId('crystal_organ')?.midiChannel,
        equals(4),
      );
      expect(registry.resolveForChannel(4).timbreId, equals('crystal_organ'));
    });
  });

  group('MidiPlaybackController with Real SMF Type-1 Assets & Ensemble Mixer', () {
    test('plays 01_sunlit_glade.mid emitting BeatTickEvent and multi-stem notes', () async {
      final StreamDomainEventBus bus = StreamDomainEventBus();
      final FakeSensoryBridge bridge = FakeSensoryBridge();
      final MidiSongData glade = _parseRealMidiAsset(
        midiParser,
        '01_sunlit_glade.mid',
      );

      final List<BeatTickEvent> beatEvents = <BeatTickEvent>[];
      final List<MidiStemNoteEvent> stemEvents = <MidiStemNoteEvent>[];
      final StreamSubscription<BeatTickEvent> beatSub =
          bus.on<BeatTickEvent>().listen(beatEvents.add);
      final StreamSubscription<MidiStemNoteEvent> stemSub =
          bus.on<MidiStemNoteEvent>().listen(stemEvents.add);

      final MidiPlaybackController controller = MidiPlaybackController(
        eventBus: bus,
        sensoryBridge: bridge,
        initialSong: glade,
        loop: false,
      );

      // Initial loadSong cuts any residual notes via stopAll()
      expect(bridge.stopAllCount, equals(1));
      expect(controller.isPlaying, isTrue);
      expect(controller.songDurationMs, greaterThan(5000.0));

      for (int frame = 0; frame < 60; frame++) {
        controller.update(100.0);
      }

      expect(beatEvents, isNotEmpty);
      expect(beatEvents.first.beatIndex, equals(0));
      for (int i = 1; i < beatEvents.length; i++) {
        expect(beatEvents[i].beatIndex, equals(beatEvents[i - 1].beatIndex + 1));
      }

      expect(stemEvents.length, equals(bridge.midiNotes.length));
      expect(stemEvents, isNotEmpty);

      final Set<int> observedChannels =
          bridge.midiNotes.map((RecordedMidiNoteCall c) => c.channel).toSet();
      expect(observedChannels.length, greaterThanOrEqualTo(3));

      await controller.pause();
      expect(controller.isPlaying, isFalse);
      expect(bridge.isPaused, isTrue);
      final int notesBeforePausedUpdate = bridge.midiNotes.length;
      controller.update(500.0);
      expect(bridge.midiNotes.length, equals(notesBeforePausedUpdate));

      // play() wakes paused native audio session via resume()
      controller.play();
      expect(controller.isPlaying, isTrue);
      expect(bridge.isPaused, isFalse);
      expect(bridge.callOrder.last, equals('resume'));

      final int stopCountBeforeStop = bridge.stopAllCount;
      await controller.stop();
      expect(controller.isPlaying, isFalse);
      expect(controller.currentSongMs, equals(0.0));
      expect(bridge.stopAllCount, equals(stopCountBeforeStop + 1));

      await beatSub.cancel();
      await stemSub.cancel();
      await bus.dispose();
    });

    test('filters muted and soloed stems in Live Ensemble Mixer accurately', () async {
      final StreamDomainEventBus bus = StreamDomainEventBus();
      final FakeSensoryBridge bridge = FakeSensoryBridge();
      final MidiSongData glade = _parseRealMidiAsset(
        midiParser,
        '01_sunlit_glade.mid',
      );

      final List<MidiStemNoteEvent> stemEvents = <MidiStemNoteEvent>[];
      final List<BeatTickEvent> beatEvents = <BeatTickEvent>[];
      final StreamSubscription<MidiStemNoteEvent> stemSub =
          bus.on<MidiStemNoteEvent>().listen(stemEvents.add);
      final StreamSubscription<BeatTickEvent> beatSub =
          bus.on<BeatTickEvent>().listen(beatEvents.add);

      final MidiPlaybackController controller = MidiPlaybackController(
        eventBus: bus,
        sensoryBridge: bridge,
      );
      controller.loadSong(glade, loop: false);
      expect(bridge.stopAllCount, equals(1));

      // Mute Ember Drum (Ch 3) and Percussion (Ch 9)
      controller.setChannelMuted(3, true);
      controller.setChannelMuted(9, true);
      expect(controller.mutedChannels, equals(<int>{3, 9}));
      expect(controller.isChannelAudible(3), isFalse);
      expect(controller.isChannelAudible(9), isFalse);
      expect(controller.isChannelAudible(0), isTrue);

      controller.update(4000.0);
      expect(bridge.midiNotes, isNotEmpty);
      expect(
        bridge.midiNotes.any(
          (RecordedMidiNoteCall n) => n.channel == 3 || n.channel == 9,
        ),
        isFalse,
      );
      expect(
        stemEvents.any(
          (MidiStemNoteEvent e) => e.channel == 3 || e.channel == 9,
        ),
        isFalse,
      );

      // Solo Ember Drum (Ch 3) — solo overrides mute matrix while active
      bridge.reset();
      stemEvents.clear();
      beatEvents.clear();
      controller.seekToMs(0.0);
      controller.setSoloChannel(3);
      expect(controller.soloChannel, equals(3));
      expect(controller.isChannelAudible(3), isTrue);
      expect(controller.isChannelAudible(0), isFalse);
      expect(controller.isChannelAudible(1), isFalse);
      expect(controller.isChannelAudible(2), isFalse);

      controller.update(6000.0);
      expect(beatEvents, isNotEmpty);
      expect(bridge.midiNotes, isNotEmpty);
      for (final RecordedMidiNoteCall call in bridge.midiNotes) {
        expect(call.channel, equals(3));
        expect(call.timbre, equals('ember_drum'));
      }
      for (final MidiStemNoteEvent event in stemEvents) {
        expect(event.channel, equals(3));
      }

      // Clearing solo restores previous mute matrix
      controller.setSoloChannel(null);
      expect(controller.soloChannel, isNull);
      expect(controller.isChannelAudible(3), isFalse);
      expect(controller.isChannelAudible(0), isTrue);

      await stemSub.cancel();
      await beatSub.cancel();
      await bus.dispose();
    });

    test('handles multi-tempo 20_boss_silent_maestro.mid, seekToMs, and looping without seam duplicates', () async {
      final StreamDomainEventBus bus = StreamDomainEventBus();
      final FakeSensoryBridge bridge = FakeSensoryBridge();
      final MidiSongData maestro = _parseRealMidiAsset(
        midiParser,
        '20_boss_silent_maestro.mid',
      );

      final List<BeatTickEvent> beatEvents = <BeatTickEvent>[];
      final StreamSubscription<BeatTickEvent> beatSub =
          bus.on<BeatTickEvent>().listen(beatEvents.add);

      final MidiPlaybackController controller = MidiPlaybackController(
        eventBus: bus,
        sensoryBridge: bridge,
        initialSong: maestro,
        loop: true,
      );

      // Play across entire Boss track + wrap into loop 2
      final double totalMs = controller.songDurationMs;
      expect(totalMs, greaterThan(10000.0));

      double stepped = 0.0;
      while (stepped < totalMs + 1500.0) {
        controller.update(250.0);
        stepped += 250.0;
      }

      expect(controller.loopCount, equals(1));
      expect(controller.isPlaying, isTrue);

      // Ensure phantom EndOfTrack boundary beat at songDurationMs was not emitted
      expect(
        beatEvents.any((BeatTickEvent b) => b.songTimeMs >= totalMs - 1e-3),
        isFalse,
      );

      final Set<int> roundedBpms =
          beatEvents.map((BeatTickEvent b) => b.bpm.round()).toSet();
      expect(roundedBpms, containsAll(<int>[164, 174]));

      // Verify non-loop termination after seek near end
      controller.loop = false;
      controller.seekToMs(totalMs - 200.0);
      controller.update(500.0);
      expect(controller.isPlaying, isFalse);
      expect(controller.currentSongMs, closeTo(totalMs, 0.01));

      await beatSub.cancel();
      await bus.dispose();
    });

    test('applies offsetMs calibration shift, guards NaN/Infinity deltaMs, and cuts notes on loadSong', () async {
      final StreamDomainEventBus bus = StreamDomainEventBus();
      final FakeSensoryBridge bridge = FakeSensoryBridge();
      final MidiSongData glade = _parseRealMidiAsset(
        midiParser,
        '01_sunlit_glade.mid',
      );
      final MidiSongData maestro = _parseRealMidiAsset(
        midiParser,
        '20_boss_silent_maestro.mid',
      );

      final MidiPlaybackController unshifted = MidiPlaybackController(
        eventBus: bus,
        sensoryBridge: bridge,
        latencyProfile: AudioLatencyProfile(offsetMs: 0, tempoScale: 1.0),
        initialSong: glade,
        loop: false,
      );

      final FakeSensoryBridge shiftedBridge = FakeSensoryBridge();
      final MidiPlaybackController shifted = MidiPlaybackController(
        eventBus: bus,
        sensoryBridge: shiftedBridge,
        latencyProfile: AudioLatencyProfile(offsetMs: 80, tempoScale: 1.0),
        initialSong: glade,
        loop: false,
      );

      // Initial loadSong triggered stopAll()
      expect(shiftedBridge.stopAllCount, equals(1));

      unshifted.update(300.0);
      shifted.update(300.0);

      final BeatClockSnapshot unshiftedSnap = unshifted.currentBeatSnapshot!;
      final BeatClockSnapshot shiftedSnap = shifted.currentBeatSnapshot!;

      expect(unshiftedSnap.effectiveSongMs, closeTo(300.0, 0.01));
      expect(shiftedSnap.effectiveSongMs, closeTo(220.0, 0.01));
      expect(
        shiftedSnap.beatPhase,
        isNot(closeTo(unshiftedSnap.beatPhase, 0.01)),
      );

      // NaN, +Infinity, and -Infinity must not throw, hang, or corrupt currentSongMs
      shifted.update(double.nan);
      shifted.update(double.infinity);
      shifted.update(double.negativeInfinity);
      shifted.seekToMs(double.nan);
      expect(shifted.currentSongMs, closeTo(300.0, 0.01));

      // Switching songs via loadSong invokes stopAll() before resetting timeline
      shifted.loadSong(maestro, loop: true);
      expect(shiftedBridge.stopAllCount, equals(2));
      expect(shifted.currentSongMs, equals(0.0));

      // play() invokes resume() on native bridge
      await shifted.pause();
      expect(shiftedBridge.isPaused, isTrue);
      shifted.play();
      expect(shiftedBridge.isPaused, isFalse);
      expect(shiftedBridge.callOrder.last, equals('resume'));

      await bus.dispose();
    });

    test('SmfMidiParser skips non-MTrk extension chunks without dropping final MTrk', () {
      final Uint8List rawGlade = _readRealMidiBytes('01_sunlit_glade.mid');
      final MidiSongData baseline = midiParser.parse(rawGlade);
      expect(baseline.trackCount, equals(6));

      // Splice an unknown 12-byte chunk ('XEXT' + length 4 + 4 payload bytes) after 14-byte MThd
      final List<int> spliced = <int>[
        ...rawGlade.sublist(0, 14),
        0x58, 0x45, 0x58, 0x54, // 'XEXT'
        0x00, 0x00, 0x00, 0x04, // chunk length = 4
        0xDE, 0xAD, 0xBE, 0xEF, // payload
        ...rawGlade.sublist(14),
      ];

      final MidiSongData parsedWithUnknown = midiParser.parse(
        Uint8List.fromList(spliced),
      );
      expect(parsedWithUnknown.trackCount, equals(6));
      expect(parsedWithUnknown.notes.length, equals(baseline.notes.length));
      expect(parsedWithUnknown.tracks.last.index, equals(5));
    });
  });

  group('SensoryFeedbackDispatcher Observer & Haptics Gate', () {
    test('dispatches audio and haptics for all domain events and syncs volume', () async {
      final StreamDomainEventBus bus = StreamDomainEventBus();
      final FakeSensoryBridge bridge = FakeSensoryBridge();

      final SensoryFeedbackDispatcher dispatcher = SensoryFeedbackDispatcher(
        eventBus: bus,
        sensoryBridge: bridge,
        initialProfile: AudioLatencyProfile(
          masterVolume: 0.72,
          hapticsEnabled: true,
        ),
      );

      expect(bridge.masterVolume, closeTo(0.72, 0.001));

      bus.publish(
        const BeatTickEvent(
          timestampMs: 50,
          beatIndex: 0,
          barIndex: 0,
          beatInBar: 0,
          bpm: 120.0,
          songTimeMs: 0.0,
        ),
      );
      bus.publish(
        const CombatStrikeEvent(
          timestampMs: 100,
          judgment: BeatJudgment.perfect,
          damage: 150,
          comboCount: 12,
          timingDeltaMs: 4.0,
        ),
      );
      bus.publish(
        const ParrySuccessEvent(
          timestampMs: 160,
          reflectedDamage: 240,
          timingDeltaMs: -6.0,
          synergyGain: 0.35,
        ),
      );
      bus.publish(
        const DashEvadeEvent(
          timestampMs: 220,
          judgment: BeatJudgment.great,
          invulnerableMs: 240,
          angleRadians: 0.5,
        ),
      );
      bus.publish(
        const BossPhaseShiftEvent(
          timestampMs: 300,
          bossId: 'silent_maestro',
          phaseLabel: 'OVERDRIVE',
          phaseIndex: 3,
          bpm: 174.0,
        ),
      );
      bus.publish(
        const KinPettedEvent(
          timestampMs: 400,
          species: KinSpecies.vesper,
          strokeVelocity: 420.0,
          affectionGain: 5,
        ),
      );
      bus.publish(
        const KinFedEvent(
          timestampMs: 500,
          species: KinSpecies.taiko,
          treatId: 'amber_berry',
          xpGain: 40,
          moodAfter: KinMood.harmonious,
        ),
      );
      bus.publish(
        const KinEvolvedEvent(
          timestampMs: 600,
          species: KinSpecies.chime,
          fromTier: KinEvolutionTier.hatchling,
          toTier: KinEvolutionTier.resonant,
          level: 10,
        ),
      );
      bus.publish(
        const AchievementUnlockedEvent(
          timestampMs: 700,
          achievementId: 'first_resonant_kin',
          title: 'First Resonance',
          rewardShards: 50,
        ),
      );
      // MidiStemNoteEvent should not duplicate playback inside dispatcher
      final int notesBeforeStemEvent = bridge.midiNotes.length;
      bus.publish(
        const MidiStemNoteEvent(
          timestampMs: 750,
          channel: 0,
          pitch: 69,
          velocity: 96,
          durationMs: 220.0,
          songTimeMs: 750.0,
        ),
      );
      expect(bridge.midiNotes.length, equals(notesBeforeStemEvent));
      expect(dispatcher.handledEventCount, equals(9));

      final Set<HapticPatternId> observedHaptics =
          bridge.haptics.map((RecordedHapticCall h) => h.pattern).toSet();
      expect(
        observedHaptics,
        containsAll(<HapticPatternId>[
          HapticPatternId.beatPulse,
          HapticPatternId.perfectHit,
          HapticPatternId.parryClang,
          HapticPatternId.dashWhoosh,
          HapticPatternId.bossShift,
          HapticPatternId.kinPurr,
          HapticPatternId.evolutionChime,
        ]),
      );

      final Set<String> observedTimbres =
          bridge.midiNotes.map((RecordedMidiNoteCall n) => n.timbre).toSet();
      expect(
        observedTimbres,
        containsAll(<String>[
          'solar_harp',
          'tide_flute',
          'astral_carillon',
          'ember_drum',
        ]),
      );

      await dispatcher.dispose();
      expect(dispatcher.isDisposed, isTrue);

      // Publishing after dispose triggers neither notes nor haptics
      bridge.reset();
      bus.publish(
        const ParrySuccessEvent(
          timestampMs: 900,
          reflectedDamage: 100,
          timingDeltaMs: 0.0,
          synergyGain: 0.2,
        ),
      );
      expect(bridge.midiNotes, isEmpty);
      expect(bridge.haptics, isEmpty);

      await bus.dispose();
    });

    test('strictly blocks triggerHaptic when hapticsEnabled is false', () async {
      final StreamDomainEventBus bus = StreamDomainEventBus();
      final FakeSensoryBridge bridge = FakeSensoryBridge();

      final SensoryFeedbackDispatcher dispatcher = SensoryFeedbackDispatcher(
        eventBus: bus,
        sensoryBridge: bridge,
        activeCompanion: KinSpecies.taiko,
        initialProfile: AudioLatencyProfile(
          hapticsEnabled: false,
          masterVolume: 0.50,
        ),
      );

      expect(bridge.masterVolume, closeTo(0.50, 0.001));

      bus.publish(
        const BeatTickEvent(
          timestampMs: 10,
          beatIndex: 0,
          barIndex: 0,
          beatInBar: 0,
          bpm: 120.0,
          songTimeMs: 0.0,
        ),
      );
      bus.publish(
        const CombatStrikeEvent(
          timestampMs: 20,
          judgment: BeatJudgment.perfect,
          damage: 120,
          comboCount: 4,
          timingDeltaMs: 2.0,
        ),
      );
      bus.publish(
        const ParrySuccessEvent(
          timestampMs: 30,
          reflectedDamage: 180,
          timingDeltaMs: 1.0,
          synergyGain: 0.5,
        ),
      );
      bus.publish(
        const KinPettedEvent(
          timestampMs: 40,
          species: KinSpecies.lyra,
          strokeVelocity: 500.0,
          affectionGain: 4,
        ),
      );
      bus.publish(
        const KinEvolvedEvent(
          timestampMs: 50,
          species: KinSpecies.lyra,
          fromTier: KinEvolutionTier.hatchling,
          toTier: KinEvolutionTier.resonant,
          level: 10,
        ),
      );

      // Audio notes still play, while haptics remain strictly empty
      expect(bridge.midiNotes, isNotEmpty);
      expect(bridge.haptics, isEmpty);

      // Re-enabling haptics via updateLatencyProfile restores haptic output and syncs volume
      dispatcher.updateLatencyProfile(
        AudioLatencyProfile(
          hapticsEnabled: true,
          masterVolume: 0.95,
        ),
      );
      expect(bridge.masterVolume, closeTo(0.95, 0.001));

      bus.publish(
        const ParrySuccessEvent(
          timestampMs: 60,
          reflectedDamage: 200,
          timingDeltaMs: 0.0,
          synergyGain: 0.4,
        ),
      );
      expect(bridge.haptics.length, equals(1));
      expect(bridge.haptics.first.pattern, equals(HapticPatternId.parryClang));

      await dispatcher.dispose();
      await bus.dispose();
    });
  });

  group('MethodChannel Bridges Resilience & Wire Contract', () {
    const MethodChannel sensoryChannel = MethodChannel(
      MethodChannelSensoryBridge.channelName,
    );
    const MethodChannel billingChannel = MethodChannel(
      MethodChannelBillingBridge.channelName,
    );

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(sensoryChannel, null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(billingChannel, null);
    });

    test('degrades safely on MissingPluginException without native host', () async {
      final MethodChannelSensoryBridge sensoryBridge =
          MethodChannelSensoryBridge();
      await sensoryBridge.warmup();
      await sensoryBridge.playMidiNote(
        channel: 0,
        timbre: 'solar_harp',
        pitch: 69,
        velocity: 100,
        durationMs: 250,
      );
      await sensoryBridge.triggerHaptic(
        pattern: HapticPatternId.perfectHit,
        intensity: 0.8,
      );
      await sensoryBridge.setMasterVolume(0.75);
      await sensoryBridge.pause();
      await sensoryBridge.resume();
      await sensoryBridge.stopAll();

      expect(sensoryBridge.isDegraded, isTrue);
      expect(sensoryBridge.fallbackCount, equals(7));

      final MethodChannelBillingBridge billingBridge =
          MethodChannelBillingBridge();
      final List<StoreProductInfo> products =
          await billingBridge.queryProducts();
      expect(products, isEmpty);
      expect(billingBridge.isStoreAvailable, isFalse);

      final PurchaseOutcome purchase = await billingBridge.purchaseProduct(
        BillingProductCatalog.founderPass,
      );
      expect(purchase.status, equals(PurchaseStatus.unavailable));
      expect(purchase.productId, equals(BillingProductCatalog.founderPass));

      final PurchaseOutcome restore = await billingBridge.restorePurchases();
      expect(restore.status, equals(PurchaseStatus.unavailable));
    });

    test('verifies exact MethodChannel wire payloads and PlatformException safety', () async {
      final List<MethodCall> sensoryCalls = <MethodCall>[];
      bool throwOnNextSensory = false;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        sensoryChannel,
        (MethodCall call) async {
          sensoryCalls.add(call);
          if (throwOnNextSensory) {
            throw PlatformException(code: 'AUDIO_BUSY', message: 'Device busy');
          }
          return null;
        },
      );

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        billingChannel,
        (MethodCall call) async {
          if (call.method == 'queryProducts') {
            return <Map<String, Object>>[
              <String, Object>{
                'productId': BillingProductCatalog.founderPass,
                'title': 'Founder Sanctuary Pass',
                'description': 'Golden conservatory crest',
                'formattedPrice': r'$4.99',
                'rawPrice': 4.99,
                'currencyCode': 'USD',
                'isConsumable': false,
                'available': true,
              },
              <String, Object>{
                'productId': BillingProductCatalog.astralMelodyPack,
                'title': 'Unavailable Placeholder',
                'description': 'Not configured on store',
                'formattedPrice': r'$2.99',
                'rawPrice': 2.99,
                'currencyCode': 'USD',
                'isConsumable': false,
                'available': false,
              },
            ];
          }
          if (call.method == 'purchaseProduct') {
            final Object? rawArgs = call.arguments;
            String requestedId = '';
            if (rawArgs is Map<Object?, Object?>) {
              final Object? idVal = rawArgs['productId'];
              if (idVal is String) {
                requestedId = idVal;
              }
            }
            return <String, Object>{
              'status': 'purchased',
              'productId': requestedId,
              'transactionId': 'native_tx_901',
            };
          }
          if (call.method == 'restorePurchases') {
            return <String, Object>{
              'status': 'restored',
              'restoredProductIds': <String>[
                BillingProductCatalog.founderPass,
              ],
            };
          }
          return null;
        },
      );

      final MethodChannelSensoryBridge sensoryBridge =
          MethodChannelSensoryBridge();
      await sensoryBridge.warmup();
      await sensoryBridge.playMidiNote(
        channel: 2,
        timbre: 'astral_carillon',
        pitch: 81,
        velocity: 112,
        durationMs: 320,
      );
      await sensoryBridge.triggerHaptic(
        pattern: HapticPatternId.parryClang,
        intensity: 0.9,
      );

      expect(sensoryCalls.length, equals(3));
      expect(sensoryCalls[0].method, equals('warmup'));
      expect(sensoryCalls[1].method, equals('playMidiNote'));
      final Object? noteArgs = sensoryCalls[1].arguments;
      expect(noteArgs, isA<Map<Object?, Object?>>());
      if (noteArgs is Map<Object?, Object?>) {
        expect(noteArgs['channel'], equals(2));
        expect(noteArgs['timbre'], equals('astral_carillon'));
        expect(noteArgs['pitch'], equals(81));
        expect(noteArgs['velocity'], equals(112));
        expect(noteArgs['durationMs'], equals(320));
      }

      final Object? hapticArgs = sensoryCalls[2].arguments;
      if (hapticArgs is Map<Object?, Object?>) {
        expect(hapticArgs['pattern'], equals('parry_clang'));
        expect(hapticArgs['intensity'], equals(0.9));
      }

      throwOnNextSensory = true;
      await sensoryBridge.stopAll();
      expect(sensoryBridge.isDegraded, isTrue);
      expect(sensoryBridge.lastErrorCode, equals('AUDIO_BUSY'));

      final MethodChannelBillingBridge billingBridge =
          MethodChannelBillingBridge();
      final List<StoreProductInfo> products =
          await billingBridge.queryProducts();
      expect(billingBridge.isStoreAvailable, isTrue);
      expect(products.length, equals(1));
      expect(products.first.available, isTrue);
      expect(
        products.first.productId,
        equals(BillingProductCatalog.founderPass),
      );

      final PurchaseOutcome bought = await billingBridge.purchaseProduct(
        BillingProductCatalog.founderPass,
      );
      expect(bought.isSuccess, isTrue);
      expect(bought.transactionId, equals('native_tx_901'));

      final PurchaseOutcome restored = await billingBridge.restorePurchases();
      expect(restored.status, equals(PurchaseStatus.restored));
      expect(
        restored.restoredProductIds,
        contains(BillingProductCatalog.founderPass),
      );
    });

    test('returns empty list and isStoreAvailable false when native returns available: false', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        billingChannel,
        (MethodCall call) async {
          if (call.method == 'queryProducts') {
            return <Map<String, Object>>[
              <String, Object>{
                'productId': BillingProductCatalog.founderPass,
                'title': 'Placeholder Pass',
                'description': 'StoreKit unavailable in simulator',
                'formattedPrice': r'$4.99',
                'rawPrice': 4.99,
                'currencyCode': 'USD',
                'isConsumable': false,
                'available': false,
              },
            ];
          }
          return null;
        },
      );

      final MethodChannelBillingBridge billingBridge =
          MethodChannelBillingBridge();
      final List<StoreProductInfo> products =
          await billingBridge.queryProducts();
      expect(products, isEmpty);
      expect(billingBridge.isStoreAvailable, isFalse);

      // SimulatedBillingBridge(storeAvailable: false) matches exact LSP contract
      final SimulatedBillingBridge unavailableSim = SimulatedBillingBridge(
        storeAvailable: false,
      );
      expect(await unavailableSim.queryProducts(), isEmpty);
      final PurchaseOutcome simBuy = await unavailableSim.purchaseProduct(
        BillingProductCatalog.founderPass,
      );
      expect(simBuy.status, equals(PurchaseStatus.unavailable));
      final PurchaseOutcome simRestore =
          await unavailableSim.restorePurchases();
      expect(simRestore.status, equals(PurchaseStatus.unavailable));
    });
  });

  group('SimulatedBillingBridge & Riverpod Sensory Providers', () {
    test('simulates purchase, cancellation, and restore across global products', () async {
      final SimulatedBillingBridge billing = SimulatedBillingBridge();
      final List<StoreProductInfo> catalog = await billing.queryProducts();
      expect(catalog.length, equals(4));
      expect(catalog.first.toMap()['available'], isTrue);

      // Purchase non-consumable Founder Pass
      final PurchaseOutcome passPurchase = await billing.purchaseProduct(
        BillingProductCatalog.founderPass,
      );
      expect(passPurchase.status, equals(PurchaseStatus.purchased));
      expect(passPurchase.isSuccess, isTrue);

      // Purchase consumable Shards Pouch (does not enter non-consumable restore set)
      final PurchaseOutcome shardsPurchase = await billing.purchaseProduct(
        BillingProductCatalog.shardsPouch,
      );
      expect(shardsPurchase.status, equals(PurchaseStatus.purchased));
      expect(
        billing.ownedNonConsumables,
        equals(<String>{BillingProductCatalog.founderPass}),
      );

      // Inject user cancellation scenario
      billing.nextPurchaseStatus = PurchaseStatus.cancelled;
      final PurchaseOutcome cancelled = await billing.purchaseProduct(
        BillingProductCatalog.astralMelodyPack,
      );
      expect(cancelled.status, equals(PurchaseStatus.cancelled));
      expect(cancelled.isSuccess, isFalse);

      // Restore purchases returns previously bought Founder Pass
      final PurchaseOutcome restored = await billing.restorePurchases();
      expect(restored.status, equals(PurchaseStatus.restored));
      expect(
        restored.restoredProductIds,
        equals(<String>[BillingProductCatalog.founderPass]),
      );
    });

    test('wires Riverpod providers and syncs audioLatencyProfile updates', () {
      final FakeSensoryBridge fakeBridge = FakeSensoryBridge();
      final SimulatedBillingBridge simBilling = SimulatedBillingBridge();

      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          nativeSensoryBridgeProvider.overrideWith((Ref ref) => fakeBridge),
          nativeBillingBridgeProvider.overrideWith((Ref ref) => simBilling),
        ],
      );
      addTearDown(container.dispose);

      expect(
        SensoryEngineManifest.describe()['sensoryChannel'],
        equals('com.cadencekin.app/sensory'),
      );
      expect(
        SensoryEngineManifest.describe()['billingChannel'],
        equals('com.cadencekin.app/billing'),
      );

      final SensoryFeedbackDispatcher dispatcher = container.read(
        sensoryDispatcherProvider,
      );
      final MidiPlaybackController playback = container.read(
        midiPlaybackControllerProvider,
      );
      final IDomainEventBus bus = container.read(domainEventBusProvider);

      // Update latency profile via StateProvider and confirm live propagation
      container.read(audioLatencyProfileProvider.notifier).state =
          AudioLatencyProfile(
            offsetMs: -30,
            tempoScale: 1.10,
            hapticsEnabled: false,
            masterVolume: 0.62,
          );

      expect(dispatcher.latencyProfile.hapticsEnabled, isFalse);
      expect(fakeBridge.masterVolume, closeTo(0.62, 0.001));

      final MidiSongData glade = _parseRealMidiAsset(
        midiParser,
        '01_sunlit_glade.mid',
      );
      playback.loadSong(glade, loop: false);
      expect(playback.beatClock?.tempoScale, closeTo(1.10, 0.001));
      expect(playback.beatClock?.offsetMs, equals(-30));

      bus.publish(
        const ParrySuccessEvent(
          timestampMs: 100,
          reflectedDamage: 90,
          timingDeltaMs: 0.0,
          synergyGain: 0.25,
        ),
      );
      expect(fakeBridge.haptics, isEmpty);
      expect(fakeBridge.midiNotes, isNotEmpty);
    });
  });
}

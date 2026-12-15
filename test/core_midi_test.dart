import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cadence_kin/core/core.dart';
import 'package:cadence_kin/sensory_engine/midi/midi_engine.dart';
import 'package:flutter_test/flutter_test.dart';

class _CounterState {
  int value = 0;
  final List<String> log = <String>[];
}

class _AddCommand implements IGameCommand {
  _AddCommand(this._state, this._delta, this.label);

  final _CounterState _state;
  final int _delta;

  @override
  final String label;

  @override
  void execute() {
    _state.value += _delta;
    _state.log.add('exec:$label');
  }

  @override
  void undo() {
    _state.value -= _delta;
    _state.log.add('undo:$label');
  }
}

class _TrialState implements IGameState<List<String>> {
  const _TrialState(this.stateId);

  @override
  final String stateId;

  @override
  void onEnter(List<String> context) {
    context.add('enter:$stateId');
  }

  @override
  void onExit(List<String> context) {
    context.add('exit:$stateId');
  }
}

void main() {
  const SmfMidiParser parser = SmfMidiParser();
  const CombatChoreographyCompiler compiler = CombatChoreographyCompiler();

  const List<String> orderedMidiFiles = <String>[
    '00a_first_heartbeat.mid',
    '00b_echo_step.mid',
    '00c_counter_chime.mid',
    '00d_hatching_duet.mid',
    '01_sunlit_glade.mid',
    '02_dewdrop_march.mid',
    '03_clover_breeze.mid',
    '04_lantern_path.mid',
    '05_boss_briar_metronome.mid',
    '06_anvil_spark.mid',
    '07_copper_waltz.mid',
    '08_bellows_rush.mid',
    '09_molten_arpeggio.mid',
    '10_boss_clockwork_bell.mid',
    '11_coral_prelude.mid',
    '12_abyssal_tide.mid',
    '13_pearl_staccato.mid',
    '14_maelstrom_fugue.mid',
    '15_boss_leviathan_organ.mid',
    '16_starlight_sprint.mid',
    '17_eclipse_bolero.mid',
    '18_prism_cascade.mid',
    '19_supernova_toccata.mid',
    '20_boss_silent_maestro.mid',
  ];

  Uint8List loadMidiBytes(String filename) {
    final File file = File('assets/midi/$filename');
    expect(file.existsSync(), isTrue, reason: 'Missing MIDI asset: $filename');
    return file.readAsBytesSync();
  }

  group('SMF Type-1 MIDI Parser & Choreography Compiler (24 real tracks)', () {
    test('parses all 24 real .mid files with monotonic BPM 76 -> 164', () {
      double previousBpm = 0.0;
      double firstBpm = 0.0;
      double lastBpm = 0.0;

      for (int i = 0; i < orderedMidiFiles.length; i++) {
        final String filename = orderedMidiFiles[i];
        final MidiSongData song = parser.parse(loadMidiBytes(filename));

        expect(song.format, equals(1), reason: '$filename should be SMF Type-1');
        expect(song.ticksPerQuarterNote, equals(480));
        expect(song.trackCount, equals(6));
        expect(song.notes, isNotEmpty, reason: '$filename should contain notes');
        expect(song.tempoEvents, isNotEmpty);
        expect(song.timeSignatures, isNotEmpty);

        final double bpm = song.initialBpm;
        if (i == 0) {
          firstBpm = bpm;
        }
        if (i == orderedMidiFiles.length - 1) {
          lastBpm = bpm;
        }
        expect(
          bpm,
          greaterThanOrEqualTo(previousBpm),
          reason: '$filename BPM ($bpm) should not drop below $previousBpm',
        );
        previousBpm = bpm;

        final CompiledChoreography compiled = compiler.compile(song);
        expect(
          compiled.telegraphCues,
          isNotEmpty,
          reason: '$filename must compile TelegraphCue list',
        );
        expect(
          compiled.beatPulseCues,
          isNotEmpty,
          reason: '$filename must compile BeatPulseCue list',
        );
        expect(
          compiled.phaseShiftCues,
          isNotEmpty,
          reason: '$filename must compile PhaseShiftCue list',
        );
        expect(
          compiled.melodyEchoCues,
          isNotEmpty,
          reason: '$filename must compile MelodyEchoCue list',
        );
        expect(
          compiled.harmonyShrineCues,
          isNotEmpty,
          reason: '$filename must compile HarmonyShrineCue list',
        );

        // Determinism check: compiling twice yields identical cue counts and timestamps
        final CompiledChoreography compiledAgain = compiler.compile(song);
        expect(
          compiledAgain.telegraphCues.length,
          equals(compiled.telegraphCues.length),
        );
        expect(
          compiledAgain.telegraphCues.first.impactTimeMs,
          equals(compiled.telegraphCues.first.impactTimeMs),
        );
      }

      expect(firstBpm, closeTo(76.0, 0.1));
      expect(lastBpm, closeTo(164.0, 0.1));
    });

    test('verifies 3/4, 6/8, and 5/4 time signatures and beat enumeration', () {
      final MidiSongData waltz = parser.parse(loadMidiBytes('07_copper_waltz.mid'));
      expect(waltz.initialTimeSignature.numerator, equals(3));
      expect(waltz.initialTimeSignature.denominator, equals(4));
      expect(waltz.initialTimeSignature.label, equals('3/4'));
      final List<BeatPoint> waltzBeats = TempoMap.fromSong(waltz).enumerateBeatPoints();
      expect(waltzBeats[3].barIndex, equals(1));
      expect(waltzBeats[3].beatInBar, equals(0));

      final MidiSongData tide = parser.parse(loadMidiBytes('12_abyssal_tide.mid'));
      expect(tide.initialTimeSignature.numerator, equals(6));
      expect(tide.initialTimeSignature.denominator, equals(8));
      expect(tide.initialTimeSignature.label, equals('6/8'));
      final List<BeatPoint> tideBeats = TempoMap.fromSong(tide).enumerateBeatPoints();
      expect(tideBeats[6].barIndex, equals(1));
      expect(tideBeats[6].beatInBar, equals(0));

      final MidiSongData bolero = parser.parse(loadMidiBytes('17_eclipse_bolero.mid'));
      expect(bolero.initialTimeSignature.numerator, equals(5));
      expect(bolero.initialTimeSignature.denominator, equals(4));
      expect(bolero.initialTimeSignature.label, equals('5/4'));
      final List<BeatPoint> boleroBeats = TempoMap.fromSong(bolero).enumerateBeatPoints();
      expect(boleroBeats[5].barIndex, equals(1));
      expect(boleroBeats[5].beatInBar, equals(0));
    });

    test('parses multi-tempo changes and PHASE_1/PHASE_2/OVERDRIVE in 20_boss_silent_maestro.mid', () {
      final MidiSongData maestro =
          parser.parse(loadMidiBytes('20_boss_silent_maestro.mid'));

      expect(maestro.tempoEvents.length, greaterThanOrEqualTo(2));
      expect(maestro.tempoEvents.first.bpm, closeTo(164.0, 0.2));
      expect(maestro.tempoEvents.last.bpm, closeTo(174.0, 0.2));

      final List<String> markerLabels =
          maestro.markers.map((MidiMarkerEvent m) => m.label).toList();
      expect(
        markerLabels,
        containsAllInOrder(<String>['PHASE_1', 'PHASE_2', 'OVERDRIVE']),
      );

      final TempoMap tempoMap = TempoMap.fromSong(maestro);
      final int overdriveTick = maestro.markers
          .firstWhere((MidiMarkerEvent m) => m.label == 'OVERDRIVE')
          .tick;
      expect(tempoMap.bpmAtTick(0), closeTo(164.0, 0.2));
      expect(tempoMap.bpmAtTick(overdriveTick), closeTo(174.0, 0.2));

      // Round-trip tick <-> ms accuracy across tempo transition
      final double overdriveMs = tempoMap.tickToMs(overdriveTick + 960);
      final double recoveredTick = tempoMap.msToTick(overdriveMs);
      expect(recoveredTick, closeTo(overdriveTick + 960, 0.01));

      final CompiledChoreography compiled = compiler.compile(maestro);
      expect(compiled.phaseShiftCues.length, equals(3));
      expect(compiled.phaseShiftCues[2].label, equals('OVERDRIVE'));
      expect(compiled.phaseShiftCues[2].bpmAfter, closeTo(174.0, 0.2));
    });

    test('BeatClock handles tempoScale, offsetMs, beatPhase, and cadenceAssist', () {
      final MidiSongData heartbeat =
          parser.parse(loadMidiBytes('00a_first_heartbeat.mid'));
      final TempoMap tempoMap = TempoMap.fromSong(heartbeat);
      final BeatClock clock = BeatClock(
        tempoMap: tempoMap,
        latencyProfile: AudioLatencyProfile(
          offsetMs: 40,
          tempoScale: 1.0,
          cadenceAssist: false,
        ),
      );

      final double oneBeatMs = tempoMap.tickToMs(480);
      final BeatClockSnapshot onBeat = clock.sample(oneBeatMs + 40.0);
      expect(onBeat.beatIndex, equals(1));
      expect(onBeat.beatPhase, greaterThanOrEqualTo(0.0));
      expect(onBeat.beatPhase, lessThan(1.0));
      expect(onBeat.nearestBeatErrorMs.abs(), lessThan(0.5));
      expect(clock.evaluateJudgment(oneBeatMs + 40.0), equals(BeatJudgment.perfect));

      // 60ms late is GREAT without assist, PERFECT with cadenceAssist (+45ms bonus)
      expect(
        clock.evaluateJudgment(oneBeatMs + 100.0, cadenceAssist: false),
        equals(BeatJudgment.great),
      );
      expect(
        clock.evaluateJudgment(oneBeatMs + 100.0, cadenceAssist: true),
        equals(BeatJudgment.perfect),
      );

      // Tempo scale clamping
      clock.tempoScale = 2.5;
      expect(clock.tempoScale, equals(AudioLatencyProfile.maxTempoScale));
      clock.tempoScale = 0.1;
      expect(clock.tempoScale, equals(AudioLatencyProfile.minTempoScale));

      // Advance emits crossed beats monotonically
      clock.applyProfile(AudioLatencyProfile.defaults);
      clock.reset();
      final List<BeatPoint> crossed = clock.advance(oneBeatMs * 2.1);
      expect(crossed.length, equals(3));
      expect(crossed.first.beatIndex, equals(0));
      expect(crossed.last.beatIndex, equals(2));
    });
  });

  group('Core Architecture (Command, EventBus, StateMachine, LocalVault, DI)', () {
    test('CommandHistoryStack supports execute, undo, redo, and maxDepth', () {
      final _CounterState state = _CounterState();
      final CommandHistoryStack stack = CommandHistoryStack(maxDepth: 3);

      stack.executeAndPush(_AddCommand(state, 5, 'add_5'));
      stack.executeAndPush(_AddCommand(state, 10, 'add_10'));
      expect(state.value, equals(15));
      expect(stack.canUndo, isTrue);
      expect(stack.canRedo, isFalse);

      expect(stack.undo(), isTrue);
      expect(state.value, equals(5));
      expect(stack.canRedo, isTrue);

      expect(stack.redo(), isTrue);
      expect(state.value, equals(15));

      // Pushing beyond maxDepth drops oldest command
      stack.executeAndPush(_AddCommand(state, 1, 'add_1'));
      stack.executeAndPush(_AddCommand(state, 2, 'add_2'));
      expect(stack.undoCount, equals(3));
      expect(stack.undoLabels, equals(<String>['add_10', 'add_1', 'add_2']));

      // Undo then push clears redo stack
      expect(stack.undo(), isTrue);
      expect(stack.canRedo, isTrue);
      stack.executeAndPush(_AddCommand(state, 7, 'add_7'));
      expect(stack.canRedo, isFalse);
      expect(state.value, equals(23));
    });

    test('StreamDomainEventBus publishes typed events and disposes safely', () async {
      final StreamDomainEventBus bus = StreamDomainEventBus();
      final List<BeatTickEvent> ticks = <BeatTickEvent>[];
      final List<BossPhaseShiftEvent> shifts = <BossPhaseShiftEvent>[];

      final StreamSubscription<BeatTickEvent> sub1 =
          bus.on<BeatTickEvent>().listen(ticks.add);
      final StreamSubscription<BossPhaseShiftEvent> sub2 =
          bus.on<BossPhaseShiftEvent>().listen(shifts.add);

      bus.publish(
        const BeatTickEvent(
          timestampMs: 100,
          beatIndex: 1,
          barIndex: 0,
          beatInBar: 1,
          bpm: 120.0,
          songTimeMs: 500.0,
        ),
      );
      bus.publish(
        const BossPhaseShiftEvent(
          timestampMs: 200,
          bossId: 'silent_maestro',
          phaseLabel: 'OVERDRIVE',
          phaseIndex: 3,
          bpm: 174.0,
        ),
      );

      expect(ticks.length, equals(1));
      expect(ticks.first.beatIndex, equals(1));
      expect(shifts.length, equals(1));
      expect(shifts.first.phaseLabel, equals('OVERDRIVE'));
      expect(bus.publishedCount, equals(2));

      await sub1.cancel();
      await sub2.cancel();
      await bus.dispose();
      expect(bus.isDisposed, isTrue);

      // Publishing after dispose must not throw
      bus.publish(
        const BeatTickEvent(
          timestampMs: 300,
          beatIndex: 2,
          barIndex: 0,
          beatInBar: 2,
          bpm: 120.0,
          songTimeMs: 1000.0,
        ),
      );
      expect(bus.publishedCount, equals(2));
    });

    test('BaseStateMachine runs onExit/onEnter and tracks transitionHistory', () {
      final List<String> trace = <String>[];
      final BaseStateMachine<List<String>, _TrialState> machine =
          BaseStateMachine<List<String>, _TrialState>(
        context: trace,
        initialState: const _TrialState('awakening'),
      );

      expect(machine.currentStateId, equals('awakening'));
      expect(machine.transitionTo(const _TrialState('awakening')), isFalse);
      expect(machine.transitionTo(const _TrialState('combat_trial')), isTrue);
      expect(machine.isInState('combat_trial'), isTrue);
      expect(
        trace,
        equals(<String>[
          'enter:awakening',
          'exit:awakening',
          'enter:combat_trial',
        ]),
      );
      expect(
        machine.transitionHistory,
        equals(<String>['awakening', 'combat_trial']),
      );
    });

    test('InMemoryLocalVault handles normal persistence and corrupt JSON fallback', () async {
      final InMemoryLocalVault vault = InMemoryLocalVault();
      final Map<String, Object?> fallback = <String, Object?>{
        'theme': 'twilight_conservatory',
        'offsetMs': 0,
      };

      // Missing key returns fallback
      final Map<String, Object?> initial =
          await vault.readJson('settings', fallback: fallback);
      expect(initial['theme'], equals('twilight_conservatory'));

      // Normal write/read round-trip
      await vault.writeJson('settings', <String, Object?>{
        'theme': 'sunlit_meadow',
        'offsetMs': -25,
      });
      final Map<String, Object?> loaded =
          await vault.readJson('settings', fallback: fallback);
      expect(loaded['theme'], equals('sunlit_meadow'));
      expect(loaded['offsetMs'], equals(-25));

      // Corrupted JSON falls back cleanly
      vault.injectRawForTesting('settings', '{corrupted_json:::');
      final Map<String, Object?> recovered =
          await vault.readJson('settings', fallback: fallback);
      expect(recovered, equals(fallback));

      // Wrong schema version falls back cleanly
      vault.injectRawForTesting(
        'settings',
        jsonEncode(<String, Object?>{'v': 99, 'data': <String, Object?>{}}),
      );
      final Map<String, Object?> versionMismatch =
          await vault.readJson('settings', fallback: fallback);
      expect(versionMismatch, equals(fallback));
    });

    test('ServiceLocator registers and resolves core abstractions', () async {
      final ServiceLocator locator = ServiceLocator();
      await locator.registerCoreServices(resetExisting: true);

      expect(locator.isRegistered<ILocalVault>(), isTrue);
      expect(locator.isRegistered<IDomainEventBus>(), isTrue);
      expect(locator.isRegistered<CommandHistoryStack>(), isTrue);
      expect(locator.get<ILocalVault>().schemaVersion, equals(1));
      expect(CoreLayerManifest.describe()['layer'], equals('core'));
      expect(MidiEngineManifest.describe()['stemCount'], equals(5));

      await locator.reset();
    });
  });
}

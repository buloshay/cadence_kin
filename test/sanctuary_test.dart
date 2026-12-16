import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cadence_kin/core/core.dart';
import 'package:cadence_kin/design_system/design_system.dart';
import 'package:cadence_kin/features/sanctuary/sanctuary.dart';
import 'package:cadence_kin/sensory_engine/sensory_engine.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _SanctuaryTestHarness {
  _SanctuaryTestHarness({
    SanctuaryState? initialState,
    AudioLatencyProfile Function()? readLatencyProfile,
  })  : vault = InMemoryLocalVault(),
        eventBus = StreamDomainEventBus(),
        commandHistory = CommandHistoryStack(),
        sensoryBridge = FakeSensoryBridge() {
    playbackController = MidiPlaybackController(
      eventBus: eventBus,
      sensoryBridge: sensoryBridge,
    );
    controller = SanctuaryController(
      vault: vault,
      eventBus: eventBus,
      commandHistory: commandHistory,
      playbackController: playbackController,
      sensoryBridge: sensoryBridge,
      readLatencyProfile: readLatencyProfile,
      initialState: initialState,
    );
  }

  final InMemoryLocalVault vault;
  final StreamDomainEventBus eventBus;
  final CommandHistoryStack commandHistory;
  final FakeSensoryBridge sensoryBridge;
  late final MidiPlaybackController playbackController;
  late final SanctuaryController controller;

  Future<void> dispose() async {
    if (controller.mounted) {
      controller.dispose();
    }
    await playbackController.stop();
    await eventBus.dispose();
  }
}

Widget _buildTestableSanctuary({
  required KinThemeData theme,
  required _SanctuaryTestHarness harness,
  SanctuaryOverlayTab initialOverlayTab = SanctuaryOverlayTab.none,
  Size viewport = const Size(390.0, 844.0),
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
        (Ref ref) => harness.controller,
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
            child: SanctuaryScreen(
              initialOverlayTab: initialOverlayTab,
              autoLoadDefaultSong: false,
              enableLiveTicker: false,
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('1. Egg Hatching & Velocity-Sensitive Petting Physics', () {
    test('hatches all 4 Kin eggs and activates their MIDI stems', () async {
      final SanctuaryState allLocked = SanctuaryState(
        companions: <KinSpecies, KinCompanionState>{
          for (final KinSpecies s in KinSpecies.values)
            s: KinCompanionState.initial(s, unlocked: false),
        },
        resonanceShards: 500,
        ingredientInventory: const <SanctuaryIngredient, int>{
          SanctuaryIngredient.sungrain: 6,
          SanctuaryIngredient.dewdrop: 6,
          SanctuaryIngredient.cinderberry: 6,
          SanctuaryIngredient.stardust: 6,
        },
        treatInventory: const <String, int>{},
        forgedRelicIds: const <String>{},
      );
      final _SanctuaryTestHarness harness =
          _SanctuaryTestHarness(initialState: allLocked);
      addTearDown(harness.dispose);

      for (final KinSpecies species in KinSpecies.values) {
        expect(harness.controller.state.companionOf(species).unlocked, isFalse);
        expect(harness.controller.isSpeciesAudible(species), isFalse);

        final int beforeShards = harness.controller.state.resonanceShards;
        final int cost = SanctuaryCatalog.hatchCostFor(species);
        final bool hatched = harness.controller.hatchCompanion(species);

        expect(hatched, isTrue);
        expect(harness.controller.state.companionOf(species).unlocked, isTrue);
        expect(
          harness.controller.state.resonanceShards,
          beforeShards - cost,
        );
        expect(harness.controller.isSpeciesAudible(species), isTrue);
      }

      expect(
        harness.sensoryBridge.haptics
            .any((RecordedHapticCall h) => h.pattern == HapticPatternId.evolutionChime),
        isTrue,
      );
    });

    test(
      'velocity-sensitive petting deforms spring offset, shifts mood restless->playful->harmonious, and publishes KinPettedEvent',
      () async {
        final SanctuaryState initial = SanctuaryState.initial().withCompanion(
          KinCompanionState.initial(KinSpecies.lyra, unlocked: true).copyWith(
            mood: KinMood.restless,
            affection: 20,
            happiness: 60,
          ),
        );
        final _SanctuaryTestHarness harness =
            _SanctuaryTestHarness(initialState: initial);
        addTearDown(harness.dispose);

        final List<KinPettedEvent> petEvents = <KinPettedEvent>[];
        final StreamSubscription<KinPettedEvent> sub =
            harness.eventBus.on<KinPettedEvent>().listen(petEvents.add);
        addTearDown(sub.cancel);

        // 第一次舒缓速率滑动（600 px/s）：restless -> playful，弹簧形变产生并生成粒子
        final bool firstStroke = harness.controller.petCompanion(
          species: KinSpecies.lyra,
          delta: const Offset(12.0, -6.0),
          elapsedMs: 22.0,
        );
        expect(firstStroke, isTrue);
        expect(
          harness.controller.state.companionOf(KinSpecies.lyra).mood,
          KinMood.playful,
        );
        expect(petEvents.length, 1);
        expect(petEvents.first.species, KinSpecies.lyra);
        expect(petEvents.first.strokeVelocity, greaterThan(200.0));
        expect(petEvents.first.affectionGain, 4);

        final Offset displaced =
            harness.controller.runtimeFrame.value.petOffsetFor(KinSpecies.lyra);
        expect(displaced.distance, greaterThan(0.5));
        expect(
          harness.controller.runtimeFrame.value
              .particlesFor(KinSpecies.lyra)
              .isNotEmpty,
          isTrue,
        );

        // 第二次轻抚（<140 px/s 极慢轻触与第二次进阶）：playful -> harmonious
        final bool secondStroke = harness.controller.petCompanion(
          species: KinSpecies.lyra,
          delta: const Offset(2.0, 1.0),
          elapsedMs: 40.0,
        );
        expect(secondStroke, isTrue);
        expect(
          harness.controller.state.companionOf(KinSpecies.lyra).mood,
          KinMood.harmonious,
        );
        expect(petEvents.length, 2);
        expect(petEvents.last.affectionGain, 2);

        // 推进欠阻尼胡克弹簧，校验 petOffset 平滑收敛回零点
        for (int i = 0; i < 45; i++) {
          harness.controller.advanceFrame(16.0);
        }
        expect(
          harness.controller.runtimeFrame.value
              .petOffsetFor(KinSpecies.lyra)
              .distance,
          lessThan(0.5),
        );
      },
    );
  });

  group('2. 6-Treat Bakery, Favorite +35% Bonus & Evolution Milestones', () {
    test(
      'bakes all 6 treats, grants +35% XP & Happiness on Favorite Treat, and emits KinFedEvent',
      () async {
        final _SanctuaryTestHarness harness = _SanctuaryTestHarness();
        addTearDown(harness.dispose);

        expect(SanctuaryCatalog.treats.length, 6);
        harness.controller.grantIngredients(const <SanctuaryIngredient, int>{
          SanctuaryIngredient.sungrain: 20,
          SanctuaryIngredient.dewdrop: 20,
          SanctuaryIngredient.cinderberry: 20,
          SanctuaryIngredient.stardust: 20,
        });

        for (final TreatDefinition treat in SanctuaryCatalog.treats) {
          final int beforeCount = harness.controller.state.treatCount(treat.id);
          final bool baked = harness.controller.bakeTreat(treat.id);
          expect(baked, isTrue, reason: 'Failed to bake ${treat.id}');
          expect(
            harness.controller.state.treatCount(treat.id),
            beforeCount + 1,
          );
        }

        final List<KinFedEvent> fedEvents = <KinFedEvent>[];
        final StreamSubscription<KinFedEvent> fedSub =
            harness.eventBus.on<KinFedEvent>().listen(fedEvents.add);
        addTearDown(fedSub.cancel);

        // Lyra 的 Favorite Treat 为 harmony_nectar（基础 130 XP / 20 Happiness -> +35% = 176 XP / 27 Happiness）
        final TreatDefinition favTreat =
            SanctuaryCatalog.findTreat('harmony_nectar')!;
        expect(favTreat.resolveXpGain(isFavorite: false), 130);
        expect(favTreat.resolveXpGain(isFavorite: true), 176);
        expect(favTreat.resolveHappinessGain(isFavorite: true), 27);

        final KinCompanionState beforeLyra =
            harness.controller.state.companionOf(KinSpecies.lyra).copyWith(
                  happiness: 50,
                );
        harness.controller.commitCommandState(
          harness.controller.state.withCompanion(beforeLyra),
        );

        final bool fed =
            harness.controller.feedCompanion(treatId: 'harmony_nectar');
        expect(fed, isTrue);
        expect(fedEvents.length, 1);
        expect(fedEvents.single.xpGain, 176);
        expect(fedEvents.single.treatId, 'harmony_nectar');

        final KinCompanionState afterLyra =
            harness.controller.state.companionOf(KinSpecies.lyra);
        expect(afterLyra.happiness, 77);
        // 176 XP 跨过 Lv1->Lv2 阈值 100 XP，升至 Lv2 且余 76 XP
        expect(afterLyra.level, 2);
        expect(afterLyra.xp, 76);
      },
    );

    test(
      'crossing Lv 10 (Resonant) and Lv 20 (Ascended) triggers Evolution Ceremony and KinEvolvedEvent',
      () async {
        final SanctuaryState preLv10 = SanctuaryState.initial().copyWith(
          treatInventory: const <String, int>{
            'starlight_ambrosia': 4,
          },
        ).withCompanion(
          KinCompanionState.initial(KinSpecies.lyra, unlocked: true).copyWith(
            level: 9,
            xp: 260,
          ),
        );
        final _SanctuaryTestHarness harness =
            _SanctuaryTestHarness(initialState: preLv10);
        addTearDown(harness.dispose);

        final List<KinEvolvedEvent> evolvedEvents = <KinEvolvedEvent>[];
        final StreamSubscription<KinEvolvedEvent> evolvedSub =
            harness.eventBus.on<KinEvolvedEvent>().listen(evolvedEvents.add);
        addTearDown(evolvedSub.cancel);

        // Lv9 阈值 300 XP，投喂 Starlight Ambrosia (+220 XP) 跨越 Lv10 -> Resonant
        expect(
          harness.controller.feedCompanion(treatId: 'starlight_ambrosia'),
          isTrue,
        );
        expect(
          harness.controller.state.companionOf(KinSpecies.lyra).evolutionTier,
          KinEvolutionTier.resonant,
        );
        expect(harness.controller.state.pendingCeremony, isNotNull);
        expect(
          harness.controller.state.pendingCeremony!.toTier,
          KinEvolutionTier.resonant,
        );
        expect(evolvedEvents.length, 1);
        expect(evolvedEvents.first.fromTier, KinEvolutionTier.hatchling);
        expect(evolvedEvents.first.toTier, KinEvolutionTier.resonant);

        harness.controller.dismissEvolutionCeremony();
        expect(harness.controller.state.pendingCeremony, isNull);

        // 将 Lyra 推进至 Lv19 临近升级，再次投喂跨越 Lv20 -> Ascended
        final KinCompanionState lv19Lyra =
            harness.controller.state.companionOf(KinSpecies.lyra).copyWith(
                  level: 19,
                  xp: 500,
                );
        harness.controller.commitCommandState(
          harness.controller.state.withCompanion(lv19Lyra),
        );

        expect(
          harness.controller.feedCompanion(treatId: 'starlight_ambrosia'),
          isTrue,
        );
        expect(
          harness.controller.state.companionOf(KinSpecies.lyra).evolutionTier,
          KinEvolutionTier.ascended,
        );
        expect(harness.controller.state.pendingCeremony, isNotNull);
        expect(
          harness.controller.state.pendingCeremony!.toTier,
          KinEvolutionTier.ascended,
        );
        expect(evolvedEvents.length, 2);
        expect(evolvedEvents.last.fromTier, KinEvolutionTier.resonant);
        expect(evolvedEvents.last.toTier, KinEvolutionTier.ascended);
      },
    );
  });

  group('3. 6-Node Branching Trait Tree & 16 Elemental Relics Synergies', () {
    test('enforces DAG prerequisite dependencies across 24 trait nodes', () async {
      final _SanctuaryTestHarness harness = _SanctuaryTestHarness();
      addTearDown(harness.dispose);

      expect(SanctuaryCatalog.traits.length, 24);
      for (final KinSpecies s in KinSpecies.values) {
        expect(SanctuaryCatalog.traitsForSpecies(s).length, 6);
      }

      harness.controller.grantShards(600);

      // 未解锁起点时无法越级解锁分支节点与终极节点
      expect(
        harness.controller.unlockTrait(traitId: 'lyra_cadence_overtone'),
        isFalse,
      );
      expect(
        harness.controller.unlockTrait(traitId: 'lyra_apex_crescendo'),
        isFalse,
      );
      expect(harness.commandHistory.canUndo, isFalse);

      // 依次解锁起点与左分支后，终极节点仍需右分支前置完成
      expect(
        harness.controller.unlockTrait(traitId: 'lyra_origin_chord'),
        isTrue,
      );
      expect(
        harness.controller.unlockTrait(traitId: 'lyra_cadence_overtone'),
        isTrue,
      );
      expect(
        harness.controller.unlockTrait(traitId: 'lyra_cadence_flare'),
        isTrue,
      );
      expect(
        harness.controller.unlockTrait(traitId: 'lyra_apex_crescendo'),
        isFalse,
      );

      // 完成右分支后终极核心节点成功激活，提供 +1 额外冲刺次数
      expect(
        harness.controller.unlockTrait(traitId: 'lyra_bastion_grace'),
        isTrue,
      );
      expect(
        harness.controller.unlockTrait(traitId: 'lyra_bastion_halo'),
        isTrue,
      );
      expect(
        harness.controller.unlockTrait(traitId: 'lyra_apex_crescendo'),
        isTrue,
      );

      final SanctuaryCombatBonus bonus = harness.controller.exportCombatBonus();
      expect(bonus.extraDashCharges, 1);
      expect(bonus.attackMultiplier, greaterThan(1.30));
    });

    test(
      'forges 16 elemental relics and activates 2-piece, 4-piece & Favorite Element Resonance',
      () async {
        final _SanctuaryTestHarness harness = _SanctuaryTestHarness();
        addTearDown(harness.dispose);

        expect(SanctuaryCatalog.relics.length, 16);
        for (final RelicElement elem in RelicElement.values) {
          expect(SanctuaryCatalog.relicsForElement(elem).length, 4);
        }

        harness.controller.grantShards(1200);
        harness.controller.hatchCompanion(KinSpecies.taiko);

        for (final RelicDefinition relic in SanctuaryCatalog.relics) {
          if (!harness.controller.state.forgedRelicIds.contains(relic.id)) {
            expect(harness.controller.forgeRelic(relic.id), isTrue);
          }
        }
        expect(harness.controller.state.forgedRelicIds.length, 16);

        // Lyra（本命元素 Solar）装备 2 枚 Solar 遗物 -> 激活本命共鸣 + Solar 二件套
        expect(
          harness.controller.equipRelic(
            species: KinSpecies.lyra,
            relicId: 'solar_dawn_pick',
          ),
          isTrue,
        );
        expect(
          harness.controller.equipRelic(
            species: KinSpecies.lyra,
            relicId: 'solar_sunburst_bridge',
          ),
          isTrue,
        );

        final SanctuaryCombatBonus twoPcBonus =
            harness.controller.exportCombatBonus(primarySpecies: KinSpecies.lyra);
        expect(twoPcBonus.favoriteElementResonanceCount, 2);
        expect(
          twoPcBonus.activeSetSynergies.any((String s) => s.contains('Solar 2pc')),
          isTrue,
        );
        expect(
          twoPcBonus.activeSetSynergies
              .any((String s) => s.contains('Favorite Element Resonance')),
          isTrue,
        );

        // 全队凑齐 4 枚 Solar 遗物（Lyra 3 枚 + Taiko 1 枚）-> 同时激活 Solar 4 件套
        expect(
          harness.controller.equipRelic(
            species: KinSpecies.lyra,
            relicId: 'solar_aureole_plume',
          ),
          isTrue,
        );
        expect(
          harness.controller.equipRelic(
            species: KinSpecies.taiko,
            relicId: 'solar_zenith_diadem',
          ),
          isTrue,
        );

        final SanctuaryCombatBonus fourPcBonus =
            harness.controller.exportCombatBonus(primarySpecies: KinSpecies.lyra);
        expect(
          fourPcBonus.activeSetSynergies.any((String s) => s.contains('Solar 4pc')),
          isTrue,
        );
        expect(
          fourPcBonus.attackMultiplier,
          greaterThan(twoPcBonus.attackMultiplier),
        );
      },
    );
  });

  group('4. Reversible Command History Undo & Redo Round-Trip', () {
    test(
      'FeedKinCommand, EquipRelicCommand, UnlockTraitCommand, and RenameKinCommand undo and redo losslessly',
      () async {
        final _SanctuaryTestHarness harness = _SanctuaryTestHarness();
        addTearDown(harness.dispose);

        // 1) RenameKinCommand Undo/Redo
        final String originalName =
            harness.controller.state.companionOf(KinSpecies.lyra).customName;
        expect(
          harness.controller.renameCompanion(
            species: KinSpecies.lyra,
            newName: 'Aria Prime',
          ),
          isTrue,
        );
        expect(
          harness.controller.state.companionOf(KinSpecies.lyra).customName,
          'Aria Prime',
        );
        expect(harness.controller.undoLastCommand(), isTrue);
        expect(
          harness.controller.state.companionOf(KinSpecies.lyra).customName,
          originalName,
        );
        expect(harness.controller.redoLastCommand(), isTrue);
        expect(
          harness.controller.state.companionOf(KinSpecies.lyra).customName,
          'Aria Prime',
        );

        // 2) UnlockTraitCommand Undo/Redo
        final int shardsBeforeTrait = harness.controller.state.resonanceShards;
        expect(
          harness.controller.unlockTrait(
            species: KinSpecies.lyra,
            traitId: 'lyra_origin_chord',
          ),
          isTrue,
        );
        expect(
          harness.controller.state
              .companionOf(KinSpecies.lyra)
              .unlockedTraitIds,
          contains('lyra_origin_chord'),
        );
        expect(harness.controller.undoLastCommand(), isTrue);
        expect(
          harness.controller.state.resonanceShards,
          shardsBeforeTrait,
        );
        expect(
          harness.controller.state
              .companionOf(KinSpecies.lyra)
              .unlockedTraitIds,
          isEmpty,
        );
        expect(harness.controller.redoLastCommand(), isTrue);
        expect(
          harness.controller.state
              .companionOf(KinSpecies.lyra)
              .unlockedTraitIds,
          contains('lyra_origin_chord'),
        );

        // 3) EquipRelicCommand Undo/Redo（含槽位替换还原）
        expect(
          harness.controller.equipRelic(
            species: KinSpecies.lyra,
            relicId: 'solar_dawn_pick',
            slotIndex: 0,
          ),
          isTrue,
        );
        expect(
          harness.controller.equipRelic(
            species: KinSpecies.lyra,
            relicId: 'tide_coral_reed',
            slotIndex: 0,
          ),
          isTrue,
        );
        expect(
          harness.controller.state
              .companionOf(KinSpecies.lyra)
              .equippedRelicIds
              .first,
          'tide_coral_reed',
        );
        expect(harness.controller.undoLastCommand(), isTrue);
        expect(
          harness.controller.state
              .companionOf(KinSpecies.lyra)
              .equippedRelicIds
              .first,
          'solar_dawn_pick',
        );
        expect(harness.controller.redoLastCommand(), isTrue);
        expect(
          harness.controller.state
              .companionOf(KinSpecies.lyra)
              .equippedRelicIds
              .first,
          'tide_coral_reed',
        );

        // 4) FeedKinCommand Undo/Redo（退回料理库存与等级/经验快照）
        final int tartsBefore = harness.controller.state.treatCount('tempo_tart');
        final int xpBefore =
            harness.controller.state.companionOf(KinSpecies.lyra).xp;
        expect(
          harness.controller.feedCompanion(
            species: KinSpecies.lyra,
            treatId: 'tempo_tart',
          ),
          isTrue,
        );
        expect(
          harness.controller.state.treatCount('tempo_tart'),
          tartsBefore - 1,
        );
        expect(
          harness.controller.state.companionOf(KinSpecies.lyra).xp,
          greaterThan(xpBefore),
        );
        expect(harness.controller.undoLastCommand(), isTrue);
        expect(harness.controller.state.treatCount('tempo_tart'), tartsBefore);
        expect(
          harness.controller.state.companionOf(KinSpecies.lyra).xp,
          xpBefore,
        );
        expect(harness.controller.redoLastCommand(), isTrue);
        expect(
          harness.controller.state.treatCount('tempo_tart'),
          tartsBefore - 1,
        );
      },
    );
  });

  group('5. Live Multi-Stem Ensemble Mixer & ILocalVault Persistence', () {
    test(
      'drives MidiPlaybackController mute/solo channels on real 01_sunlit_glade.mid and round-trips through ILocalVault',
      () async {
        final _SanctuaryTestHarness harness = _SanctuaryTestHarness();
        addTearDown(harness.dispose);

        final Uint8List midiBytes =
            File('assets/midi/01_sunlit_glade.mid').readAsBytesSync();
        final MidiSongData realSong = const SmfMidiParser().parse(midiBytes);
        harness.controller.loadEnsembleSong(realSong);

        // 初始仅 Lyra (Ch 0) 已解锁，其余灵宠通道全部静音
        expect(harness.playbackController.isChannelAudible(0), isTrue);
        expect(harness.playbackController.isChannelAudible(1), isFalse);
        expect(harness.playbackController.isChannelAudible(2), isFalse);
        expect(harness.playbackController.isChannelAudible(3), isFalse);

        // 孵化 Vesper (Ch 1) 后双声部同时发声
        expect(harness.controller.hatchCompanion(KinSpecies.vesper), isTrue);
        expect(harness.playbackController.isChannelAudible(0), isTrue);
        expect(harness.playbackController.isChannelAudible(1), isTrue);

        // Mute Lyra -> Ch 0 关闭，Ch 1 保持发声
        expect(
          harness.controller.toggleCompanionMute(KinSpecies.lyra),
          isTrue,
        );
        expect(harness.playbackController.isChannelAudible(0), isFalse);
        expect(harness.playbackController.isChannelAudible(1), isTrue);

        // Solo Lyra -> 自动解除静音并独奏 Ch 0，压制 Ch 1
        expect(
          harness.controller.toggleCompanionSolo(KinSpecies.lyra),
          isTrue,
        );
        expect(harness.playbackController.soloChannel, 0);
        expect(harness.playbackController.isChannelAudible(0), isTrue);
        expect(harness.playbackController.isChannelAudible(1), isFalse);

        // 推进播放帧，验证原生桥接仅收到独奏通道 Ch 0 或全局打击通道音符，绝无 Ch 1 串音
        harness.sensoryBridge.reset();
        harness.controller.advanceFrame(90.0);
        for (int i = 0; i < 12; i++) {
          harness.controller.advanceFrame(80.0);
        }
        expect(harness.sensoryBridge.midiNotes, isNotEmpty);
        expect(
          harness.sensoryBridge.midiNotes
              .every((RecordedMidiNoteCall c) => c.channel == 0),
          isTrue,
        );

        // 验证 ILocalVault 持久化恢复及损坏 JSON 安全回退
        await harness.controller.persistToVault();

        final StreamDomainEventBus bus2 = StreamDomainEventBus();
        final FakeSensoryBridge bridge2 = FakeSensoryBridge();
        final MidiPlaybackController playback2 = MidiPlaybackController(
          eventBus: bus2,
          sensoryBridge: bridge2,
        );
        final SanctuaryController restoredController = SanctuaryController(
          vault: harness.vault,
          eventBus: bus2,
          commandHistory: CommandHistoryStack(),
          playbackController: playback2,
          sensoryBridge: bridge2,
        );
        addTearDown(() async {
          restoredController.dispose();
          await playback2.stop();
          await bus2.dispose();
        });

        await restoredController.hydrateFromVault();
        expect(
          restoredController.state.companionOf(KinSpecies.vesper).unlocked,
          isTrue,
        );
        expect(restoredController.state.soloSpecies, KinSpecies.lyra);
        expect(playback2.soloChannel, 0);

        // 注入损坏字符串验证安全回退不崩溃
        harness.vault.injectRawForTesting(
          SanctuaryState.vaultStorageKey,
          '{broken_json!!!',
        );
        await restoredController.hydrateFromVault();
        expect(
          restoredController.state.companionOf(KinSpecies.lyra).unlocked,
          isTrue,
        );
      },
    );
  });

  group('6. Dual-Theme & Adaptive SanctuaryScreen Widget Rendering', () {
    testWidgets(
      'renders iPhone portrait & iPad dual-column across Twilight/Sunlit themes and all overlay drawers without overflow',
      (WidgetTester tester) async {
        final KinThemeData darkTheme =
            const TwilightConservatoryFactory().buildTheme();
        final KinThemeData lightTheme =
            const SunlitMeadowFactory().buildTheme();

        for (final SanctuaryOverlayTab tab in SanctuaryOverlayTab.values) {
          final _SanctuaryTestHarness harness = _SanctuaryTestHarness();
          addTearDown(harness.dispose);

          await tester.pumpWidget(
            _buildTestableSanctuary(
              theme: tab.index.isEven ? darkTheme : lightTheme,
              harness: harness,
              initialOverlayTab: tab,
              viewport: const Size(390.0, 844.0),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Compact viewport threw on tab ${tab.id}',
          );
        }

        // iPad 宽屏双栏自适应布局渲染与页签切换校验
        final _SanctuaryTestHarness wideHarness = _SanctuaryTestHarness();
        addTearDown(wideHarness.dispose);
        await tester.binding.setSurfaceSize(const Size(1024.0, 768.0));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          _buildTestableSanctuary(
            theme: lightTheme,
            harness: wideHarness,
            viewport: const Size(1024.0, 768.0),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Trait Tree'));
        await tester.pumpAndSettle();
        expect(find.text('Sunlit Tuning'), findsOneWidget);

        await tester.tap(find.text('Relic Forge'));
        await tester.pumpAndSettle();
        expect(find.text('Dawnlight Plectrum'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'supports drag petting, egg hatching, bakery feed, rename dialog, Undo/Redo, and >=48dp touch targets',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(390.0, 844.0));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final KinThemeData darkTheme =
            const TwilightConservatoryFactory().buildTheme();
        final _SanctuaryTestHarness harness = _SanctuaryTestHarness();
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          _buildTestableSanctuary(
            theme: darkTheme,
            harness: harness,
            viewport: const Size(390.0, 844.0),
          ),
        );
        await tester.pumpAndSettle();

        // 校验全部可见按钮尺寸 >= 48dp
        for (final Element element in find.byType(KinButton).evaluate()) {
          final Size size = element.size!;
          expect(size.width, greaterThanOrEqualTo(48.0));
          expect(size.height, greaterThanOrEqualTo(48.0));
        }

        // 1. 拖拽抚摸 Lyra 台座
        final int affectionBefore =
            harness.controller.state.companionOf(KinSpecies.lyra).affection;
        await tester.drag(
          find.byKey(const ValueKey<String>('sanctuary_pet_zone_lyra')),
          const Offset(42.0, -18.0),
        );
        await tester.pump();
        expect(
          harness.controller.state.companionOf(KinSpecies.lyra).affection,
          greaterThan(affectionBefore),
        );

        // 2. 点击孵化 Taiko 灵蛋
        await tester.tap(
          find.byKey(const ValueKey<String>('sanctuary_hatch_taiko')),
        );
        await tester.pumpAndSettle();
        expect(
          harness.controller.state.companionOf(KinSpecies.taiko).unlocked,
          isTrue,
        );

        // 3. 打开料理厨房投喂并测试顶栏一键 Undo / Redo
        final Finder bakeryBtn =
            find.byKey(const ValueKey<String>('sanctuary_tab_treats'));
        await tester.ensureVisible(bakeryBtn);
        await tester.tap(bakeryBtn);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey<String>('sanctuary_feed_tempo_tart')),
        );
        await tester.pumpAndSettle();
        expect(
          harness.controller.state.companionOf(KinSpecies.taiko).xp,
          greaterThan(0),
        );

        await tester.tap(find.bySemanticsLabel('Close'));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey<String>('sanctuary_undo_btn')),
        );
        await tester.pumpAndSettle();
        expect(harness.controller.state.companionOf(KinSpecies.taiko).xp, 0);

        await tester.tap(
          find.byKey(const ValueKey<String>('sanctuary_redo_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          harness.controller.state.companionOf(KinSpecies.taiko).xp,
          greaterThan(0),
        );

        // 4. 打开零 Material 重命名弹窗并改名
        final Finder renameOpenBtn =
            find.byKey(const ValueKey<String>('sanctuary_open_rename'));
        await tester.ensureVisible(renameOpenBtn);
        await tester.tap(renameOpenBtn);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Solstice'));
        await tester.pump();
        await tester.tap(
          find.byKey(const ValueKey<String>('sanctuary_confirm_rename')),
        );
        await tester.pumpAndSettle();
        expect(
          harness.controller.state.companionOf(KinSpecies.taiko).customName,
          'Solstice',
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('7. Critic #2 Regressions (Localized Undo, Overflow, Keys, Haptics & Species Fallback)', () {
    test(
      'interleaved Feed Lyra -> Hatch Taiko & Forge Relic -> Undo Feed preserves Taiko hatch & forged relic',
      () async {
        final _SanctuaryTestHarness harness = _SanctuaryTestHarness();
        addTearDown(harness.dispose);

        harness.controller.grantShards(200);
        final int tartsBefore =
            harness.controller.state.treatCount('tempo_tart');
        final int lyraXpBefore =
            harness.controller.state.companionOf(KinSpecies.lyra).xp;

        // 1) 执行可撤销喂食命令（Lyra）
        expect(
          harness.controller.feedCompanion(
            species: KinSpecies.lyra,
            treatId: 'tempo_tart',
          ),
          isTrue,
        );
        expect(
          harness.controller.state.companionOf(KinSpecies.lyra).xp,
          greaterThan(lyraXpBefore),
        );

        // 2) 期间交错执行非命令操作：孵化 Taiko + 锻造遗物 solar_aureole_plume
        expect(harness.controller.hatchCompanion(KinSpecies.taiko), isTrue);
        expect(
          harness.controller.forgeRelic('solar_aureole_plume'),
          isTrue,
        );
        final int shardsAfterInterleaved =
            harness.controller.state.resonanceShards;

        // 3) 点击 Undo 撤销喂食：仅回滚 Lyra 经验与料理库存，绝不回滚 Taiko 孵化与新锻造遗物
        expect(harness.controller.undoLastCommand(), isTrue);
        expect(
          harness.controller.state.companionOf(KinSpecies.lyra).xp,
          lyraXpBefore,
        );
        expect(
          harness.controller.state.treatCount('tempo_tart'),
          tartsBefore,
        );
        expect(
          harness.controller.state.companionOf(KinSpecies.taiko).unlocked,
          isTrue,
        );
        expect(
          harness.controller.state.forgedRelicIds,
          contains('solar_aureole_plume'),
        );
        expect(
          harness.controller.state.resonanceShards,
          shardsAfterInterleaved,
        );
      },
    );

    test(
      're-equipping same relic in same slot is a no-op that preserves undoCount and redo stack',
      () async {
        final _SanctuaryTestHarness harness = _SanctuaryTestHarness();
        addTearDown(harness.dispose);

        expect(
          harness.controller.equipRelic(
            species: KinSpecies.lyra,
            relicId: 'solar_dawn_pick',
            slotIndex: 0,
          ),
          isTrue,
        );
        expect(harness.commandHistory.undoCount, 1);

        // 创建一条待重做分支，验证空操作不会清空 redoStack
        expect(
          harness.controller.renameCompanion(
            species: KinSpecies.lyra,
            newName: 'Aurelia',
          ),
          isTrue,
        );
        expect(harness.controller.undoLastCommand(), isTrue);
        expect(harness.commandHistory.undoCount, 1);
        expect(harness.commandHistory.canRedo, isTrue);

        // 在同一槽位重复装备同一枚遗物 -> 返回 false，不压栈且保留 redo
        expect(
          harness.controller.equipRelic(
            species: KinSpecies.lyra,
            relicId: 'solar_dawn_pick',
            slotIndex: 0,
          ),
          isFalse,
        );
        expect(harness.commandHistory.undoCount, 1);
        expect(harness.commandHistory.canRedo, isTrue);
      },
    );

    test(
      'corrupt unknown species JSON preserves fallbackSpecies, exports activeSetSynergyKeys, and gates hapticsEnabled',
      () async {
        final KinCompanionState recovered = KinCompanionState.fromJson(
          const <String, Object?>{
            'species': 'corrupt_unknown',
            'level': 12,
          },
          fallbackSpecies: KinSpecies.chime,
        );
        expect(recovered.species, KinSpecies.chime);
        expect(recovered.favoriteRelicElement, RelicElement.astral);

        final AudioLatencyProfile profile =
            AudioLatencyProfile(hapticsEnabled: false);
        final _SanctuaryTestHarness harness = _SanctuaryTestHarness(
          readLatencyProfile: () => profile,
        );
        addTearDown(harness.dispose);

        harness.controller.grantShards(500);
        expect(harness.controller.hatchCompanion(KinSpecies.taiko), isTrue);
        expect(
          harness.controller.forgeRelic('solar_aureole_plume'),
          isTrue,
        );
        expect(
          harness.controller.forgeRelic('solar_zenith_diadem'),
          isTrue,
        );
        expect(
          harness.controller.equipRelic(
            species: KinSpecies.lyra,
            relicId: 'solar_dawn_pick',
          ),
          isTrue,
        );
        expect(
          harness.controller.equipRelic(
            species: KinSpecies.lyra,
            relicId: 'solar_sunburst_bridge',
          ),
          isTrue,
        );
        expect(
          harness.controller.equipRelic(
            species: KinSpecies.lyra,
            relicId: 'solar_aureole_plume',
          ),
          isTrue,
        );
        expect(
          harness.controller.equipRelic(
            species: KinSpecies.taiko,
            relicId: 'solar_zenith_diadem',
          ),
          isTrue,
        );

        // hapticsEnabled == false 时，控制器直接触发的触觉调用必须严格为 0
        expect(harness.sensoryBridge.haptics, isEmpty);

        // SanctuaryLoadoutExport 别名与 activeSetSynergyKeys 标准短键校验
        final SanctuaryLoadoutExport loadout =
            harness.controller.exportCombatBonus(primarySpecies: KinSpecies.lyra);
        expect(loadout.activeSetSynergyKeys, containsAll(<String>['solar_2', 'solar_4']));

        // 连续抚摸防抖写盘与显式 flushPersistence 落盘校验
        harness.controller.petCompanion(
          species: KinSpecies.lyra,
          delta: const Offset(14.0, -6.0),
          elapsedMs: 16.0,
        );
        expect(harness.controller.hasPendingPersistence, isTrue);
        await harness.controller.flushPersistence();
        expect(harness.controller.hasPendingPersistence, isFalse);
      },
    );

    testWidgets(
      '390x844 portrait renders active Solar 4pc + Favorite Element Resonance in Relic Forge and non-overlapping Trait nodes with zero overflow',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(390.0, 844.0));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final _SanctuaryTestHarness harness = _SanctuaryTestHarness();
        addTearDown(harness.dispose);

        harness.controller.grantShards(500);
        harness.controller.hatchCompanion(KinSpecies.taiko);
        harness.controller.forgeRelic('solar_aureole_plume');
        harness.controller.forgeRelic('solar_zenith_diadem');
        harness.controller.equipRelic(
          species: KinSpecies.lyra,
          relicId: 'solar_dawn_pick',
        );
        harness.controller.equipRelic(
          species: KinSpecies.lyra,
          relicId: 'solar_sunburst_bridge',
        );
        harness.controller.equipRelic(
          species: KinSpecies.lyra,
          relicId: 'solar_aureole_plume',
        );
        harness.controller.equipRelic(
          species: KinSpecies.taiko,
          relicId: 'solar_zenith_diadem',
        );
        harness.controller.selectSpecies(KinSpecies.lyra);

        final KinThemeData darkTheme =
            const TwilightConservatoryFactory().buildTheme();
        await tester.pumpWidget(
          _buildTestableSanctuary(
            theme: darkTheme,
            harness: harness,
            initialOverlayTab: SanctuaryOverlayTab.relics,
            viewport: const Size(390.0, 844.0),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 切换到 Trait Tree 抽屉，验证 6 个 48x48dp 星图触控节点两两零几何重叠
        await tester.tap(find.bySemanticsLabel('Close'));
        await tester.pumpAndSettle();
        final Finder traitsBtn =
            find.byKey(const ValueKey<String>('sanctuary_tab_traits'));
        await tester.ensureVisible(traitsBtn);
        await tester.tap(traitsBtn);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final List<TraitNodeDefinition> lyraNodes =
            SanctuaryCatalog.traitsForSpecies(KinSpecies.lyra);
        final List<Rect> nodeRects = <Rect>[
          for (final TraitNodeDefinition node in lyraNodes)
            tester.getRect(
              find.byKey(ValueKey<String>('sanctuary_trait_node_${node.id}')),
            ),
        ];
        expect(nodeRects.length, 6);
        for (int i = 0; i < nodeRects.length; i++) {
          expect(nodeRects[i].width, greaterThanOrEqualTo(48.0));
          expect(nodeRects[i].height, greaterThanOrEqualTo(48.0));
          for (int j = i + 1; j < nodeRects.length; j++) {
            expect(
              nodeRects[i].overlaps(nodeRects[j]),
              isFalse,
              reason: 'Trait node $i overlapped with node $j',
            );
          }
        }
      },
    );

    test(
      'reordering an already-equipped relic across slots swaps without dropping the 3rd relic',
      () {
        final _SanctuaryTestHarness harness = _SanctuaryTestHarness();
        addTearDown(harness.dispose);
        harness.controller.grantShards(1000);

        final List<String> ids =
            harness.controller.state.forgedRelicIds.take(3).toList();
        for (int i = 0; i < 3; i++) {
          expect(
            harness.controller.equipRelic(
              species: KinSpecies.lyra,
              relicId: ids[i],
              slotIndex: i,
            ),
            isTrue,
          );
        }
        expect(
          harness.controller.state.companionOf(KinSpecies.lyra).equippedRelicIds,
          equals(<String>[ids[0], ids[1], ids[2]]),
        );

        // Move slot 0 relic (ids[0]) to slot 1 -> swaps to [ids[1], ids[0], ids[2]]
        expect(
          harness.controller.equipRelic(
            species: KinSpecies.lyra,
            relicId: ids[0],
            slotIndex: 1,
          ),
          isTrue,
        );
        expect(
          harness.controller.state.companionOf(KinSpecies.lyra).equippedRelicIds,
          equals(<String>[ids[1], ids[0], ids[2]]),
        );
        expect(harness.controller.undoLastCommand(), isTrue);
        expect(
          harness.controller.state.companionOf(KinSpecies.lyra).equippedRelicIds,
          equals(<String>[ids[0], ids[1], ids[2]]),
        );
      },
    );
  });
}

import '../../../core/core.dart';
import 'sanctuary_models.dart';

/// 庇护所可逆命令执行目标抽象接口。
///
/// 【职责说明】为喂食、镶嵌遗物、解锁天赋与重命名四类命令提供最小化的实时状态读取、局部状态提交与领域事件发布契约。
/// 【设计模式】命令模式（Command）接收者抽象（Receiver Interface）。
/// 【设计原则】依赖倒置原则（DIP）与接口隔离原则（ISP），使命令对象独立于 Riverpod 控制器与 UI 框架即可单测。
abstract interface class ISanctuaryCommandTarget {
  /// 读取当前最新的庇护所聚合根不可变快照。
  SanctuaryState get currentState;

  /// 提交命令按局部增量计算出的新庇护所状态并触发异步持久化。
  void commitCommandState(SanctuaryState nextState);

  /// 向领域事件总线发布一条养成领域事件。
  void emitDomainEvent(DomainEvent event);

  /// 生成单调递增的事件时间戳（毫秒）。
  int nextEventTimestampMs();
}

/// 灵宠料理投喂局部可逆命令。
///
/// 【职责说明】消耗 1 份指定料理并按喜好加成（+35% XP 与快乐度）结算目标灵宠经验、升级与跨阶进化仪式；撤销时仅按局部字段回滚目标灵宠养成数值与该料理库存 `+1`，绝不覆盖期间发生的孵蛋、锻造、碎片或其他灵宠状态。
/// 【设计模式】命令模式（Command）结合局部增量回滚（Localized Delta Rollback）。
/// 【设计原则】单一职责原则（SRP）与最小惊讶原则，杜绝全量快照覆盖导致的跨操作进度丢失。
class FeedKinCommand implements IGameCommand {
  /// 构造灵宠投喂命令。
  FeedKinCommand({
    required ISanctuaryCommandTarget target,
    required this.species,
    required this.treatId,
  }) : _target = target;

  /// 命令作用的庇护所状态接收者。
  final ISanctuaryCommandTarget _target;

  /// 接受投喂的目标灵宠种族。
  final KinSpecies species;

  /// 投喂料理的稳定英文标识符。
  final String treatId;

  /// 投喂前目标灵宠的等级局部记录。
  int? _previousLevel;

  /// 投喂前目标灵宠的经验局部记录。
  int? _previousXp;

  /// 投喂前目标灵宠的亲密度局部记录。
  int? _previousAffection;

  /// 投喂前目标灵宠的快乐度局部记录。
  int? _previousHappiness;

  /// 投喂前目标灵宠的情绪局部记录。
  KinMood? _previousMood;

  /// 投喂前挂起的进化仪式快照引用（用于仅在本次生成了新仪式时精准还原）。
  EvolutionCeremonySnapshot? _previousCeremony;

  /// 本次投喂新生成的进化仪式快照引用。
  EvolutionCeremonySnapshot? _spawnedCeremony;

  /// 本次执行是否实际生效。
  bool _didApply = false;

  /// 查询最近一次 `execute` 是否成功完成投喂变更。
  bool get didApply => _didApply;

  @override
  String get label {
    final TreatDefinition? treat = SanctuaryCatalog.findTreat(treatId);
    final String treatName = treat?.name ?? treatId;
    return 'Feed ${species.displayName} ($treatName)';
  }

  @override
  void execute() {
    final SanctuaryState live = _target.currentState;
    _didApply = false;
    _spawnedCeremony = null;

    final TreatDefinition? treat = SanctuaryCatalog.findTreat(treatId);
    final KinCompanionState beforeKin = live.companionOf(species);
    final int availableCount = live.treatCount(treatId);
    if (treat == null || !beforeKin.unlocked || availableCount <= 0) {
      return;
    }

    _previousLevel = beforeKin.level;
    _previousXp = beforeKin.xp;
    _previousAffection = beforeKin.affection;
    _previousHappiness = beforeKin.happiness;
    _previousMood = beforeKin.mood;
    _previousCeremony = live.pendingCeremony;

    final bool isFavorite = beforeKin.favoriteTreatId == treat.id;
    final int xpGain = treat.resolveXpGain(isFavorite: isFavorite);
    final int happinessGain =
        treat.resolveHappinessGain(isFavorite: isFavorite);
    final int projectedHappiness =
        (beforeKin.happiness + happinessGain).clamp(0, 100);
    final KinMood moodAfter = (isFavorite || projectedHappiness >= 80)
        ? KinMood.harmonious
        : treat.inducedMood;

    final KinEvolutionTier tierBefore = beforeKin.evolutionTier;
    final KinCompanionState afterKin = beforeKin.gainExperience(
      addedXp: xpGain,
      addedAffection: treat.affectionGain,
      addedHappiness: happinessGain,
      nextMood: moodAfter,
    );
    final KinEvolutionTier tierAfter = afterKin.evolutionTier;

    final Map<String, int> nextTreats = Map<String, int>.from(
      live.treatInventory,
    );
    nextTreats[treat.id] = availableCount - 1;

    final bool evolved = tierAfter.minLevel > tierBefore.minLevel;
    EvolutionCeremonySnapshot? nextCeremony = live.pendingCeremony;
    if (evolved) {
      final EvolutionCeremonySnapshot created = EvolutionCeremonySnapshot(
        species: species,
        companionName: afterKin.customName,
        fromTier: tierBefore,
        toTier: tierAfter,
        reachedLevel: afterKin.level,
      );
      _spawnedCeremony = created;
      nextCeremony = created;
    }

    _didApply = true;
    _target.commitCommandState(
      live.withCompanion(afterKin).copyWith(
            treatInventory: nextTreats,
            pendingCeremony: nextCeremony,
          ),
    );

    final int ts = _target.nextEventTimestampMs();
    _target.emitDomainEvent(
      KinFedEvent(
        timestampMs: ts,
        species: species,
        treatId: treat.id,
        xpGain: xpGain,
        moodAfter: afterKin.mood,
      ),
    );

    if (evolved) {
      _target.emitDomainEvent(
        KinEvolvedEvent(
          timestampMs: ts,
          species: species,
          fromTier: tierBefore,
          toTier: tierAfter,
          level: afterKin.level,
        ),
      );
    }
  }

  @override
  void undo() {
    if (!_didApply ||
        _previousLevel == null ||
        _previousXp == null ||
        _previousAffection == null ||
        _previousHappiness == null ||
        _previousMood == null) {
      return;
    }
    final SanctuaryState current = _target.currentState;
    final KinCompanionState currentKin = current.companionOf(species);
    final KinCompanionState revertedKin = currentKin.copyWith(
      level: _previousLevel,
      xp: _previousXp,
      affection: _previousAffection,
      happiness: _previousHappiness,
      mood: _previousMood,
    );

    final Map<String, int> nextTreats = Map<String, int>.from(
      current.treatInventory,
    );
    nextTreats[treatId] = current.treatCount(treatId) + 1;

    final bool shouldRevertCeremony = _spawnedCeremony != null &&
        identical(current.pendingCeremony, _spawnedCeremony);

    _target.commitCommandState(
      current.withCompanion(revertedKin).copyWith(
            treatInventory: nextTreats,
            pendingCeremony:
                shouldRevertCeremony ? _previousCeremony : current.pendingCeremony,
            clearPendingCeremony:
                shouldRevertCeremony && _previousCeremony == null,
          ),
    );
  }
}

/// 元素遗物镶嵌与替换局部可逆命令。
///
/// 【职责说明】将已锻造元素遗物镶嵌至目标灵宠的指定槽位（最多 3 槽，支持跨宠自动摘除与卸下槽位）；撤销时仅回滚受影响灵宠的 `equippedRelicIds` 列表，绝不覆盖其他养成或资源字段。
/// 【设计模式】命令模式（Command）结合受影响槽位局部快照（Scoped Slot Snapshot）。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），确保全队遗物唯一性与局部撤销安全性。
class EquipRelicCommand implements IGameCommand {
  /// 构造遗物镶嵌或卸下命令；当 `relicId` 为空时表示卸下 `slotIndex` 处的遗物。
  EquipRelicCommand({
    required ISanctuaryCommandTarget target,
    required this.species,
    this.relicId,
    this.slotIndex,
  }) : _target = target;

  /// 命令作用的庇护所状态接收者。
  final ISanctuaryCommandTarget _target;

  /// 目标灵宠种族。
  final KinSpecies species;

  /// 待镶嵌的遗物 ID；为空表示卸下指定槽位上的遗物。
  final String? relicId;

  /// 目标槽位序号（0..2）；未传时优先追加到空槽，满 3 槽时替换末槽。
  final int? slotIndex;

  /// 本次操作涉及变更的灵宠及其变更前的 `equippedRelicIds` 局部映射。
  Map<KinSpecies, List<String>>? _previousSlotsBySpecies;

  /// 本次执行是否实际改变了槽位配置。
  bool _didApply = false;

  /// 查询最近一次 `execute` 是否成功完成遗物槽位变更。
  bool get didApply => _didApply;

  /// 纯函数预检给定遗物装备/卸下请求是否会产生真实的槽位变化（用于拦截同槽位重复装备空操作）。
  static bool wouldMutateSlots(
    SanctuaryState state, {
    required KinSpecies species,
    String? relicId,
    int? slotIndex,
  }) {
    final KinCompanionState targetKin = state.companionOf(species);
    if (!targetKin.unlocked) {
      return false;
    }
    if (relicId == null) {
      if (targetKin.equippedRelicIds.isEmpty) {
        return false;
      }
      if (slotIndex != null &&
          (slotIndex < 0 || slotIndex >= targetKin.equippedRelicIds.length)) {
        return false;
      }
      return true;
    }
    if (SanctuaryCatalog.findRelic(relicId) == null) {
      return false;
    }
    final List<String> currentSlots = targetKin.equippedRelicIds;
    final int existingIdx = currentSlots.indexOf(relicId);
    if (existingIdx >= 0) {
      if (slotIndex == null) {
        return false;
      }
      final int clampedSlot =
          slotIndex.clamp(0, SanctuaryCatalog.maxRelicSlotsPerKin - 1);
      final int effectiveTargetIdx = clampedSlot < currentSlots.length
          ? clampedSlot
          : currentSlots.length - 1;
      if (effectiveTargetIdx == existingIdx) {
        return false;
      }
    }
    return true;
  }

  @override
  String get label {
    final String? id = relicId;
    if (id == null) {
      return 'Unequip Relic from ${species.displayName}';
    }
    final RelicDefinition? def = SanctuaryCatalog.findRelic(id);
    return 'Equip ${def?.name ?? id} on ${species.displayName}';
  }

  @override
  void execute() {
    final SanctuaryState live = _target.currentState;
    _didApply = false;
    _previousSlotsBySpecies = null;

    if (!wouldMutateSlots(
      live,
      species: species,
      relicId: relicId,
      slotIndex: slotIndex,
    )) {
      return;
    }

    final KinCompanionState targetKin = live.companionOf(species);
    final Map<KinSpecies, List<String>> recordedBefore =
        <KinSpecies, List<String>>{
      species: List<String>.unmodifiable(targetKin.equippedRelicIds),
    };
    final Map<KinSpecies, KinCompanionState> nextCompanions =
        Map<KinSpecies, KinCompanionState>.from(live.companions);

    final String? incomingId = relicId;
    if (incomingId == null) {
      final List<String> slots = List<String>.from(targetKin.equippedRelicIds);
      final int removeIdx =
          (slotIndex ?? (slots.length - 1)).clamp(0, slots.length - 1);
      slots.removeAt(removeIdx);
      nextCompanions[species] = targetKin.copyWith(equippedRelicIds: slots);
      _previousSlotsBySpecies = recordedBefore;
      _didApply = true;
      _target.commitCommandState(live.copyWith(companions: nextCompanions));
      return;
    }

    // 若其他灵宠已佩戴该枚唯一遗物，记录其旧槽位并安全摘除
    for (final KinSpecies other in KinSpecies.values) {
      if (other == species) {
        continue;
      }
      final KinCompanionState otherKin = live.companionOf(other);
      if (otherKin.equippedRelicIds.contains(incomingId)) {
        recordedBefore[other] =
            List<String>.unmodifiable(otherKin.equippedRelicIds);
        final List<String> pruned = otherKin.equippedRelicIds
            .where((String id) => id != incomingId)
            .toList(growable: false);
        nextCompanions[other] = otherKin.copyWith(equippedRelicIds: pruned);
      }
    }

    final List<String> updatedSlots =
        List<String>.from(targetKin.equippedRelicIds);
    final int existingIdx = updatedSlots.indexOf(incomingId);
    if (existingIdx >= 0 && slotIndex != null) {
      final int clampedSlot =
          slotIndex!.clamp(0, SanctuaryCatalog.maxRelicSlotsPerKin - 1);
      if (clampedSlot < updatedSlots.length) {
        final String displaced = updatedSlots[clampedSlot];
        updatedSlots[clampedSlot] = incomingId;
        updatedSlots[existingIdx] = displaced;
      } else {
        updatedSlots.removeAt(existingIdx);
        updatedSlots.add(incomingId);
      }
    } else {
      if (existingIdx >= 0) {
        updatedSlots.removeAt(existingIdx);
      }
      if (slotIndex != null) {
        final int clampedSlot =
            slotIndex!.clamp(0, SanctuaryCatalog.maxRelicSlotsPerKin - 1);
        if (clampedSlot < updatedSlots.length) {
          updatedSlots[clampedSlot] = incomingId;
        } else {
          updatedSlots.add(incomingId);
        }
      } else if (updatedSlots.length < SanctuaryCatalog.maxRelicSlotsPerKin) {
        updatedSlots.add(incomingId);
      } else {
        updatedSlots[SanctuaryCatalog.maxRelicSlotsPerKin - 1] = incomingId;
      }
    }

    nextCompanions[species] =
        targetKin.copyWith(equippedRelicIds: updatedSlots);
    _previousSlotsBySpecies = recordedBefore;
    _didApply = true;
    _target.commitCommandState(live.copyWith(companions: nextCompanions));
  }

  @override
  void undo() {
    final Map<KinSpecies, List<String>>? recorded = _previousSlotsBySpecies;
    if (!_didApply || recorded == null) {
      return;
    }
    final SanctuaryState current = _target.currentState;
    final Map<KinSpecies, KinCompanionState> patched =
        Map<KinSpecies, KinCompanionState>.from(current.companions);
    recorded.forEach((KinSpecies affectedSpecies, List<String> oldSlots) {
      final KinCompanionState kin = current.companionOf(affectedSpecies);
      patched[affectedSpecies] = kin.copyWith(equippedRelicIds: oldSlots);
    });
    _target.commitCommandState(current.copyWith(companions: patched));
  }
}

/// 六节点分支天赋解锁局部可逆命令。
///
/// 【职责说明】校验前置星图节点依赖与共鸣碎片余额后激活指定天赋节点；撤销时仅从目标灵宠移除该天赋并按该节点费用 `+shardCost` 退还碎片。
/// 【设计模式】命令模式（Command）结合局部资源增量回滚。
/// 【设计原则】单一职责原则（SRP），保护期间其他灵宠与碎片变动不被全量快照抹除。
class UnlockTraitCommand implements IGameCommand {
  /// 构造解锁天赋节点命令。
  UnlockTraitCommand({
    required ISanctuaryCommandTarget target,
    required this.species,
    required this.traitId,
  }) : _target = target;

  /// 命令作用的庇护所状态接收者。
  final ISanctuaryCommandTarget _target;

  /// 目标灵宠种族。
  final KinSpecies species;

  /// 待激活的天赋节点唯一 ID。
  final String traitId;

  /// 执行前目标灵宠已解锁天赋列表局部记录。
  List<String>? _previousTraitIds;

  /// 本次激活实际消耗的碎片数量。
  int _spentShardCost = 0;

  /// 本次执行是否成功扣除碎片并解锁天赋。
  bool _didApply = false;

  /// 查询最近一次 `execute` 是否成功解锁该天赋节点。
  bool get didApply => _didApply;

  @override
  String get label {
    final TraitNodeDefinition? node = SanctuaryCatalog.findTrait(traitId);
    return 'Unlock Trait ${node?.title ?? traitId}';
  }

  @override
  void execute() {
    final SanctuaryState live = _target.currentState;
    _didApply = false;
    _previousTraitIds = null;
    _spentShardCost = 0;

    final TraitNodeDefinition? node = SanctuaryCatalog.findTrait(traitId);
    if (node == null || node.species != species) {
      return;
    }

    final KinCompanionState kin = live.companionOf(species);
    if (!kin.unlocked || kin.unlockedTraitIds.contains(traitId)) {
      return;
    }

    if (live.resonanceShards < node.shardCost) {
      return;
    }

    for (final String prereq in node.prerequisiteIds) {
      if (!kin.unlockedTraitIds.contains(prereq)) {
        return;
      }
    }

    _previousTraitIds = List<String>.unmodifiable(kin.unlockedTraitIds);
    _spentShardCost = node.shardCost;
    final List<String> nextTraits = <String>[
      ...kin.unlockedTraitIds,
      traitId,
    ];

    _didApply = true;
    _target.commitCommandState(
      live.withCompanion(kin.copyWith(unlockedTraitIds: nextTraits)).copyWith(
            resonanceShards: live.resonanceShards - node.shardCost,
          ),
    );
  }

  @override
  void undo() {
    final List<String>? oldTraits = _previousTraitIds;
    if (!_didApply || oldTraits == null) {
      return;
    }
    final SanctuaryState current = _target.currentState;
    final KinCompanionState currentKin = current.companionOf(species);
    _target.commitCommandState(
      current.withCompanion(currentKin.copyWith(unlockedTraitIds: oldTraits)).copyWith(
            resonanceShards: current.resonanceShards + _spentShardCost,
          ),
    );
  }
}

/// 灵宠昵称修改局部可逆命令。
///
/// 【职责说明】安全裁剪并更新已孵化目标灵宠的英文自定义昵称；撤销时仅恢复该灵宠的 `customName` 字段。
/// 【设计模式】命令模式（Command）局部属性回滚。
/// 【设计原则】单一职责原则（SRP），将输入清洗、长度限制与单字段回退封装为原子单元。
class RenameKinCommand implements IGameCommand {
  /// 构造灵宠重命名命令。
  RenameKinCommand({
    required ISanctuaryCommandTarget target,
    required this.species,
    required String newName,
  })  : _target = target,
        newName = _sanitizeName(newName, species);

  /// 灵宠昵称允许的最大字符数。
  static const int maxNameLength = 22;

  /// 命令作用的庇护所状态接收者。
  final ISanctuaryCommandTarget _target;

  /// 目标灵宠种族。
  final KinSpecies species;

  /// 清洗并截断后的目标新英文昵称。
  final String newName;

  /// 执行前目标灵宠的旧昵称局部记录。
  String? _previousCustomName;

  /// 本次重命名是否产生了实际昵称变化。
  bool _didApply = false;

  /// 查询最近一次 `execute` 是否实际更新了灵宠名字。
  bool get didApply => _didApply;

  /// 清洗首尾空白、限制最大长度并在空串时回退为默认种族名称。
  static String _sanitizeName(String raw, KinSpecies fallbackSpecies) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return fallbackSpecies.displayName;
    }
    if (trimmed.length <= maxNameLength) {
      return trimmed;
    }
    return trimmed.substring(0, maxNameLength).trimRight();
  }

  @override
  String get label => 'Rename ${species.displayName} to $newName';

  @override
  void execute() {
    final SanctuaryState live = _target.currentState;
    _didApply = false;
    _previousCustomName = null;

    final KinCompanionState kin = live.companionOf(species);
    if (!kin.unlocked || kin.customName == newName) {
      return;
    }

    _previousCustomName = kin.customName;
    _didApply = true;
    _target.commitCommandState(
      live.withCompanion(kin.copyWith(customName: newName)),
    );
  }

  @override
  void undo() {
    final String? oldName = _previousCustomName;
    if (!_didApply || oldName == null) {
      return;
    }
    final SanctuaryState current = _target.currentState;
    final KinCompanionState currentKin = current.companionOf(species);
    _target.commitCommandState(
      current.withCompanion(currentKin.copyWith(customName: oldName)),
    );
  }
}

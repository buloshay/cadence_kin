import 'dart:math' as math;

import 'smf_midi_parser.dart';
import 'tempo_map.dart';

/// 敌人攻击预警编舞节点（由 Channel 3 低音轨编译）。
///
/// 【职责说明】定义单次敌人攻击的预警开始时刻、实际落点时刻、攻击方向角与威胁强度。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），将乐谱低音触发点转化为战斗舞台可直接渲染的预警线数据。
class TelegraphCue {
  /// 构造敌人攻击预警节点。
  const TelegraphCue({
    required this.id,
    required this.tick,
    required this.impactTimeMs,
    required this.leadTimeMs,
    required this.angleRadians,
    required this.pitch,
    required this.velocity,
    required this.intensity,
    required this.isHeavy,
  });

  /// 确定性唯一英文节点编号。
  final String id;

  /// 对应 MIDI 低音音符的起始绝对 Tick。
  final int tick;

  /// 攻击实际生效（格挡/闪避判定落点）的曲目毫秒时刻。
  final double impactTimeMs;

  /// 提前向玩家展示预警线条的时长（毫秒）。
  final double leadTimeMs;

  /// 攻击来袭方向弧度角（0 到 2*pi）。
  final double angleRadians;

  /// 来源 MIDI 音符音高。
  final int pitch;

  /// 来源 MIDI 音符力度。
  final int velocity;

  /// 归一化攻击强度（0.0 到 1.0）。
  final double intensity;

  /// 是否为重击预警（需要完美格挡或大跨度冲刺）。
  final bool isHeavy;

  /// 预警开始显现的曲目毫秒时刻（下限钳位为 0.0）。
  double get telegraphStartMs =>
      impactTimeMs > leadTimeMs ? impactTimeMs - leadTimeMs : 0.0;
}

/// 灵宠旋律共鸣回响节点（由 Channel 0 莱拉旋律轨编译）。
///
/// 【职责说明】标记主旋律乐句中的重音共鸣窗，用于触发灵宠连携加分与音符波纹。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），将旋律重音筛选结果封装为确定性时间窗。
class MelodyEchoCue {
  /// 构造旋律共鸣回响节点。
  const MelodyEchoCue({
    required this.id,
    required this.tick,
    required this.timeMs,
    required this.durationMs,
    required this.pitch,
    required this.velocity,
    required this.accentStrength,
  });

  /// 确定性唯一英文节点编号。
  final String id;

  /// 对应旋律音符起始 Tick。
  final int tick;

  /// 共鸣窗起始曲目时间（毫秒）。
  final double timeMs;

  /// 共鸣窗持续时长（毫秒）。
  final double durationMs;

  /// 旋律音符音高。
  final int pitch;

  /// 旋律音符力度。
  final int velocity;

  /// 归一化乐句重音强度（0.0 到 1.0）。
  final double accentStrength;
}

/// 和声圣坛增益窗口节点（由 Channel 1/2 维斯珀与钟鸣声部编译）。
///
/// 【职责说明】根据和声与琶音声部生成护盾或能量球刷新时机与场内方位角。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），将和声声部与战斗资源投放解耦。
class HarmonyShrineCue {
  /// 构造和声圣坛刷新节点。
  const HarmonyShrineCue({
    required this.id,
    required this.tick,
    required this.timeMs,
    required this.durationMs,
    required this.channel,
    required this.pitch,
    required this.velocity,
    required this.shrineType,
    required this.spawnAngleRadians,
  });

  /// 确定性唯一英文节点编号。
  final String id;

  /// 对应和声音符起始 Tick。
  final int tick;

  /// 刷新生效曲目时间（毫秒）。
  final double timeMs;

  /// 圣坛增益窗口持续时长（毫秒）。
  final double durationMs;

  /// 来源 MIDI 通道（1 为维斯珀护盾，2 为钟鸣能量球）。
  final int channel;

  /// 来源 MIDI 音高。
  final int pitch;

  /// 来源 MIDI 力度。
  final int velocity;

  /// 圣坛增益英文类型标识（'shield' 或 'energy'）。
  final String shrineType;

  /// 圣坛在环形战场上的生成方位弧度角。
  final double spawnAngleRadians;
}

/// 舞台打击乐脉动拍点（由 Channel 9 打击乐轨编译）。
///
/// 【职责说明】驱动舞台边缘光环、着色器律动强度与底鼓重音反馈。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），从多音鼓组中归并出清晰的视觉脉动序列。
class BeatPulseCue {
  /// 构造舞台打击乐脉动节点。
  const BeatPulseCue({
    required this.id,
    required this.tick,
    required this.timeMs,
    required this.drumPitch,
    required this.velocity,
    required this.isAccent,
  });

  /// 确定性唯一英文节点编号。
  final String id;

  /// 打击乐触发绝对 Tick。
  final int tick;

  /// 脉动触发曲目时间（毫秒）。
  final double timeMs;

  /// 代表鼓件音高（例如 36 底鼓、38 军鼓、42 踩镲）。
  final int drumPitch;

  /// 打击乐触发力度。
  final int velocity;

  /// 是否为强拍重音（底鼓或军鼓重击）。
  final bool isAccent;
}

/// Boss 阶段切换触发点（由 Meta Marker 编译）。
///
/// 【职责说明】将 PHASE_1、PHASE_2、OVERDRIVE 等乐谱标记映射为战斗阶段切换时间点与新曲速。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），确保 Boss 换阶段与乐曲结构严格对齐。
class PhaseShiftCue {
  /// 构造阶段切换触发点。
  const PhaseShiftCue({
    required this.id,
    required this.tick,
    required this.timeMs,
    required this.label,
    required this.phaseIndex,
    required this.bpmAfter,
  });

  /// 确定性唯一英文节点编号。
  final String id;

  /// 标记所在的绝对 Tick。
  final int tick;

  /// 阶段切换生效的曲目时间（毫秒）。
  final double timeMs;

  /// 原始英文阶段标记文本（如 PHASE_1、PHASE_2、OVERDRIVE）。
  final String label;

  /// 阶段顺序编号（从 1 开始）。
  final int phaseIndex;

  /// 该阶段切换点生效后的曲速（BPM）。
  final double bpmAfter;
}

/// 确定性编译完成的战斗编舞总表。
///
/// 【职责说明】聚合整首 MIDI 曲目编译出的全部攻击预警、旋律回响、和声圣坛、打击脉动与阶段切换序列。
/// 【设计模式】不可变聚合根（Immutable Aggregate Root）。
/// 【设计原则】单一职责原则（SRP）与迪米特法则（LoD），提供时间窗检索与当前阶段查询。
class CompiledChoreography {
  /// 构造编译完成的战斗编舞总表。
  const CompiledChoreography({
    required this.title,
    required this.initialBpm,
    required this.totalDurationMs,
    required this.tempoMap,
    required this.telegraphCues,
    required this.melodyEchoCues,
    required this.harmonyShrineCues,
    required this.beatPulseCues,
    required this.phaseShiftCues,
  });

  /// 乐曲英文标题。
  final String title;

  /// 乐曲首拍初始曲速（BPM）。
  final double initialBpm;

  /// 乐曲总时长（毫秒）。
  final double totalDurationMs;

  /// 关联的精确曲速时序映射器。
  final TempoMap tempoMap;

  /// 按落点时间升序排列的敌人攻击预警列表。
  final List<TelegraphCue> telegraphCues;

  /// 按时间升序排列的灵宠旋律共鸣回响列表。
  final List<MelodyEchoCue> melodyEchoCues;

  /// 按时间升序排列的和声圣坛刷新列表。
  final List<HarmonyShrineCue> harmonyShrineCues;

  /// 按时间升序排列的舞台打击乐脉动列表。
  final List<BeatPulseCue> beatPulseCues;

  /// 按时间升序排列的 Boss 阶段切换列表。
  final List<PhaseShiftCue> phaseShiftCues;

  /// 检索在指定曲目时间窗口 [windowStartMs, windowEndMs] 内处于活跃预警期的攻击节点。
  List<TelegraphCue> activeTelegraphsAt(double currentTimeMs) {
    return telegraphCues
        .where(
          (TelegraphCue cue) =>
              currentTimeMs >= cue.telegraphStartMs &&
              currentTimeMs <= cue.impactTimeMs,
        )
        .toList();
  }

  /// 查询指定曲目时间点对应的当前生效阶段切换节点。
  PhaseShiftCue? phaseAtMs(double currentTimeMs) {
    if (phaseShiftCues.isEmpty) {
      return null;
    }
    PhaseShiftCue active = phaseShiftCues.first;
    for (int i = 1; i < phaseShiftCues.length; i++) {
      if (phaseShiftCues[i].timeMs <= currentTimeMs) {
        active = phaseShiftCues[i];
      } else {
        break;
      }
    }
    return active;
  }
}

/// SMF MIDI 到战斗编舞的确定性编译器。
///
/// 【职责说明】将多轨 MIDI 音符与 Meta 标记确定性地编译为战斗预警、旋律回响、圣坛与阶段切换事件表。
/// 【设计模式】编译器 / 策略构建器（Deterministic Compiler / Builder）。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），无随机副作用，确保每次编译结果完全可复现。
class CombatChoreographyCompiler {
  /// 构造确定性战斗编舞编译器，可配置预警提前拍数与时长上下限。
  const CombatChoreographyCompiler({
    this.telegraphLeadBeats = 1.5,
    this.minLeadTimeMs = 420.0,
    this.maxLeadTimeMs = 900.0,
  });

  /// 敌人攻击预警默认提前的拍数。
  final double telegraphLeadBeats;

  /// 攻击预警提前时长的最小毫秒下限。
  final double minLeadTimeMs;

  /// 攻击预警提前时长的最大毫秒上限。
  final double maxLeadTimeMs;

  /// 将解析完成的 MIDI 乐曲数据编译为确定性战斗编舞总表。
  CompiledChoreography compile(MidiSongData song) {
    final TempoMap tempoMap = TempoMap.fromSong(song);
    final List<TelegraphCue> telegraphs = _compileTelegraphs(song, tempoMap);
    final List<MelodyEchoCue> melodyEchoes = _compileMelodyEchoes(song, tempoMap);
    final List<HarmonyShrineCue> shrines = _compileHarmonyShrines(song, tempoMap);
    final List<BeatPulseCue> beatPulses = _compileBeatPulses(song, tempoMap);
    final List<PhaseShiftCue> phaseShifts = _compilePhaseShifts(song, tempoMap);

    return CompiledChoreography(
      title: song.title,
      initialBpm: song.initialBpm,
      totalDurationMs: tempoMap.totalDurationMs,
      tempoMap: tempoMap,
      telegraphCues: List<TelegraphCue>.unmodifiable(telegraphs),
      melodyEchoCues: List<MelodyEchoCue>.unmodifiable(melodyEchoes),
      harmonyShrineCues: List<HarmonyShrineCue>.unmodifiable(shrines),
      beatPulseCues: List<BeatPulseCue>.unmodifiable(beatPulses),
      phaseShiftCues: List<PhaseShiftCue>.unmodifiable(phaseShifts),
    );
  }

  /// 编译 Channel 3 低音轨为敌人攻击预警序列。
  List<TelegraphCue> _compileTelegraphs(MidiSongData song, TempoMap tempoMap) {
    final List<MidiNote> bassNotes = song.notesForChannel(3);
    final List<TelegraphCue> cues = <TelegraphCue>[];
    for (int i = 0; i < bassNotes.length; i++) {
      final MidiNote note = bassNotes[i];
      final double impactMs = tempoMap.tickToMs(note.startTick);
      final double localBpm = tempoMap.bpmAtTick(note.startTick);
      final double beatMs = 60000.0 / localBpm;
      final double leadMs =
          (beatMs * telegraphLeadBeats).clamp(minLeadTimeMs, maxLeadTimeMs);
      final double rawAngle =
          ((note.pitch % 12) * (math.pi / 6.0)) + (i * (math.pi / 4.0));
      final double normalizedAngle = rawAngle % (math.pi * 2.0);
      final double intensity = (note.velocity / 127.0).clamp(0.2, 1.0);

      cues.add(
        TelegraphCue(
          id: 'telegraph_${i}_${note.startTick}',
          tick: note.startTick,
          impactTimeMs: impactMs,
          leadTimeMs: leadMs,
          angleRadians: normalizedAngle,
          pitch: note.pitch,
          velocity: note.velocity,
          intensity: intensity,
          isHeavy: note.velocity >= 100,
        ),
      );
    }
    return cues;
  }

  /// 编译 Channel 0 旋律轨乐句重音为灵宠共鸣回响序列。
  List<MelodyEchoCue> _compileMelodyEchoes(MidiSongData song, TempoMap tempoMap) {
    final List<MidiNote> melodyNotes = song.notesForChannel(0);
    final List<MelodyEchoCue> cues = <MelodyEchoCue>[];
    final int ppqn = song.ticksPerQuarterNote;

    for (int i = 0; i < melodyNotes.length; i++) {
      final MidiNote note = melodyNotes[i];
      final bool isOnBeat = (note.startTick % ppqn) == 0;
      final bool isHighVelocity = note.velocity >= 94;
      if (!isOnBeat && !isHighVelocity) {
        continue;
      }
      final double startMs = tempoMap.tickToMs(note.startTick);
      final double endMs = tempoMap.tickToMs(note.endTick);
      cues.add(
        MelodyEchoCue(
          id: 'melody_${cues.length}_${note.startTick}',
          tick: note.startTick,
          timeMs: startMs,
          durationMs: math.max(80.0, endMs - startMs),
          pitch: note.pitch,
          velocity: note.velocity,
          accentStrength: (note.velocity / 127.0).clamp(0.25, 1.0),
        ),
      );
    }

    if (cues.isEmpty && melodyNotes.isNotEmpty) {
      for (int i = 0; i < melodyNotes.length; i++) {
        final MidiNote note = melodyNotes[i];
        final double startMs = tempoMap.tickToMs(note.startTick);
        final double endMs = tempoMap.tickToMs(note.endTick);
        cues.add(
          MelodyEchoCue(
            id: 'melody_${i}_${note.startTick}',
            tick: note.startTick,
            timeMs: startMs,
            durationMs: math.max(80.0, endMs - startMs),
            pitch: note.pitch,
            velocity: note.velocity,
            accentStrength: (note.velocity / 127.0).clamp(0.25, 1.0),
          ),
        );
      }
    }
    return cues;
  }

  /// 编译 Channel 1/2 和声与琶音轨为护盾与能量圣坛刷新窗口。
  List<HarmonyShrineCue> _compileHarmonyShrines(MidiSongData song, TempoMap tempoMap) {
    final List<MidiNote> harmonyNotes = song.notes
        .where((MidiNote n) => n.channel == 1 || n.channel == 2)
        .toList();
    final List<HarmonyShrineCue> cues = <HarmonyShrineCue>[];
    int lastShieldTick = -1000000;
    int lastEnergyTick = -1000000;
    final int minGapTicks = song.ticksPerQuarterNote;

    for (final MidiNote note in harmonyNotes) {
      final bool isShield = note.channel == 1;
      if (isShield) {
        if (note.startTick - lastShieldTick < minGapTicks) {
          continue;
        }
        lastShieldTick = note.startTick;
      } else {
        if (note.startTick - lastEnergyTick < minGapTicks * 2) {
          continue;
        }
        lastEnergyTick = note.startTick;
      }

      final double startMs = tempoMap.tickToMs(note.startTick);
      final double endMs = tempoMap.tickToMs(note.endTick);
      final double angle =
          (((note.pitch % 12) * 0.5235987756) + (isShield ? 0.0 : math.pi)) %
              (math.pi * 2.0);
      cues.add(
        HarmonyShrineCue(
          id: 'shrine_${cues.length}_${note.channel}_${note.startTick}',
          tick: note.startTick,
          timeMs: startMs,
          durationMs: math.max(180.0, endMs - startMs),
          channel: note.channel,
          pitch: note.pitch,
          velocity: note.velocity,
          shrineType: isShield ? 'shield' : 'energy',
          spawnAngleRadians: angle,
        ),
      );
    }
    return cues;
  }

  /// 编译 Channel 9 打击乐轨为去重后的舞台脉动拍点。
  List<BeatPulseCue> _compileBeatPulses(MidiSongData song, TempoMap tempoMap) {
    final List<MidiNote> drumNotes = song.notesForChannel(9);
    final Map<int, MidiNote> dominantByTick = <int, MidiNote>{};

    for (final MidiNote note in drumNotes) {
      final MidiNote? existing = dominantByTick[note.startTick];
      if (existing == null ||
          _drumPriority(note.pitch) > _drumPriority(existing.pitch) ||
          (_drumPriority(note.pitch) == _drumPriority(existing.pitch) &&
              note.velocity > existing.velocity)) {
        dominantByTick[note.startTick] = note;
      }
    }

    final List<int> sortedTicks = dominantByTick.keys.toList()..sort();
    final List<BeatPulseCue> cues = <BeatPulseCue>[];
    for (int i = 0; i < sortedTicks.length; i++) {
      final int tick = sortedTicks[i];
      final MidiNote note = dominantByTick[tick]!;
      cues.add(
        BeatPulseCue(
          id: 'pulse_${i}_$tick',
          tick: tick,
          timeMs: tempoMap.tickToMs(tick),
          drumPitch: note.pitch,
          velocity: note.velocity,
          isAccent: note.pitch == 36 || note.pitch == 38,
        ),
      );
    }
    return cues;
  }

  /// 编译乐曲 Meta Marker 为 Boss 阶段切换触发点。
  List<PhaseShiftCue> _compilePhaseShifts(MidiSongData song, TempoMap tempoMap) {
    final List<PhaseShiftCue> cues = <PhaseShiftCue>[];
    for (int i = 0; i < song.markers.length; i++) {
      final MidiMarkerEvent marker = song.markers[i];
      cues.add(
        PhaseShiftCue(
          id: 'phase_${i + 1}_${marker.tick}',
          tick: marker.tick,
          timeMs: tempoMap.tickToMs(marker.tick),
          label: marker.label,
          phaseIndex: i + 1,
          bpmAfter: tempoMap.bpmAtTick(marker.tick),
        ),
      );
    }

    if (cues.isEmpty) {
      cues.add(
        PhaseShiftCue(
          id: 'phase_1_0',
          tick: 0,
          timeMs: 0.0,
          label: 'PHASE_1',
          phaseIndex: 1,
          bpmAfter: song.initialBpm,
        ),
      );
    }
    return cues;
  }

  int _drumPriority(int pitch) {
    if (pitch == 36) {
      return 3;
    }
    if (pitch == 38) {
      return 2;
    }
    return 1;
  }
}

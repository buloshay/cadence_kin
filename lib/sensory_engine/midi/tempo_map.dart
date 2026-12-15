import 'smf_midi_parser.dart';

/// 曲速分段快照。
///
/// 【职责说明】表示曲目时间轴上某一段恒定曲速区间的起始 Tick、起始毫秒与微秒拍长。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），用于支撑二分查找实现 O(log N) 级精确时序换算。
class TempoSegment {
  /// 构造曲速分段记录。
  const TempoSegment({
    required this.startTick,
    required this.startMs,
    required this.microsecondsPerQuarter,
  });

  /// 该恒定曲速段生效的起始绝对 Tick。
  final int startTick;

  /// 该曲速段起始位置对应的累计曲目时间（毫秒）。
  final double startMs;

  /// 该段内每个四分音符的微秒时长。
  final int microsecondsPerQuarter;

  /// 该段对应的每分钟拍数（BPM）。
  double get bpm => 60000000.0 / microsecondsPerQuarter;
}

/// 乐曲拍点网格节点。
///
/// 【职责说明】表示按拍号精确枚举出的单个乐拍点，携带小节号、小节内拍序、时间与强拍标志。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），统一支撑节拍时钟、舞台节拍环与练歌房网格渲染。
class BeatPoint {
  /// 构造乐拍点数据模型。
  const BeatPoint({
    required this.beatIndex,
    required this.barIndex,
    required this.beatInBar,
    required this.tick,
    required this.timeMs,
    required this.bpm,
    required this.numerator,
    required this.denominator,
  });

  /// 全曲累计拍点索引（从 0 开始）。
  final int beatIndex;

  /// 所属小节索引（从 0 开始）。
  final int barIndex;

  /// 当前小节内的拍序索引（从 0 开始）。
  final int beatInBar;

  /// 拍点对应的绝对 MIDI Tick（支持小数插值）。
  final double tick;

  /// 拍点对应的精确曲目毫秒时间。
  final double timeMs;

  /// 拍点生效时刻的曲速（BPM）。
  final double bpm;

  /// 拍点生效时刻的拍号分子。
  final int numerator;

  /// 拍点生效时刻的拍号分母。
  final int denominator;

  /// 是否为小节第一拍（强拍/下拍）。
  bool get isDownbeat => beatInBar == 0;
}

/// 多段变速 MIDI 曲速与拍号时序映射器。
///
/// 【职责说明】在任意多段 Tempo 与 4/4、3/4、6/8、5/4 拍号变更下提供精确的 tick <-> ms 双向换算与拍点枚举。
/// 【设计模式】查找表适配器（Lookup Table / Time-Mapping Engine）。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），将复杂乐理时序计算封装为纯确定性数学层。
class TempoMap {
  /// 从解析完成的 MIDI 乐曲数据构建曲速时序映射表。
  factory TempoMap.fromSong(MidiSongData song) {
    return TempoMap(
      ticksPerQuarterNote: song.ticksPerQuarterNote,
      tempoEvents: song.tempoEvents,
      timeSignatures: song.timeSignatures,
      totalTicks: song.totalTicks,
    );
  }

  /// 根据 PPQN、曲速事件表、拍号事件表与总 Tick 构建时序映射表。
  TempoMap({
    required this.ticksPerQuarterNote,
    required List<MidiTempoEvent> tempoEvents,
    required List<MidiTimeSignatureEvent> timeSignatures,
    required this.totalTicks,
  })  : assert(ticksPerQuarterNote > 0, 'ticksPerQuarterNote must be positive'),
        _timeSignatures = _normalizeTimeSignatures(timeSignatures),
        _segments = _buildSegments(ticksPerQuarterNote, tempoEvents);

  /// 每四分音符对应的 Tick 数（PPQN）。
  final int ticksPerQuarterNote;

  /// 全曲最大绝对 Tick。
  final int totalTicks;

  /// 按起始 Tick 升序缓存的曲速分段数组。
  final List<TempoSegment> _segments;

  /// 规范化后的拍号事件数组。
  final List<MidiTimeSignatureEvent> _timeSignatures;

  /// 延迟缓存的全曲拍点网格。
  List<BeatPoint>? _cachedBeatPoints;

  /// 获取按起始 Tick 排序的全部曲速分段列表。
  List<TempoSegment> get segments => List<TempoSegment>.unmodifiable(_segments);

  /// 获取规范化后的全部拍号变更列表。
  List<MidiTimeSignatureEvent> get timeSignatures {
    return List<MidiTimeSignatureEvent>.unmodifiable(_timeSignatures);
  }

  /// 曲目总时长（毫秒）。
  double get totalDurationMs => tickToMs(totalTicks);

  /// 将绝对 MIDI Tick 精确换算为曲目时间（毫秒）。
  double tickToMs(num tick) {
    final double targetTick = tick.toDouble();
    if (targetTick <= 0.0) {
      return 0.0;
    }
    final TempoSegment segment = _segmentForTick(targetTick);
    final double deltaTicks = targetTick - segment.startTick;
    final double msPerTick =
        (segment.microsecondsPerQuarter / 1000.0) / ticksPerQuarterNote;
    return segment.startMs + deltaTicks * msPerTick;
  }

  /// 将曲目时间（毫秒）精确反算为绝对 MIDI Tick。
  double msToTick(double timeMs) {
    if (timeMs <= 0.0) {
      return 0.0;
    }
    final TempoSegment segment = _segmentForMs(timeMs);
    final double deltaMs = timeMs - segment.startMs;
    final double msPerTick =
        (segment.microsecondsPerQuarter / 1000.0) / ticksPerQuarterNote;
    return segment.startTick + (deltaMs / msPerTick);
  }

  /// 查询指定 Tick 处生效的曲速（BPM）。
  double bpmAtTick(num tick) => _segmentForTick(tick.toDouble()).bpm;

  /// 查询指定曲目毫秒位置生效的曲速（BPM）。
  double bpmAtMs(double timeMs) => _segmentForMs(timeMs).bpm;

  /// 查询指定 Tick 处生效的拍号事件。
  MidiTimeSignatureEvent timeSignatureAtTick(num tick) {
    final double target = tick.toDouble();
    MidiTimeSignatureEvent active = _timeSignatures.first;
    for (int i = 1; i < _timeSignatures.length; i++) {
      if (_timeSignatures[i].tick <= target) {
        active = _timeSignatures[i];
      } else {
        break;
      }
    }
    return active;
  }

  /// 枚举全曲或指定 Tick 范围内的全部小节与拍点网格，支持 4/4、3/4、6/8、5/4 拍号。
  List<BeatPoint> enumerateBeatPoints({int? upToTick}) {
    final int limitTick = upToTick ?? totalTicks;
    if (upToTick == null && _cachedBeatPoints != null) {
      return _cachedBeatPoints!;
    }

    final List<BeatPoint> points = <BeatPoint>[];
    if (limitTick <= 0) {
      points.add(
        BeatPoint(
          beatIndex: 0,
          barIndex: 0,
          beatInBar: 0,
          tick: 0.0,
          timeMs: 0.0,
          bpm: _segments.first.bpm,
          numerator: _timeSignatures.first.numerator,
          denominator: _timeSignatures.first.denominator,
        ),
      );
      return List<BeatPoint>.unmodifiable(points);
    }

    int beatIndex = 0;
    int barIndex = 0;
    int beatInBar = 0;
    int sigIdx = 0;
    double cursorTick = 0.0;

    while (cursorTick <= limitTick + 1e-6) {
      while (sigIdx + 1 < _timeSignatures.length &&
          _timeSignatures[sigIdx + 1].tick <= cursorTick + 1e-6) {
        sigIdx += 1;
        if (beatInBar != 0) {
          barIndex += 1;
          beatInBar = 0;
        }
      }

      final MidiTimeSignatureEvent sig = _timeSignatures[sigIdx];
      points.add(
        BeatPoint(
          beatIndex: beatIndex,
          barIndex: barIndex,
          beatInBar: beatInBar,
          tick: cursorTick,
          timeMs: tickToMs(cursorTick),
          bpm: bpmAtTick(cursorTick),
          numerator: sig.numerator,
          denominator: sig.denominator,
        ),
      );

      final double ticksPerBeat = ticksPerQuarterNote * (4.0 / sig.denominator);
      cursorTick += ticksPerBeat;
      beatIndex += 1;
      beatInBar += 1;
      if (beatInBar >= sig.numerator) {
        beatInBar = 0;
        barIndex += 1;
      }
    }

    final List<BeatPoint> frozen = List<BeatPoint>.unmodifiable(points);
    if (upToTick == null) {
      _cachedBeatPoints = frozen;
    }
    return frozen;
  }

  TempoSegment _segmentForTick(double tick) {
    int low = 0;
    int high = _segments.length - 1;
    while (low < high) {
      final int mid = (low + high + 1) >> 1;
      if (_segments[mid].startTick <= tick) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    return _segments[low];
  }

  TempoSegment _segmentForMs(double timeMs) {
    int low = 0;
    int high = _segments.length - 1;
    while (low < high) {
      final int mid = (low + high + 1) >> 1;
      if (_segments[mid].startMs <= timeMs) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    return _segments[low];
  }

  /// 排序并确保 Tick 0 存在默认拍号事件。
  static List<MidiTimeSignatureEvent> _normalizeTimeSignatures(List<MidiTimeSignatureEvent> input) {
    final List<MidiTimeSignatureEvent> sorted =
        List<MidiTimeSignatureEvent>.from(input)
          ..sort(
            (MidiTimeSignatureEvent a, MidiTimeSignatureEvent b) =>
                a.tick.compareTo(b.tick),
          );
    if (sorted.isEmpty || sorted.first.tick > 0) {
      sorted.insert(
        0,
        const MidiTimeSignatureEvent(tick: 0, numerator: 4, denominator: 4),
      );
    }
    return sorted;
  }

  /// 合并同刻曲速事件并预计算各段累计毫秒起点。
  static List<TempoSegment> _buildSegments(int ppqn, List<MidiTempoEvent> input) {
    final List<MidiTempoEvent> sorted = List<MidiTempoEvent>.from(input)
      ..sort(
        (MidiTempoEvent a, MidiTempoEvent b) => a.tick.compareTo(b.tick),
      );

    if (sorted.isEmpty || sorted.first.tick > 0) {
      sorted.insert(
        0,
        const MidiTempoEvent(tick: 0, microsecondsPerQuarter: 500000),
      );
    }

    final List<MidiTempoEvent> deduped = <MidiTempoEvent>[];
    for (final MidiTempoEvent event in sorted) {
      if (deduped.isNotEmpty && deduped.last.tick == event.tick) {
        deduped[deduped.length - 1] = event;
      } else {
        deduped.add(event);
      }
    }

    final List<TempoSegment> segments = <TempoSegment>[];
    double accumulatedMs = 0.0;
    for (int i = 0; i < deduped.length; i++) {
      final MidiTempoEvent current = deduped[i];
      if (i > 0) {
        final MidiTempoEvent prev = deduped[i - 1];
        final int deltaTicks = current.tick - prev.tick;
        final double prevMsPerTick =
            (prev.microsecondsPerQuarter / 1000.0) / ppqn;
        accumulatedMs += deltaTicks * prevMsPerTick;
      }
      segments.add(
        TempoSegment(
          startTick: current.tick,
          startMs: accumulatedMs,
          microsecondsPerQuarter: current.microsecondsPerQuarter,
        ),
      );
    }
    return segments;
  }
}

import 'dart:convert';
import 'dart:typed_data';

/// SMF MIDI 二进制解析异常。
///
/// 【职责说明】在解析损坏、截断或不支持格式的 SMF 字节流时抛出结构化错误上下文。
/// 【设计模式】领域异常值对象（Domain Exception）。
/// 【设计原则】单一职责原则（SRP），将字节级解析失败与上层业务逻辑清晰隔离。
class SmfParseException implements Exception {
  /// 构造 SMF 解析异常并记录英文诊断消息与字节偏移位置。
  const SmfParseException(this.message, {this.byteOffset});

  /// 英文错误说明。
  final String message;

  /// 发生解析异常时的字节偏移量（可选）。
  final int? byteOffset;

  @override
  String toString() {
    if (byteOffset == null) {
      return 'SmfParseException: $message';
    }
    return 'SmfParseException at byte $byteOffset: $message';
  }
}

/// MIDI 曲速变更 Meta 事件（0x51）。
///
/// 【职责说明】记录曲目时间轴上指定 Tick 处生效的四分音符微秒数与对应 BPM。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），纯数据表达单次曲速变化。
class MidiTempoEvent {
  /// 构造 MIDI 曲速事件。
  const MidiTempoEvent({
    required this.tick,
    required this.microsecondsPerQuarter,
  });

  /// 事件发生的绝对 MIDI Tick 位置。
  final int tick;

  /// 每个四分音符占据的微秒数（标准 120 BPM 为 500000）。
  final int microsecondsPerQuarter;

  /// 由微秒数换算得到的每分钟拍数（BPM）。
  double get bpm => 60000000.0 / microsecondsPerQuarter;
}

/// MIDI 拍号变更 Meta 事件（0x58）。
///
/// 【职责说明】记录乐曲的分子、分母及节拍器时钟参数，支持 4/4、3/4、6/8、5/4 等拍号。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），封装拍号元数据与小节拍数换算逻辑。
class MidiTimeSignatureEvent {
  /// 构造 MIDI 拍号事件。
  const MidiTimeSignatureEvent({
    required this.tick,
    required this.numerator,
    required this.denominator,
    this.clocksPerClick = 24,
    this.thirtySecondNotesPerQuarter = 8,
  });

  /// 事件发生的绝对 MIDI Tick 位置。
  final int tick;

  /// 拍号分子（每小节拍数，例如 3、4、5、6）。
  final int numerator;

  /// 拍号分母（以何种音符为一拍，例如 4 或 8）。
  final int denominator;

  /// 每个节拍器滴答对应的 MIDI 时钟脉冲数。
  final int clocksPerClick;

  /// 每个四分音符包含的三十二分音符数量。
  final int thirtySecondNotesPerQuarter;

  /// 按四分音符折算的每小节长度（例如 4/4 为 4.0，6/8 为 3.0，5/4 为 5.0）。
  double get quarterNotesPerBar => numerator * (4.0 / denominator);

  /// 英文标准拍号文本标签（如 "4/4" 或 "6/8"）。
  String get label => '$numerator/$denominator';
}

/// MIDI 标记 Meta 事件（0x06）。
///
/// 【职责说明】保存曲目中嵌入的阶段切换标记（如 PHASE_1、PHASE_2、OVERDRIVE）。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），将乐谱段落语义与战斗阶段编排解耦。
class MidiMarkerEvent {
  /// 构造 MIDI 标记事件。
  const MidiMarkerEvent({
    required this.tick,
    required this.label,
  });

  /// 标记所在的绝对 MIDI Tick 位置。
  final int tick;

  /// 标记的 ASCII 英文标签文本。
  final String label;
}

/// MIDI 音色切换事件（0xCn）。
///
/// 【职责说明】记录指定通道在某 Tick 切换的 General MIDI 乐器音色编号。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），用于驱动原生合成器与灵宠声部映射。
class MidiProgramChangeEvent {
  /// 构造 MIDI 音色切换事件。
  const MidiProgramChangeEvent({
    required this.tick,
    required this.channel,
    required this.program,
  });

  /// 切换发生的绝对 Tick 位置。
  final int tick;

  /// MIDI 通道编号（0 到 15）。
  final int channel;

  /// General MIDI 乐器编号（0 到 127）。
  final int program;
}

/// 配对完成的 MIDI 音符对象。
///
/// 【职责说明】将原始 NoteOn 与 NoteOff 配对为具有明确起止 Tick、音高与力度的不可变音符。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），为时序转换与战斗编舞编译器提供统一输入。
class MidiNote {
  /// 构造配对完成的 MIDI 音符。
  const MidiNote({
    required this.trackIndex,
    required this.channel,
    required this.pitch,
    required this.velocity,
    required this.startTick,
    required this.endTick,
  });

  /// 音符来源的 MTrk 轨道序号。
  final int trackIndex;

  /// MIDI 通道编号（0 到 15，其中 9 为打击乐通道）。
  final int channel;

  /// MIDI 音高编号（0 到 127）。
  final int pitch;

  /// NoteOn 触发力度（1 到 127）。
  final int velocity;

  /// 音符起始绝对 Tick。
  final int startTick;

  /// 音符结束绝对 Tick。
  final int endTick;

  /// 音符持续的 Tick 长度。
  int get durationTicks => endTick > startTick ? endTick - startTick : 0;
}

/// 单个 MIDI 轨道解析结果。
///
/// 【职责说明】聚合单条 MTrk 轨道的名称、音符集合与音色切换事件。
/// 【设计模式】聚合根子实体（Aggregate Member）。
/// 【设计原则】单一职责原则（SRP），保留多轨结构以便灵宠声部独立静音或独奏。
class MidiTrackData {
  /// 构造 MIDI 轨道数据对象。
  const MidiTrackData({
    required this.index,
    required this.name,
    required this.notes,
    required this.programChanges,
    required this.endTick,
  });

  /// 轨道在 SMF 文件中的顺序索引（从 0 开始）。
  final int index;

  /// 由 Meta 0x03 提取的轨道英文名称。
  final String name;

  /// 本轨道内配对完成的音符只读列表。
  final List<MidiNote> notes;

  /// 本轨道内的音色切换事件列表。
  final List<MidiProgramChangeEvent> programChanges;

  /// 本轨道 EndOfTrack 所在的最后 Tick 位置。
  final int endTick;
}

/// 完整解析后的 SMF MIDI 乐曲数据模型。
///
/// 【职责说明】保存头部参数、全轨音符、曲速表、拍号表与阶段标记，作为后续时序与编舞引擎的唯一数据源。
/// 【设计模式】不可变聚合根（Immutable Aggregate Root）。
/// 【设计原则】单一职责原则（SRP）与迪米特法则（LoD），对外提供按通道筛选与初始拍速查询。
class MidiSongData {
  /// 构造完整 MIDI 乐曲模型。
  const MidiSongData({
    required this.format,
    required this.ticksPerQuarterNote,
    required this.title,
    required this.totalTicks,
    required this.tracks,
    required this.notes,
    required this.tempoEvents,
    required this.timeSignatures,
    required this.markers,
    required this.programChanges,
  });

  /// SMF 格式类型（0 表示单轨，1 表示多轨同步）。
  final int format;

  /// 每四分音符对应的 Tick 分辨率（PPQN，常见为 480）。
  final int ticksPerQuarterNote;

  /// 乐曲英文标题（优先取 Track 0 轨道名）。
  final String title;

  /// 全曲最大绝对 Tick 长度。
  final int totalTicks;

  /// 全部解析后的轨道列表。
  final List<MidiTrackData> tracks;

  /// 全曲合并并按起始 Tick 排序的音符列表。
  final List<MidiNote> notes;

  /// 按 Tick 升序排列的曲速变更事件列表。
  final List<MidiTempoEvent> tempoEvents;

  /// 按 Tick 升序排列的拍号变更事件列表。
  final List<MidiTimeSignatureEvent> timeSignatures;

  /// 按 Tick 升序排列的 Meta Marker 列表。
  final List<MidiMarkerEvent> markers;

  /// 按 Tick 升序排列的音色切换事件列表。
  final List<MidiProgramChangeEvent> programChanges;

  /// 获取曲目轨道总数。
  int get trackCount => tracks.length;

  /// 获取首拍生效的初始 BPM。
  double get initialBpm =>
      tempoEvents.isNotEmpty ? tempoEvents.first.bpm : 120.0;

  /// 获取首拍生效的初始拍号事件。
  MidiTimeSignatureEvent get initialTimeSignature => timeSignatures.isNotEmpty
      ? timeSignatures.first
      : const MidiTimeSignatureEvent(tick: 0, numerator: 4, denominator: 4);

  /// 筛选并返回指定 MIDI 通道上的全部音符。
  List<MidiNote> notesForChannel(int channel) {
    return notes.where((MidiNote note) => note.channel == channel).toList();
  }
}

class _ActiveNote {
  const _ActiveNote({
    required this.trackIndex,
    required this.channel,
    required this.pitch,
    required this.velocity,
    required this.startTick,
  });

  /// 轨道索引。
  final int trackIndex;

  /// 通道编号。
  final int channel;

  /// 音高编号。
  final int pitch;

  /// 力度值。
  final int velocity;

  /// 起始绝对 Tick。
  final int startTick;
}

class _ByteCursor {
  _ByteCursor(this.bytes, [this.offset = 0]);

  /// 待解析的底层字节缓冲区。
  final Uint8List bytes;

  /// 当前游标读取位置。
  int offset;

  /// 缓冲区中剩余可读字节数。
  int get remaining => bytes.length - offset;

  /// 读取 1 字节无符号整数。
  int readUint8() {
    if (offset >= bytes.length) {
      throw SmfParseException(
        'Unexpected end of MIDI data while reading uint8',
        byteOffset: offset,
      );
    }
    return bytes[offset++];
  }

  /// 读取大端序 16 位无符号整数。
  int readUint16BE() {
    if (remaining < 2) {
      throw SmfParseException(
        'Unexpected end of MIDI data while reading uint16',
        byteOffset: offset,
      );
    }
    final int value = (bytes[offset] << 8) | bytes[offset + 1];
    offset += 2;
    return value;
  }

  /// 读取大端序 32 位无符号整数。
  int readUint32BE() {
    if (remaining < 4) {
      throw SmfParseException(
        'Unexpected end of MIDI data while reading uint32',
        byteOffset: offset,
      );
    }
    final int value = (bytes[offset] << 24) |
        (bytes[offset + 1] << 16) |
        (bytes[offset + 2] << 8) |
        bytes[offset + 3];
    offset += 4;
    return value;
  }

  /// 读取指定长度的 ASCII 字符串。
  String readAscii(int length) {
    if (remaining < length) {
      throw SmfParseException(
        'Unexpected end of MIDI data while reading ASCII string',
        byteOffset: offset,
      );
    }
    final Uint8List slice = bytes.sublist(offset, offset + length);
    offset += length;
    return ascii.decode(slice, allowInvalid: true);
  }

  /// 读取指定长度的字节切片。
  Uint8List readBytes(int length) {
    if (length < 0 || remaining < length) {
      throw SmfParseException(
        'Invalid chunk slice length $length',
        byteOffset: offset,
      );
    }
    final Uint8List slice = bytes.sublist(offset, offset + length);
    offset += length;
    return slice;
  }

  /// 读取标准 MIDI 变长整数（VLQ，最多 4 字节）。
  int readVlq() {
    int value = 0;
    for (int i = 0; i < 4; i++) {
      final int byte = readUint8();
      value = (value << 7) | (byte & 0x7F);
      if ((byte & 0x80) == 0) {
        return value;
      }
    }
    throw SmfParseException(
      'VLQ exceeded 4-byte SMF limit',
      byteOffset: offset,
    );
  }
}

/// 纯 Dart SMF Type-0 与 Type-1 二进制 MIDI 解析器。
///
/// 【职责说明】零外部依赖地解析标准 MIDI 二进制流，完整支持 Running Status、VLQ 变长整型、Meta 事件与音符配对。
/// 【设计模式】无状态解析器（Stateless Parser / Builder）。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），专注二进制解码而不耦合音频回放。
class SmfMidiParser {
  /// 构造无状态 SMF MIDI 解析器实例。
  const SmfMidiParser();

  /// 从二进制字节数组解析 SMF Type-0/1 乐曲数据模型。
  MidiSongData parse(Uint8List bytes) {
    final _ByteCursor cursor = _ByteCursor(bytes);
    final String headerId = cursor.readAscii(4);
    if (headerId != 'MThd') {
      throw SmfParseException(
        'Missing MThd header chunk, found "$headerId"',
        byteOffset: 0,
      );
    }

    final int headerLength = cursor.readUint32BE();
    if (headerLength < 6) {
      throw SmfParseException(
        'Invalid MThd header length $headerLength',
        byteOffset: cursor.offset,
      );
    }

    final int format = cursor.readUint16BE();
    if (format != 0 && format != 1) {
      throw SmfParseException(
        'Unsupported SMF format $format (only Type-0 and Type-1 are supported)',
        byteOffset: cursor.offset,
      );
    }

    final int declaredTracks = cursor.readUint16BE();
    final int division = cursor.readUint16BE();
    if ((division & 0x8000) != 0 || division == 0) {
      throw SmfParseException(
        'SMPTE or zero time division is not supported: $division',
        byteOffset: cursor.offset,
      );
    }

    if (headerLength > 6) {
      cursor.readBytes(headerLength - 6);
    }

    final List<MidiTrackData> tracks = <MidiTrackData>[];
    final List<MidiNote> allNotes = <MidiNote>[];
    final List<MidiTempoEvent> tempoEvents = <MidiTempoEvent>[];
    final List<MidiTimeSignatureEvent> timeSignatures =
        <MidiTimeSignatureEvent>[];
    final List<MidiMarkerEvent> markers = <MidiMarkerEvent>[];
    final List<MidiProgramChangeEvent> allProgramChanges =
        <MidiProgramChangeEvent>[];

    int maxTick = 0;

    for (int trackIdx = 0; trackIdx < declaredTracks; trackIdx++) {
      if (cursor.remaining < 8) {
        break;
      }
      final String chunkId = cursor.readAscii(4);
      final int chunkLength = cursor.readUint32BE();
      final Uint8List chunkBytes = cursor.readBytes(chunkLength);
      if (chunkId != 'MTrk') {
        continue;
      }

      final MidiTrackData track = _parseTrack(
        trackIndex: trackIdx,
        chunkBytes: chunkBytes,
        tempoEvents: tempoEvents,
        timeSignatures: timeSignatures,
        markers: markers,
      );
      tracks.add(track);
      allNotes.addAll(track.notes);
      allProgramChanges.addAll(track.programChanges);
      if (track.endTick > maxTick) {
        maxTick = track.endTick;
      }
    }

    if (tempoEvents.isEmpty) {
      tempoEvents.add(
        const MidiTempoEvent(tick: 0, microsecondsPerQuarter: 500000),
      );
    } else {
      tempoEvents.sort(
        (MidiTempoEvent a, MidiTempoEvent b) => a.tick.compareTo(b.tick),
      );
    }

    if (timeSignatures.isEmpty) {
      timeSignatures.add(
        const MidiTimeSignatureEvent(tick: 0, numerator: 4, denominator: 4),
      );
    } else {
      timeSignatures.sort(
        (MidiTimeSignatureEvent a, MidiTimeSignatureEvent b) =>
            a.tick.compareTo(b.tick),
      );
    }

    markers.sort(
      (MidiMarkerEvent a, MidiMarkerEvent b) => a.tick.compareTo(b.tick),
    );
    allProgramChanges.sort(
      (MidiProgramChangeEvent a, MidiProgramChangeEvent b) =>
          a.tick.compareTo(b.tick),
    );
    allNotes.sort((MidiNote a, MidiNote b) {
      final int byTick = a.startTick.compareTo(b.startTick);
      if (byTick != 0) {
        return byTick;
      }
      final int byChannel = a.channel.compareTo(b.channel);
      if (byChannel != 0) {
        return byChannel;
      }
      return a.pitch.compareTo(b.pitch);
    });

    final String title =
        tracks.isNotEmpty && tracks.first.name.trim().isNotEmpty
            ? tracks.first.name.trim()
            : 'Untitled Track';

    return MidiSongData(
      format: format,
      ticksPerQuarterNote: division,
      title: title,
      totalTicks: maxTick,
      tracks: List<MidiTrackData>.unmodifiable(tracks),
      notes: List<MidiNote>.unmodifiable(allNotes),
      tempoEvents: List<MidiTempoEvent>.unmodifiable(tempoEvents),
      timeSignatures: List<MidiTimeSignatureEvent>.unmodifiable(timeSignatures),
      markers: List<MidiMarkerEvent>.unmodifiable(markers),
      programChanges: List<MidiProgramChangeEvent>.unmodifiable(
        allProgramChanges,
      ),
    );
  }

  MidiTrackData _parseTrack({
    required int trackIndex,
    required Uint8List chunkBytes,
    required List<MidiTempoEvent> tempoEvents,
    required List<MidiTimeSignatureEvent> timeSignatures,
    required List<MidiMarkerEvent> markers,
  }) {
    final _ByteCursor cursor = _ByteCursor(chunkBytes);
    final List<MidiNote> notes = <MidiNote>[];
    final List<MidiProgramChangeEvent> programChanges =
        <MidiProgramChangeEvent>[];
    final Map<int, List<_ActiveNote>> activeNotes = <int, List<_ActiveNote>>{};

    int absoluteTick = 0;
    int runningStatus = 0;
    String trackName = 'Track $trackIndex';

    while (cursor.remaining > 0) {
      final int deltaTicks = cursor.readVlq();
      absoluteTick += deltaTicks;

      if (cursor.remaining <= 0) {
        break;
      }

      final int peek = cursor.bytes[cursor.offset];
      int status;
      if ((peek & 0x80) != 0) {
        status = cursor.readUint8();
        if (status < 0xF0) {
          runningStatus = status;
        } else if (status == 0xF0 || status == 0xF7 || status == 0xFF) {
          runningStatus = 0;
        }
      } else {
        if (runningStatus == 0) {
          throw SmfParseException(
            'Encountered data byte without active running status',
            byteOffset: cursor.offset,
          );
        }
        status = runningStatus;
      }

      if (status == 0xFF) {
        final int metaType = cursor.readUint8();
        final int metaLength = cursor.readVlq();
        final Uint8List payload = cursor.readBytes(metaLength);

        if (metaType == 0x2F) {
          break;
        } else if (metaType == 0x03) {
          trackName = utf8.decode(payload, allowMalformed: true).trim();
        } else if (metaType == 0x06) {
          final String label =
              utf8.decode(payload, allowMalformed: true).trim();
          if (label.isNotEmpty) {
            markers.add(MidiMarkerEvent(tick: absoluteTick, label: label));
          }
        } else if (metaType == 0x51 && payload.length == 3) {
          final int usPerQuarter =
              (payload[0] << 16) | (payload[1] << 8) | payload[2];
          if (usPerQuarter > 0) {
            tempoEvents.add(
              MidiTempoEvent(
                tick: absoluteTick,
                microsecondsPerQuarter: usPerQuarter,
              ),
            );
          }
        } else if (metaType == 0x58 && payload.length >= 2) {
          final int numerator = payload[0];
          final int denominator = 1 << payload[1];
          final int clocks = payload.length >= 3 ? payload[2] : 24;
          final int thirtySeconds = payload.length >= 4 ? payload[3] : 8;
          timeSignatures.add(
            MidiTimeSignatureEvent(
              tick: absoluteTick,
              numerator: numerator,
              denominator: denominator,
              clocksPerClick: clocks,
              thirtySecondNotesPerQuarter: thirtySeconds,
            ),
          );
        }
        continue;
      }

      if (status == 0xF0 || status == 0xF7) {
        final int sysexLength = cursor.readVlq();
        cursor.readBytes(sysexLength);
        continue;
      }

      final int eventType = status & 0xF0;
      final int channel = status & 0x0F;

      switch (eventType) {
        case 0x80:
          final int pitch = cursor.readUint8() & 0x7F;
          cursor.readUint8();
          _closeActiveNote(
            activeNotes: activeNotes,
            notes: notes,
            channel: channel,
            pitch: pitch,
            endTick: absoluteTick,
          );
        case 0x90:
          final int pitch = cursor.readUint8() & 0x7F;
          final int velocity = cursor.readUint8() & 0x7F;
          if (velocity == 0) {
            _closeActiveNote(
              activeNotes: activeNotes,
              notes: notes,
              channel: channel,
              pitch: pitch,
              endTick: absoluteTick,
            );
          } else {
            final int key = (channel << 7) | pitch;
            activeNotes.putIfAbsent(key, () => <_ActiveNote>[]).add(
                  _ActiveNote(
                    trackIndex: trackIndex,
                    channel: channel,
                    pitch: pitch,
                    velocity: velocity,
                    startTick: absoluteTick,
                  ),
                );
          }
        case 0xA0:
        case 0xB0:
        case 0xE0:
          cursor.readUint8();
          cursor.readUint8();
        case 0xC0:
          final int program = cursor.readUint8() & 0x7F;
          programChanges.add(
            MidiProgramChangeEvent(
              tick: absoluteTick,
              channel: channel,
              program: program,
            ),
          );
        case 0xD0:
          cursor.readUint8();
        default:
          break;
      }
    }

    // 将未正常收到 NoteOff 的残留活跃音符安全闭合到轨道结尾
    for (final List<_ActiveNote> queue in activeNotes.values) {
      for (final _ActiveNote active in queue) {
        final int closedEnd = absoluteTick > active.startTick
            ? absoluteTick
            : active.startTick + 1;
        notes.add(
          MidiNote(
            trackIndex: active.trackIndex,
            channel: active.channel,
            pitch: active.pitch,
            velocity: active.velocity,
            startTick: active.startTick,
            endTick: closedEnd,
          ),
        );
      }
    }

    notes.sort((MidiNote a, MidiNote b) => a.startTick.compareTo(b.startTick));

    return MidiTrackData(
      index: trackIndex,
      name: trackName,
      notes: List<MidiNote>.unmodifiable(notes),
      programChanges: List<MidiProgramChangeEvent>.unmodifiable(programChanges),
      endTick: absoluteTick,
    );
  }

  void _closeActiveNote({
    required Map<int, List<_ActiveNote>> activeNotes,
    required List<MidiNote> notes,
    required int channel,
    required int pitch,
    required int endTick,
  }) {
    final int key = (channel << 7) | pitch;
    final List<_ActiveNote>? queue = activeNotes[key];
    if (queue == null || queue.isEmpty) {
      return;
    }
    final _ActiveNote active = queue.removeAt(0);
    final int resolvedEnd =
        endTick > active.startTick ? endTick : active.startTick + 1;
    notes.add(
      MidiNote(
        trackIndex: active.trackIndex,
        channel: active.channel,
        pitch: active.pitch,
        velocity: active.velocity,
        startTick: active.startTick,
        endTick: resolvedEnd,
      ),
    );
  }
}

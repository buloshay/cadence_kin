import '../../core/models/core_types.dart';
import 'tempo_map.dart';

/// 节拍时钟瞬时采样快照。
///
/// 【职责说明】封装单帧查询得到的有效曲目时间、拍相位、最近拍误差与当前小节拍序信息。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），避免渲染与物理帧在单帧内重复查询曲速表。
class BeatClockSnapshot {
  /// 构造节拍时钟快照。
  const BeatClockSnapshot({
    required this.rawElapsedMs,
    required this.effectiveSongMs,
    required this.beatIndex,
    required this.barIndex,
    required this.beatInBar,
    required this.beatPhase,
    required this.nearestBeatErrorMs,
    required this.bpm,
    required this.effectiveBpm,
    required this.isDownbeat,
  });

  /// 未经倍率与偏移处理的原始播放流逝毫秒数。
  final double rawElapsedMs;

  /// 经速度倍率缩放并扣除延迟偏移后的曲目内部时间（毫秒）。
  final double effectiveSongMs;

  /// 当前所处拍点的全局累计索引（从 0 开始）。
  final int beatIndex;

  /// 当前所处小节索引（从 0 开始）。
  final int barIndex;

  /// 当前小节内的拍序索引（从 0 开始）。
  final int beatInBar;

  /// 当前拍内归一化相位，严格位于 [0.0, 1.0) 区间。
  final double beatPhase;

  /// 距离最近理想拍点的真实物理时间误差（毫秒，负值偏早、正值偏晚）。
  final double nearestBeatErrorMs;

  /// 当前段落原始乐谱曲速（BPM）。
  final double bpm;

  /// 乘以播放速度倍率后的实际感知曲速（BPM）。
  final double effectiveBpm;

  /// 当前所处拍是否为小节首拍强拍。
  final bool isDownbeat;
}

/// 支持变速倍率与声画延迟校准的实时节拍时钟。
///
/// 【职责说明】基于 TempoMap 计算任意播放时刻的拍相位 [0.0, 1.0)、最近拍距离误差与节拍命中判定。
/// 【设计模式】时钟外观器（Clock Facade）与状态采样器。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），隔离变速与校准偏移算法。
class BeatClock {
  /// 使用曲速映射表与可选声画延迟配置构造节拍时钟。
  BeatClock({
    required TempoMap tempoMap,
    AudioLatencyProfile? latencyProfile,
  })  : _tempoMap = tempoMap,
        _beatPoints = tempoMap.enumerateBeatPoints(),
        _tempoScale = (latencyProfile?.tempoScale ?? 1.0).clamp(
          AudioLatencyProfile.minTempoScale,
          AudioLatencyProfile.maxTempoScale,
        ),
        _offsetMs = (latencyProfile?.offsetMs ?? 0).clamp(
          AudioLatencyProfile.minOffsetMs,
          AudioLatencyProfile.maxOffsetMs,
        );

  final TempoMap _tempoMap;

  /// 缓存的全曲乐拍点网格列表。
  final List<BeatPoint> _beatPoints;
  double _tempoScale;
  int _offsetMs;
  int _lastEmittedBeatIndex = -1;

  /// 获取底层关联的曲速映射表。
  TempoMap get tempoMap => _tempoMap;

  /// 获取当前生效的播放速度倍率（0.75 到 1.15）。
  double get tempoScale => _tempoScale;

  /// 更新播放速度倍率并自动钳位至安全区间 [0.75, 1.15]。
  set tempoScale(double value) {
    _tempoScale = value.clamp(
      AudioLatencyProfile.minTempoScale,
      AudioLatencyProfile.maxTempoScale,
    );
  }

  /// 获取当前生效的声画校准偏移毫秒数（-120 到 +120）。
  int get offsetMs => _offsetMs;

  /// 更新声画校准偏移毫秒数并自动钳位至 [-120, +120]。
  set offsetMs(int value) {
    _offsetMs = value.clamp(
      AudioLatencyProfile.minOffsetMs,
      AudioLatencyProfile.maxOffsetMs,
    );
  }

  /// 一次性应用完整的声画延迟与变速配置。
  void applyProfile(AudioLatencyProfile profile) {
    tempoScale = profile.tempoScale;
    offsetMs = profile.offsetMs;
  }

  /// 重置已触发的拍点推进游标，用于重新开始曲目播放。
  void reset() {
    _lastEmittedBeatIndex = -1;
  }

  /// 将真实播放流逝毫秒换算为曲目内部毫秒时间轴位置。
  double rawToEffectiveSongMs(double rawElapsedMs) {
    return (rawElapsedMs * _tempoScale) - _offsetMs;
  }

  /// 在指定原始流逝毫秒处采样完整节拍时钟快照。
  BeatClockSnapshot sample(double rawElapsedMs) {
    final double songMs = rawToEffectiveSongMs(rawElapsedMs);
    if (_beatPoints.isEmpty) {
      return BeatClockSnapshot(
        rawElapsedMs: rawElapsedMs,
        effectiveSongMs: songMs,
        beatIndex: 0,
        barIndex: 0,
        beatInBar: 0,
        beatPhase: 0.0,
        nearestBeatErrorMs: 0.0,
        bpm: 120.0,
        effectiveBpm: 120.0 * _tempoScale,
        isDownbeat: true,
      );
    }

    if (songMs < _beatPoints.first.timeMs) {
      final BeatPoint first = _beatPoints.first;
      final double beatDurationMs = _estimateBeatDurationMs(0);
      final double signedSongDelta = songMs - first.timeMs;
      final double rawPhase = (signedSongDelta / beatDurationMs) % 1.0;
      final double normalizedPhase =
          rawPhase < 0.0 ? (rawPhase + 1.0) % 1.0 : rawPhase;
      return BeatClockSnapshot(
        rawElapsedMs: rawElapsedMs,
        effectiveSongMs: songMs,
        beatIndex: 0,
        barIndex: 0,
        beatInBar: 0,
        beatPhase: normalizedPhase >= 1.0 ? 0.0 : normalizedPhase,
        nearestBeatErrorMs: signedSongDelta / _tempoScale,
        bpm: first.bpm,
        effectiveBpm: first.bpm * _tempoScale,
        isDownbeat: true,
      );
    }

    final int idx = _findFloorBeatIndex(songMs);
    final BeatPoint current = _beatPoints[idx];
    final double beatDurationMs = _estimateBeatDurationMs(idx);

    final double elapsedInBeatMs = songMs - current.timeMs;
    final double rawPhase =
        beatDurationMs > 0.0 ? (elapsedInBeatMs / beatDurationMs) : 0.0;
    final double clampedPhase = rawPhase.floorToDouble() == rawPhase
        ? 0.0
        : (rawPhase - rawPhase.floorToDouble()).clamp(0.0, 0.999999);

    double nearestSongDelta = songMs - current.timeMs;
    if (idx + 1 < _beatPoints.length) {
      final double toNext = songMs - _beatPoints[idx + 1].timeMs;
      if (toNext.abs() < nearestSongDelta.abs()) {
        nearestSongDelta = toNext;
      }
    } else if (beatDurationMs > 0.0) {
      final double projectedNext = current.timeMs + beatDurationMs;
      final double toNext = songMs - projectedNext;
      if (toNext.abs() < nearestSongDelta.abs()) {
        nearestSongDelta = toNext;
      }
    }

    return BeatClockSnapshot(
      rawElapsedMs: rawElapsedMs,
      effectiveSongMs: songMs,
      beatIndex: current.beatIndex,
      barIndex: current.barIndex,
      beatInBar: current.beatInBar,
      beatPhase: clampedPhase,
      nearestBeatErrorMs: nearestSongDelta / _tempoScale,
      bpm: current.bpm,
      effectiveBpm: current.bpm * _tempoScale,
      isDownbeat: current.isDownbeat,
    );
  }

  /// 推进节拍时钟并返回自上次推进以来新跨越的拍点列表。
  List<BeatPoint> advance(double rawElapsedMs) {
    final double songMs = rawToEffectiveSongMs(rawElapsedMs);
    if (_beatPoints.isEmpty || songMs < _beatPoints.first.timeMs) {
      return const <BeatPoint>[];
    }

    final int floorIdx = _findFloorBeatIndex(songMs);
    if (floorIdx <= _lastEmittedBeatIndex) {
      return const <BeatPoint>[];
    }

    final List<BeatPoint> crossed = <BeatPoint>[];
    for (int i = _lastEmittedBeatIndex + 1; i <= floorIdx; i++) {
      crossed.add(_beatPoints[i]);
    }
    _lastEmittedBeatIndex = floorIdx;
    return crossed;
  }

  /// 根据当前时刻相对最近拍点的误差评定节拍判定等级，可选开启节奏辅助宽容窗口。
  BeatJudgment evaluateJudgment(
    double rawElapsedMs, {
    bool cadenceAssist = false,
  }) {
    final double absErrorMs = sample(rawElapsedMs).nearestBeatErrorMs.abs();
    final double assistBonus = cadenceAssist ? 45.0 : 0.0;
    if (absErrorMs <= 45.0 + assistBonus * 0.55) {
      return BeatJudgment.perfect;
    }
    if (absErrorMs <= 95.0 + assistBonus) {
      return BeatJudgment.great;
    }
    if (absErrorMs <= 160.0 + assistBonus) {
      return BeatJudgment.offBeat;
    }
    return BeatJudgment.miss;
  }

  int _findFloorBeatIndex(double songMs) {
    int low = 0;
    int high = _beatPoints.length - 1;
    while (low < high) {
      final int mid = (low + high + 1) >> 1;
      if (_beatPoints[mid].timeMs <= songMs) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    return low;
  }

  double _estimateBeatDurationMs(int index) {
    if (index + 1 < _beatPoints.length) {
      return _beatPoints[index + 1].timeMs - _beatPoints[index].timeMs;
    }
    if (index > 0) {
      return _beatPoints[index].timeMs - _beatPoints[index - 1].timeMs;
    }
    final BeatPoint point = _beatPoints[index];
    return (60000.0 / point.bpm) * (4.0 / point.denominator);
  }
}

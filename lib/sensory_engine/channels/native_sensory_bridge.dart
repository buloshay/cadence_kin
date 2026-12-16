import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 触觉震动预设波形标识枚举。
///
/// 【职责说明】枚举战斗打击、完美格挡、冲刺闪避、灵宠呼噜与仪式升华等八种跨端统一触觉反馈标识。
/// 【设计模式】值对象枚举（Value Object Enum），统一 Dart 侧与 iOS/Android 原生通道的协议键名。
/// 【设计原则】开闭原则（OCP）与接口隔离原则（ISP），业务层不感知 Core Haptics 或 Vibrator 硬件差异。
enum HapticPatternId {
  /// 节拍推进脉搏微振。
  beatPulse('beat_pulse'),

  /// 完美卡拍打击清脆震动。
  perfectHit('perfect_hit'),

  /// 完美格挡金属碰撞震动。
  parryClang('parry_clang'),

  /// 节拍冲刺气流掠过震动。
  dashWhoosh('dash_whoosh'),

  /// 灵宠抚摸或投喂呼噜共鸣震动。
  kinPurr('kin_purr'),

  /// 首领换阶段重低音震颤。
  bossShift('boss_shift'),

  /// 灵宠进化或成就解锁圣咏长震。
  evolutionChime('evolution_chime'),

  /// 通用界面轻触点按微振。
  uiTap('ui_tap');

  /// 构造触觉波形枚举项并绑定原生通道协议键名。
  const HapticPatternId(this.wireKey);

  /// 传递至原生 `MethodChannel` 的下划线协议字符串。
  final String wireKey;

  /// 根据协议字符串或枚举名反查波形标识，不匹配时返回空值。
  static HapticPatternId? tryFromWireKey(String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    for (final HapticPatternId item in HapticPatternId.values) {
      if (item.wireKey == raw || item.name == raw) {
        return item;
      }
    }
    return null;
  }
}

/// 单次 MIDI 音符桥接调用轨迹记录。
///
/// 【职责说明】在测试替身 `FakeSensoryBridge` 中不可变保存每次请求原生播放的通道、音色、音高、力度与时长。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），专门用于单元测试断言多声部回放与分发行为。
@immutable
class RecordedMidiNoteCall {
  /// 构造单次 MIDI 音符调用记录。
  const RecordedMidiNoteCall({
    required this.channel,
    required this.timbre,
    required this.pitch,
    required this.velocity,
    required this.durationMs,
  });

  /// 请求发声的 MIDI 通道编号（0 到 15）。
  final int channel;

  /// 请求使用的音色英文标识符。
  final String timbre;

  /// 请求播放的 MIDI 音高（0 到 127）。
  final int pitch;

  /// 请求播放的触键力度（1 到 127）。
  final int velocity;

  /// 请求持续发声的毫秒数。
  final int durationMs;
}

/// 单次触觉震动桥接调用轨迹记录。
///
/// 【职责说明】在测试替身 `FakeSensoryBridge` 中不可变保存每次触发的触觉波形枚举与归一化强度。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），支撑震动触发与 `hapticsEnabled: false` 零调用拦截断言。
@immutable
class RecordedHapticCall {
  /// 构造单次触觉震动调用记录。
  const RecordedHapticCall({
    required this.pattern,
    required this.intensity,
  });

  /// 触发的触觉波形枚举项。
  final HapticPatternId pattern;

  /// 钳位后的震动强度（0.0 到 1.0）。
  final double intensity;
}

/// 多感官原生音频与触觉桥接抽象接口。
///
/// 【职责说明】定义低延迟合成器预热、MIDI 音符实时发声、触觉波形触发、主音量调节及播放生命周期控制契约。
/// 【设计模式】桥接模式（Bridge Pattern）实现端接口（Implementor）。
/// 【设计原则】依赖倒置原则（DIP），将 Dart 音乐调度层与 iOS AVAudioEngine / Android AudioTrack 彻底解耦。
abstract interface class INativeSensoryBridge {
  /// 预热原生音频合成器与触觉引擎以消除首帧冷启动延迟。
  Future<void> warmup();

  /// 在指定通道与音色上实时触发单个 MIDI 音符包络发声。
  Future<void> playMidiNote({
    required int channel,
    required String timbre,
    required int pitch,
    required int velocity,
    required int durationMs,
  });

  /// 触发指定预设波形与归一化强度的原生触觉震动。
  Future<void> triggerHaptic({
    required HapticPatternId pattern,
    double intensity = 1.0,
  });

  /// 设置原生合成器全局主音量增益（0.0 到 1.0）。
  Future<void> setMasterVolume(double volume);

  /// 立即停止所有活跃声部发声并清空挂起包络。
  Future<void> stopAll();

  /// 暂停原生音频输出会话（如应用退至后台或打开暂停遮罩）。
  Future<void> pause();

  /// 恢复已暂停的原生音频输出会话。
  Future<void> resume();
}

/// 基于 `MethodChannel` 的原生双端音频与触觉桥接实现。
///
/// 【职责说明】通过 `com.cadencekin.app/sensory` 通道向 iOS 与 Android 原生宿主转发音频与震动指令，并在宿主缺失或异常时静默降级。
/// 【设计模式】桥接模式（Bridge Pattern）具体平台实现与空对象安全降级（Graceful Degradation）。
/// 【设计原则】里氏替换原则（LSP）与防御式编程，捕获 `MissingPluginException` 与 `PlatformException` 确保绝不崩溃。
class MethodChannelSensoryBridge implements INativeSensoryBridge {
  /// 构造绑定到指定或默认通道名的原生感官桥接实例。
  MethodChannelSensoryBridge({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  /// 与 Wave 2B iOS/Android 原生插件严格对齐的感官通道名称常量。
  static const String channelName = 'com.cadencekin.app/sensory';

  /// 底层平台方法通道实例。
  final MethodChannel _channel;

  /// 是否已因宿主未注册插件或平台报错进入安全静默降级状态。
  bool _isDegraded = false;

  /// 累计被安全拦截的平台通道异常次数。
  int _fallbackCount = 0;

  /// 最近一次捕获到的平台错误代码或类型英文摘要。
  String? _lastErrorCode;

  /// 查询当前桥接器是否发生过静默降级。
  bool get isDegraded => _isDegraded;

  /// 查询累计被安全吞掉的插件缺失或平台异常次数。
  int get fallbackCount => _fallbackCount;

  /// 查询最近一次平台异常代码摘要，无异常时为空值。
  String? get lastErrorCode => _lastErrorCode;

  /// 调用原生 `warmup` 方法预热合成器与触觉硬件。
  @override
  Future<void> warmup() async {
    await _invokeSafely('warmup');
  }

  /// 钳位全部 MIDI 参数后调用原生 `playMidiNote` 方法。
  @override
  Future<void> playMidiNote({
    required int channel,
    required String timbre,
    required int pitch,
    required int velocity,
    required int durationMs,
  }) async {
    final Map<String, Object> arguments = <String, Object>{
      'channel': channel.clamp(0, 15),
      'timbre': timbre,
      'pitch': pitch.clamp(0, 127),
      'velocity': velocity.clamp(1, 127),
      'durationMs': durationMs.clamp(1, 60000),
    };
    await _invokeSafely('playMidiNote', arguments);
  }

  /// 钳位震动强度后调用原生 `triggerHaptic` 方法。
  @override
  Future<void> triggerHaptic({
    required HapticPatternId pattern,
    double intensity = 1.0,
  }) async {
    final Map<String, Object> arguments = <String, Object>{
      'pattern': pattern.wireKey,
      'intensity': intensity.clamp(0.0, 1.0),
    };
    await _invokeSafely('triggerHaptic', arguments);
  }

  /// 钳位音量范围后调用原生 `setMasterVolume` 方法。
  @override
  Future<void> setMasterVolume(double volume) async {
    final Map<String, Object> arguments = <String, Object>{
      'volume': volume.clamp(0.0, 1.0),
    };
    await _invokeSafely('setMasterVolume', arguments);
  }

  /// 调用原生 `stopAll` 方法终止所有正在播放的音符。
  @override
  Future<void> stopAll() async {
    await _invokeSafely('stopAll');
  }

  /// 调用原生 `pause` 方法挂起音频引擎。
  @override
  Future<void> pause() async {
    await _invokeSafely('pause');
  }

  /// 调用原生 `resume` 方法恢复音频引擎。
  @override
  Future<void> resume() async {
    await _invokeSafely('resume');
  }

  /// 统一封装平台方法调用并安全捕获缺失插件或运行时平台异常。
  Future<void> _invokeSafely(String method, [Map<String, Object>? arguments]) async {
    try {
      await _channel.invokeMethod<Object?>(method, arguments);
    } on MissingPluginException {
      _isDegraded = true;
      _fallbackCount += 1;
      _lastErrorCode = 'missing_plugin:$method';
    } on PlatformException catch (error) {
      _isDegraded = true;
      _fallbackCount += 1;
      _lastErrorCode = error.code;
    }
  }
}

/// 面向单元测试与无头模拟环境的多感官桥接替身。
///
/// 【职责说明】完整记录每一次预热、MIDI 音符发声、触觉波形触发、音量调节与生命周期控制轨迹，零平台依赖。
/// 【设计模式】测试替身模式（Test Spy / Fake Object）与桥接模式可替换实现。
/// 【设计原则】里氏替换原则（LSP）与接口隔离原则（ISP），无需启动原生引擎即可精确校验全部感官输出。
class FakeSensoryBridge implements INativeSensoryBridge {
  /// 构造空的感官测试替身实例。
  FakeSensoryBridge();

  /// 按时间顺序记录的方法调用名称列表。
  final List<String> _callOrder = <String>[];

  /// 累计触发的全部 MIDI 音符调用记录列表。
  final List<RecordedMidiNoteCall> _midiNotes = <RecordedMidiNoteCall>[];

  /// 累计触发的全部触觉震动调用记录列表。
  final List<RecordedHapticCall> _haptics = <RecordedHapticCall>[];

  /// 累计设置的音量变更历史列表。
  final List<double> _volumeHistory = <double>[];

  /// 当前记录的主音量数值。
  double _masterVolume = 0.85;

  /// 是否已完成预热调用。
  bool _isWarmedUp = false;

  /// 当前是否处于暂停状态。
  bool _isPaused = false;

  /// 累计调用 `stopAll` 的次数。
  int _stopAllCount = 0;

  /// 获取按调用先后排列的方法名只读列表。
  List<String> get callOrder => List<String>.unmodifiable(_callOrder);

  /// 获取已记录的全部 MIDI 音符播放轨迹只读列表。
  List<RecordedMidiNoteCall> get midiNotes {
    return List<RecordedMidiNoteCall>.unmodifiable(_midiNotes);
  }

  /// 获取已记录的全部触觉震动调用轨迹只读列表。
  List<RecordedHapticCall> get haptics {
    return List<RecordedHapticCall>.unmodifiable(_haptics);
  }

  /// 获取主音量调整历史只读列表。
  List<double> get volumeHistory => List<double>.unmodifiable(_volumeHistory);

  /// 获取当前生效的主音量数值。
  double get masterVolume => _masterVolume;

  /// 获取是否已调用过 `warmup`。
  bool get isWarmedUp => _isWarmedUp;

  /// 获取当前是否处于 `pause` 挂起状态。
  bool get isPaused => _isPaused;

  /// 获取累计执行 `stopAll` 的次数。
  int get stopAllCount => _stopAllCount;

  /// 记录一次合成器预热调用。
  @override
  Future<void> warmup() async {
    _isWarmedUp = true;
    _callOrder.add('warmup');
  }

  /// 记录一次参数钳位后的 MIDI 音符播放请求。
  @override
  Future<void> playMidiNote({
    required int channel,
    required String timbre,
    required int pitch,
    required int velocity,
    required int durationMs,
  }) async {
    _callOrder.add('playMidiNote');
    _midiNotes.add(
      RecordedMidiNoteCall(
        channel: channel.clamp(0, 15),
        timbre: timbre,
        pitch: pitch.clamp(0, 127),
        velocity: velocity.clamp(1, 127),
        durationMs: durationMs.clamp(1, 60000),
      ),
    );
  }

  /// 记录一次参数钳位后的触觉波形触发请求。
  @override
  Future<void> triggerHaptic({
    required HapticPatternId pattern,
    double intensity = 1.0,
  }) async {
    _callOrder.add('triggerHaptic');
    _haptics.add(
      RecordedHapticCall(
        pattern: pattern,
        intensity: intensity.clamp(0.0, 1.0),
      ),
    );
  }

  /// 记录并更新主音量设置值。
  @override
  Future<void> setMasterVolume(double volume) async {
    final double clamped = volume.clamp(0.0, 1.0);
    _masterVolume = clamped;
    _volumeHistory.add(clamped);
    _callOrder.add('setMasterVolume');
  }

  /// 记录一次停止全部发声调用。
  @override
  Future<void> stopAll() async {
    _stopAllCount += 1;
    _callOrder.add('stopAll');
  }

  /// 记录暂停状态切换。
  @override
  Future<void> pause() async {
    _isPaused = true;
    _callOrder.add('pause');
  }

  /// 记录恢复播放状态切换。
  @override
  Future<void> resume() async {
    _isPaused = false;
    _callOrder.add('resume');
  }

  /// 清空所有已记录的调用轨迹与计数器，便于分段断言。
  void reset() {
    _callOrder.clear();
    _midiNotes.clear();
    _haptics.clear();
    _volumeHistory.clear();
    _isWarmedUp = false;
    _isPaused = false;
    _stopAllCount = 0;
  }
}

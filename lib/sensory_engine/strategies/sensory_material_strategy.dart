import 'package:flutter/foundation.dart';

import '../../core/core.dart';

/// 多感官材质冲击响应快照。
///
/// 【职责说明】封装单次物理打击或抚摸力度经材质策略换算后的有效震动强度、锐度、包络时长与推荐音高力度。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），将材质声学与触觉的力度映射结果固化为无副作用数据包。
@immutable
class SensoryImpactDescriptor {
  /// 构造多感官材质冲击响应快照。
  const SensoryImpactDescriptor({
    required this.timbreId,
    required this.midiChannel,
    required this.clampedForce,
    required this.effectiveIntensity,
    required this.effectiveSharpness,
    required this.envelopeDurationMs,
    required this.recommendedPitch,
    required this.recommendedVelocity,
    required this.summary,
  });

  /// 材质对应的原生合成器音色英文标识。
  final String timbreId;

  /// 材质绑定的标准 MIDI 通道编号（0 到 15）。
  final int midiChannel;

  /// 钳位至 `[0.0, 1.0]` 区间的归一化输入力度。
  final double clampedForce;

  /// 折算后的最终触觉震动强度（0.0 到 1.0）。
  final double effectiveIntensity;

  /// 折算后的最终触觉震动锐度（0.0 到 1.0）。
  final double effectiveSharpness;

  /// 综合起音与衰减计算的建议发声持续毫秒数。
  final int envelopeDurationMs;

  /// 该材质在即时互动反馈中推荐触发的特征 MIDI 音高（0 到 127）。
  final int recommendedPitch;

  /// 随输入力度缩放后的推荐 MIDI 触键力度（1 到 127）。
  final int recommendedVelocity;

  /// 用于诊断日志与测试断言的纯英文声学触觉摘要。
  final String summary;
}

/// 音色与触觉材质策略抽象接口。
///
/// 【职责说明】统一声明不同灵宠乐器与打击乐声部的合成器音色标识、MIDI 通道、AD 包络参数及触觉物理特性。
/// 【设计模式】策略模式（Strategy Pattern）抽象策略契约。
/// 【设计原则】开闭原则（OCP）与依赖倒置原则（DIP），回放与分发模块仅面向此抽象编程。
abstract interface class ISensoryMaterialStrategy {
  /// 原生音频引擎识别的稳定音色英文标识符。
  String get timbreId;

  /// 面向调试与界面展示的纯英文乐器材质名称。
  String get displayName;

  /// 该音色材质默认绑定的 MIDI 声部通道编号（0 到 15）。
  int get midiChannel;

  /// 关联的灵宠种族枚举，公共打击乐材质为空值。
  KinSpecies? get boundSpecies;

  /// 材质标志性的基准 MIDI 音高编号（0 到 127）。
  int get signaturePitch;

  /// 触觉脉冲锐度基准值（0.0 柔和绵长，1.0 清脆锐利）。
  double get hapticSharpness;

  /// 触觉脉冲强度基准值（0.0 到 1.0）。
  double get hapticIntensity;

  /// 声音包络起音阶段时长（毫秒）。
  int get attackMs;

  /// 声音包络自然衰减阶段时长（毫秒）。
  int get decayMs;

  /// 根据归一化冲击力度计算本次交互的声学包络与触觉反馈描述符。
  SensoryImpactDescriptor describeImpact(double normalizedForce);
}

/// 太阳竖琴（莱拉 Ch 0）多感官材质策略实现。
///
/// 【职责说明】刻画莱拉主旋律拨弦竖琴温暖明亮的起音包络与中等锐度琴弦共鸣震感。
/// 【设计模式】策略模式（Strategy Pattern）具体策略与无状态享元（Flyweight）。
/// 【设计原则】里氏替换原则（LSP）与单一职责原则（SRP），独立封装竖琴声学触觉曲线。
class SolarHarpStrategy implements ISensoryMaterialStrategy {
  /// 构造无状态太阳竖琴材质策略常量实例。
  const SolarHarpStrategy();

  /// 原生通道约定的太阳竖琴音色标识常量。
  static const String id = 'solar_harp';

  /// 返回太阳竖琴音色标识。
  @override
  String get timbreId => id;

  /// 返回太阳竖琴英文显示名称。
  @override
  String get displayName => 'Solar Harp';

  /// 返回莱拉绑定的 MIDI 通道 0。
  @override
  int get midiChannel => 0;

  /// 返回绑定的莱拉灵宠种族。
  @override
  KinSpecies? get boundSpecies => KinSpecies.lyra;

  /// 返回太阳竖琴明亮的 A4 特征音高（69）。
  @override
  int get signaturePitch => 69;

  /// 返回琴弦拨动的中高锐度基准。
  @override
  double get hapticSharpness => 0.64;

  /// 返回温暖均衡的震动强度基准。
  @override
  double get hapticIntensity => 0.60;

  /// 返回拨弦瞬态起音毫秒数。
  @override
  int get attackMs => 12;

  /// 返回琴弦泛音余韵衰减毫秒数。
  @override
  int get decayMs => 360;

  /// 计算太阳竖琴在给定归一化力度下的拨弦声学与震动快照。
  @override
  SensoryImpactDescriptor describeImpact(double normalizedForce) {
    final double force = normalizedForce.clamp(0.0, 1.0);
    final double intensity = (hapticIntensity * (0.38 + 0.62 * force)).clamp(
      0.0,
      1.0,
    );
    final double sharpness = (hapticSharpness + 0.14 * force).clamp(0.0, 1.0);
    final int duration = attackMs + (decayMs * (0.55 + 0.45 * force)).round();
    final int velocity = (42 + (force * 82)).round().clamp(1, 127);

    return SensoryImpactDescriptor(
      timbreId: timbreId,
      midiChannel: midiChannel,
      clampedForce: force,
      effectiveIntensity: intensity,
      effectiveSharpness: sharpness,
      envelopeDurationMs: duration,
      recommendedPitch: signaturePitch,
      recommendedVelocity: velocity,
      summary: 'Solar Harp warm plucked harmonic bloom',
    );
  }
}

/// 潮汐长笛（维斯珀 Ch 1）多感官材质策略实现。
///
/// 【职责说明】刻画维斯珀和声木管长笛柔和渐强的气息包络与丝滑低锐度水流触感。
/// 【设计模式】策略模式（Strategy Pattern）具体策略与无状态享元（Flyweight）。
/// 【设计原则】里氏替换原则（LSP）与单一职责原则（SRP），独立封装木管气息触觉曲线。
class TideFluteStrategy implements ISensoryMaterialStrategy {
  /// 构造无状态潮汐长笛材质策略常量实例。
  const TideFluteStrategy();

  /// 原生通道约定的潮汐长笛音色标识常量。
  static const String id = 'tide_flute';

  /// 返回潮汐长笛音色标识。
  @override
  String get timbreId => id;

  /// 返回潮汐长笛英文显示名称。
  @override
  String get displayName => 'Tide Flute';

  /// 返回维斯珀绑定的 MIDI 通道 1。
  @override
  int get midiChannel => 1;

  /// 返回绑定的维斯珀灵宠种族。
  @override
  KinSpecies? get boundSpecies => KinSpecies.vesper;

  /// 返回潮汐长笛清澈的 D5 特征音高（74）。
  @override
  int get signaturePitch => 74;

  /// 返回气流吹奏的柔和低锐度基准。
  @override
  double get hapticSharpness => 0.28;

  /// 返回轻盈绵长的震动强度基准。
  @override
  double get hapticIntensity => 0.46;

  /// 返回木管气息渐入起音毫秒数。
  @override
  int get attackMs => 46;

  /// 返回长笛腔体共鸣衰减毫秒数。
  @override
  int get decayMs => 420;

  /// 计算潮汐长笛在给定归一化力度下的气息包络与柔和震动快照。
  @override
  SensoryImpactDescriptor describeImpact(double normalizedForce) {
    final double force = normalizedForce.clamp(0.0, 1.0);
    final double intensity = (hapticIntensity * (0.42 + 0.58 * force)).clamp(
      0.0,
      1.0,
    );
    final double sharpness = (hapticSharpness + 0.08 * force).clamp(0.0, 1.0);
    final int duration = attackMs + (decayMs * (0.60 + 0.40 * force)).round();
    final int velocity = (36 + (force * 78)).round().clamp(1, 127);

    return SensoryImpactDescriptor(
      timbreId: timbreId,
      midiChannel: midiChannel,
      clampedForce: force,
      effectiveIntensity: intensity,
      effectiveSharpness: sharpness,
      envelopeDurationMs: duration,
      recommendedPitch: signaturePitch,
      recommendedVelocity: velocity,
      summary: 'Tide Flute airy breath swell',
    );
  }
}

/// 星穹编钟（钟鸣 Ch 2）多感官材质策略实现。
///
/// 【职责说明】刻画钟鸣琶音编钟极速瞬态金属敲击、长尾晶莹泛音与高锐度冰晶触觉脉冲。
/// 【设计模式】策略模式（Strategy Pattern）具体策略与无状态享元（Flyweight）。
/// 【设计原则】里氏替换原则（LSP）与单一职责原则（SRP），独立封装金属钟琴高频触觉曲线。
class AstralCarillonStrategy implements ISensoryMaterialStrategy {
  /// 构造无状态星穹编钟材质策略常量实例。
  const AstralCarillonStrategy();

  /// 原生通道约定的星穹编钟音色标识常量。
  static const String id = 'astral_carillon';

  /// 返回星穹编钟音色标识。
  @override
  String get timbreId => id;

  /// 返回星穹编钟英文显示名称。
  @override
  String get displayName => 'Astral Carillon';

  /// 返回钟鸣绑定的 MIDI 通道 2。
  @override
  int get midiChannel => 2;

  /// 返回绑定的钟鸣灵宠种族。
  @override
  KinSpecies? get boundSpecies => KinSpecies.chime;

  /// 返回星穹编钟晶莹的 A5 特征音高（81）。
  @override
  int get signaturePitch => 81;

  /// 返回金属钟体敲击的极高锐度基准。
  @override
  double get hapticSharpness => 0.92;

  /// 返回清脆穿透的震动强度基准。
  @override
  double get hapticIntensity => 0.68;

  /// 返回钟槌敲击极短起音毫秒数。
  @override
  int get attackMs => 4;

  /// 返回星穹泛音长尾衰减毫秒数。
  @override
  int get decayMs => 540;

  /// 计算星穹编钟在给定归一化力度下的金属瞬态与晶莹余振快照。
  @override
  SensoryImpactDescriptor describeImpact(double normalizedForce) {
    final double force = normalizedForce.clamp(0.0, 1.0);
    final double intensity = (hapticIntensity * (0.40 + 0.60 * force)).clamp(
      0.0,
      1.0,
    );
    final double sharpness = (hapticSharpness + 0.08 * force).clamp(0.0, 1.0);
    final int duration = attackMs + (decayMs * (0.50 + 0.50 * force)).round();
    final int velocity = (48 + (force * 79)).round().clamp(1, 127);

    return SensoryImpactDescriptor(
      timbreId: timbreId,
      midiChannel: midiChannel,
      clampedForce: force,
      effectiveIntensity: intensity,
      effectiveSharpness: sharpness,
      envelopeDurationMs: duration,
      recommendedPitch: signaturePitch,
      recommendedVelocity: velocity,
      summary: 'Astral Carillon crystalline bell transient',
    );
  }
}

/// 余烬战鼓（太鼓 Ch 3）多感官材质策略实现。
///
/// 【职责说明】刻画太鼓低音预警声部厚重饱满的胸腔共鸣低频冲击与高强度低锐度重锤震感。
/// 【设计模式】策略模式（Strategy Pattern）具体策略与无状态享元（Flyweight）。
/// 【设计原则】里氏替换原则（LSP）与单一职责原则（SRP），独立封装低频鼓面重击触觉曲线。
class EmberDrumStrategy implements ISensoryMaterialStrategy {
  /// 构造无状态余烬战鼓材质策略常量实例。
  const EmberDrumStrategy();

  /// 原生通道约定的余烬战鼓音色标识常量。
  static const String id = 'ember_drum';

  /// 返回余烬战鼓音色标识。
  @override
  String get timbreId => id;

  /// 返回余烬战鼓英文显示名称。
  @override
  String get displayName => 'Ember Drum';

  /// 返回太鼓绑定的 MIDI 通道 3。
  @override
  int get midiChannel => 3;

  /// 返回绑定的太鼓灵宠种族。
  @override
  KinSpecies? get boundSpecies => KinSpecies.taiko;

  /// 返回余烬战鼓浑厚的 A2 低音特征音高（45）。
  @override
  int get signaturePitch => 45;

  /// 返回厚重鼓皮冲击的低锐度基准。
  @override
  double get hapticSharpness => 0.34;

  /// 返回澎湃饱满的高震动强度基准。
  @override
  double get hapticIntensity => 0.94;

  /// 返回鼓槌落点快速起音毫秒数。
  @override
  int get attackMs => 8;

  /// 返回鼓腔低频收束衰减毫秒数。
  @override
  int get decayMs => 280;

  /// 计算余烬战鼓在给定归一化力度下的低频重锤冲击与震动快照。
  @override
  SensoryImpactDescriptor describeImpact(double normalizedForce) {
    final double force = normalizedForce.clamp(0.0, 1.0);
    final double intensity = (hapticIntensity * (0.45 + 0.55 * force)).clamp(
      0.0,
      1.0,
    );
    final double sharpness = (hapticSharpness + 0.12 * force).clamp(0.0, 1.0);
    final int duration = attackMs + (decayMs * (0.48 + 0.52 * force)).round();
    final int velocity = (54 + (force * 73)).round().clamp(1, 127);

    return SensoryImpactDescriptor(
      timbreId: timbreId,
      midiChannel: midiChannel,
      clampedForce: force,
      effectiveIntensity: intensity,
      effectiveSharpness: sharpness,
      envelopeDurationMs: duration,
      recommendedPitch: signaturePitch,
      recommendedVelocity: velocity,
      summary: 'Ember Drum deep resonant sub-bass thump',
    );
  }
}

/// 舞台打击乐组（Ch 9 Drum Kit）多感官材质策略实现。
///
/// 【职责说明】刻画标准 General MIDI 通道 9 节奏骨架打击乐组的短促瞬态与干脆利落的节拍脉冲触感。
/// 【设计模式】策略模式（Strategy Pattern）具体策略与无状态享元（Flyweight）。
/// 【设计原则】里氏替换原则（LSP）与单一职责原则（SRP），独立封装节奏打击乐瞬态反馈。
class PercussionKitStrategy implements ISensoryMaterialStrategy {
  /// 构造无状态舞台打击乐组材质策略常量实例。
  const PercussionKitStrategy();

  /// 原生通道约定的打击乐组音色标识常量。
  static const String id = 'percussion';

  /// 返回打击乐组音色标识。
  @override
  String get timbreId => id;

  /// 返回舞台打击乐组英文显示名称。
  @override
  String get displayName => 'Arena Percussion Kit';

  /// 返回标准 General MIDI 打击乐通道 9。
  @override
  int get midiChannel => 9;

  /// 公共舞台打击乐组不绑定单一灵宠种族。
  @override
  KinSpecies? get boundSpecies => null;

  /// 返回标准军鼓特征音高（38）。
  @override
  int get signaturePitch => 38;

  /// 返回干脆瞬态的高锐度基准。
  @override
  double get hapticSharpness => 0.80;

  /// 返回扎实有力的节拍震动强度基准。
  @override
  double get hapticIntensity => 0.82;

  /// 返回打击乐瞬时起音毫秒数。
  @override
  int get attackMs => 3;

  /// 返回紧凑不拖沓的短衰减毫秒数。
  @override
  int get decayMs => 150;

  /// 计算舞台打击乐组在给定归一化力度下的节奏脉冲快照。
  @override
  SensoryImpactDescriptor describeImpact(double normalizedForce) {
    final double force = normalizedForce.clamp(0.0, 1.0);
    final double intensity = (hapticIntensity * (0.40 + 0.60 * force)).clamp(
      0.0,
      1.0,
    );
    final double sharpness = (hapticSharpness + 0.10 * force).clamp(0.0, 1.0);
    final int duration = attackMs + (decayMs * (0.45 + 0.55 * force)).round();
    final int velocity = (50 + (force * 77)).round().clamp(1, 127);

    return SensoryImpactDescriptor(
      timbreId: timbreId,
      midiChannel: midiChannel,
      clampedForce: force,
      effectiveIntensity: intensity,
      effectiveSharpness: sharpness,
      envelopeDurationMs: duration,
      recommendedPitch: signaturePitch,
      recommendedVelocity: velocity,
      summary: 'Arena Percussion crisp rhythmic transient',
    );
  }
}

/// 多感官材质策略注册与解析中心。
///
/// 【职责说明】维护 `KinSpecies`、`midiChannel` 与 `timbreId` 到材质策略实例的索引表，支持运行时热扩展新材质。
/// 【设计模式】注册表模式（Registry Pattern）结合策略工厂（Strategy Resolver）。
/// 【设计原则】开闭原则（OCP）与单一职责原则（SRP），新增音色策略只需调用 `register` 即可接入全链路。
class SensoryMaterialRegistry {
  /// 构造材质策略注册中心，默认预载全部五种官方音色触觉策略。
  SensoryMaterialRegistry({
    Iterable<ISensoryMaterialStrategy>? initialStrategies,
    ISensoryMaterialStrategy? fallbackStrategy,
  }) : _fallbackStrategy = fallbackStrategy ?? const SolarHarpStrategy() {
    final Iterable<ISensoryMaterialStrategy> seeds =
        initialStrategies ?? defaultStrategies;
    for (final ISensoryMaterialStrategy strategy in seeds) {
      register(strategy);
    }
  }

  /// 官方内置的五种核心音色材质策略只读常量列表。
  static const List<ISensoryMaterialStrategy> defaultStrategies =
      <ISensoryMaterialStrategy>[
        SolarHarpStrategy(),
        TideFluteStrategy(),
        AstralCarillonStrategy(),
        EmberDrumStrategy(),
        PercussionKitStrategy(),
      ];

  /// 未命中通道或音色标识时的安全兜底材质策略。
  final ISensoryMaterialStrategy _fallbackStrategy;

  /// 按 MIDI 通道索引的策略映射表。
  final Map<int, ISensoryMaterialStrategy> _byChannel =
      <int, ISensoryMaterialStrategy>{};

  /// 按灵宠种族索引的策略映射表。
  final Map<KinSpecies, ISensoryMaterialStrategy> _bySpecies =
      <KinSpecies, ISensoryMaterialStrategy>{};

  /// 按音色英文标识索引的策略映射表。
  final Map<String, ISensoryMaterialStrategy> _byTimbreId =
      <String, ISensoryMaterialStrategy>{};

  /// 获取当前兜底材质策略。
  ISensoryMaterialStrategy get fallbackStrategy => _fallbackStrategy;

  /// 获取当前已注册的全部唯一材质策略只读列表。
  List<ISensoryMaterialStrategy> get strategies {
    return List<ISensoryMaterialStrategy>.unmodifiable(_byTimbreId.values);
  }

  /// 获取当前已注册的全部音色标识英文列表。
  List<String> get registeredTimbreIds {
    return List<String>.unmodifiable(_byTimbreId.keys);
  }

  /// 注册或覆盖一个音色触觉材质策略，同步更新通道、灵宠与音色标识三张索引。
  void register(ISensoryMaterialStrategy strategy) {
    _byTimbreId[strategy.timbreId] = strategy;
    _byChannel[strategy.midiChannel] = strategy;
    final KinSpecies? species = strategy.boundSpecies;
    if (species != null) {
      _bySpecies[species] = strategy;
    }
  }

  /// 根据灵宠种族解析对应的材质策略，若未显式绑定则按灵宠声部通道兜底。
  ISensoryMaterialStrategy resolveForSpecies(KinSpecies species) {
    return _bySpecies[species] ??
        _byChannel[species.midiChannel] ??
        _fallbackStrategy;
  }

  /// 根据 MIDI 通道编号解析对应的材质策略，未知扩展通道安全回退至默认策略。
  ISensoryMaterialStrategy resolveForChannel(int midiChannel) {
    return _byChannel[midiChannel] ?? _fallbackStrategy;
  }

  /// 根据音色英文标识尝试查找材质策略，不存在时返回空值。
  ISensoryMaterialStrategy? tryResolveByTimbreId(String timbreId) {
    return _byTimbreId[timbreId];
  }

  /// 根据音色英文标识解析材质策略，不存在时安全回退至默认策略。
  ISensoryMaterialStrategy resolveByTimbreId(String timbreId) {
    return _byTimbreId[timbreId] ?? _fallbackStrategy;
  }
}

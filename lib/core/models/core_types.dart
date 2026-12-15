import 'package:flutter/foundation.dart';

/// 主题外观模式枚举。
///
/// 【职责说明】定义应用支持的暗夜星穹与晨光草甸双极视觉主题标识。
/// 【设计模式】值对象（Value Object）枚举，用于驱动抽象工厂选择主题实现。
/// 【设计原则】开闭原则（OCP），新增主题枚举项即可扩展视觉体系而不破坏调用方。
enum ThemeModeId {
  /// 暗夜星穹深色主题。
  twilightConservatory('twilight_conservatory', 'Twilight Conservatory'),

  /// 晨光草甸浅色主题。
  sunlitMeadow('sunlit_meadow', 'Sunlit Meadow');

  /// 构造主题模式枚举项。
  const ThemeModeId(this.storageKey, this.displayName);

  /// 持久化存储使用的稳定键名。
  final String storageKey;

  /// 面向玩家的英文主题显示名称。
  final String displayName;

  /// 根据存储键名反序列化主题模式，无法匹配时回退至暗夜星穹。
  static ThemeModeId fromStorageKey(String? key) {
    for (final ThemeModeId mode in ThemeModeId.values) {
      if (mode.storageKey == key) {
        return mode;
      }
    }
    return ThemeModeId.twilightConservatory;
  }
}

/// 战斗操控方案枚举。
///
/// 【职责说明】区分单指混合自动吸附与双指动作分离两种核心战斗操控模式。
/// 【设计模式】策略标识值对象（Strategy Key），用于切换输入解析策略。
/// 【设计原则】接口隔离原则（ISP），将操控偏好与具体渲染和物理层解耦。
enum ControlScheme {
  /// 单指混合操控（移动、打击与冲刺融合）。
  oneThumbHybrid('one_thumb_hybrid', 'One-Thumb Hybrid'),

  /// 双指动作操控（左摇杆移动、右按键打击格挡冲刺）。
  twinThumbAction('twin_thumb_action', 'Twin-Thumb Action');

  /// 构造操控方案枚举项。
  const ControlScheme(this.storageKey, this.displayName);

  /// 持久化存储键名。
  final String storageKey;

  /// 面向玩家的英文操控方案名称。
  final String displayName;

  /// 根据存储键名解析操控方案，无效时回退至单指混合模式。
  static ControlScheme fromStorageKey(String? key) {
    for (final ControlScheme scheme in ControlScheme.values) {
      if (scheme.storageKey == key) {
        return scheme;
      }
    }
    return ControlScheme.oneThumbHybrid;
  }
}

/// 音律灵宠种族枚举。
///
/// 【职责说明】定义四位核心音律灵宠及其绑定的 MIDI 声部通道与乐器角色。
/// 【设计模式】享元元数据枚举（Flyweight Metadata），集中提供不可变种族属性。
/// 【设计原则】单一职责原则（SRP），统一维护灵宠标识与声部通道映射。
enum KinSpecies {
  /// 莱拉：太阳竖琴主旋律灵宠，对应 MIDI Channel 0。
  lyra('lyra', 'Lyra', 'Solar Harp', 0),

  /// 太鼓：余烬战鼓低音灵宠，对应 MIDI Channel 3。
  taiko('taiko', 'Taiko', 'Ember Drum', 3),

  /// 维斯珀：潮汐长笛和声灵宠，对应 MIDI Channel 1。
  vesper('vesper', 'Vesper', 'Tide Flute', 1),

  /// 钟鸣：星穹编钟琶音灵宠，对应 MIDI Channel 2。
  chime('chime', 'Chime', 'Astral Carillon', 2);

  /// 构造灵宠种族枚举项。
  const KinSpecies(
    this.id,
    this.displayName,
    this.instrumentName,
    this.midiChannel,
  );

  /// 灵宠稳定唯一标识符。
  final String id;

  /// 面向玩家的英文灵宠名称。
  final String displayName;

  /// 灵宠对应的英文乐器称号。
  final String instrumentName;

  /// 灵宠在 SMF Type-1 曲库中绑定的 MIDI 通道编号。
  final int midiChannel;

  /// 根据标识符查找灵宠种族，未找到时回退至莱拉。
  static KinSpecies fromId(String? value) {
    for (final KinSpecies species in KinSpecies.values) {
      if (species.id == value) {
        return species;
      }
    }
    return KinSpecies.lyra;
  }
}

/// 灵宠进化阶段枚举。
///
/// 【职责说明】刻画灵宠从幼体、共鸣体到升华体的三阶成长里程碑。
/// 【设计模式】状态分级值对象（Value Object），约束进化阈值与阶段名称。
/// 【设计原则】单一职责原则（SRP），将等级到进化阶段的判定集中管理。
enum KinEvolutionTier {
  /// 一阶幼体形态（1 级起）。
  hatchling('hatchling', 'Hatchling', 1),

  /// 二阶共鸣形态（10 级起）。
  resonant('resonant', 'Resonant', 10),

  /// 三阶升华形态（20 级起）。
  ascended('ascended', 'Ascended', 20);

  /// 构造进化阶段枚举项。
  const KinEvolutionTier(this.id, this.displayName, this.minLevel);

  /// 进化阶段稳定标识符。
  final String id;

  /// 面向玩家的英文阶段名称。
  final String displayName;

  /// 解锁该阶段所需的最低等级。
  final int minLevel;

  /// 根据当前等级计算对应的进化阶段。
  static KinEvolutionTier fromLevel(int level) {
    if (level >= ascended.minLevel) {
      return KinEvolutionTier.ascended;
    }
    if (level >= resonant.minLevel) {
      return KinEvolutionTier.resonant;
    }
    return KinEvolutionTier.hatchling;
  }
}

/// 灵宠情绪状态枚举。
///
/// 【职责说明】表示灵宠在庇护所互动与战斗后的实时情绪状态。
/// 【设计模式】有限状态值对象（Value Object），供养成与表现层共享。
/// 【设计原则】迪米特法则（LoD），调用方无需感知情绪内部计算细节。
enum KinMood {
  /// 和谐愉悦状态，共鸣效率最高。
  harmonious('harmonious', 'Harmonious', 1.15),

  /// 活泼好动状态，触发额外互动回馈。
  playful('playful', 'Playful', 1.08),

  /// 专注凝聚状态，提升节拍判定宽容度。
  focused('focused', 'Focused', 1.05),

  /// 焦躁不安状态，需要抚摸或喂食安抚。
  restless('restless', 'Restless', 0.92);

  /// 构造灵宠情绪枚举项。
  const KinMood(this.id, this.displayName, this.resonanceMultiplier);

  /// 情绪状态稳定标识符。
  final String id;

  /// 面向玩家的英文情绪标签。
  final String displayName;

  /// 该情绪对共鸣充能的倍率加成。
  final double resonanceMultiplier;
}

/// 节拍命中判定等级枚举。
///
/// 【职责说明】定义玩家攻击、闪避、格挡操作相对当前乐拍的时间误差评级。
/// 【设计模式】值对象枚举（Value Object），封装得分倍率与连击维持规则。
/// 【设计原则】单一职责原则（SRP），统一战斗与教程对节拍判定的语义。
enum BeatJudgment {
  /// 完美卡拍，满额倍率并维持连击。
  perfect('perfect', 'PERFECT', 1.5, true),

  /// 优秀卡拍，高额倍率并维持连击。
  great('great', 'GREAT', 1.15, true),

  /// 偏拍命中，基础倍率不中断动作但降低加成。
  offBeat('off_beat', 'OFF-BEAT', 0.75, false),

  /// 失误漏拍，无倍率且中断连击。
  miss('miss', 'MISS', 0.0, false);

  /// 构造节拍判定枚举项。
  const BeatJudgment(
    this.id,
    this.label,
    this.scoreMultiplier,
    this.preservesCombo,
  );

  /// 判定等级稳定标识符。
  final String id;

  /// 战斗飘字使用的英文评级文本。
  final String label;

  /// 该判定对应的伤害与得分倍率。
  final double scoreMultiplier;

  /// 该判定是否维持当前连击计数。
  final bool preservesCombo;
}

/// 声画延迟校准与节奏辅助配置模型。
///
/// 【职责说明】保存玩家在延迟校准实验室与设置页调整的音频偏移、变速倍率与震动偏好。
/// 【设计模式】不可变值对象（Immutable Value Object），通过 copyWith 生成新快照。
/// 【设计原则】单一职责原则（SRP）与防御式边界约束，确保参数始终处于安全区间。
@immutable
class AudioLatencyProfile {
  /// 最小允许的声画校准偏移毫秒数。
  static const int minOffsetMs = -120;

  /// 最大允许的声画校准偏移毫秒数。
  static const int maxOffsetMs = 120;

  /// 最小允许的乐曲播放速度倍率。
  static const double minTempoScale = 0.75;

  /// 最大允许的乐曲播放速度倍率。
  static const double maxTempoScale = 1.15;

  /// 构造声画延迟与辅助配置，自动对关键数值执行边界钳位。
  AudioLatencyProfile({
    int offsetMs = 0,
    this.cadenceAssist = false,
    double tempoScale = 1.0,
    this.hapticsEnabled = true,
    double masterVolume = 0.85,
  })  : offsetMs = offsetMs.clamp(minOffsetMs, maxOffsetMs),
        tempoScale = tempoScale.clamp(minTempoScale, maxTempoScale),
        masterVolume = masterVolume.clamp(0.0, 1.0);

  /// 默认出厂配置常量实例。
  static final AudioLatencyProfile defaults = AudioLatencyProfile();

  /// 声画同步校准偏移（毫秒，范围 -120 到 +120）。
  final int offsetMs;

  /// 是否开启节奏辅助模式（放宽判定窗口）。
  final bool cadenceAssist;

  /// 全局演奏速度倍率（范围 0.75 到 1.15）。
  final double tempoScale;

  /// 是否启用原生触觉震动反馈。
  final bool hapticsEnabled;

  /// 主音量增益（范围 0.0 到 1.0）。
  final double masterVolume;

  /// 复制并修改指定字段，返回新的不可变配置对象。
  AudioLatencyProfile copyWith({
    int? offsetMs,
    bool? cadenceAssist,
    double? tempoScale,
    bool? hapticsEnabled,
    double? masterVolume,
  }) {
    return AudioLatencyProfile(
      offsetMs: offsetMs ?? this.offsetMs,
      cadenceAssist: cadenceAssist ?? this.cadenceAssist,
      tempoScale: tempoScale ?? this.tempoScale,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      masterVolume: masterVolume ?? this.masterVolume,
    );
  }

  /// 将配置序列化为 JSON 映射，便于持久化保存。
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'offsetMs': offsetMs,
      'cadenceAssist': cadenceAssist,
      'tempoScale': tempoScale,
      'hapticsEnabled': hapticsEnabled,
      'masterVolume': masterVolume,
    };
  }

  /// 从 JSON 映射安全反序列化配置，缺失或异常字段自动回退默认值。
  static AudioLatencyProfile fromJson(Map<String, Object?> json) {
    final Object? rawOffset = json['offsetMs'];
    final Object? rawAssist = json['cadenceAssist'];
    final Object? rawTempo = json['tempoScale'];
    final Object? rawHaptics = json['hapticsEnabled'];
    final Object? rawVolume = json['masterVolume'];

    return AudioLatencyProfile(
      offsetMs: rawOffset is num ? rawOffset.round() : 0,
      cadenceAssist: rawAssist is bool ? rawAssist : false,
      tempoScale: rawTempo is num ? rawTempo.toDouble() : 1.0,
      hapticsEnabled: rawHaptics is bool ? rawHaptics : true,
      masterVolume: rawVolume is num ? rawVolume.toDouble() : 0.85,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is AudioLatencyProfile &&
        other.offsetMs == offsetMs &&
        other.cadenceAssist == cadenceAssist &&
        other.tempoScale == tempoScale &&
        other.hapticsEnabled == hapticsEnabled &&
        other.masterVolume == masterVolume;
  }

  @override
  int get hashCode => Object.hash(
        offsetMs,
        cadenceAssist,
        tempoScale,
        hapticsEnabled,
        masterVolume,
      );
}

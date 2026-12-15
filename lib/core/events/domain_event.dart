import 'package:flutter/foundation.dart';

import '../models/core_types.dart';

/// 领域事件密封基类。
///
/// 【职责说明】统一封装战斗、养成、MIDI 声部与新手引导产生的不可变领域事件载荷。
/// 【设计模式】观察者模式（Observer）消息载体与代数数据类型（Sealed Class）。
/// 【设计原则】开闭原则（OCP）与里氏替换原则（LSP），所有子事件共享时间戳与事件类型契约。
@immutable
sealed class DomainEvent {
  /// 构造领域事件基类，记录事件发生的逻辑时间戳（毫秒）。
  const DomainEvent({required this.timestampMs});

  /// 事件触发时的逻辑时间戳（毫秒）。
  final int timestampMs;

  /// 用于诊断日志与遥测统计的英文事件类型标识。
  String get eventType;
}

/// 乐拍推进事件。
///
/// 【职责说明】在每次节拍时钟跨入新拍时通知战斗舞台、着色器与 UI 脉动响应。
/// 【设计模式】观察者模式（Observer）具体事件消息。
/// 【设计原则】单一职责原则（SRP），仅携带当前拍号与曲速快照。
final class BeatTickEvent extends DomainEvent {
  /// 构造乐拍推进事件。
  const BeatTickEvent({
    required super.timestampMs,
    required this.beatIndex,
    required this.barIndex,
    required this.beatInBar,
    required this.bpm,
    required this.songTimeMs,
  });

  /// 全局累计拍索引（从 0 开始）。
  final int beatIndex;

  /// 当前所在小节索引（从 0 开始）。
  final int barIndex;

  /// 当前小节内的拍序索引（从 0 开始）。
  final int beatInBar;

  /// 当前段落的有效每分钟拍数（BPM）。
  final double bpm;

  /// 当前曲目时间轴位置（毫秒）。
  final double songTimeMs;

  @override
  String get eventType => 'beat_tick';
}

/// 战斗节拍打击事件。
///
/// 【职责说明】记录玩家一次节拍攻击的判定等级、伤害量、连击数与时间偏差。
/// 【设计模式】观察者模式（Observer）具体事件消息。
/// 【设计原则】单一职责原则（SRP），解耦战斗伤害结算与视听飘字表现。
final class CombatStrikeEvent extends DomainEvent {
  /// 构造战斗打击事件。
  const CombatStrikeEvent({
    required super.timestampMs,
    required this.judgment,
    required this.damage,
    required this.comboCount,
    required this.timingDeltaMs,
  });

  /// 本次打击对应的节拍判定等级。
  final BeatJudgment judgment;

  /// 本次打击造成的最终伤害值。
  final int damage;

  /// 打击结算后的当前连击计数。
  final int comboCount;

  /// 相对最近理想拍点的时间误差（毫秒，负值为偏早，正值为偏晚）。
  final double timingDeltaMs;

  @override
  String get eventType => 'combat_strike';
}

/// 完美格挡反制成功事件。
///
/// 【职责说明】在玩家踩点格挡敌人预警攻击时广播反伤数值与共鸣充能增量。
/// 【设计模式】观察者模式（Observer）具体事件消息。
/// 【设计原则】单一职责原则（SRP），独立承载格挡反制反馈数据。
final class ParrySuccessEvent extends DomainEvent {
  /// 构造格挡反制成功事件。
  const ParrySuccessEvent({
    required super.timestampMs,
    required this.reflectedDamage,
    required this.timingDeltaMs,
    required this.synergyGain,
  });

  /// 格挡反弹给目标敌人的伤害值。
  final int reflectedDamage;

  /// 格挡触发时刻相对攻击落点的时间误差（毫秒）。
  final double timingDeltaMs;

  /// 本次格挡提供的灵宠连携槽充能增量（0.0 到 1.0）。
  final double synergyGain;

  @override
  String get eventType => 'parry_success';
}

/// 节拍冲刺闪避事件。
///
/// 【职责说明】记录玩家沿指定方向角发动冲刺闪避的节拍评级与无敌帧时长。
/// 【设计模式】观察者模式（Observer）具体事件消息。
/// 【设计原则】单一职责原则（SRP），让粒子拖尾与震动系统按需订阅。
final class DashEvadeEvent extends DomainEvent {
  /// 构造冲刺闪避事件。
  const DashEvadeEvent({
    required super.timestampMs,
    required this.judgment,
    required this.invulnerableMs,
    required this.angleRadians,
  });

  /// 冲刺触发时的节拍判定等级。
  final BeatJudgment judgment;

  /// 本次闪避授予的无敌时间长度（毫秒）。
  final int invulnerableMs;

  /// 冲刺方向弧度角（0 指向正右方）。
  final double angleRadians;

  @override
  String get eventType => 'dash_evade';
}

/// Boss 阶段切换事件。
///
/// 【职责说明】当 MIDI Meta Marker 触发 Boss 换阶段或超载狂暴时通知战斗与表现层。
/// 【设计模式】观察者模式（Observer）具体事件消息。
/// 【设计原则】单一职责原则（SRP），将乐谱标记与 Boss AI 状态迁移解耦。
final class BossPhaseShiftEvent extends DomainEvent {
  /// 构造 Boss 阶段切换事件。
  const BossPhaseShiftEvent({
    required super.timestampMs,
    required this.bossId,
    required this.phaseLabel,
    required this.phaseIndex,
    required this.bpm,
  });

  /// 当前章节 Boss 的唯一标识符。
  final String bossId;

  /// MIDI 标记对应的英文阶段标签（如 PHASE_2 或 OVERDRIVE）。
  final String phaseLabel;

  /// 切换后的阶段序号（从 1 开始）。
  final int phaseIndex;

  /// 切换后生效的乐曲曲速（BPM）。
  final double bpm;

  @override
  String get eventType => 'boss_phase_shift';
}

/// 灵宠抚摸互动事件。
///
/// 【职责说明】记录玩家在庇护所抚摸灵宠时的滑动速度与亲密度增益。
/// 【设计模式】观察者模式（Observer）具体事件消息。
/// 【设计原则】单一职责原则（SRP），分离手势物理检测与音频/成就响应。
final class KinPettedEvent extends DomainEvent {
  /// 构造灵宠抚摸互动事件。
  const KinPettedEvent({
    required super.timestampMs,
    required this.species,
    required this.strokeVelocity,
    required this.affectionGain,
  });

  /// 被抚摸的灵宠种族。
  final KinSpecies species;

  /// 玩家手势抚摸的速度模长（像素每秒）。
  final double strokeVelocity;

  /// 本次抚摸提升的亲密度数值。
  final int affectionGain;

  @override
  String get eventType => 'kin_petted';
}

/// 灵宠喂食事件。
///
/// 【职责说明】记录玩家在庇护所向灵宠投喂料理后的经验提升与情绪变化。
/// 【设计模式】观察者模式（Observer）具体事件消息。
/// 【设计原则】单一职责原则（SRP），解耦喂食命令执行与成就统计。
final class KinFedEvent extends DomainEvent {
  /// 构造灵宠喂食事件。
  const KinFedEvent({
    required super.timestampMs,
    required this.species,
    required this.treatId,
    required this.xpGain,
    required this.moodAfter,
  });

  /// 接受喂食的灵宠种族。
  final KinSpecies species;

  /// 投喂料理的稳定英文标识。
  final String treatId;

  /// 本次投喂增加的经验值。
  final int xpGain;

  /// 喂食完成后灵宠所处的情绪状态。
  final KinMood moodAfter;

  @override
  String get eventType => 'kin_fed';
}

/// 灵宠进化事件。
///
/// 【职责说明】在灵宠达到 10 级或 20 级并完成形态升华时广播进化仪式信息。
/// 【设计模式】观察者模式（Observer）具体事件消息。
/// 【设计原则】单一职责原则（SRP），驱动进化特效、声部解锁与成就检查。
final class KinEvolvedEvent extends DomainEvent {
  /// 构造灵宠进化事件。
  const KinEvolvedEvent({
    required super.timestampMs,
    required this.species,
    required this.fromTier,
    required this.toTier,
    required this.level,
  });

  /// 完成进化的灵宠种族。
  final KinSpecies species;

  /// 进化前的形态阶段。
  final KinEvolutionTier fromTier;

  /// 进化后的形态阶段。
  final KinEvolutionTier toTier;

  /// 触发进化时的灵宠等级。
  final int level;

  @override
  String get eventType => 'kin_evolved';
}

/// 新手引导步骤完成事件。
///
/// 【职责说明】记录四层渐进新手引导中单个试炼或仪式节点的完成与跳过状态。
/// 【设计模式】观察者模式（Observer）具体事件消息。
/// 【设计原则】单一职责原则（SRP），使存档层与埋点层独立监听引导进度。
final class OnboardingStepCompletedEvent extends DomainEvent {
  /// 构造新手引导步骤完成事件。
  const OnboardingStepCompletedEvent({
    required super.timestampMs,
    required this.stepId,
    required this.stepIndex,
    required this.skipped,
  });

  /// 引导步骤的唯一英文标识符。
  final String stepId;

  /// 引导步骤的顺序索引（从 0 开始）。
  final int stepIndex;

  /// 玩家是否通过跳过入口完成该步骤。
  final bool skipped;

  @override
  String get eventType => 'onboarding_step_completed';
}

/// 成就解锁事件。
///
/// 【职责说明】在玩家达成任意成就里程碑时通知横幅提示与奖励发放模块。
/// 【设计模式】观察者模式（Observer）具体事件消息。
/// 【设计原则】单一职责原则（SRP），隔离成就条件判定与界面弹窗展现。
final class AchievementUnlockedEvent extends DomainEvent {
  /// 构造成就解锁事件。
  const AchievementUnlockedEvent({
    required super.timestampMs,
    required this.achievementId,
    required this.title,
    required this.rewardShards,
  });

  /// 成就的唯一英文标识符。
  final String achievementId;

  /// 面向玩家的英文成就标题。
  final String title;

  /// 解锁后发放的共鸣碎片奖励数量。
  final int rewardShards;

  @override
  String get eventType => 'achievement_unlocked';
}

/// MIDI 声部音符触发事件。
///
/// 【职责说明】在乐曲播放或庇护所合奏触发单个 MIDI 音符时向音频合成与光环渲染广播。
/// 【设计模式】观察者模式（Observer）具体事件消息。
/// 【设计原则】单一职责原则（SRP），保持乐谱编排层与原生音频引擎完全解耦。
final class MidiStemNoteEvent extends DomainEvent {
  /// 构造 MIDI 声部音符事件。
  const MidiStemNoteEvent({
    required super.timestampMs,
    required this.channel,
    required this.pitch,
    required this.velocity,
    required this.durationMs,
    required this.songTimeMs,
  });

  /// 音符所属的 MIDI 通道编号（0 到 15）。
  final int channel;

  /// MIDI 音高编号（0 到 127）。
  final int pitch;

  /// MIDI 触键力度（1 到 127）。
  final int velocity;

  /// 音符持续时长（毫秒）。
  final double durationMs;

  /// 音符在曲目时间轴上的起始毫秒位置。
  final double songTimeMs;

  @override
  String get eventType => 'midi_stem_note';
}

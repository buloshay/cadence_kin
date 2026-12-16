import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import '../../../core/core.dart';
import 'combat_models.dart';
import 'enemy_behavior_strategy.dart';

/// 灵宠共鸣爆发技执行上下文对象。
///
/// 【职责说明】向 `ISynergyBurstStrategy` 提供玩家实体、出战属性、场上敌人、敌方弹幕与敌人策略表，完成解耦的爆发结算。
/// 【设计模式】参数上下文对象（Context Object）。
/// 【设计原则】迪米特法则（LoD）与依赖倒置原则（DIP），使爆发策略不直接依赖 `CombatEngineController`。
class SynergyBurstContext {
  /// 构造灵宠共鸣爆发执行上下文。
  SynergyBurstContext({
    required this.player,
    required this.loadout,
    required this.modifiers,
    required this.enemies,
    required this.projectiles,
    required this.enemyRegistry,
    required this.nextProjectileId,
  });

  /// 当前战场玩家与同伴实体。
  final CombatPlayerEntity player;

  /// 出战灵宠属性快照。
  final CombatCompanionLoadout loadout;

  /// 本局叠加共鸣卡后的实时增益快照。
  final CombatRunModifiers modifiers;

  /// 当前场上全部活跃敌人与首领可变列表。
  final List<CombatEnemyEntity> enemies;

  /// 当前场上全部飞行弹道可变列表。
  final List<CombatProjectile> projectiles;

  /// 敌人行为策略注册表（用于统一调用受击与破盾逻辑）。
  final EnemyBehaviorRegistry enemyRegistry;

  /// 生成唯一玩家弹道编号的确定性回调。
  final String Function() nextProjectileId;

  /// 计算综合出战灵宠攻击力与本局卡牌倍率后的基准爆发攻击力。
  int get scaledBaseAttack {
    return math.max(
      1,
      (loadout.effectiveAttack * modifiers.damageMultiplier).round(),
    );
  }
}

/// 灵宠共鸣爆发技结算结果值对象。
///
/// 【职责说明】汇总单次灵宠爆发技造成的总伤害、命中目标数、击碎护盾数、回复生命护盾、净场弹幕数与派生追踪弹道。
/// 【设计模式】不可变值对象（Immutable Value Object）。
/// 【设计原则】单一职责原则（SRP），便于测试断言、成就统计与战斗飘字展示。
@immutable
class SynergyBurstOutcome {
  /// 构造灵宠共鸣爆发结算结果。
  const SynergyBurstOutcome({
    required this.species,
    required this.skillName,
    this.totalDamageDealt = 0,
    this.enemiesHit = 0,
    this.shieldsBroken = 0,
    this.healedHp = 0,
    this.shieldGranted = 0,
    this.cleansedProjectiles = 0,
    this.frozenEnemies = 0,
    this.spawnedProjectiles = const <CombatProjectile>[],
  });

  /// 释放爆发技的灵宠种族。
  final KinSpecies species;

  /// 爆发技英文名称。
  final String skillName;

  /// 本次爆发直接造成的总伤害值。
  final int totalDamageDealt;

  /// 直接命中的敌方目标数量。
  final int enemiesHit;

  /// 本次爆发直接粉碎的敌方音律护盾数量。
  final int shieldsBroken;

  /// 为玩家恢复的生命点数。
  final int healedHp;

  /// 为玩家赋予的额外音律护盾值。
  final int shieldGranted;

  /// 净场清除的敌方威胁弹幕数量。
  final int cleansedProjectiles;

  /// 被冻结节拍行动的敌方单位数量。
  final int frozenEnemies;

  /// 本次爆发新生成的追踪弹道只读列表（如钟鸣的 8 发星弦齐射）。
  final List<CombatProjectile> spawnedProjectiles;
}

/// 四大音律灵宠专属共鸣爆发技策略抽象接口。
///
/// 【职责说明】定义莱拉、太鼓、维斯珀、钟鸣四位灵宠在共鸣槽蓄满时的终极爆发技名称、说明与确定性结算契约。
/// 【设计模式】策略模式（Strategy Pattern）抽象策略接口。
/// 【设计原则】开闭原则（OCP）与里氏替换原则（LSP），支持手动触发与 Auto-Fever 满槽自动触发共享同一策略实现。
abstract interface class ISynergyBurstStrategy {
  /// 策略归属的灵宠种族。
  KinSpecies get species;

  /// 面向玩家的英文爆发技招式名。
  String get skillName;

  /// 面向玩家的简短英文效果说明。
  String get description;

  /// 执行灵宠专属共鸣爆发技并返回不可变结算结果。
  SynergyBurstOutcome execute(SynergyBurstContext context);
}

/// 莱拉（`Lyra`）专属爆发策略：*Solar Crescendo*（全场音刃连斩）。
///
/// 【职责说明】奏响太阳竖琴终极乐章，对全场所有存活敌人降下多段高额音刃斩击，并赋予玩家短暂金色无敌护佑。
/// 【设计模式】策略模式（Strategy）具体策略实现。
/// 【设计原则】单一职责原则（SRP），凸显主旋律输出核心的全屏清场爆发力。
class LyraSolarCrescendoStrategy implements ISynergyBurstStrategy {
  /// 构造莱拉 *Solar Crescendo* 爆发策略。
  const LyraSolarCrescendoStrategy();

  @override
  KinSpecies get species => KinSpecies.lyra;

  @override
  String get skillName => 'Solar Crescendo';

  @override
  String get description =>
      'Unleash arena-wide solar harp blades slashing all active enemies.';

  @override
  SynergyBurstOutcome execute(SynergyBurstContext context) {
    final int slashDamage = (context.scaledBaseAttack * 3.25).round();
    int totalDamage = 0;
    int hitCount = 0;
    int brokenCount = 0;

    for (final CombatEnemyEntity enemy in context.enemies) {
      if (!enemy.isAlive) {
        continue;
      }
      final bool hadShield = enemy.hasShield;
      final IEnemyBehaviorStrategy behavior =
          context.enemyRegistry.resolve(enemy.archetype);
      final int dealt = behavior.applyIncomingDamage(
        enemy: enemy,
        rawDamage: slashDamage,
        breaksShield: context.modifiers.shieldBreaker,
      );
      if (hadShield && !enemy.hasShield) {
        brokenCount += 1;
      }
      totalDamage += dealt;
      hitCount += 1;
    }

    context.player.invulnerableRemainingMs =
        math.max(context.player.invulnerableRemainingMs, 420.0);

    return SynergyBurstOutcome(
      species: species,
      skillName: skillName,
      totalDamageDealt: totalDamage,
      enemiesHit: hitCount,
      shieldsBroken: brokenCount,
    );
  }
}

/// 太鼓（`Taiko`）专属爆发策略：*Ember Quake*（震荡波破盾击退）。
///
/// 【职责说明】轰击余烬战鼓掀起震荡波，瞬间粉碎全场所有敌人的音律护盾（包括 `Aegis Bell` 与 `Clockwork Bell`），造成重创并向外环强力击退。
/// 【设计模式】策略模式（Strategy）具体策略实现。
/// 【设计原则】单一职责原则（SRP），打造重低音破盾控场专精定位。
class TaikoEmberQuakeStrategy implements ISynergyBurstStrategy {
  /// 构造太鼓 *Ember Quake* 爆发策略。
  const TaikoEmberQuakeStrategy();

  @override
  KinSpecies get species => KinSpecies.taiko;

  @override
  String get skillName => 'Ember Quake';

  @override
  String get description =>
      'Shatter all enemy Rhythm Shields with a seismic shockwave and knock foes back.';

  @override
  SynergyBurstOutcome execute(SynergyBurstContext context) {
    final int quakeDamage = (context.scaledBaseAttack * 2.85).round();
    int totalDamage = 0;
    int hitCount = 0;
    int brokenCount = 0;

    for (final CombatEnemyEntity enemy in context.enemies) {
      if (!enemy.isAlive) {
        continue;
      }
      final bool hadShield = enemy.hasShield;
      final IEnemyBehaviorStrategy behavior =
          context.enemyRegistry.resolve(enemy.archetype);
      final int dealt = behavior.applyIncomingDamage(
        enemy: enemy,
        rawDamage: quakeDamage,
        breaksShield: true,
      );
      if (hadShield && !enemy.hasShield) {
        brokenCount += 1;
      }

      final Offset away = enemy.position - context.player.position;
      final double dist = away.distance;
      final Offset pushUnit =
          dist > 1e-5 ? (away / dist) : const Offset(0.0, -1.0);
      final double pushDist = enemy.isBoss ? 0.12 : 0.28;
      final Offset pushed = enemy.position + pushUnit * pushDist;
      final double pushedRadius = pushed.distance;
      enemy.position =
          pushedRadius > 0.88 ? (pushed / pushedRadius) * 0.88 : pushed;
      enemy.chargeWindupMs = 0.0;
      enemy.lockedChargeVector = Offset.zero;

      totalDamage += dealt;
      hitCount += 1;
    }

    context.player.invulnerableRemainingMs =
        math.max(context.player.invulnerableRemainingMs, 380.0);

    return SynergyBurstOutcome(
      species: species,
      skillName: skillName,
      totalDamageDealt: totalDamage,
      enemiesHit: hitCount,
      shieldsBroken: brokenCount,
    );
  }
}

/// 维斯珀（`Vesper`）专属爆发策略：*Tide Sanctuary*（回血净场并冻结敌人节拍）。
///
/// 【职责说明】吹响潮汐长笛展开治愈结界，大幅回复生命并赋予护盾、抹除全场敌方飞行弹幕，并将所有敌人节拍行动冻结 3.2 秒。
/// 【设计模式】策略模式（Strategy）具体策略实现。
/// 【设计原则】单一职责原则（SRP），提供高危弹幕下的绝地续航与时间冻结战术手段。
class VesperTideSanctuaryStrategy implements ISynergyBurstStrategy {
  /// 构造维斯珀 *Tide Sanctuary* 爆发策略。
  const VesperTideSanctuaryStrategy();

  @override
  KinSpecies get species => KinSpecies.vesper;

  @override
  String get skillName => 'Tide Sanctuary';

  @override
  String get description =>
      'Restore HP & Shield, cleanse hostile projectiles, and freeze enemy beats.';

  @override
  SynergyBurstOutcome execute(SynergyBurstContext context) {
    final int missingHp =
        math.max(0, context.player.maxHp - context.player.hp);
    final int desiredHeal = math.max(18, (context.player.maxHp * 0.35).round());
    final int actualHealed = math.min(missingHp, desiredHeal);
    context.player.hp += actualHealed;

    const int bonusShield = 26;
    context.player.shield =
        math.min(context.player.maxShield, context.player.shield + bonusShield);
    context.player.invulnerableRemainingMs =
        math.max(context.player.invulnerableRemainingMs, 550.0);

    int cleansed = 0;
    context.projectiles.removeWhere((CombatProjectile proj) {
      if (!proj.fromPlayer) {
        cleansed += 1;
        return true;
      }
      return false;
    });

    final int tideDamage = (context.scaledBaseAttack * 1.45).round();
    int totalDamage = 0;
    int frozenCount = 0;
    for (final CombatEnemyEntity enemy in context.enemies) {
      if (!enemy.isAlive) {
        continue;
      }
      enemy.frozenRemainingMs = math.max(enemy.frozenRemainingMs, 3200.0);
      frozenCount += 1;
      final IEnemyBehaviorStrategy behavior =
          context.enemyRegistry.resolve(enemy.archetype);
      totalDamage += behavior.applyIncomingDamage(
        enemy: enemy,
        rawDamage: tideDamage,
        breaksShield: false,
      );
    }

    return SynergyBurstOutcome(
      species: species,
      skillName: skillName,
      totalDamageDealt: totalDamage,
      enemiesHit: frozenCount,
      healedHp: actualHealed,
      shieldGranted: bonusShield,
      cleansedProjectiles: cleansed,
      frozenEnemies: frozenCount,
    );
  }
}

/// 钟鸣（`Chime`）专属爆发策略：*Astral Barrage*（追踪星弦齐射）。
///
/// 【职责说明】敲响星穹编钟，环绕玩家一次性齐射 8 枚具备破盾与自动寻敌转向能力的星辉追踪飞矢。
/// 【设计模式】策略模式（Strategy）具体策略实现。
/// 【设计原则】单一职责原则（SRP），凸显琶音声部对单体首领与分散敌群的高频精准追猎。
class ChimeAstralBarrageStrategy implements ISynergyBurstStrategy {
  /// 构造钟鸣 *Astral Barrage* 爆发策略。
  const ChimeAstralBarrageStrategy();

  /// 单次齐射生成的追踪星弦飞矢总数。
  static const int barrageBoltCount = 8;

  @override
  KinSpecies get species => KinSpecies.chime;

  @override
  String get skillName => 'Astral Barrage';

  @override
  String get description =>
      'Launch 8 homing starlight bolts that seek and pierce shielded targets.';

  @override
  SynergyBurstOutcome execute(SynergyBurstContext context) {
    final int perBoltDamage =
        math.max(1, (context.scaledBaseAttack * 0.85).round());
    final List<CombatProjectile> bolts = <CombatProjectile>[];
    const double stepAngle = (math.pi * 2.0) / barrageBoltCount;

    for (int i = 0; i < barrageBoltCount; i++) {
      final double angle = context.player.facingAngle + stepAngle * i;
      final Offset dir = Offset(math.cos(angle), math.sin(angle));
      final CombatProjectile bolt = CombatProjectile(
        id: context.nextProjectileId(),
        fromPlayer: true,
        position: context.player.position + dir * 0.045,
        velocity: dir * 1.25,
        radius: 0.032,
        damage: perBoltDamage,
        remainingLifeMs: 2800.0,
        remainingPierce: context.modifiers.pierceCount,
        homing: true,
        breaksShield: true,
      );
      bolts.add(bolt);
      context.projectiles.add(bolt);
    }

    context.player.invulnerableRemainingMs =
        math.max(context.player.invulnerableRemainingMs, 320.0);

    return SynergyBurstOutcome(
      species: species,
      skillName: skillName,
      spawnedProjectiles: List<CombatProjectile>.unmodifiable(bolts),
    );
  }
}

/// 灵宠共鸣爆发技策略注册表。
///
/// 【职责说明】维护 `KinSpecies` 到四只灵宠专属 `ISynergyBurstStrategy` 的注册映射，支持扩展与单测替换。
/// 【设计模式】策略注册表模式（Strategy Registry）。
/// 【设计原则】开闭原则（OCP）与依赖倒置原则（DIP），统一由抽象策略接口驱动手动与 Auto-Fever 爆发。
class SynergyBurstRegistry {
  /// 构造默认注册全部四位灵宠爆发技策略的注册表。
  SynergyBurstRegistry({
    Map<KinSpecies, ISynergyBurstStrategy>? overrides,
  }) : _strategies = <KinSpecies, ISynergyBurstStrategy>{
          KinSpecies.lyra: const LyraSolarCrescendoStrategy(),
          KinSpecies.taiko: const TaikoEmberQuakeStrategy(),
          KinSpecies.vesper: const VesperTideSanctuaryStrategy(),
          KinSpecies.chime: const ChimeAstralBarrageStrategy(),
          ...?overrides,
        };

  /// 内部种族到爆发技策略实例的映射表。
  final Map<KinSpecies, ISynergyBurstStrategy> _strategies;

  /// 根据灵宠种族解析对应的共鸣爆发策略。
  ISynergyBurstStrategy resolve(KinSpecies species) {
    return _strategies[species] ?? const LyraSolarCrescendoStrategy();
  }

  /// 注册或覆盖指定灵宠种族的爆发策略实现。
  void register(ISynergyBurstStrategy strategy) {
    _strategies[strategy.species] = strategy;
  }

  /// 获取当前注册的全部灵宠爆发技策略只读列表。
  List<ISynergyBurstStrategy> get allStrategies {
    return List<ISynergyBurstStrategy>.unmodifiable(_strategies.values);
  }
}

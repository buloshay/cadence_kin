import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'combat_models.dart';

/// 敌人单帧步进上下文对象。
///
/// 【职责说明】向各敌人与首领行为策略提供当前帧长、节拍相位、玩家坐标、难度倍率与弹道发射收集器。
/// 【设计模式】参数上下文对象（Context Object）。
/// 【设计原则】迪米特法则（LoD）与接口隔离原则（ISP），策略无需访问控制器内部私有字段。
class EnemyStepContext {
  /// 构造敌人单帧步进上下文。
  EnemyStepContext({
    required this.dtMs,
    required this.elapsedSec,
    required this.beatPhase,
    required this.bpm,
    required this.isDownbeatWindow,
    required this.playerPosition,
    required this.difficultyMultiplier,
    required this.chillSlowRatio,
    required this.nextProjectileId,
    required this.nextChildEnemyId,
  });

  /// 本次物理子步进毫秒时长。
  final double dtMs;

  /// 累计战斗经过秒数。
  final double elapsedSec;

  /// 当前乐拍归一化相位（0.0 到 1.0）。
  final double beatPhase;

  /// 当前生效曲速（BPM）。
  final double bpm;

  /// 当前是否处于强拍触发时间窗口内。
  final bool isDownbeatWindow;

  /// 玩家当前归一化星盘位置。
  final Offset playerPosition;

  /// 关卡全局难度缩放倍率。
  final double difficultyMultiplier;

  /// 冰缓异常生效时的额外减速比例。
  final double chillSlowRatio;

  /// 生成唯一敌方弹道编号的确定性回调。
  final String Function() nextProjectileId;

  /// 生成唯一分裂子敌人编号的确定性回调。
  final String Function() nextChildEnemyId;

  /// 本帧策略请求新发射的敌方弹道收集缓冲列表。
  final List<CombatProjectile> spawnedProjectiles = <CombatProjectile>[];

  /// 计算经冻结与冰缓修正后的有效移动速度倍率。
  double effectiveSpeedScale(CombatEnemyEntity enemy) {
    if (enemy.isFrozen) {
      return 0.0;
    }
    final double chillFactor =
        enemy.chillRemainingMs > 0.0 ? (1.0 - chillSlowRatio.clamp(0.0, 0.6)) : 1.0;
    final double phaseBoost = switch (enemy.phaseIndex) {
      1 => 1.0,
      2 => 1.18,
      _ => 1.36,
    };
    return chillFactor * phaseBoost;
  }

  /// 向缓冲池压入一颗新发射的敌方扇形或定向弹幕。
  void emitEnemyOrb({
    required Offset origin,
    required double angleRadians,
    required double speed,
    required int baseDamage,
    double radius = 0.026,
    double lifeMs = 2800.0,
  }) {
    final Offset dir = Offset(math.cos(angleRadians), math.sin(angleRadians));
    final int scaledDamage =
        math.max(1, (baseDamage * difficultyMultiplier).round());
    spawnedProjectiles.add(
      CombatProjectile(
        id: nextProjectileId(),
        fromPlayer: false,
        position: origin,
        velocity: dir * speed,
        radius: radius,
        damage: scaledDamage,
        remainingLifeMs: lifeMs,
      ),
    );
  }
}

/// 敌人运动几何与环形扇面弹道公共辅助器。
///
/// 【职责说明】集中封装向量归一化、舞台边界钳位、扇面与环形弹幕发射算法，消除策略类之间的重复数学代码。
/// 【设计模式】无状态辅助工具类（Stateless Helper）。
/// 【设计原则】单一职责原则（SRP）与不重复原则（DRY）。
class EnemyKinematicsHelper {
  /// 私有构造器，禁止外部实例化纯静态几何工具。
  const EnemyKinematicsHelper._();

  /// 计算从起点指向目标点的单位方向向量与距离。
  static (Offset unitDir, double distance, double angle) aimTowards(
    Offset from,
    Offset to,
  ) {
    final Offset delta = to - from;
    final double dist = delta.distance;
    if (dist <= 1e-6) {
      return (const Offset(0.0, 1.0), 0.0, math.pi / 2.0);
    }
    final Offset unit = delta / dist;
    return (unit, dist, math.atan2(unit.dy, unit.dx));
  }

  /// 按指定速度推进实体位置并将坐标钳位在星盘安全半径之内。
  static void integratePosition(
    CombatEnemyEntity enemy,
    Offset velocity,
    double dtSec, {
    double maxArenaRadius = 0.90,
  }) {
    enemy.velocity = velocity;
    final Offset next = enemy.position + velocity * dtSec;
    final double dist = next.distance;
    if (dist > maxArenaRadius && dist > 1e-6) {
      enemy.position = (next / dist) * maxArenaRadius;
    } else {
      enemy.position = next;
    }
  }

  /// 沿中心角向两侧均匀发射多颗扇形弹幕。
  static void emitFanBurst({
    required EnemyStepContext context,
    required Offset origin,
    required double centerAngle,
    required int count,
    required double totalSpreadRadians,
    required double speed,
    required int baseDamage,
    double radius = 0.026,
  }) {
    if (count <= 1) {
      context.emitEnemyOrb(
        origin: origin,
        angleRadians: centerAngle,
        speed: speed,
        baseDamage: baseDamage,
        radius: radius,
      );
      return;
    }
    final double startAngle = centerAngle - totalSpreadRadians * 0.5;
    final double step = totalSpreadRadians / (count - 1);
    for (int i = 0; i < count; i++) {
      context.emitEnemyOrb(
        origin: origin,
        angleRadians: startAngle + step * i,
        speed: speed,
        baseDamage: baseDamage,
        radius: radius,
      );
    }
  }

  /// 围绕起点发射 360 度等角环形弹幕。
  static void emitRadialRing({
    required EnemyStepContext context,
    required Offset origin,
    required int count,
    required double phaseAngleOffset,
    required double speed,
    required int baseDamage,
    double radius = 0.026,
  }) {
    if (count <= 0) {
      return;
    }
    final double step = (math.pi * 2.0) / count;
    for (int i = 0; i < count; i++) {
      context.emitEnemyOrb(
        origin: origin,
        angleRadians: phaseAngleOffset + step * i,
        speed: speed,
        baseDamage: baseDamage,
        radius: radius,
      );
    }
  }
}

/// 敌人与章节首领 AI 行为策略抽象接口。
///
/// 【职责说明】定义不同敌人与多阶段首领在 120Hz 节拍循环中的走位、瞄准蓄力、弹幕编排、护盾受到冲击及阵亡分裂契约。
/// 【设计模式】策略模式（Strategy Pattern）抽象策略接口。
/// 【设计原则】开闭原则（OCP）与里氏替换原则（LSP），新增敌人或首领无需修改战斗引擎主循环。
abstract interface class IEnemyBehaviorStrategy {
  /// 该策略绑定的敌人或首领原型。
  EnemyArchetype get archetype;

  /// 在单个确定性物理步中更新敌人运动、蓄力状态与弹幕释放。
  void updateEnemy({
    required CombatEnemyEntity enemy,
    required EnemyStepContext context,
  });

  /// 计算该敌人在当前护盾与阶段状态下实际承受的生命与护盾扣减（返回实际扣除的 HP）。
  int applyIncomingDamage({
    required CombatEnemyEntity enemy,
    required int rawDamage,
    required bool breaksShield,
  });

  /// 当敌人生命归零阵亡时触发（如 `splitPhantom` 返回分裂出的微灵列表）。
  List<CombatEnemyEntity> onDefeated({
    required CombatEnemyEntity defeated,
    required EnemyStepContext context,
  });
}

/// 敌人行为策略通用模板基类。
///
/// 【职责说明】提供标准的音律护盾减伤吸收、破盾粉碎与无分裂默认钩子，供各具体敌人策略按需复用或覆写。
/// 【设计模式】模板方法模式（Template Method）配合策略模式（Strategy）。
/// 【设计原则】单一职责原则（SRP）与代码复用，避免十个策略重复编写护盾抵扣逻辑。
abstract class BaseEnemyBehaviorStrategy implements IEnemyBehaviorStrategy {
  /// 构造通用敌人行为策略基类。
  const BaseEnemyBehaviorStrategy();

  /// 默认护盾抵扣规则：持有音律护盾时非破盾攻击仅造成 20% 穿透伤害，破盾重击直接击碎护盾并灌入全额伤害。
  @override
  int applyIncomingDamage({
    required CombatEnemyEntity enemy,
    required int rawDamage,
    required bool breaksShield,
  }) {
    final int safeDamage = math.max(1, rawDamage);
    if (enemy.hasShield) {
      if (breaksShield) {
        enemy.shieldHp = 0;
        final int dealt = math.min(enemy.hp, safeDamage);
        enemy.hp -= dealt;
        enemy.hitFlashMs = 160.0;
        return dealt;
      }
      final int shieldChip = math.max(1, (safeDamage * 0.35).round());
      enemy.shieldHp = math.max(0, enemy.shieldHp - shieldChip);
      final int mitigated = math.max(1, (safeDamage * 0.20).round());
      final int dealt = math.min(enemy.hp, mitigated);
      enemy.hp -= dealt;
      enemy.hitFlashMs = 95.0;
      return dealt;
    }
    final int dealt = math.min(enemy.hp, safeDamage);
    enemy.hp -= dealt;
    enemy.hitFlashMs = 135.0;
    return dealt;
  }

  /// 默认阵亡无衍生分裂单位。
  @override
  List<CombatEnemyEntity> onDefeated({
    required CombatEnemyEntity defeated,
    required EnemyStepContext context,
  }) {
    return const <CombatEnemyEntity>[];
  }
}

/// 脉动微灵（`pulseWisp`）行为策略。
///
/// 【职责说明】随节拍脉冲螺旋向玩家靠近，并在冷却归零的拍点发射单颗温和追踪音球。
/// 【设计模式】策略模式（Strategy）具体策略实现。
/// 【设计原则】单一职责原则（SRP），专注基础入门级节奏走位威胁。
class PulseWispStrategy extends BaseEnemyBehaviorStrategy {
  /// 构造脉动微灵行为策略。
  const PulseWispStrategy();

  @override
  EnemyArchetype get archetype => EnemyArchetype.pulseWisp;

  @override
  void updateEnemy({
    required CombatEnemyEntity enemy,
    required EnemyStepContext context,
  }) {
    if (enemy.isFrozen) {
      enemy.velocity = Offset.zero;
      return;
    }
    final double dtSec = context.dtMs / 1000.0;
    final (Offset toPlayer, double dist, double angle) =
        EnemyKinematicsHelper.aimTowards(enemy.position, context.playerPosition);
    enemy.facingAngle = angle;

    final double beatSurge = 0.75 + 0.55 * math.exp(-3.2 * context.beatPhase);
    final Offset tangent = Offset(-toPlayer.dy, toPlayer.dx) * 0.35;
    final Offset moveDir = dist > 0.22 ? (toPlayer * 0.85 + tangent) : tangent;
    final double speed =
        archetype.baseSpeed * beatSurge * context.effectiveSpeedScale(enemy);
    EnemyKinematicsHelper.integratePosition(enemy, moveDir * speed, dtSec);

    enemy.intentCooldownMs -= context.dtMs;
    if (enemy.intentCooldownMs <= 0.0) {
      enemy.intentCooldownMs = 1650.0;
      enemy.attackCycleCount += 1;
      context.emitEnemyOrb(
        origin: enemy.position,
        angleRadians: angle,
        speed: 0.52,
        baseDamage: archetype.contactDamage,
      );
    }
  }
}

/// 疾拍突袭者（`tempoCharger`）行为策略。
///
/// 【职责说明】先进入蓄力锁定阶段对准玩家静止瞄准，随后沿锁定直线发动高速节拍冲刺突袭。
/// 【设计模式】策略模式（Strategy）具体策略实现。
/// 【设计原则】单一职责原则（SRP），创造鲜明的“锁定预警 -> 冲刺闪避/格挡”动作博弈。
class TempoChargerStrategy extends BaseEnemyBehaviorStrategy {
  /// 构造疾拍突袭者行为策略。
  const TempoChargerStrategy();

  @override
  EnemyArchetype get archetype => EnemyArchetype.tempoCharger;

  @override
  void updateEnemy({
    required CombatEnemyEntity enemy,
    required EnemyStepContext context,
  }) {
    if (enemy.isFrozen) {
      enemy.velocity = Offset.zero;
      return;
    }
    final double dtSec = context.dtMs / 1000.0;
    final (Offset toPlayer, _, double angle) =
        EnemyKinematicsHelper.aimTowards(enemy.position, context.playerPosition);
    final double scale = context.effectiveSpeedScale(enemy);

    if (enemy.chargeWindupMs > 0.0) {
      enemy.chargeWindupMs -= context.dtMs;
      enemy.velocity = Offset.zero;
      if (enemy.chargeWindupMs <= 0.0) {
        enemy.intentCooldownMs = 360.0;
        enemy.attackCycleCount += 1;
      }
      return;
    }

    if (enemy.lockedChargeVector != Offset.zero && enemy.intentCooldownMs > 0.0) {
      enemy.intentCooldownMs -= context.dtMs;
      final double dashSpeed = archetype.baseSpeed * 2.85 * scale;
      EnemyKinematicsHelper.integratePosition(
        enemy,
        enemy.lockedChargeVector * dashSpeed,
        dtSec,
      );
      if (enemy.intentCooldownMs <= 0.0) {
        enemy.lockedChargeVector = Offset.zero;
        enemy.intentCooldownMs = 1400.0;
      }
      return;
    }

    enemy.facingAngle = angle;
    EnemyKinematicsHelper.integratePosition(
      enemy,
      toPlayer * (archetype.baseSpeed * 0.72 * scale),
      dtSec,
    );
    enemy.intentCooldownMs -= context.dtMs;
    if (enemy.intentCooldownMs <= 0.0) {
      enemy.lockedChargeVector = toPlayer;
      enemy.facingAngle = angle;
      enemy.chargeWindupMs = 460.0;
    }
  }
}

/// 和弦炮塔（`chordTurret`）行为策略。
///
/// 【职责说明】巡航于星盘外圈轨道（半径约 0.68），定期朝玩家方向齐射三音和弦扇形弹幕。
/// 【设计模式】策略模式（Strategy）具体策略实现。
/// 【设计原则】单一职责原则（SRP），提供远程空间封锁与弹幕穿插可读性。
class ChordTurretStrategy extends BaseEnemyBehaviorStrategy {
  /// 构造和弦炮塔行为策略。
  const ChordTurretStrategy();

  @override
  EnemyArchetype get archetype => EnemyArchetype.chordTurret;

  @override
  void updateEnemy({
    required CombatEnemyEntity enemy,
    required EnemyStepContext context,
  }) {
    if (enemy.isFrozen) {
      enemy.velocity = Offset.zero;
      return;
    }
    final double dtSec = context.dtMs / 1000.0;
    final (_, _, double aimAngle) =
        EnemyKinematicsHelper.aimTowards(enemy.position, context.playerPosition);
    enemy.facingAngle = aimAngle;

    final double currentRadius = enemy.position.distance;
    final Offset radialUnit = currentRadius > 1e-5
        ? (enemy.position / currentRadius)
        : const Offset(0.0, -1.0);
    final Offset orbitTangent = Offset(-radialUnit.dy, radialUnit.dx);
    final double radialCorrection = (0.68 - currentRadius) * 1.4;
    final Offset moveVec =
        (orbitTangent + radialUnit * radialCorrection) *
        (archetype.baseSpeed * context.effectiveSpeedScale(enemy));
    EnemyKinematicsHelper.integratePosition(enemy, moveVec, dtSec);

    enemy.intentCooldownMs -= context.dtMs;
    if (enemy.intentCooldownMs <= 0.0) {
      enemy.intentCooldownMs = 1850.0;
      enemy.attackCycleCount += 1;
      EnemyKinematicsHelper.emitFanBurst(
        context: context,
        origin: enemy.position,
        centerAngle: aimAngle,
        count: 3,
        totalSpreadRadians: 0.56,
        speed: 0.56,
        baseDamage: archetype.contactDamage,
      );
    }
  }
}

/// 圣盾编钟（`aegisBell`）行为策略。
///
/// 【职责说明】身披高减伤音律护盾稳步压迫玩家并释放震荡音环；唯有完美格挡反制、破盾词条或太鼓爆发可瞬间击碎护盾。
/// 【设计模式】策略模式（Strategy）具体策略实现。
/// 【设计原则】单一职责原则（SRP），引导玩家主动运用完美格挡与灵宠破盾连携。
class AegisBellStrategy extends BaseEnemyBehaviorStrategy {
  /// 构造圣盾编钟行为策略。
  const AegisBellStrategy();

  @override
  EnemyArchetype get archetype => EnemyArchetype.aegisBell;

  @override
  void updateEnemy({
    required CombatEnemyEntity enemy,
    required EnemyStepContext context,
  }) {
    if (enemy.isFrozen) {
      enemy.velocity = Offset.zero;
      return;
    }
    final double dtSec = context.dtMs / 1000.0;
    final (Offset toPlayer, double dist, double angle) =
        EnemyKinematicsHelper.aimTowards(enemy.position, context.playerPosition);
    enemy.facingAngle = angle;

    final double speedFactor = enemy.hasShield ? 1.0 : 1.25;
    final Offset velocity = dist > 0.20
        ? toPlayer *
            (archetype.baseSpeed * speedFactor * context.effectiveSpeedScale(enemy))
        : Offset.zero;
    EnemyKinematicsHelper.integratePosition(enemy, velocity, dtSec);

    enemy.intentCooldownMs -= context.dtMs;
    if (enemy.intentCooldownMs <= 0.0) {
      enemy.intentCooldownMs = 2100.0;
      enemy.attackCycleCount += 1;
      EnemyKinematicsHelper.emitFanBurst(
        context: context,
        origin: enemy.position,
        centerAngle: angle,
        count: 2,
        totalSpreadRadians: 0.36,
        speed: 0.48,
        baseDamage: archetype.contactDamage,
      );
    }
  }
}

/// 裂影幻灵（`splitPhantom`）行为策略。
///
/// 【职责说明】以正弦切分折线游走逼近，母体被击杀时在原地两侧分裂出两只敏捷次级微灵（次级微灵不再继续分裂）。
/// 【设计模式】策略模式（Strategy）具体策略实现。
/// 【设计原则】单一职责原则（SRP）与边界终止保证，确保分裂行为确定性收敛。
class SplitPhantomStrategy extends BaseEnemyBehaviorStrategy {
  /// 构造裂影幻灵行为策略。
  const SplitPhantomStrategy();

  @override
  EnemyArchetype get archetype => EnemyArchetype.splitPhantom;

  @override
  void updateEnemy({
    required CombatEnemyEntity enemy,
    required EnemyStepContext context,
  }) {
    if (enemy.isFrozen) {
      enemy.velocity = Offset.zero;
      return;
    }
    final double dtSec = context.dtMs / 1000.0;
    final (Offset toPlayer, _, double angle) =
        EnemyKinematicsHelper.aimTowards(enemy.position, context.playerPosition);
    enemy.facingAngle = angle;

    final double zig = math.sin(context.elapsedSec * 5.2 + enemy.hashCode * 0.1);
    final Offset perp = Offset(-toPlayer.dy, toPlayer.dx) * (zig * 0.65);
    final double childBoost = enemy.isSplitChild ? 1.28 : 1.0;
    final Offset dir = toPlayer * 0.80 + perp;
    final double speed =
        archetype.baseSpeed * childBoost * context.effectiveSpeedScale(enemy);
    EnemyKinematicsHelper.integratePosition(enemy, dir * speed, dtSec);
  }

  @override
  List<CombatEnemyEntity> onDefeated({
    required CombatEnemyEntity defeated,
    required EnemyStepContext context,
  }) {
    if (defeated.isSplitChild) {
      return const <CombatEnemyEntity>[];
    }
    final int childMaxHp = math.max(16, (defeated.maxHp * 0.42).round());
    final List<CombatEnemyEntity> children = <CombatEnemyEntity>[];
    for (final double sign in const <double>[-1.0, 1.0]) {
      final Offset offset = Offset(sign * 0.075, -sign * 0.045);
      final Offset rawPos = defeated.position + offset;
      final double d = rawPos.distance;
      final Offset clampedPos = d > 0.88 ? (rawPos / d) * 0.88 : rawPos;
      children.add(
        CombatEnemyEntity(
          id: context.nextChildEnemyId(),
          archetype: EnemyArchetype.splitPhantom,
          position: clampedPos,
          facingAngle: defeated.facingAngle,
          hp: childMaxHp,
          maxHp: childMaxHp,
          isSplitChild: true,
          intentCooldownMs: 900.0,
        ),
      );
    }
    return children;
  }
}

/// 破壳二重奏（`hatchingDuet`）试炼迷你首领策略。
///
/// 【职责说明】以从容清晰的二拍交替双发声波引导新手掌握闪避与完美格挡节奏。
/// 【设计模式】策略模式（Strategy）具体首领策略实现。
/// 【设计原则】单一职责原则（SRP），保证新手试炼首领高可读低挫败。
class HatchingDuetBossStrategy extends BaseEnemyBehaviorStrategy {
  /// 构造破壳二重奏迷你首领策略。
  const HatchingDuetBossStrategy();

  @override
  EnemyArchetype get archetype => EnemyArchetype.hatchingDuet;

  @override
  void updateEnemy({
    required CombatEnemyEntity enemy,
    required EnemyStepContext context,
  }) {
    if (enemy.isFrozen) {
      enemy.velocity = Offset.zero;
      return;
    }
    final double dtSec = context.dtMs / 1000.0;
    final (_, _, double aimAngle) =
        EnemyKinematicsHelper.aimTowards(enemy.position, context.playerPosition);
    enemy.facingAngle = aimAngle;

    final Offset anchor = Offset(
      math.sin(context.elapsedSec * 0.9) * 0.34,
      -0.42 + math.cos(context.elapsedSec * 1.4) * 0.08,
    );
    final Offset drift = (anchor - enemy.position) *
        (1.2 * context.effectiveSpeedScale(enemy));
    EnemyKinematicsHelper.integratePosition(enemy, drift, dtSec);

    enemy.intentCooldownMs -= context.dtMs;
    if (enemy.intentCooldownMs <= 0.0) {
      enemy.intentCooldownMs = enemy.phaseIndex >= 2 ? 1250.0 : 1650.0;
      enemy.attackCycleCount += 1;
      EnemyKinematicsHelper.emitFanBurst(
        context: context,
        origin: enemy.position,
        centerAngle: aimAngle,
        count: enemy.phaseIndex >= 2 ? 3 : 2,
        totalSpreadRadians: 0.42,
        speed: 0.48,
        baseDamage: archetype.contactDamage,
      );
    }
  }
}

/// 第一幕首领：荆棘节拍器（`briarMetronome`）多相策略。
///
/// 【职责说明】呈钟摆轨迹横扫上半场并挥洒藤蔓扇形音刃；进入 `PHASE_2` 与 `OVERDRIVE` 后扇面扩增并叠加环形荆棘花瓣。
/// 【设计模式】策略模式（Strategy）多阶段首领策略实现。
/// 【设计原则】开闭原则（OCP）与单一职责原则（SRP），根据 `phaseIndex` 平滑升级弹幕密度。
class BriarMetronomeBossStrategy extends BaseEnemyBehaviorStrategy {
  /// 构造荆棘节拍器首领策略。
  const BriarMetronomeBossStrategy();

  @override
  EnemyArchetype get archetype => EnemyArchetype.briarMetronome;

  @override
  void updateEnemy({
    required CombatEnemyEntity enemy,
    required EnemyStepContext context,
  }) {
    if (enemy.isFrozen) {
      enemy.velocity = Offset.zero;
      return;
    }
    final double dtSec = context.dtMs / 1000.0;
    final (_, _, double aimAngle) =
        EnemyKinematicsHelper.aimTowards(enemy.position, context.playerPosition);
    enemy.facingAngle = aimAngle;

    final double swingRate = 1.05 + (enemy.phaseIndex - 1) * 0.38;
    final Offset pendulumTarget = Offset(
      math.sin(context.elapsedSec * swingRate) * 0.48,
      -0.44 + math.cos(context.elapsedSec * swingRate).abs() * 0.14,
    );
    final Offset vel = (pendulumTarget - enemy.position) *
        (1.65 * context.effectiveSpeedScale(enemy));
    EnemyKinematicsHelper.integratePosition(enemy, vel, dtSec);

    enemy.intentCooldownMs -= context.dtMs;
    if (enemy.intentCooldownMs <= 0.0) {
      final int phase = enemy.phaseIndex;
      enemy.intentCooldownMs = phase >= 3 ? 880.0 : (phase == 2 ? 1150.0 : 1450.0);
      enemy.attackCycleCount += 1;
      final int fanCount = phase >= 3 ? 5 : (phase == 2 ? 4 : 3);
      EnemyKinematicsHelper.emitFanBurst(
        context: context,
        origin: enemy.position,
        centerAngle: aimAngle,
        count: fanCount,
        totalSpreadRadians: 0.78 + phase * 0.14,
        speed: 0.54 + phase * 0.05,
        baseDamage: archetype.contactDamage,
      );
      if (phase >= 2 && enemy.attackCycleCount.isEven) {
        EnemyKinematicsHelper.emitRadialRing(
          context: context,
          origin: enemy.position,
          count: phase >= 3 ? 8 : 6,
          phaseAngleOffset: enemy.attackCycleCount * 0.35,
          speed: 0.44,
          baseDamage: archetype.contactDamage - 2,
        );
      }
    }
  }
}

/// 第二幕首领：发条巨钟（`clockworkBell`）多相策略。
///
/// 【职责说明】自带高耐久发条铜钟护盾并在换相或周期循环中重铸轻盾，发射十二刻度齿轮环形弹幕与十字交叉钟摆束。
/// 【设计模式】策略模式（Strategy）多阶段首领策略实现。
/// 【设计原则】单一职责原则（SRP），凸显第二幕三拍圆舞曲机械齿轮与破盾节奏感。
class ClockworkBellBossStrategy extends BaseEnemyBehaviorStrategy {
  /// 构造发条巨钟首领策略。
  const ClockworkBellBossStrategy();

  @override
  EnemyArchetype get archetype => EnemyArchetype.clockworkBell;

  @override
  void updateEnemy({
    required CombatEnemyEntity enemy,
    required EnemyStepContext context,
  }) {
    if (enemy.isFrozen) {
      enemy.velocity = Offset.zero;
      return;
    }
    final double dtSec = context.dtMs / 1000.0;
    final (_, _, double aimAngle) =
        EnemyKinematicsHelper.aimTowards(enemy.position, context.playerPosition);
    enemy.facingAngle = aimAngle;

    final double orbitAngle = context.elapsedSec * (0.65 + enemy.phaseIndex * 0.2);
    final Offset clockTarget = Offset(
      math.cos(orbitAngle) * 0.32,
      math.sin(orbitAngle) * 0.26 - 0.18,
    );
    EnemyKinematicsHelper.integratePosition(
      enemy,
      (clockTarget - enemy.position) * (1.5 * context.effectiveSpeedScale(enemy)),
      dtSec,
    );

    enemy.intentCooldownMs -= context.dtMs;
    if (enemy.intentCooldownMs <= 0.0) {
      final int phase = enemy.phaseIndex;
      enemy.intentCooldownMs = phase >= 3 ? 860.0 : (phase == 2 ? 1120.0 : 1420.0);
      enemy.attackCycleCount += 1;

      if (!enemy.hasShield && enemy.maxShieldHp > 0 && enemy.attackCycleCount % 5 == 0) {
        enemy.shieldHp = (enemy.maxShieldHp * 0.45).round();
      }

      EnemyKinematicsHelper.emitRadialRing(
        context: context,
        origin: enemy.position,
        count: phase >= 3 ? 10 : (phase == 2 ? 8 : 6),
        phaseAngleOffset: enemy.attackCycleCount * (math.pi / 12.0),
        speed: 0.48 + phase * 0.04,
        baseDamage: archetype.contactDamage,
      );
      if (phase >= 2) {
        EnemyKinematicsHelper.emitFanBurst(
          context: context,
          origin: enemy.position,
          centerAngle: aimAngle,
          count: 3,
          totalSpreadRadians: 0.45,
          speed: 0.62,
          baseDamage: archetype.contactDamage,
        );
      }
    }
  }
}

/// 第三幕首领：利维坦管风琴（`leviathanOrgan`）多相策略。
///
/// 【职责说明】在深海潮汐轨道上巡游，交替喷涌宽幅管风琴声浪排炮与旋转深渊涡流弹幕。
/// 【设计模式】策略模式（Strategy）多阶段首领策略实现。
/// 【设计原则】单一职责原则（SRP），强化 6/8 复合拍波浪走位与冲刺穿越体验。
class LeviathanOrganBossStrategy extends BaseEnemyBehaviorStrategy {
  /// 构造利维坦管风琴首领策略。
  const LeviathanOrganBossStrategy();

  @override
  EnemyArchetype get archetype => EnemyArchetype.leviathanOrgan;

  @override
  void updateEnemy({
    required CombatEnemyEntity enemy,
    required EnemyStepContext context,
  }) {
    if (enemy.isFrozen) {
      enemy.velocity = Offset.zero;
      return;
    }
    final double dtSec = context.dtMs / 1000.0;
    final (_, _, double aimAngle) =
        EnemyKinematicsHelper.aimTowards(enemy.position, context.playerPosition);
    enemy.facingAngle = aimAngle;

    final double t = context.elapsedSec * (0.8 + enemy.phaseIndex * 0.18);
    final Offset figureEight = Offset(
      math.sin(t) * 0.46,
      -0.32 + math.sin(t * 2.0) * 0.16,
    );
    EnemyKinematicsHelper.integratePosition(
      enemy,
      (figureEight - enemy.position) * (1.45 * context.effectiveSpeedScale(enemy)),
      dtSec,
    );

    enemy.intentCooldownMs -= context.dtMs;
    if (enemy.intentCooldownMs <= 0.0) {
      final int phase = enemy.phaseIndex;
      enemy.intentCooldownMs = phase >= 3 ? 780.0 : (phase == 2 ? 1050.0 : 1320.0);
      enemy.attackCycleCount += 1;

      final double spiralBase = enemy.attackCycleCount * 0.48;
      EnemyKinematicsHelper.emitRadialRing(
        context: context,
        origin: enemy.position,
        count: phase >= 3 ? 9 : 6,
        phaseAngleOffset: spiralBase,
        speed: 0.50 + phase * 0.04,
        baseDamage: archetype.contactDamage,
      );
      EnemyKinematicsHelper.emitFanBurst(
        context: context,
        origin: enemy.position,
        centerAngle: aimAngle,
        count: phase >= 2 ? 4 : 2,
        totalSpreadRadians: 0.92,
        speed: 0.58,
        baseDamage: archetype.contactDamage,
      );
    }
  }
}

/// 第四幕终局首领：无声指挥家（`silentMaestro`）多相策略。
///
/// 【职责说明】按星盘方位角闪现迁跃并挥洒高密度切分音交响弹幕；在 `OVERDRIVE` 终章火力全开检验玩家打击、闪避与格挡全套技艺。
/// 【设计模式】策略模式（Strategy）终局多阶段首领策略实现。
/// 【设计原则】单一职责原则（SRP），将 5/4 与高速切分音编舞推向终极高潮。
class SilentMaestroBossStrategy extends BaseEnemyBehaviorStrategy {
  /// 构造无声指挥家终局首领策略。
  const SilentMaestroBossStrategy();

  @override
  EnemyArchetype get archetype => EnemyArchetype.silentMaestro;

  @override
  void updateEnemy({
    required CombatEnemyEntity enemy,
    required EnemyStepContext context,
  }) {
    if (enemy.isFrozen) {
      enemy.velocity = Offset.zero;
      return;
    }
    final double dtSec = context.dtMs / 1000.0;
    final (_, _, double aimAngle) =
        EnemyKinematicsHelper.aimTowards(enemy.position, context.playerPosition);
    enemy.facingAngle = aimAngle;

    final int podiumSlot = (enemy.attackCycleCount ~/ 2) % 4;
    final Offset podiumTarget = switch (podiumSlot) {
      0 => const Offset(0.0, -0.48),
      1 => const Offset(0.46, -0.18),
      2 => const Offset(-0.46, -0.18),
      _ => const Offset(0.0, -0.26),
    };
    EnemyKinematicsHelper.integratePosition(
      enemy,
      (podiumTarget - enemy.position) *
          (2.2 * context.effectiveSpeedScale(enemy)),
      dtSec,
    );

    enemy.intentCooldownMs -= context.dtMs;
    if (enemy.intentCooldownMs <= 0.0) {
      final int phase = enemy.phaseIndex;
      enemy.intentCooldownMs = phase >= 3 ? 680.0 : (phase == 2 ? 920.0 : 1200.0);
      enemy.attackCycleCount += 1;

      final int fanBolts = phase >= 3 ? 5 : (phase == 2 ? 4 : 3);
      EnemyKinematicsHelper.emitFanBurst(
        context: context,
        origin: enemy.position,
        centerAngle: aimAngle,
        count: fanBolts,
        totalSpreadRadians: 0.72 + phase * 0.12,
        speed: 0.62 + phase * 0.05,
        baseDamage: archetype.contactDamage,
      );

      if (phase >= 2 || enemy.attackCycleCount.isOdd) {
        EnemyKinematicsHelper.emitRadialRing(
          context: context,
          origin: enemy.position,
          count: phase >= 3 ? 12 : 8,
          phaseAngleOffset: enemy.attackCycleCount * 0.29,
          speed: 0.48 + phase * 0.04,
          baseDamage: archetype.contactDamage - 2,
        );
      }
    }
  }
}

/// 敌人与首领行为策略注册表。
///
/// 【职责说明】集中维护全部 10 种 `EnemyArchetype` 到对应 `IEnemyBehaviorStrategy` 的策略路由映射，支持按需注入自定义替换策略。
/// 【设计模式】策略注册表模式（Strategy Registry）。
/// 【设计原则】开闭原则（OCP）与依赖倒置原则（DIP），使战斗引擎通过抽象接口调度全部敌方行为。
class EnemyBehaviorRegistry {
  /// 构造默认装配全部 10 种官方敌人与首领策略的注册表。
  EnemyBehaviorRegistry({
    Map<EnemyArchetype, IEnemyBehaviorStrategy>? overrides,
  }) : _strategies = <EnemyArchetype, IEnemyBehaviorStrategy>{
          EnemyArchetype.pulseWisp: const PulseWispStrategy(),
          EnemyArchetype.tempoCharger: const TempoChargerStrategy(),
          EnemyArchetype.chordTurret: const ChordTurretStrategy(),
          EnemyArchetype.aegisBell: const AegisBellStrategy(),
          EnemyArchetype.splitPhantom: const SplitPhantomStrategy(),
          EnemyArchetype.hatchingDuet: const HatchingDuetBossStrategy(),
          EnemyArchetype.briarMetronome: const BriarMetronomeBossStrategy(),
          EnemyArchetype.clockworkBell: const ClockworkBellBossStrategy(),
          EnemyArchetype.leviathanOrgan: const LeviathanOrganBossStrategy(),
          EnemyArchetype.silentMaestro: const SilentMaestroBossStrategy(),
          ...?overrides,
        };

  /// 内部原型到行为策略实例的映射字典。
  final Map<EnemyArchetype, IEnemyBehaviorStrategy> _strategies;

  /// 根据敌人原型解析对应的 AI 行为策略实例。
  IEnemyBehaviorStrategy resolve(EnemyArchetype archetype) {
    return _strategies[archetype] ?? const PulseWispStrategy();
  }

  /// 动态注册或覆盖指定敌人原型的行为策略。
  void register(IEnemyBehaviorStrategy strategy) {
    _strategies[strategy.archetype] = strategy;
  }

  /// 获取当前已注册的全部敌人原型只读集合。
  Iterable<EnemyArchetype> get registeredArchetypes => _strategies.keys;
}

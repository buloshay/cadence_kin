/// Cadence Kin 360° 节拍动作战斗模块统一导出入口。
///
/// 职责：集中暴露战斗配置模型、12 张局内共鸣卡目录、10 类敌人与多相首领行为策略、4 类灵宠共鸣爆发策略、
/// 7 阶段生命周期状态机、120Hz 确定性步进控制器、星盘自绘画布、汇聚节拍条与主战斗屏幕。
library;

import 'domain/combat_models.dart';

export 'domain/combat_engine_controller.dart';
export 'domain/combat_models.dart';
export 'domain/combat_phase_state.dart';
export 'domain/enemy_behavior_strategy.dart';
export 'domain/synergy_burst_strategy.dart';
export 'presentation/combat_arena_painter.dart';
export 'presentation/combat_hud_widgets.dart';
export 'presentation/combat_screen.dart';

/// 360° 节拍动作战斗特性模块元数据清单描述符。
///
/// 【职责说明】集中声明战斗引擎版本号、目标物理步进频率、敌人/首领原型规模、局内共鸣卡牌池数量与四灵宠爆发技清单，供启动诊断与审计自检读取。
/// 【设计模式】外观模式（Facade）聚合导出入口与不可变特性元数据描述符。
/// 【设计原则】单一职责原则（SRP）与迪米特法则（LoD），外部模块只需导入 `combat.dart` 且零耦合 `features/sanctuary`。
class CombatFeatureManifest {
  /// 私有构造器，防止外部实例化纯静态特性元数据清单。
  const CombatFeatureManifest._();

  /// 战斗特性层语义化版本号。
  static const String featureVersion = '1.0.0';

  /// 确定性物理步进目标帧率（赫兹）。
  static const int targetTickRateHz = 120;

  /// 星盘片元着色器资产路径常量。
  static const String arenaShaderAsset = 'shaders/arena_pulse.frag';

  /// 官方内置的四位灵宠专属共鸣爆发技英文名称列表。
  static const List<String> synergySkills = <String>[
    'Solar Crescendo',
    'Ember Quake',
    'Tide Sanctuary',
    'Astral Barrage',
  ];

  /// 生成用于运行时诊断与启动自检的结构化战斗模块摘要映射。
  static Map<String, Object> describe() {
    return <String, Object>{
      'feature': 'combat',
      'version': featureVersion,
      'targetTickRateHz': targetTickRateHz,
      'arenaShaderAsset': arenaShaderAsset,
      'regularEnemyCount': EnemyArchetype.regularArchetypes.length,
      'bossCount': EnemyArchetype.bossArchetypes.length,
      'resonanceCardCount': ResonanceCardCatalog.allCards.length,
      'synergySkills': synergySkills,
    };
  }
}

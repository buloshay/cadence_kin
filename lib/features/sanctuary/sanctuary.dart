/// Cadence Kin 音律灵宠庇护所特性统一导出入口。
///
/// 职责：集中暴露灵宠领域模型、可撤销命令、庇护所控制器、四声部舞台组件、厨房/天赋/遗物/进化抽屉以及 Riverpod 状态装配 Provider。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/core.dart';
import '../../sensory_engine/sensory_engine.dart';
import 'domain/sanctuary_controller.dart';
import 'domain/sanctuary_models.dart';

export 'domain/sanctuary_commands.dart';
export 'domain/sanctuary_controller.dart';
export 'domain/sanctuary_models.dart';
export 'presentation/sanctuary_screen.dart';
export 'presentation/sanctuary_sheets.dart';
export 'presentation/sanctuary_stage_widget.dart';

/// 音律灵宠庇护所特性层元数据描述符。
///
/// 【职责说明】集中声明庇护所模块版本、持久化存储键、灵宠种族数量、料理数、天赋节点总数及元素遗物总数，供启动自检与架构审计使用。
/// 【设计模式】外观模式（Facade）聚合导出入口与不可变特性清单描述符。
/// 【设计原则】单一职责原则（SRP）与迪米特法则（LoD），上层路由或编排器只需导入 `sanctuary.dart` 即可获得完整庇护所能力。
class SanctuaryFeatureManifest {
  /// 私有构造器，禁止外部实例化纯静态特性清单类。
  const SanctuaryFeatureManifest._();

  /// 庇护所模块语义化版本号。
  static const String featureVersion = '1.0.0';

  /// 庇护所存档写入 `ILocalVault` 的稳定键名。
  static const String vaultKey = SanctuaryState.vaultStorageKey;

  /// 庇护所默认合奏 SMF Type-1 曲目资源路径。
  static const String defaultEnsembleMidi =
      SanctuaryController.defaultEnsembleMidiAsset;

  /// 庇护所容纳的核心音律灵宠总数。
  static const int companionCount = 4;

  /// 料理厨房支持的烘焙点心种类数。
  static const int treatCount = 6;

  /// 全灵宠分支天赋节点总数（4 宠 × 6 节点）。
  static const int totalTraitNodes = 24;

  /// 元素遗物熔炉总遗物数（4 元素套装 × 4 枚）。
  static const int totalElementalRelics = 16;

  /// 生成用于启动诊断的结构化元数据摘要映射。
  static Map<String, Object> describe() {
    return <String, Object>{
      'feature': 'sanctuary',
      'version': featureVersion,
      'vaultKey': vaultKey,
      'defaultEnsembleMidi': defaultEnsembleMidi,
      'companionCount': companionCount,
      'treatCount': treatCount,
      'totalTraitNodes': totalTraitNodes,
      'totalElementalRelics': totalElementalRelics,
    };
  }
}

/// 内部 Riverpod 依赖装配工厂，统一构造庇护所控制器与派生战斗加成快照。
class _SanctuaryProviderWiring {
  /// 私有构造器，禁止外部实例化内部装配工厂。
  const _SanctuaryProviderWiring._();

  /// 构建并绑定庇护所核心领域控制器，自动联动 `audioLatencyProfileProvider` 触觉开关。
  static SanctuaryController buildController(Ref ref) {
    final ILocalVault vault = ref.watch(localVaultProvider);
    final IDomainEventBus eventBus = ref.watch(domainEventBusProvider);
    final CommandHistoryStack commandHistory =
        ref.watch(commandHistoryProvider);
    final MidiPlaybackController playbackController = ref.watch(
      midiPlaybackControllerProvider,
    );
    final INativeSensoryBridge sensoryBridge = ref.watch(
      nativeSensoryBridgeProvider,
    );

    return SanctuaryController(
      vault: vault,
      eventBus: eventBus,
      commandHistory: commandHistory,
      playbackController: playbackController,
      sensoryBridge: sensoryBridge,
      readLatencyProfile: () => ref.read(audioLatencyProfileProvider),
    );
  }

  /// 构建当前聚焦出战灵宠的战斗与套装共鸣加成快照。
  static SanctuaryCombatBonus buildCombatBonus(Ref ref) {
    final SanctuaryState sanctuaryState =
        ref.watch(sanctuaryControllerProvider);
    return sanctuaryState.computeCombatBonus();
  }
}

/// 提供庇护所核心领域控制器与不可变聚合根状态的 Riverpod Provider。
final StateNotifierProvider<SanctuaryController, SanctuaryState>
    sanctuaryControllerProvider =
    StateNotifierProvider<SanctuaryController, SanctuaryState>(
  _SanctuaryProviderWiring.buildController,
);

/// 提供当前聚焦出战灵宠实时战斗与套装共鸣加成的派生只读 Provider。
final Provider<SanctuaryCombatBonus> sanctuaryCombatBonusProvider =
    Provider<SanctuaryCombatBonus>(
  _SanctuaryProviderWiring.buildCombatBonus,
);

/// Cadence Kin 个人档案、18 项全球成就、全球合规内购与圣殿设置模块统一导出入口。
library;

import '../../sensory_engine/sensory_engine.dart';
import 'domain/profile_store_models.dart';

export 'domain/profile_store_controller.dart';
export 'domain/profile_store_models.dart';
export 'presentation/achievements_ledger_tab.dart';
export 'presentation/conservatory_settings_tab.dart';
export 'presentation/store_catalog_tab.dart';
export 'presentation/vault_store_screen.dart';

/// 个人档案、全球内购商店与无障碍合规设置特性模块元数据清单。
///
/// 【职责说明】集中声明 Wave 4C 档案与商店特性的版本号、18 项全球成就数量、4 项跨端商品目录、
/// 本地持久化键名与子页签标识，供启动诊断与跨模块集成校验读取。
/// 【设计模式】外观模式（Facade）聚合导出入口与只读元数据常量描述符。
/// 【设计原则】单一职责原则（SRP）与迪米特法则（LoD），外部只需导入 `profile_store.dart` 即可访问本特性全部公开契约。
class ProfileStoreFeatureManifest {
  /// 私有构造器，防止外部实例化纯静态特性清单类。
  const ProfileStoreFeatureManifest._();

  /// 档案与商店特性模块稳定英文名称。
  static const String featureId = 'profile_store';

  /// 特性模块语义化版本号。
  static const String featureVersion = '1.0.0';

  /// 全球发行区域合规声明摘要（不含中国大陆市场）。
  static const String distributionScope =
      'Global App Store & Google Play (Excl. Mainland China)';

  /// 顶部分段页签英文名称列表。
  static const List<String> sections = <String>[
    'Store',
    'Achievements',
    'Settings',
  ];

  /// 官方内置全球成就总数量。
  static int get totalAchievements => AchievementCatalog.definitions.length;

  /// 官方内置全球内购商品总数量。
  static int get totalStoreProducts =>
      BillingProductCatalog.allProductIds.length;

  /// 生成用于启动自检与诊断面板的结构化特性摘要映射。
  static Map<String, Object> describe() {
    return <String, Object>{
      'feature': featureId,
      'version': featureVersion,
      'distributionScope': distributionScope,
      'sections': sections,
      'totalAchievements': totalAchievements,
      'totalStoreProducts': totalStoreProducts,
      'vaultStorageKey': VaultEntitlementState.vaultStorageKey,
      'settingsStorageKey': VaultEntitlementState.settingsStorageKey,
    };
  }
}

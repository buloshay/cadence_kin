/// Cadence Kin 四幕星图战役、战前变速练习室与无尽安可特性统一导出入口。
///
/// 职责：集中暴露 20 首真实 MIDI 战役领域模型、零双算套装桥接控制器、四幕星图主界面、无尽安可竞技场及全局 Riverpod Provider。
library;

import '../../core/core.dart';
import 'domain/campaign_models.dart';

export 'domain/campaign_controller.dart';
export 'domain/campaign_models.dart';
export 'presentation/campaign_atlas_screen.dart';
export 'presentation/campaign_tempo_lab_control.dart';
export 'presentation/encore_hub_screen.dart';

/// 四幕星图战役与无尽安可特性层元数据描述符。
///
/// 【职责说明】集中声明战役模块版本、持久化存储键、幕次总数、20 首真实 MIDI 关卡总数、满星上限及练习倍速区间，供启动诊断与架构审计读取。
/// 【设计模式】外观模式（Facade）聚合导出入口与不可变特性清单描述符。
/// 【设计原则】单一职责原则（SRP）与迪米特法则（LoD），上层壳层仅需导入 `campaign.dart` 即可接入完整星图与安可能力。
class CampaignFeatureManifest {
  /// 私有构造器，禁止外部实例化纯静态特性清单类。
  const CampaignFeatureManifest._();

  /// 战役模块语义化版本号。
  static const String featureVersion = '1.0.0';

  /// 战役存档持久化至 `ILocalVault` 的稳定键名。
  static const String vaultKey = CampaignState.vaultStorageKey;

  /// 四幕星图章节总数。
  static const int actCount = 4;

  /// 打包 SMF Type-1 真实 MIDI 战役关卡总数。
  static const int stageCount = 20;

  /// 战役星图可收集的最大总星数（20 关 × 3 星）。
  static const int maxTotalStars = CampaignCatalog.totalPossibleStars;

  /// 战前练习室支持的最低放慢曲速倍率。
  static const double minPracticeTempo = AudioLatencyProfile.minTempoScale;

  /// 战前练习室支持的最高加速曲速倍率。
  static const double maxPracticeTempo = AudioLatencyProfile.maxTempoScale;

  /// 含非 4/4 特殊拍号（3/4、6/8、5/4）的代表关卡 ID 只读清单。
  static const List<String> oddMeterStageIds = <String>[
    '07_copper_waltz',
    '12_abyssal_tide',
    '17_eclipse_bolero',
  ];

  /// 四大幕末首领决战关卡 ID 只读清单。
  static const List<String> bossStageIds = <String>[
    '05_boss_briar_metronome',
    '10_boss_clockwork_bell',
    '15_boss_leviathan_organ',
    '20_boss_silent_maestro',
  ];

  /// 生成用于启动自检与诊断日志的结构化特性元数据映射。
  static Map<String, Object> describe() {
    return <String, Object>{
      'feature': 'campaign',
      'version': featureVersion,
      'vaultKey': vaultKey,
      'actCount': actCount,
      'stageCount': stageCount,
      'maxTotalStars': maxTotalStars,
      'minPracticeTempo': minPracticeTempo,
      'maxPracticeTempo': maxPracticeTempo,
      'oddMeterStageIds': oddMeterStageIds,
      'bossStageIds': bossStageIds,
    };
  }
}

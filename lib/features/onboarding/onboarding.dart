/// Cadence Kin 四层渐进新手引导、声画延迟校准实验室与战术图鉴统一导出入口。
///
/// 职责：集中暴露引导阶段与试炼模型、七阶段有限状态机、引导与延迟校准控制器、孵蛋唤醒屏、四段可玩试炼流、延迟校准实验室、图鉴面板及全流程编排视图。
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'domain/onboarding_controller.dart';
import 'domain/onboarding_models.dart';
import 'presentation/awakening_screen.dart';
import 'presentation/calibration_lab_screen.dart';
import 'presentation/guided_trial_flow_screen.dart';

export 'domain/onboarding_controller.dart';
export 'domain/onboarding_models.dart';
export 'domain/onboarding_state_machine.dart';
export 'presentation/awakening_screen.dart';
export 'presentation/calibration_lab_screen.dart';
export 'presentation/field_codex_sheet.dart';
export 'presentation/guided_trial_flow_screen.dart';

/// 四层渐进新手引导与延迟校准特性模块元数据清单描述符。
///
/// 【职责说明】集中声明引导模块版本号、持久化仓库键名、可玩试炼曲目数、校准采样数与图鉴词条总数，供启动自检与架构审计读取。
/// 【设计模式】外观模式（Facade）聚合导出入口与不可变特性清单描述符。
/// 【设计原则】单一职责原则（SRP）与迪米特法则（LoD），外部路由只需导入 `onboarding.dart` 即可消费完整引导与校准能力。
class OnboardingFeatureManifest {
  /// 私有构造器，禁止外部实例化纯静态特性元数据清单。
  const OnboardingFeatureManifest._();

  /// 新手引导特性层语义化版本号。
  static const String featureVersion = '1.0.0';

  /// 写入 `ILocalVault` 的稳定存档键名。
  static const String vaultKey = OnboardingState.vaultStorageKey;

  /// 零表单唤醒仪式所需心跳点击数。
  static const int awakeningTapTarget = OnboardingState.requiredAwakeningTaps;

  /// 渐进可玩微试炼总数（`00a` 到 `00d`）。
  static const int guidedTrialCount = 4;

  /// 声画延迟校准标准采样拍点数。
  static const int calibrationTapCount =
      OnboardingState.targetCalibrationSamples;

  /// 战术与养成图鉴内置英文主题词条总数。
  static const int codexEntryCount = 6;

  /// 生成用于启动诊断与架构自检的结构化模块摘要映射。
  static Map<String, Object> describe() {
    return <String, Object>{
      'feature': 'onboarding',
      'version': featureVersion,
      'vaultKey': vaultKey,
      'awakeningTapTarget': awakeningTapTarget,
      'guidedTrialCount': guidedTrialCount,
      'calibrationTapCount': calibrationTapCount,
      'codexEntryCount': codexEntryCount,
    };
  }
}

/// 四层渐进新手引导全流程路由编排宿主组件。
///
/// 【职责说明】根据 `OnboardingState.stage` 自动在 `AwakeningScreen`、`GuidedTrialFlowScreen`、`CalibrationLabScreen` 与完成态回调之间无缝切换。
/// 【设计模式】状态驱动视图路由器（State-Driven View Switcher）。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），使顶层应用外壳能够一键挂载整套渐进引导流程。
class OnboardingFlowScreen extends ConsumerWidget {
  /// 创建新手引导全流程编排宿主组件。
  const OnboardingFlowScreen({
    this.enableLiveTicker,
    this.autoAdvanceTrials = true,
    this.onFinished,
    super.key,
  });

  /// 是否启用内部实时动画与物理 Ticker。
  final bool? enableLiveTicker;

  /// 单场微试炼达成目标后是否自动无缝推进至下一试炼。
  final bool autoAdvanceTrials;

  /// 引导全部完成或玩家点击跳过进入主界面时的回调。
  final VoidCallback? onFinished;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final OnboardingState state = ref.watch(onboardingControllerProvider);
    final OnboardingController controller =
        ref.read(onboardingControllerProvider.notifier);

    if (state.stage == OnboardingStageId.awakening) {
      return AwakeningScreen(
        controller: controller,
        enableLiveTicker: enableLiveTicker,
        onSkipped: onFinished,
      );
    }

    if (state.stage.isGuidedTrial) {
      return GuidedTrialFlowScreen(
        controller: controller,
        enableLiveTicker: enableLiveTicker,
        autoAdvanceOnGoal: autoAdvanceTrials,
        onSkipped: onFinished,
      );
    }

    return CalibrationLabScreen(
      controller: controller,
      enableLiveTicker: enableLiveTicker,
      onComplete: onFinished,
      onSkip: onFinished,
    );
  }
}

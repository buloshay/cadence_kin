import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/core.dart';
import 'sensory_engine/sensory_engine.dart';

/// 应用冷启动持久化与依赖注入引导加载器。
///
/// 【职责说明】初始化 Flutter Widgets 绑定、打开本地 `SharedPrefsLocalVault`、注册 `ServiceLocator` 核心单例，并以零 Material 的 `ProviderScope` 启动 `CadenceKinApp`。
/// 【设计模式】组合根启动器（Composition Root Bootstrapper）。
/// 【设计原则】单一职责原则（SRP）与依赖倒置原则（DIP），将平台插件与存储实现集中在入口边缘注入。
class CadenceBootstrapRunner {
  /// 私有构造器，禁止外部实例化静态启动器。
  const CadenceBootstrapRunner._();

  /// 解析调试模式下通过编译参数、环境变量或原生启动通道传入的确定性预览路由（发布模式下恒返回空值）。
  static Future<CadenceCaptureRoute?> resolveDebugCaptureRoute() async {
    if (!kDebugMode) {
      return null;
    }
    const String defineRoute = String.fromEnvironment('CADENCE_CAPTURE_ROUTE');
    final CadenceCaptureRoute? fromDefine =
        CadenceCaptureRoute.tryParse(defineRoute);
    if (fromDefine != null) {
      return fromDefine;
    }
    try {
      final CadenceCaptureRoute? fromEnv = CadenceCaptureRoute.tryParse(
        Platform.environment['CADENCE_CAPTURE_ROUTE'],
      );
      if (fromEnv != null) {
        return fromEnv;
      }
    } catch (_) {
      // 部分受限宿主机环境读取环境变量时可能抛出异常，安全降级至原生通道查询。
    }
    try {
      final String? fromNative = await const MethodChannel(
        'com.cadencekin.app/sensory',
      ).invokeMethod<String>('getLaunchCaptureRoute').timeout(
            const Duration(milliseconds: 300),
          );
      return CadenceCaptureRoute.tryParse(fromNative);
    } catch (_) {
      return null;
    }
  }

  /// 解析当前宿主环境下应注入的内购账单桥接实例（仅在调试预览商店路由时使用模拟目录，其余全部绑定原生通道）。
  static INativeBillingBridge resolveBillingBridge({
    CadenceCaptureRoute? captureRoute,
  }) {
    if (kDebugMode) {
      CadenceCaptureRoute? effectiveRoute = captureRoute;
      if (effectiveRoute == null) {
        try {
          effectiveRoute = CadenceCaptureRoute.tryParse(
            Platform.environment['CADENCE_CAPTURE_ROUTE'],
          );
        } catch (_) {
          effectiveRoute = null;
        }
      }
      if (effectiveRoute == CadenceCaptureRoute.vaultStoreSettings) {
        return SimulatedBillingBridge();
      }
    }
    return MethodChannelBillingBridge();
  }

  /// 执行完整异步启动引导并挂载根组件树。
  static Future<void> run() async {
    WidgetsFlutterBinding.ensureInitialized();
    final ILocalVault vault = await SharedPrefsLocalVault.open();
    await ServiceLocator.instance.registerCoreServices(
      vault: vault,
      resetExisting: true,
    );

    final CadenceCaptureRoute? captureRoute = await resolveDebugCaptureRoute();
    final INativeSensoryBridge sensoryBridge = MethodChannelSensoryBridge();
    final INativeBillingBridge billingBridge = resolveBillingBridge(
      captureRoute: captureRoute,
    );

    runApp(
      ProviderScope(
        overrides: buildCadenceAppOverrides(
          vault: vault,
          sensoryBridge: sensoryBridge,
          billingBridge: billingBridge,
        ),
        child: CadenceKinApp(
          captureRouteOverride: captureRoute?.routeKey,
        ),
      ),
    );
  }
}

/// 应用启动主入口函数，委托 `CadenceBootstrapRunner` 完成零 Material 组合根装配。
Future<void> main() => CadenceBootstrapRunner.run();

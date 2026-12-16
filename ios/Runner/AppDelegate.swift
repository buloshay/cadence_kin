import Flutter
import UIKit

/// iOS 宿主应用主入口与 Flutter 3.50 隐式引擎生命周期委托。
///
/// 【职责说明】在 `didInitializeImplicitFlutterEngine` 阶段注册第三方自动生成插件及项目自研的
/// `CadenceSensoryPlugin`（音频合成与触觉引擎）与 `CadenceStoreKitPlugin`（StoreKit 2 内购引擎），
/// 并在应用激活、失活、退入后台与终止时统一恢复、暂停或释放原生音频图与触觉硬件资源。
/// 【设计模式】委托模式（Application & Implicit Engine Delegate）与外观生命周期编排。
/// 【设计原则】单一职责原则（SRP）与防御式资源释放，与 `SceneDelegate` 协同确保全生命周期闭环。
@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// 完成 `UIApplication` 启动初始化并交由 `FlutterAppDelegate` 托管窗口与场景。
  ///
  /// 【职责说明】转发应用启动生命周期钩子至 `FlutterAppDelegate` 基类。
  /// 【设计模式】模板方法模式（Template Method）。
  /// 【设计原则】里氏替换原则（LSP），保持 Flutter 3.50 标准场景委托启动链完整。
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// 在 Flutter 3.50 隐式引擎桥接初始化完成后注册全部自动插件与双端自研原生插件。
  ///
  /// 【职责说明】通过 `engineBridge.pluginRegistry` 注册生成插件、`CadenceSensoryPlugin` 与 `CadenceStoreKitPlugin`。
  /// 【设计模式】依赖注入与插件注册表模式（Plugin Registry）。
  /// 【设计原则】开闭原则（OCP），遵循 Flutter 3.50 `FlutterImplicitEngineDelegate` 标准扩展点挂载通道。
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    if let sensoryRegistrar = engineBridge.pluginRegistry.registrar(
      forPlugin: "CadenceSensoryPlugin"
    ) {
      CadenceSensoryPlugin.register(with: sensoryRegistrar)
    }

    if #available(iOS 15.0, *),
      let billingRegistrar = engineBridge.pluginRegistry.registrar(
        forPlugin: "CadenceStoreKitPlugin"
      )
    {
      CadenceStoreKitPlugin.register(with: billingRegistrar)
    }
  }

  /// 应用进入前台活跃状态时恢复实时音频与触觉引擎。
  ///
  /// 【职责说明】先调用父类 `applicationDidBecomeActive`，再唤醒 `CadenceSensoryPlugin` 共享硬件资源。
  /// 【设计模式】生命周期回调转发（Lifecycle Callback Forwarding）。
  /// 【设计原则】对称性原则，与 `applicationWillResignActive` 构成严格对称的恢复路径。
  override func applicationDidBecomeActive(_ application: UIApplication) {
    super.applicationDidBecomeActive(application)
    CadenceSensoryPlugin.resumeSharedResources()
  }

  /// 应用即将失去焦点（如来电、下拉控制中心或切换应用）时挂起实时音频与震动输出。
  ///
  /// 【职责说明】通知 `CadenceSensoryPlugin` 清空活跃声部并暂停音频图与触觉硬件。
  /// 【设计模式】观察者/生命周期回调转发（Lifecycle Callback Forwarding）。
  /// 【设计原则】最小资源占用原则，避免应用失活期间继续输出合成尾音。
  override func applicationWillResignActive(_ application: UIApplication) {
    CadenceSensoryPlugin.pauseSharedResources()
    super.applicationWillResignActive(application)
  }

  /// 应用退入后台时确保合成器声部清空并停止音频与触觉硬件会话。
  ///
  /// 【职责说明】在进入后台时二次确认挂起 `AVAudioEngine` 与 `CHHapticEngine`。
  /// 【设计模式】幂等状态挂起（Idempotent Suspend）。
  /// 【设计原则】防御式编程，杜绝后台音频会话占用导致系统强杀。
  override func applicationDidEnterBackground(_ application: UIApplication) {
    CadenceSensoryPlugin.pauseSharedResources()
    super.applicationDidEnterBackground(application)
  }

  /// 应用即将终止时彻底解绑音频节点、触觉引擎与 StoreKit 2 后台交易监听任务。
  ///
  /// 【职责说明】释放共享感官插件与 StoreKit 2 插件持有的全部原生硬件句柄及异步监听流。
  /// 【设计模式】确定性销毁模式（Deterministic Teardown）。
  /// 【设计原则】单一职责原则（SRP），集中保证进程退出前清理完毕。
  override func applicationWillTerminate(_ application: UIApplication) {
    CadenceSensoryPlugin.disposeSharedResources()
    if #available(iOS 15.0, *) {
      CadenceStoreKitPlugin.disposeSharedResources()
    }
    super.applicationWillTerminate(application)
  }
}

import Flutter
import UIKit

/// iOS 窗口场景生命周期委托，负责在 `UIApplicationSceneManifest` 模式下联动原生音频与触觉资源。
///
/// 【职责说明】继承 `FlutterSceneDelegate`，在场景进入活跃、即将失活、进入后台及即将回到前台四个关键阶段，
/// 精准转发 `CadenceSensoryPlugin` 的系统级资源挂起与唤醒指令。
/// 【设计模式】委托模式（Scene Lifecycle Delegate）与外观转发（Facade Forwarding）。
/// 【设计原则】单一职责原则（SRP）与零后台功耗原则，弥补 iOS 13+ Scene 架构下 `AppDelegate` 前后台钩子不触发的盲区。
class SceneDelegate: FlutterSceneDelegate {
  /// 场景即将失去焦点（如下拉通知中心、控制中心或来电弹窗）时挂起实时音频与触觉硬件。
  ///
  /// 【职责说明】先挂起原生多感官合成引擎，再交由 `FlutterSceneDelegate` 转发引擎失活事件。
  /// 【设计模式】模板方法扩展（Lifecycle Hook Override）。
  /// 【设计原则】防御式资源管理原则，失活瞬间停止发声与震动。
  override func sceneWillResignActive(_ scene: UIScene) {
    CadenceSensoryPlugin.pauseSharedResources()
    super.sceneWillResignActive(scene)
  }

  /// 场景彻底退入后台时幂等确认音频图与触觉引擎已停止。
  ///
  /// 【职责说明】二次确认 `CadenceSensoryPlugin` 处于后台挂起态，防止迟到回调唤醒音频硬件。
  /// 【设计模式】幂等状态挂起（Idempotent Suspend）。
  /// 【设计原则】零后台干扰原则，杜绝后台音频会话占用。
  override func sceneDidEnterBackground(_ scene: UIScene) {
    CadenceSensoryPlugin.pauseSharedResources()
    super.sceneDidEnterBackground(scene)
  }

  /// 场景即将从后台回到前台时预唤醒多感官硬件上下文。
  ///
  /// 【职责说明】调用父类恢复场景后通知 `CadenceSensoryPlugin` 解除后台封锁并按需预热引擎。
  /// 【设计模式】模板方法扩展（Lifecycle Hook Override）。
  /// 【设计原则】最小延迟恢复原则，消除切回游戏首拍发声冷启动感。
  override func sceneWillEnterForeground(_ scene: UIScene) {
    super.sceneWillEnterForeground(scene)
    CadenceSensoryPlugin.resumeSharedResources()
  }

  /// 场景进入前台可交互活跃态时确保音频图与触觉引擎已恢复就绪。
  ///
  /// 【职责说明】覆盖非退后台的短暂失活（如控制中心收起）恢复路径，唤醒多感官资源。
  /// 【设计模式】幂等状态恢复（Idempotent Resume）。
  /// 【设计原则】状态隔离原则，仅恢复系统级可用性，不覆盖业务层 `isMidiPaused` 暂停菜单状态。
  override func sceneDidBecomeActive(_ scene: UIScene) {
    super.sceneDidBecomeActive(scene)
    CadenceSensoryPlugin.resumeSharedResources()
  }
}

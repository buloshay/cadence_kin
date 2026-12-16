package com.cadencekin.app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * Android 宿主主界面与原生多感官、内购插件生命周期控制器。
 *
 * 【职责说明】继承 `FlutterActivity`，在 `configureFlutterEngine` 阶段幂等挂载或取回已注册的
 * `CadenceSensoryPlugin` 与 `CadenceBillingPlugin` 实例，并在 `onPause`、`onResume`、`onDestroy`
 * 生命周期联动调用 `pauseFromLifecycle()`、`resumeFromLifecycle()` 与 `onHostDestroyed()` / `dispose()`。
 * 【设计模式】模板方法模式（Activity Lifecycle Template Method）与插件装配根（Composition Root）。
 * 【设计原则】单一职责原则（SRP）与实例一致性原则，即使复用已缓存 `FlutterEngine` 也能精准绑定最新插件引用。
 */
class MainActivity : FlutterActivity() {

    private var sensoryPlugin: CadenceSensoryPlugin? = null
    private var billingPlugin: CadenceBillingPlugin? = null

    /**
     * 配置 Flutter 引擎并幂等挂载（或从注册表取回）自研感官合成插件与 Play Billing 7 内购插件。
     *
     * 【职责说明】检查 `flutterEngine.plugins.has(...)`：若已存在则通过 `plugins.get(...)` 取出已有实例重新绑定，
     * 否则新建并注册，保证 `sensoryPlugin` 与 `billingPlugin` 字段始终非空且指向引擎内活跃实例。
     * 【设计模式】插件注册表装配与查找（Plugin Registry Lookup & Assembly）。
     * 【设计原则】幂等性与引用一致性原则，消除 Activity 重建或引擎复用后生命周期回调丢失问题。
     */
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        if (flutterEngine.plugins.has(CadenceSensoryPlugin::class.java)) {
            sensoryPlugin =
                flutterEngine.plugins.get(CadenceSensoryPlugin::class.java) as? CadenceSensoryPlugin
        } else {
            val sensory = CadenceSensoryPlugin()
            sensoryPlugin = sensory
            flutterEngine.plugins.add(sensory)
        }

        if (flutterEngine.plugins.has(CadenceBillingPlugin::class.java)) {
            val existingBilling =
                flutterEngine.plugins.get(CadenceBillingPlugin::class.java) as? CadenceBillingPlugin
            billingPlugin = existingBilling
            existingBilling?.updateHostActivity(this)
        } else {
            val billing = CadenceBillingPlugin(initialActivity = this)
            billingPlugin = billing
            flutterEngine.plugins.add(billing)
        }
    }

    /**
     * 宿主进入前台交互态时更新内购弹窗 `Activity` 引用并调用系统级音频唤醒 `resumeFromLifecycle()`。
     *
     * 【职责说明】将当前活跃 `MainActivity` 同步给账单插件，并在不破坏业务层 `isMidiPaused` 的前提下恢复多感官引擎。
     * 【设计模式】生命周期联动恢复（Lifecycle Resume Hook）。
     * 【设计原则】状态隔离原则，系统回前台与游戏内暂停菜单互不覆盖。
     */
    override fun onResume() {
        super.onResume()
        billingPlugin?.updateHostActivity(this)
        sensoryPlugin?.resumeFromLifecycle()
    }

    /**
     * 宿主退入后台或失去焦点时立即调用 `pauseFromLifecycle()` 挂起音频线程、震动与音轨缓冲。
     *
     * 【职责说明】设置系统后台封锁位，清空活跃声部并暂停 `AudioTrack` 与 `Vibrator`。
     * 【设计模式】生命周期联动挂起（Lifecycle Pause Hook）。
     * 【设计原则】零后台干扰原则，切后台瞬间静音并阻止迟到异步 MIDI 音符复活引擎。
     */
    override fun onPause() {
        sensoryPlugin?.pauseFromLifecycle()
        super.onPause()
    }

    /**
     * 宿主销毁时通知内购插件结算挂起弹窗，并在正常退出时彻底回收后台音频线程与账单连接。
     *
     * 【职责说明】始终调用 `onHostDestroyed(this)` 释放旧 `Activity` 与未决购买回调；若 `isFinishing` 则执行完整 `dispose()`，
     * 否则（如配置旋转重建）执行 `pauseFromLifecycle()` 保留共享引擎插件可恢复性。
     * 【设计模式】确定性资源销毁（Deterministic Teardown）。
     * 【设计原则】防御式资源管理原则，兼顾彻底退出零泄漏与屏幕旋转不断连。
     */
    override fun onDestroy() {
        billingPlugin?.onHostDestroyed(this)
        if (isFinishing) {
            billingPlugin?.dispose()
            sensoryPlugin?.dispose()
        } else {
            sensoryPlugin?.pauseFromLifecycle()
        }
        billingPlugin = null
        sensoryPlugin = null
        super.onDestroy()
    }
}

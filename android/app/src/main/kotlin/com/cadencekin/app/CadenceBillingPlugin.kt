package com.cadencekin.app

import android.app.Activity
import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import com.android.billingclient.api.AcknowledgePurchaseParams
import com.android.billingclient.api.BillingClient
import com.android.billingclient.api.BillingClientStateListener
import com.android.billingclient.api.BillingFlowParams
import com.android.billingclient.api.BillingResult
import com.android.billingclient.api.ConsumeParams
import com.android.billingclient.api.PendingPurchasesParams
import com.android.billingclient.api.ProductDetails
import com.android.billingclient.api.Purchase
import com.android.billingclient.api.PurchasesUpdatedListener
import com.android.billingclient.api.QueryProductDetailsParams
import com.android.billingclient.api.QueryPurchasesParams
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean

/**
 * 基于 Google Play Billing 7 的全球合规应用内购买与权益恢复插件。
 *
 * 【职责说明】监听 `com.cadencekin.app/billing` 方法通道，封装 `BillingClient` 带代数超时自愈的异步重连、
 * `QueryProductDetailsParams` 商品详情拉取、前台实时 `Activity` 校验与 `launchBillingFlow` 支付拉起、
 * `PurchasesUpdatedListener` 严格 SKU 匹配回调、60 秒挂起防卡死保护、消耗品安全延迟消耗及无 Play 服务回退。
 * 【设计模式】桥接模式（Bridge Pattern）Android 账单实现端 + 防腐层（Anti-Corruption Layer）。
 * 【设计原则】单一职责原则（SRP）、严格 SKU 一致性与至少一次交付原则：绝不回退匹配无关商品，
 * 绝不在未确认/未消耗或服务掉线时伪造 `"purchased"`，且绝不在无 Dart 认领时盲目消耗消耗品。
 */
class CadenceBillingPlugin(
    initialActivity: Activity? = null
) : FlutterPlugin, MethodCallHandler, ActivityAware, PurchasesUpdatedListener {

    companion object {
        /** 与 Dart 层 `MethodChannelBillingBridge` 严格对齐的账单方法通道名称。 */
        const val CHANNEL_NAME: String = "com.cadencekin.app/billing"

        /** Play Billing 服务连接最大等待毫秒数，超时自动复位 `isConnecting` 防止死锁。 */
        private const val CONNECT_TIMEOUT_MS: Long = 3500L

        /** 单次购买弹窗挂起最大等待毫秒数（60 秒），防止异常退出导致后续购买永久阻塞。 */
        private const val PURCHASE_FLOW_TIMEOUT_MS: Long = 60_000L

        /** 官方四个全球标准商品有序列表。 */
        private val DEFAULT_PRODUCT_IDS: List<String> = listOf(
            "com.cadencekin.app.founder_pass",
            "com.cadencekin.app.astral_melody_pack",
            "com.cadencekin.app.shards_pouch",
            "com.cadencekin.app.shards_vault"
        )

        /** 判断指定商品 ID 是否为可重复购买的消耗品。 */
        private fun isCatalogConsumable(productId: String): Boolean {
            return productId == "com.cadencekin.app.shards_pouch" ||
                productId == "com.cadencekin.app.shards_vault"
        }
    }

    /** 无 Play 商店连接时的官方英文回退商品规格。 */
    private data class FallbackProductSpec(
        val id: String,
        val title: String,
        val description: String,
        val priceDisplay: String,
        val rawPrice: Double,
        val currencyCode: String,
        val isConsumable: Boolean
    )

    private val fallbackCatalog: Map<String, FallbackProductSpec> = mapOf(
        "com.cadencekin.app.founder_pass" to FallbackProductSpec(
            id = "com.cadencekin.app.founder_pass",
            title = "Founder Sanctuary Pass",
            description = "Unlocks radiant conservatory crest and golden tuner skin.",
            priceDisplay = "$4.99",
            rawPrice = 4.99,
            currencyCode = "USD",
            isConsumable = false
        ),
        "com.cadencekin.app.astral_melody_pack" to FallbackProductSpec(
            id = "com.cadencekin.app.astral_melody_pack",
            title = "Astral Melody Encore Pack",
            description = "Unlocks bonus celestial ensemble arrangements and aura.",
            priceDisplay = "$2.99",
            rawPrice = 2.99,
            currencyCode = "USD",
            isConsumable = false
        ),
        "com.cadencekin.app.shards_pouch" to FallbackProductSpec(
            id = "com.cadencekin.app.shards_pouch",
            title = "Resonance Shards Pouch",
            description = "Grants 250 Resonance Shards for sanctuary treats.",
            priceDisplay = "$0.99",
            rawPrice = 0.99,
            currencyCode = "USD",
            isConsumable = true
        ),
        "com.cadencekin.app.shards_vault" to FallbackProductSpec(
            id = "com.cadencekin.app.shards_vault",
            title = "Resonance Shards Vault",
            description = "Grants 1200 Resonance Shards for sanctuary treats.",
            priceDisplay = "$6.99",
            rawPrice = 6.99,
            currencyCode = "USD",
            isConsumable = true
        )
    )

    /** 挂起等待系统支付弹窗返回的单次购买请求上下文（含超时取消句柄与幂等原子标记）。 */
    private class PendingPurchaseCall(
        val productId: String,
        val result: Result,
        val completed: AtomicBoolean = AtomicBoolean(false),
        @Volatile var timeoutRunnable: Runnable? = null
    )

    private val mainHandler = Handler(Looper.getMainLooper())
    private val cachedDetails = ConcurrentHashMap<String, ProductDetails>()
    private val connectionWaiters = ArrayList<(Boolean) -> Unit>()
    private val stateLock = Any()

    private var applicationContext: Context? = null

    @Volatile
    private var currentActivity: Activity? = initialActivity

    private var methodChannel: MethodChannel? = null
    private var billingClient: BillingClient? = null
    private var isConnecting: Boolean = false
    private var connectionAttemptId: Long = 0L
    private var activePurchaseCall: PendingPurchaseCall? = null

    /**
     * 显式更新当前宿主 `Activity` 引用（兼容 `MainActivity` 直接注册与 `ActivityAware` 双路径）。
     *
     * 【职责说明】记录拉起 Google Play 支付弹窗所需的最新有效前台 `Activity`。
     * 【设计模式】宿主上下文注入（Host Context Injection）。
     * 【设计原则】最小耦合原则，支持随时更新或置空防止旧 Activity 泄漏。
     */
    fun updateHostActivity(activity: Activity?) {
        currentActivity = activity
    }

    /**
     * 在宿主 `Activity` 销毁时清理窗口引用并安全结算任何未决购买请求（供 `MainActivity.onDestroy` 调用）。
     *
     * 【职责说明】若销毁的是当前绑定的 `Activity`，置空引用并以 `unavailable` 释放 `activePurchaseCall`。
     * 【设计模式】故障安全清理钩子（Fail-Safe Host Teardown Hook）。
     * 【设计原则】防永久阻塞原则，避免支付弹窗随宿主销毁后遗留僵尸 `activePurchaseCall`。
     */
    fun onHostDestroyed(destroyedActivity: Activity? = null) {
        if (destroyedActivity == null || currentActivity === destroyedActivity) {
            currentActivity = null
        }
        val pendingToCancel: PendingPurchaseCall?
        synchronized(stateLock) {
            pendingToCancel = activePurchaseCall
            activePurchaseCall = null
        }
        if (pendingToCancel != null) {
            completePendingPurchase(
                pendingToCancel,
                buildOutcomeMap(
                    status = "unavailable",
                    productId = pendingToCancel.productId,
                    transactionId = null,
                    message = "Host Activity was destroyed before Google Play purchase completed.",
                    isSuccess = false
                )
            )
        }
    }

    /**
     * 挂载 Flutter 引擎并初始化 `com.cadencekin.app/billing` 方法通道与 `BillingClient`。
     *
     * 【职责说明】创建启用一次性商品待处理交易（Play Billing 7 `PendingPurchasesParams`）的客户端实例。
     * 【设计模式】插件生命周期钩子（Plugin Lifecycle Hook）。
     * 【设计原则】防御式初始化，创建失败不阻塞应用主流程启动。
     */
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        applicationContext = binding.applicationContext
        val channel = MethodChannel(binding.binaryMessenger, CHANNEL_NAME)
        channel.setMethodCallHandler(this)
        methodChannel = channel
        ensureBillingClientCreated()
    }

    /**
     * 从 Flutter 引擎解绑通道并关闭 `BillingClient` 连接。
     *
     * 【职责说明】清理通道监听器并释放底层 Play 服务 AIDL 绑定。
     * 【设计模式】确定性资源释放模式（Deterministic Disposal）。
     * 【设计原则】单一职责原则（SRP），避免 ServiceConnection 泄漏警告。
     */
    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        dispose()
        applicationContext = null
    }

    /**
     * 绑定前台宿主 `Activity`（由 Flutter `ActivityAware` 生命周期自动回调）。
     *
     * 【职责说明】记录当前活跃的 `Activity` 实例以支持 `BillingClient.launchBillingFlow` 弹窗拉起。
     * 【设计模式】生命周期感知绑定（Activity-Aware Binding）。
     * 【设计原则】接口隔离原则（ISP），仅按需感知宿主窗口引用。
     */
    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        currentActivity = binding.activity
    }

    /**
     * 屏幕旋转或配置变更导致 `Activity` 临时解绑时清空旧引用并安全收尾挂起弹窗。
     *
     * 【职责说明】置空即将重建的旧 `Activity` 引用并释放未决 `activePurchaseCall`。
     * 【设计模式】生命周期感知解绑（Config-Change Detach）。
     * 【设计原则】防御式内存安全原则，绝不持有失效的窗口句柄。
     */
    override fun onDetachedFromActivityForConfigChanges() {
        onHostDestroyed(currentActivity)
    }

    /**
     * 配置变更完成后重新绑定新 `Activity` 实例。
     *
     * 【职责说明】恢复有效的宿主 `Activity` 引用，保证横竖屏切换后仍可正常拉起支付面板。
     * 【设计模式】生命周期感知重连（Config-Change Reattach）。
     * 【设计原则】连续性原则，对上层 Dart 调用方透明恢复上下文。
     */
    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        currentActivity = binding.activity
    }

    /**
     * `Activity` 彻底分离时清空宿主引用并结算挂起购买状态。
     *
     * 【职责说明】断开与宿主 `Activity` 的强引用关联并清理未决购买槽位。
     * 【设计模式】确定性引用清理（Deterministic Reference Clearing）。
     * 【设计原则】最小生命周期耦合原则，杜绝 Activity 泄漏与状态锁死。
     */
    override fun onDetachedFromActivity() {
        onHostDestroyed(currentActivity)
    }

    /**
     * 释放 `BillingClient` 连接并安全结算所有尚未完成的连接与购买回调（供 `MainActivity.onDestroy` 调用）。
     *
     * 【职责说明】断开 Google Play Billing 服务，复位 `isConnecting` 并以 `unavailable` 收尾挂起请求。
     * 【设计模式】确定性销毁（Deterministic Teardown）。
     * 【设计原则】契约完整性原则，确保 Dart 侧 `Future` 绝不因宿主销毁而永久悬空。
     */
    fun dispose() {
        val pending: PendingPurchaseCall?
        val waitersSnapshot: List<(Boolean) -> Unit>
        synchronized(stateLock) {
            pending = activePurchaseCall
            activePurchaseCall = null
            waitersSnapshot = ArrayList(connectionWaiters)
            connectionWaiters.clear()
            isConnecting = false
            connectionAttemptId += 1L
        }

        for (waiter in waitersSnapshot) {
            mainHandler.post { waiter(false) }
        }

        if (pending != null) {
            completePendingPurchase(
                pending,
                buildOutcomeMap(
                    status = "unavailable",
                    productId = pending.productId,
                    transactionId = null,
                    message = "Billing session closed before purchase completed.",
                    isSuccess = false
                )
            )
        }

        cachedDetails.clear()
        try {
            billingClient?.endConnection()
        } catch (_: Throwable) {
        }
        billingClient = null
    }

    /**
     * 分发处理来自 Dart `MethodChannelBillingBridge` 的商品查询、单品购买与恢复购买请求。
     *
     * 【职责说明】解析通道调用参数并调度异步 Play Billing 7 流程。
     * 【设计模式】异步命令分发模式（Async Command Dispatcher）。
     * 【设计原则】防御式边界校验，任何异常均转换为结构化状态载荷。
     */
    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "queryProducts" -> {
                val args = call.arguments as? Map<*, *>
                val rawList = (args?.get("productIds") as? List<*>)
                    ?.mapNotNull { (it as? String)?.trim() }
                    ?.filter { it.isNotEmpty() }
                val requestedIds = if (!rawList.isNullOrEmpty()) rawList else DEFAULT_PRODUCT_IDS
                handleQueryProducts(requestedIds, result)
            }

            "purchaseProduct" -> {
                val productId = when (val raw = call.arguments) {
                    is Map<*, *> -> (raw["productId"] as? String)?.trim()
                    is String -> raw.trim()
                    else -> null
                }
                if (productId.isNullOrEmpty()) {
                    result.success(
                        buildOutcomeMap(
                            status = "error",
                            productId = null,
                            transactionId = null,
                            message = "Product identifier must not be empty.",
                            isSuccess = false
                        )
                    )
                    return
                }
                handlePurchaseProduct(productId, result)
            }

            "restorePurchases" -> {
                handleRestorePurchases(result)
            }

            else -> result.notImplemented()
        }
    }

    /**
     * 接收 Google Play 支付弹窗完成后的异步购买结果回调。
     *
     * 【职责说明】严格校验回调商品 ID 与当前挂起 `pending.productId` 精确匹配后执行确认或消耗；
     * 无挂起请求时仅对非消耗品自动 `acknowledgePurchase`，绝不盲目消耗消耗品。
     * 【设计模式】观察者回调监听器（Observer Listener）。
     * 【设计原则】严格 SKU 匹配与幂等交付原则，彻底杜绝跨商品错配消耗或后台吞单。
     */
    override fun onPurchasesUpdated(
        billingResult: BillingResult,
        purchases: MutableList<Purchase>?
    ) {
        val pending: PendingPurchaseCall?
        synchronized(stateLock) {
            pending = activePurchaseCall
            activePurchaseCall = null
        }

        if (pending == null) {
            // 无前端认领上下文时，仅可安全确认非消耗品；消耗品保留未消耗态等待 restorePurchases 认领交付
            if (billingResult.responseCode == BillingClient.BillingResponseCode.OK && purchases != null) {
                for (purchase in purchases) {
                    acknowledgeNonConsumableOnlySilently(purchase)
                }
            }
            return
        }

        when (billingResult.responseCode) {
            BillingClient.BillingResponseCode.OK -> {
                // 严格精确匹配请求的 pending.productId，绝不回退至 firstOrNull() 防止错误消耗无关商品
                val matched = purchases?.firstOrNull { it.products.contains(pending.productId) }
                if (matched == null) {
                    completePendingPurchase(
                        pending,
                        buildOutcomeMap(
                            status = "error",
                            productId = pending.productId,
                            transactionId = null,
                            message = "Google Play purchase callback did not match requested product ${pending.productId}.",
                            isSuccess = false
                        )
                    )
                    return
                }
                finalizeVerifiedPurchase(pending, matched)
            }

            BillingClient.BillingResponseCode.USER_CANCELED -> {
                completePendingPurchase(
                    pending,
                    buildOutcomeMap(
                        status = "cancelled",
                        productId = pending.productId,
                        transactionId = null,
                        message = "Purchase cancelled by user.",
                        isSuccess = false
                    )
                )
            }

            BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED -> {
                completePendingPurchase(
                    pending,
                    buildOutcomeMap(
                        status = "restored",
                        productId = pending.productId,
                        transactionId = null,
                        message = "Item is already owned on this Google Play account.",
                        isSuccess = true
                    )
                )
            }

            else -> {
                val status = mapBillingErrorCodeToStatus(billingResult.responseCode)
                val debugMsg = billingResult.debugMessage.ifBlank {
                    "Google Play billing failed (code ${billingResult.responseCode})."
                }
                completePendingPurchase(
                    pending,
                    buildOutcomeMap(
                        status = status,
                        productId = pending.productId,
                        transactionId = null,
                        message = debugMsg,
                        isSuccess = false
                    )
                )
            }
        }
    }

    // MARK: - 连接与业务流程实现

    private fun resolveValidForegroundActivity(): Activity? {
        val act = currentActivity ?: return null
        if (act.isFinishing) {
            return null
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.JELLY_BEAN_MR1 && act.isDestroyed) {
            return null
        }
        return act
    }

    private fun ensureBillingClientCreated(): BillingClient? {
        synchronized(stateLock) {
            val existing = billingClient
            if (existing != null) {
                return existing
            }
            val ctx = applicationContext ?: currentActivity?.applicationContext ?: return null
            return try {
                val pendingParams = PendingPurchasesParams.newBuilder()
                    .enableOneTimeProducts()
                    .build()
                val created = BillingClient.newBuilder(ctx)
                    .setListener(this)
                    .enablePendingPurchases(pendingParams)
                    .build()
                billingClient = created
                created
            } catch (_: Throwable) {
                null
            }
        }
    }

    private fun withConnectedClient(callback: (BillingClient?) -> Unit) {
        val client = ensureBillingClientCreated()
        if (client == null) {
            mainHandler.post { callback(null) }
            return
        }
        if (client.isReady) {
            mainHandler.post { callback(client) }
            return
        }

        val resolved = AtomicBoolean(false)
        val safeResponder: (Boolean) -> Unit = { ready ->
            if (resolved.compareAndSet(false, true)) {
                val liveClient = synchronized(stateLock) { billingClient }
                mainHandler.post {
                    callback(if (ready && liveClient?.isReady == true) liveClient else null)
                }
            }
        }

        var shouldStartConnection = false
        val currentAttempt: Long
        synchronized(stateLock) {
            connectionWaiters.add(safeResponder)
            if (!isConnecting) {
                isConnecting = true
                connectionAttemptId += 1L
                shouldStartConnection = true
            }
            currentAttempt = connectionAttemptId
        }

        // 超时自愈保底：在 stateLock 下复位 isConnecting = false 并清空挂起等待队列，绝不让后续请求卡死
        mainHandler.postDelayed({
            var timedOutWaiters: List<(Boolean) -> Unit> = emptyList()
            synchronized(stateLock) {
                if (isConnecting && connectionAttemptId == currentAttempt && !client.isReady) {
                    isConnecting = false
                    timedOutWaiters = ArrayList(connectionWaiters)
                    connectionWaiters.clear()
                } else {
                    connectionWaiters.remove(safeResponder)
                }
            }
            if (timedOutWaiters.isNotEmpty()) {
                for (waiter in timedOutWaiters) {
                    waiter(false)
                }
            } else {
                safeResponder(false)
            }
        }, CONNECT_TIMEOUT_MS)

        if (shouldStartConnection) {
            try {
                client.startConnection(object : BillingClientStateListener {
                    override fun onBillingSetupFinished(billingResult: BillingResult) {
                        val ok = billingResult.responseCode == BillingClient.BillingResponseCode.OK
                        dispatchConnectionResult(currentAttempt, ok)
                    }

                    override fun onBillingServiceDisconnected() {
                        dispatchConnectionResult(currentAttempt, false)
                    }
                })
            } catch (_: Throwable) {
                dispatchConnectionResult(currentAttempt, false)
            }
        }
    }

    private fun dispatchConnectionResult(attemptId: Long, isReady: Boolean) {
        val waiters: List<(Boolean) -> Unit>
        synchronized(stateLock) {
            if (connectionAttemptId != attemptId) {
                return
            }
            isConnecting = false
            waiters = ArrayList(connectionWaiters)
            connectionWaiters.clear()
        }
        for (waiter in waiters) {
            waiter(isReady)
        }
    }

    private fun handleQueryProducts(productIds: List<String>, result: Result) {
        withConnectedClient { client ->
            if (client == null || !client.isReady) {
                result.success(buildFallbackProductList(productIds))
                return@withConnectedClient
            }

            try {
                val queryItems = productIds.map { id ->
                    QueryProductDetailsParams.Product.newBuilder()
                        .setProductId(id)
                        .setProductType(BillingClient.ProductType.INAPP)
                        .build()
                }
                val params = QueryProductDetailsParams.newBuilder()
                    .setProductList(queryItems)
                    .build()

                client.queryProductDetailsAsync(params) { billingResult, detailsList ->
                    val fetchedMap = HashMap<String, ProductDetails>()
                    if (billingResult.responseCode == BillingClient.BillingResponseCode.OK) {
                        for (detail in detailsList) {
                            cachedDetails[detail.productId] = detail
                            fetchedMap[detail.productId] = detail
                        }
                    }

                    val responseList = productIds.map { id ->
                        val live = fetchedMap[id]
                        if (live != null) {
                            serializeLiveProduct(live)
                        } else {
                            serializeFallbackProduct(id)
                        }
                    }
                    mainHandler.post { result.success(responseList) }
                }
            } catch (_: Throwable) {
                mainHandler.post { result.success(buildFallbackProductList(productIds)) }
            }
        }
    }

    private fun handlePurchaseProduct(productId: String, result: Result) {
        if (resolveValidForegroundActivity() == null) {
            result.success(
                buildOutcomeMap(
                    status = "unavailable",
                    productId = productId,
                    transactionId = null,
                    message = "Foreground Activity is unavailable for Google Play billing.",
                    isSuccess = false
                )
            )
            return
        }

        withConnectedClient { client ->
            if (client == null || !client.isReady) {
                result.success(
                    buildOutcomeMap(
                        status = "unavailable",
                        productId = productId,
                        transactionId = null,
                        message = "Google Play Billing service is unavailable on this device.",
                        isSuccess = false
                    )
                )
                return@withConnectedClient
            }

            val cached = cachedDetails[productId]
            if (cached != null) {
                launchBillingFlowForDetails(client, productId, cached, result)
                return@withConnectedClient
            }

            try {
                val queryProduct = QueryProductDetailsParams.Product.newBuilder()
                    .setProductId(productId)
                    .setProductType(BillingClient.ProductType.INAPP)
                    .build()
                val params = QueryProductDetailsParams.newBuilder()
                    .setProductList(listOf(queryProduct))
                    .build()

                client.queryProductDetailsAsync(params) { billingResult, detailsList ->
                    val fetched = detailsList.firstOrNull { it.productId == productId }
                    if (billingResult.responseCode != BillingClient.BillingResponseCode.OK || fetched == null) {
                        val status = if (billingResult.responseCode == BillingClient.BillingResponseCode.OK) {
                            "unavailable"
                        } else {
                            mapBillingErrorCodeToStatus(billingResult.responseCode)
                        }
                        mainHandler.post {
                            result.success(
                                buildOutcomeMap(
                                    status = status,
                                    productId = productId,
                                    transactionId = null,
                                    message = "Product is unavailable in Google Play Store.",
                                    isSuccess = false
                                )
                            )
                        }
                    } else {
                        cachedDetails[fetched.productId] = fetched
                        mainHandler.post {
                            launchBillingFlowForDetails(client, productId, fetched, result)
                        }
                    }
                }
            } catch (err: Throwable) {
                result.success(
                    buildOutcomeMap(
                        status = "unavailable",
                        productId = productId,
                        transactionId = null,
                        message = err.message ?: "Failed to query product details before purchase.",
                        isSuccess = false
                    )
                )
            }
        }
    }

    private fun launchBillingFlowForDetails(
        client: BillingClient,
        productId: String,
        details: ProductDetails,
        result: Result
    ) {
        // 异步查价返回主线程后重新读取最新有效 currentActivity，绝不使用过期捕获的 Activity 引用
        val freshActivity = resolveValidForegroundActivity()
        if (freshActivity == null) {
            result.success(
                buildOutcomeMap(
                    status = "unavailable",
                    productId = productId,
                    transactionId = null,
                    message = "Foreground Activity became unavailable before launching billing sheet.",
                    isSuccess = false
                )
            )
            return
        }

        val pendingCall = PendingPurchaseCall(productId = productId, result = result)
        synchronized(stateLock) {
            if (activePurchaseCall != null) {
                result.success(
                    buildOutcomeMap(
                        status = "pending",
                        productId = productId,
                        transactionId = null,
                        message = "Another purchase flow is currently in progress.",
                        isSuccess = false
                    )
                )
                return
            }
            activePurchaseCall = pendingCall
        }

        val timeoutTask = Runnable {
            var timedOutPending: PendingPurchaseCall? = null
            synchronized(stateLock) {
                if (activePurchaseCall === pendingCall) {
                    timedOutPending = pendingCall
                    activePurchaseCall = null
                }
            }
            if (timedOutPending != null) {
                completePendingPurchase(
                    timedOutPending!!,
                    buildOutcomeMap(
                        status = "unavailable",
                        productId = productId,
                        transactionId = null,
                        message = "Google Play purchase flow timed out without completion callback.",
                        isSuccess = false
                    )
                )
            }
        }
        pendingCall.timeoutRunnable = timeoutTask
        mainHandler.postDelayed(timeoutTask, PURCHASE_FLOW_TIMEOUT_MS)

        val productDetailsParams = BillingFlowParams.ProductDetailsParams.newBuilder()
            .setProductDetails(details)
            .build()
        val flowParams = BillingFlowParams.newBuilder()
            .setProductDetailsParamsList(listOf(productDetailsParams))
            .build()

        val launchResult = try {
            client.launchBillingFlow(freshActivity, flowParams)
        } catch (err: Throwable) {
            synchronized(stateLock) {
                if (activePurchaseCall === pendingCall) {
                    activePurchaseCall = null
                }
            }
            completePendingPurchase(
                pendingCall,
                buildOutcomeMap(
                    status = "unavailable",
                    productId = productId,
                    transactionId = null,
                    message = err.message ?: "Failed to launch Google Play billing sheet.",
                    isSuccess = false
                )
            )
            return
        }

        if (launchResult.responseCode != BillingClient.BillingResponseCode.OK) {
            synchronized(stateLock) {
                if (activePurchaseCall === pendingCall) {
                    activePurchaseCall = null
                }
            }
            completePendingPurchase(
                pendingCall,
                buildOutcomeMap(
                    status = mapBillingErrorCodeToStatus(launchResult.responseCode),
                    productId = productId,
                    transactionId = null,
                    message = launchResult.debugMessage.ifBlank {
                        "Unable to launch Google Play billing flow."
                    },
                    isSuccess = false
                )
            )
        }
    }

    private fun finalizeVerifiedPurchase(pending: PendingPurchaseCall, purchase: Purchase) {
        val txId = purchase.orderId?.takeIf { it.isNotBlank() } ?: purchase.purchaseToken

        if (purchase.purchaseState == Purchase.PurchaseState.PENDING) {
            completePendingPurchase(
                pending,
                buildOutcomeMap(
                    status = "pending",
                    productId = pending.productId,
                    transactionId = txId,
                    message = "Purchase is pending payment confirmation.",
                    isSuccess = false
                )
            )
            return
        }

        if (purchase.purchaseState != Purchase.PurchaseState.PURCHASED) {
            completePendingPurchase(
                pending,
                buildOutcomeMap(
                    status = "error",
                    productId = pending.productId,
                    transactionId = txId,
                    message = "Unexpected purchase state from Google Play.",
                    isSuccess = false
                )
            )
            return
        }

        val client = synchronized(stateLock) { billingClient }
        // 若连接已断开无法执行 consume/acknowledge，绝不伪造 "purchased"，返回 "pending" 引导后续通过 Restore 完成交付
        if (client == null || !client.isReady) {
            completePendingPurchase(
                pending,
                buildOutcomeMap(
                    status = "pending",
                    productId = pending.productId,
                    transactionId = txId,
                    message = "Billing service disconnected before finalizing purchase; restore purchases to complete delivery.",
                    isSuccess = false
                )
            )
            return
        }

        if (isCatalogConsumable(pending.productId)) {
            val consumeParams = ConsumeParams.newBuilder()
                .setPurchaseToken(purchase.purchaseToken)
                .build()
            client.consumeAsync(consumeParams) { consumeResult, _ ->
                if (consumeResult.responseCode == BillingClient.BillingResponseCode.OK) {
                    completePendingPurchase(
                        pending,
                        buildOutcomeMap(
                            status = "purchased",
                            productId = pending.productId,
                            transactionId = txId,
                            message = "Consumable purchase completed and consumed.",
                            isSuccess = true
                        )
                    )
                } else {
                    completePendingPurchase(
                        pending,
                        buildOutcomeMap(
                            status = "error",
                            productId = pending.productId,
                            transactionId = txId,
                            message = consumeResult.debugMessage.ifBlank {
                                "Failed to consume purchase token."
                            },
                            isSuccess = false
                        )
                    )
                }
            }
        } else if (!purchase.isAcknowledged) {
            val ackParams = AcknowledgePurchaseParams.newBuilder()
                .setPurchaseToken(purchase.purchaseToken)
                .build()
            client.acknowledgePurchase(ackParams) { ackResult ->
                if (ackResult.responseCode == BillingClient.BillingResponseCode.OK) {
                    completePendingPurchase(
                        pending,
                        buildOutcomeMap(
                            status = "purchased",
                            productId = pending.productId,
                            transactionId = txId,
                            message = "Purchase completed and acknowledged.",
                            isSuccess = true
                        )
                    )
                } else {
                    completePendingPurchase(
                        pending,
                        buildOutcomeMap(
                            status = "error",
                            productId = pending.productId,
                            transactionId = txId,
                            message = ackResult.debugMessage.ifBlank {
                                "Failed to acknowledge non-consumable purchase."
                            },
                            isSuccess = false
                        )
                    )
                }
            }
        } else {
            completePendingPurchase(
                pending,
                buildOutcomeMap(
                    status = "purchased",
                    productId = pending.productId,
                    transactionId = txId,
                    message = "Purchase completed.",
                    isSuccess = true
                )
            )
        }
    }

    /** 仅对非消耗品执行静默确认，绝不在此处消耗无人认领的消耗品。 */
    private fun acknowledgeNonConsumableOnlySilently(purchase: Purchase) {
        if (purchase.purchaseState != Purchase.PurchaseState.PURCHASED) return
        if (purchase.isAcknowledged) return
        if (purchase.products.any { isCatalogConsumable(it) }) return

        val client = synchronized(stateLock) { billingClient } ?: return
        if (!client.isReady) return

        val params = AcknowledgePurchaseParams.newBuilder()
            .setPurchaseToken(purchase.purchaseToken)
            .build()
        client.acknowledgePurchase(params) { _ -> }
    }

    private fun handleRestorePurchases(result: Result) {
        withConnectedClient { client ->
            if (client == null || !client.isReady) {
                result.success(
                    buildRestoreOutcomeMap(
                        status = "unavailable",
                        restoredIds = emptyList(),
                        firstTransactionId = null,
                        message = "Google Play Billing service is unavailable on this device.",
                        isSuccess = false
                    )
                )
                return@withConnectedClient
            }

            try {
                val params = QueryPurchasesParams.newBuilder()
                    .setProductType(BillingClient.ProductType.INAPP)
                    .build()

                client.queryPurchasesAsync(params) { billingResult, purchasesList ->
                    if (billingResult.responseCode != BillingClient.BillingResponseCode.OK) {
                        val status = mapBillingErrorCodeToStatus(billingResult.responseCode)
                        mainHandler.post {
                            result.success(
                                buildRestoreOutcomeMap(
                                    status = status,
                                    restoredIds = emptyList(),
                                    firstTransactionId = null,
                                    message = billingResult.debugMessage.ifBlank {
                                        "Unable to restore purchases from Google Play."
                                    },
                                    isSuccess = false
                                )
                            )
                        }
                        return@queryPurchasesAsync
                    }

                    val restoredSet = sortedSetOf<String>()
                    var firstTxId: String? = null
                    val consumablesToConsume = ArrayList<Purchase>()
                    val nonConsumablesToAck = ArrayList<Purchase>()

                    for (purchase in purchasesList) {
                        if (purchase.purchaseState != Purchase.PurchaseState.PURCHASED) {
                            continue
                        }
                        val validPids = purchase.products.filter { it.isNotBlank() }
                        if (validPids.isEmpty()) {
                            continue
                        }

                        var hasConsumable = false
                        for (pid in validPids) {
                            restoredSet.add(pid)
                            if (isCatalogConsumable(pid)) {
                                hasConsumable = true
                            }
                            if (firstTxId == null) {
                                firstTxId = purchase.orderId?.takeIf { it.isNotBlank() }
                                    ?: purchase.purchaseToken
                            }
                        }

                        if (hasConsumable) {
                            consumablesToConsume.add(purchase)
                        } else if (!purchase.isAcknowledged) {
                            nonConsumablesToAck.add(purchase)
                        }
                    }

                    val restoredList = restoredSet.toList()

                    // 仅在消耗品 productId 已明确加入即将返回给 Dart 的 restoredList 后，才执行 consumeAsync
                    if (client.isReady) {
                        for (consumablePurchase in consumablesToConsume) {
                            if (consumablePurchase.products.any { restoredList.contains(it) }) {
                                val consumeParams = ConsumeParams.newBuilder()
                                    .setPurchaseToken(consumablePurchase.purchaseToken)
                                    .build()
                                client.consumeAsync(consumeParams) { _, _ -> }
                            }
                        }
                        for (nonConsumablePurchase in nonConsumablesToAck) {
                            if (nonConsumablePurchase.products.any { restoredList.contains(it) }) {
                                val ackParams = AcknowledgePurchaseParams.newBuilder()
                                    .setPurchaseToken(nonConsumablePurchase.purchaseToken)
                                    .build()
                                client.acknowledgePurchase(ackParams) { _ -> }
                            }
                        }
                    }

                    val msg = if (restoredList.isEmpty()) {
                        "No previous or unconsumed purchases found on Google Play."
                    } else {
                        "Restored ${restoredList.size} purchase(s)."
                    }

                    mainHandler.post {
                        result.success(
                            buildRestoreOutcomeMap(
                                status = "restored",
                                restoredIds = restoredList,
                                firstTransactionId = firstTxId,
                                message = msg,
                                isSuccess = true
                            )
                        )
                    }
                }
            } catch (err: Throwable) {
                mainHandler.post {
                    result.success(
                        buildRestoreOutcomeMap(
                            status = "unavailable",
                            restoredIds = emptyList(),
                            firstTransactionId = null,
                            message = err.message ?: "Failed to query existing Google Play purchases.",
                            isSuccess = false
                        )
                    )
                }
            }
        }
    }

    private fun completePendingPurchase(pending: PendingPurchaseCall, payload: Map<String, Any?>) {
        pending.timeoutRunnable?.let { mainHandler.removeCallbacks(it) }
        pending.timeoutRunnable = null
        synchronized(stateLock) {
            if (activePurchaseCall === pending) {
                activePurchaseCall = null
            }
        }
        if (pending.completed.compareAndSet(false, true)) {
            mainHandler.post {
                pending.result.success(payload)
            }
        }
    }

    // MARK: - 序列化与错误码映射

    private fun serializeLiveProduct(details: ProductDetails): Map<String, Any> {
        val offer = details.oneTimePurchaseOfferDetails
        val priceDisplay = offer?.formattedPrice ?: "$0.00"
        val rawPrice = if (offer != null) offer.priceAmountMicros.toDouble() / 1_000_000.0 else 0.0
        val currency = offer?.priceCurrencyCode ?: "USD"
        val displayTitle = details.name.ifBlank { details.title.ifBlank { details.productId } }

        return mapOf(
            "id" to details.productId,
            "productId" to details.productId,
            "title" to displayTitle,
            "description" to details.description,
            "priceDisplay" to priceDisplay,
            "formattedPrice" to priceDisplay,
            "rawPrice" to rawPrice,
            "currencyCode" to currency,
            "isConsumable" to isCatalogConsumable(details.productId),
            "available" to true
        )
    }

    private fun serializeFallbackProduct(productId: String): Map<String, Any> {
        val spec = fallbackCatalog[productId] ?: FallbackProductSpec(
            id = productId,
            title = productId,
            description = "In-app item is currently unavailable on this device.",
            priceDisplay = "$0.00",
            rawPrice = 0.0,
            currencyCode = "USD",
            isConsumable = isCatalogConsumable(productId)
        )
        return mapOf(
            "id" to spec.id,
            "productId" to spec.id,
            "title" to spec.title,
            "description" to spec.description,
            "priceDisplay" to spec.priceDisplay,
            "formattedPrice" to spec.priceDisplay,
            "rawPrice" to spec.rawPrice,
            "currencyCode" to spec.currencyCode,
            "isConsumable" to spec.isConsumable,
            "available" to false
        )
    }

    private fun buildFallbackProductList(productIds: List<String>): List<Map<String, Any>> {
        return productIds.map { serializeFallbackProduct(it) }
    }

    private fun mapBillingErrorCodeToStatus(code: Int): String {
        return when (code) {
            BillingClient.BillingResponseCode.USER_CANCELED -> "cancelled"
            BillingClient.BillingResponseCode.BILLING_UNAVAILABLE,
            BillingClient.BillingResponseCode.SERVICE_UNAVAILABLE,
            BillingClient.BillingResponseCode.SERVICE_DISCONNECTED,
            BillingClient.BillingResponseCode.FEATURE_NOT_SUPPORTED,
            BillingClient.BillingResponseCode.NETWORK_ERROR -> "unavailable"
            else -> "error"
        }
    }

    private fun buildOutcomeMap(
        status: String,
        productId: String?,
        transactionId: String?,
        message: String,
        isSuccess: Boolean
    ): Map<String, Any?> {
        return mapOf(
            "status" to status,
            "productId" to productId,
            "transactionId" to transactionId,
            "restoredProductIds" to emptyList<String>(),
            "message" to message,
            "errorMessage" to if (isSuccess) null else message
        )
    }

    private fun buildRestoreOutcomeMap(
        status: String,
        restoredIds: List<String>,
        firstTransactionId: String?,
        message: String,
        isSuccess: Boolean
    ): Map<String, Any?> {
        return mapOf(
            "status" to status,
            "productId" to restoredIds.firstOrNull(),
            "transactionId" to firstTransactionId,
            "restoredProductIds" to restoredIds,
            "message" to message,
            "errorMessage" to if (isSuccess) null else message
        )
    }
}

import Flutter
import StoreKit
import UIKit

/// 基于 Apple StoreKit 2 的全球合规应用内购买与历史权益恢复插件。
///
/// 【职责说明】监听 `com.cadencekin.app/billing` 方法通道，提供异步商品目录查询、单品发起购买、
/// JWS 签名交易验证、消耗品安全延迟确认（防止未向 Dart 交付即被 `finish()` 吞单）及历史权益恢复能力；
/// 在无 StoreKit 配置文件的模拟器环境下安全返回带 `available: false` 的结构化英文回退元数据。
/// 【设计模式】桥接模式（Bridge Pattern）iOS 账单实现端 + 防腐层（Anti-Corruption Layer）。
/// 【设计原则】单一职责原则（SRP）与至少一次交付确认原则（At-Least-Once Delivery before Finish）：
/// 后台 `Transaction.updates` 绝不盲目 `finish()` 无人认领的消耗品，仅在 Dart 层购买返回或 `restorePurchases`
/// 将该商品纳入 `restoredProductIds` 交付列表后才执行 `transaction.finish()`。
@available(iOS 15.0, *)
public final class CadenceStoreKitPlugin: NSObject, FlutterPlugin {
  /// 与 Dart 层 `MethodChannelBillingBridge` 严格对齐的方法通道名称。
  public static let channelName = "com.cadencekin.app/billing"

  /// 保护共享实例引用的互斥锁。
  private static let registryLock = NSLock()

  /// 当前活跃插件弱引用，供宿主终止生命周期释放后台交易监听任务。
  private static weak var sharedInstance: CadenceStoreKitPlugin?

  /// 全球标准商品静态回退元数据结构体（玩家可见文案保持纯正英文）。
  private struct FallbackProductSpec {
    let id: String
    let title: String
    let description: String
    let priceDisplay: String
    let rawPrice: Double
    let currencyCode: String
    let isConsumable: Bool
  }

  /// 官方四个全球标准商品有序 ID 列表。
  private static let defaultProductIds: [String] = [
    "com.cadencekin.app.founder_pass",
    "com.cadencekin.app.astral_melody_pack",
    "com.cadencekin.app.shards_pouch",
    "com.cadencekin.app.shards_vault",
  ]

  /// 无 StoreKit 配置文件或离线环境下的官方商品英文回退目录。
  private static let fallbackCatalog: [String: FallbackProductSpec] = [
    "com.cadencekin.app.founder_pass": FallbackProductSpec(
      id: "com.cadencekin.app.founder_pass",
      title: "Founder Sanctuary Pass",
      description: "Unlocks radiant conservatory crest and golden tuner skin.",
      priceDisplay: "$4.99",
      rawPrice: 4.99,
      currencyCode: "USD",
      isConsumable: false
    ),
    "com.cadencekin.app.astral_melody_pack": FallbackProductSpec(
      id: "com.cadencekin.app.astral_melody_pack",
      title: "Astral Melody Encore Pack",
      description: "Unlocks bonus celestial ensemble arrangements and aura.",
      priceDisplay: "$2.99",
      rawPrice: 2.99,
      currencyCode: "USD",
      isConsumable: false
    ),
    "com.cadencekin.app.shards_pouch": FallbackProductSpec(
      id: "com.cadencekin.app.shards_pouch",
      title: "Resonance Shards Pouch",
      description: "Grants 250 Resonance Shards for sanctuary treats.",
      priceDisplay: "$0.99",
      rawPrice: 0.99,
      currencyCode: "USD",
      isConsumable: true
    ),
    "com.cadencekin.app.shards_vault": FallbackProductSpec(
      id: "com.cadencekin.app.shards_vault",
      title: "Resonance Shards Vault",
      description: "Grants 1200 Resonance Shards for sanctuary treats.",
      priceDisplay: "$6.99",
      rawPrice: 6.99,
      currencyCode: "USD",
      isConsumable: true
    ),
  ]

  /// 保护内存商品缓存与待认领未完成交易集合的互斥锁。
  private let cacheLock = NSLock()

  /// 已从 StoreKit 2 拉取到的原生 `Product` 缓存映射表。
  private var cachedProducts: [String: Product] = [:]

  /// 经 `Transaction.updates` 捕获但尚未由 Dart 层认领交付的未完成消耗品交易缓存（按 `transaction.id` 索引）。
  private var pendingUnfinishedConsumables: [UInt64: Transaction] = [:]

  /// StoreKit 2 `Transaction.updates` 异步流守护监听任务。
  private var transactionUpdatesTask: Task<Void, Never>?

  /// 初始化 StoreKit 2 插件并立即启动后台交易更新流监听。
  ///
  /// 【职责说明】构造账单插件实例并开启 `Transaction.updates` 守护任务以捕获家长审批或中断重连交易。
  /// 【设计模式】观察者守护模式（Background Stream Observer）。
  /// 【设计原则】安全交付原则，非消耗品更新直接完成，消耗品暂存待 `restorePurchases` 认领后再 `finish()`。
  public override init() {
    super.init()
    startTransactionListener()
  }

  deinit {
    transactionUpdatesTask?.cancel()
  }

  /// 向 Flutter 插件注册表绑定 `com.cadencekin.app/billing` 通道处理器。
  ///
  /// 【职责说明】实例化 `CadenceStoreKitPlugin` 并挂载方法通道回调。
  /// 【设计模式】工厂注册模式（Plugin Registrar Factory）。
  /// 【设计原则】开闭原则（OCP），独立于业务逻辑完成商店宿主装配。
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    let instance = CadenceStoreKitPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)

    registryLock.lock()
    sharedInstance = instance
    registryLock.unlock()
  }

  /// 释放全局共享 StoreKit 2 后台监听任务（供 `AppDelegate.applicationWillTerminate` 调用）。
  ///
  /// 【职责说明】取消 `Transaction.updates` 异步流监听并清空内存缓存引用。
  /// 【设计模式】确定性资源清理模式（Deterministic Disposal）。
  /// 【设计原则】单一职责原则（SRP），避免宿主退出时残留异步任务，且不误完成未认领消耗品。
  public static func disposeSharedResources() {
    registryLock.lock()
    let instance = sharedInstance
    sharedInstance = nil
    registryLock.unlock()
    instance?.dispose()
  }

  /// 分发处理来自 Dart `MethodChannelBillingBridge` 的内购查询、购买与恢复调用。
  ///
  /// 【职责说明】将异步 StoreKit 2 协程安全桥接回主线程 `FlutterResult` 回调。
  /// 【设计模式】异步命令适配器模式（Async Command Adapter）。
  /// 【设计原则】接口隔离原则（ISP），统一输出基本类型字典/数组载荷。
  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "queryProducts":
      let args = call.arguments as? [String: Any]
      let rawIds = (args?["productIds"] as? [String])?.filter { !$0.isEmpty }
      let requestedIds = (rawIds?.isEmpty == false) ? rawIds! : Self.defaultProductIds
      Task { [weak self] in
        guard let strongSelf = self else {
          DispatchQueue.main.async { result([]) }
          return
        }
        let payload = await strongSelf.queryStoreProducts(productIds: requestedIds)
        DispatchQueue.main.async {
          result(payload)
        }
      }

    case "purchaseProduct":
      let productId: String?
      if let args = call.arguments as? [String: Any] {
        productId = args["productId"] as? String
      } else if let direct = call.arguments as? String {
        productId = direct
      } else {
        productId = nil
      }

      guard
        let validId = productId?.trimmingCharacters(in: .whitespacesAndNewlines),
        !validId.isEmpty
      else {
        result(
          Self.outcomeMap(
            status: "error",
            productId: nil,
            transactionId: nil,
            message: "Product identifier must not be empty.",
            isSuccess: false
          )
        )
        return
      }

      Task { [weak self] in
        guard let strongSelf = self else {
          DispatchQueue.main.async {
            result(
              Self.outcomeMap(
                status: "unavailable",
                productId: validId,
                transactionId: nil,
                message: "StoreKit plugin instance was released.",
                isSuccess: false
              )
            )
          }
          return
        }
        let outcome = await strongSelf.executePurchase(productId: validId)
        DispatchQueue.main.async {
          result(outcome)
        }
      }

    case "restorePurchases":
      Task { [weak self] in
        guard let strongSelf = self else {
          DispatchQueue.main.async {
            result(
              Self.restoreOutcomeMap(
                status: "unavailable",
                restoredIds: [],
                firstTransactionId: nil,
                message: "StoreKit plugin instance was released.",
                isSuccess: false
              )
            )
          }
          return
        }
        let outcome = await strongSelf.executeRestorePurchases()
        DispatchQueue.main.async {
          result(outcome)
        }
      }

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - StoreKit 2 核心实现

  /// 启动后台 `Transaction.updates` 监听流：非消耗品自动 `finish()`，消耗品保留在未完成队列等待认领恢复。
  private func startTransactionListener() {
    transactionUpdatesTask?.cancel()
    transactionUpdatesTask = Task.detached(priority: .background) { [weak self] in
      for await verification in Transaction.updates {
        guard case .verified(let transaction) = verification else {
          continue
        }
        if transaction.revocationDate != nil {
          await transaction.finish()
          continue
        }
        let isConsumable =
          (transaction.productType == .consumable)
          || Self.isCatalogConsumable(transaction.productID)

        if isConsumable {
          // 消耗品（如家长审批通过或中断后异步到账）绝不在无 Dart 认领时盲目 finish，保留待 restorePurchases 交付
          self?.cachePendingConsumable(transaction)
        } else {
          // 非消耗品即使 finish 仍永久存在于 Transaction.currentEntitlements，可安全完结队列
          await transaction.finish()
        }
      }
    }
  }

  private func cachePendingConsumable(_ transaction: Transaction) {
    cacheLock.lock()
    pendingUnfinishedConsumables[transaction.id] = transaction
    cacheLock.unlock()
  }

  private func removePendingConsumable(id: UInt64) {
    cacheLock.lock()
    pendingUnfinishedConsumables.removeValue(forKey: id)
    cacheLock.unlock()
  }

  /// 取消后台交易监听流并清空内存缓存。
  private func dispose() {
    transactionUpdatesTask?.cancel()
    transactionUpdatesTask = nil
    cacheLock.lock()
    cachedProducts.removeAll()
    pendingUnfinishedConsumables.removeAll()
    cacheLock.unlock()
  }

  /// 查询指定商品 ID 列表，若 StoreKit 未配置或模拟器无响应则安全回退 `available: false` 结构化列表。
  private func queryStoreProducts(productIds: [String]) async -> [[String: Any]] {
    var fetchedById: [String: Product] = [:]
    do {
      let storeProducts = try await Product.products(for: Set(productIds))
      cacheLock.lock()
      for item in storeProducts {
        cachedProducts[item.id] = item
        fetchedById[item.id] = item
      }
      cacheLock.unlock()
    } catch {
      // 模拟器无 StoreKit 配置或网络离线时不抛异常，走下方 available: false 安全结构化回退
    }

    var serialized: [[String: Any]] = []
    serialized.reserveCapacity(productIds.count)

    for id in productIds {
      if let liveProduct = fetchedById[id] {
        let rawPrice = NSDecimalNumber(decimal: liveProduct.price).doubleValue
        let currencyCode = liveProduct.priceFormatStyle.currencyCode
        let isConsumable =
          (liveProduct.type == .consumable)
          || Self.isCatalogConsumable(id)

        serialized.append([
          "id": liveProduct.id,
          "productId": liveProduct.id,
          "title": liveProduct.displayName,
          "description": liveProduct.description,
          "priceDisplay": liveProduct.displayPrice,
          "formattedPrice": liveProduct.displayPrice,
          "rawPrice": rawPrice,
          "currencyCode": currencyCode,
          "isConsumable": isConsumable,
          "available": true,
        ])
      } else {
        let fallback =
          Self.fallbackCatalog[id]
          ?? FallbackProductSpec(
            id: id,
            title: id,
            description: "In-app item is currently unavailable on this device.",
            priceDisplay: "$0.00",
            rawPrice: 0.0,
            currencyCode: "USD",
            isConsumable: Self.isCatalogConsumable(id)
          )
        serialized.append([
          "id": fallback.id,
          "productId": fallback.id,
          "title": fallback.title,
          "description": fallback.description,
          "priceDisplay": fallback.priceDisplay,
          "formattedPrice": fallback.priceDisplay,
          "rawPrice": fallback.rawPrice,
          "currencyCode": fallback.currencyCode,
          "isConsumable": fallback.isConsumable,
          "available": false,
        ])
      }
    }

    return serialized
  }

  /// 发起单个商品的 StoreKit 2 购买流程，仅在同步返回 Dart 成功结果前对当前购买交易执行 `finish()`。
  @MainActor
  private func executePurchase(productId: String) async -> [String: Any] {
    guard AppStore.canMakePayments else {
      return Self.outcomeMap(
        status: "unavailable",
        productId: productId,
        transactionId: nil,
        message: "In-app purchases are restricted on this device.",
        isSuccess: false
      )
    }

    var targetProduct: Product?
    cacheLock.lock()
    targetProduct = cachedProducts[productId]
    cacheLock.unlock()

    if targetProduct == nil {
      do {
        let fetched = try await Product.products(for: [productId])
        if let first = fetched.first {
          cacheLock.lock()
          cachedProducts[first.id] = first
          cacheLock.unlock()
          targetProduct = first
        }
      } catch {
        return Self.outcomeMap(
          status: "unavailable",
          productId: productId,
          transactionId: nil,
          message: "Unable to connect to the App Store: \(error.localizedDescription)",
          isSuccess: false
        )
      }
    }

    guard let product = targetProduct else {
      return Self.outcomeMap(
        status: "unavailable",
        productId: productId,
        transactionId: nil,
        message: "Product is unavailable in the current App Store environment.",
        isSuccess: false
      )
    }

    do {
      let purchaseResult = try await product.purchase()
      switch purchaseResult {
      case .success(let verification):
        switch verification {
        case .verified(let transaction):
          removePendingConsumable(id: transaction.id)
          await transaction.finish()
          return Self.outcomeMap(
            status: "purchased",
            productId: transaction.productID,
            transactionId: String(transaction.id),
            message: "Purchase completed successfully.",
            isSuccess: true
          )
        case .unverified(_, let verificationError):
          return Self.outcomeMap(
            status: "error",
            productId: productId,
            transactionId: nil,
            message:
              "StoreKit signature verification failed: \(verificationError.localizedDescription)",
            isSuccess: false
          )
        }

      case .userCancelled:
        return Self.outcomeMap(
          status: "cancelled",
          productId: productId,
          transactionId: nil,
          message: "Purchase was cancelled.",
          isSuccess: false
        )

      case .pending:
        return Self.outcomeMap(
          status: "pending",
          productId: productId,
          transactionId: nil,
          message: "Purchase is pending approval.",
          isSuccess: false
        )

      @unknown default:
        return Self.outcomeMap(
          status: "error",
          productId: productId,
          transactionId: nil,
          message: "Unrecognized StoreKit purchase state.",
          isSuccess: false
        )
      }
    } catch let storeError as StoreKitError {
      switch storeError {
      case .userCancelled:
        return Self.outcomeMap(
          status: "cancelled",
          productId: productId,
          transactionId: nil,
          message: "Purchase was cancelled.",
          isSuccess: false
        )
      case .networkError, .notAvailableInStorefront:
        return Self.outcomeMap(
          status: "unavailable",
          productId: productId,
          transactionId: nil,
          message: "App Store is temporarily unavailable.",
          isSuccess: false
        )
      default:
        return Self.outcomeMap(
          status: "error",
          productId: productId,
          transactionId: nil,
          message: storeError.localizedDescription,
          isSuccess: false
        )
      }
    } catch {
      return Self.outcomeMap(
        status: "error",
        productId: productId,
        transactionId: nil,
        message: error.localizedDescription,
        isSuccess: false
      )
    }
  }

  /// 恢复当前账号所有有效非消耗品权益及未完成交付的消耗品/非消耗品订单，并在纳入 `restoredIds` 后才执行 `finish()`。
  private func executeRestorePurchases() async -> [String: Any] {
    var restoredSet = Set<String>()
    var firstTxId: String?
    var unfinishedToFinish: [UInt64: Transaction] = [:]

    await collectRestorableTransactions(
      into: &restoredSet,
      firstTxId: &firstTxId,
      unfinishedToFinish: &unfinishedToFinish
    )

    #if !targetEnvironment(simulator)
      if restoredSet.isEmpty {
        do {
          try await AppStore.sync()
          await collectRestorableTransactions(
            into: &restoredSet,
            firstTxId: &firstTxId,
            unfinishedToFinish: &unfinishedToFinish
          )
        } catch let storeError as StoreKitError {
          if case .userCancelled = storeError {
            return Self.restoreOutcomeMap(
              status: "cancelled",
              restoredIds: [],
              firstTransactionId: nil,
              message: "Restore purchases was cancelled.",
              isSuccess: false
            )
          }
          return Self.restoreOutcomeMap(
            status: "unavailable",
            restoredIds: [],
            firstTransactionId: nil,
            message: "Unable to sync purchases with App Store.",
            isSuccess: false
          )
        } catch {
          return Self.restoreOutcomeMap(
            status: "unavailable",
            restoredIds: [],
            firstTransactionId: nil,
            message: error.localizedDescription,
            isSuccess: false
          )
        }
      }
    #endif

    let sortedIds = restoredSet.sorted()

    // 仅在对应商品 ID 真正写入将返回给 Dart 层的 sortedIds 后，才安全 finish 未完成交易并清理内存暂存
    for (txId, transaction) in unfinishedToFinish where sortedIds.contains(transaction.productID) {
      await transaction.finish()
      removePendingConsumable(id: txId)
    }

    let message =
      sortedIds.isEmpty
      ? "No previous or unfinished purchases found for this account."
      : "Restored \(sortedIds.count) purchase(s)."

    return Self.restoreOutcomeMap(
      status: "restored",
      restoredIds: sortedIds,
      firstTransactionId: firstTxId,
      message: message,
      isSuccess: true
    )
  }

  /// 汇总 `Transaction.currentEntitlements`（非消耗品权益）、`Transaction.unfinished`（未完成队列）与内存暂存消耗品。
  private func collectRestorableTransactions(
    into restoredSet: inout Set<String>,
    firstTxId: inout String?,
    unfinishedToFinish: inout [UInt64: Transaction]
  ) async {
    // 1. 扫描所有已拥有的有效非消耗品权益
    for await verification in Transaction.currentEntitlements {
      guard case .verified(let transaction) = verification else {
        continue
      }
      if transaction.revocationDate != nil {
        continue
      }
      if transaction.productType == .consumable || Self.isCatalogConsumable(transaction.productID) {
        continue
      }
      restoredSet.insert(transaction.productID)
      if firstTxId == nil {
        firstTxId = String(transaction.id)
      }
    }

    // 2. 扫描 StoreKit 2 未完成交易队列（覆盖家长审批到账或崩溃中断的消耗品与非消耗品）
    for await verification in Transaction.unfinished {
      guard case .verified(let transaction) = verification else {
        continue
      }
      if transaction.revocationDate != nil {
        await transaction.finish()
        removePendingConsumable(id: transaction.id)
        continue
      }
      restoredSet.insert(transaction.productID)
      unfinishedToFinish[transaction.id] = transaction
      if firstTxId == nil {
        firstTxId = String(transaction.id)
      }
    }

    // 3. 合并本次会话 `Transaction.updates` 捕获到的未认领消耗品缓存
    cacheLock.lock()
    let cachedSnapshot = pendingUnfinishedConsumables
    cacheLock.unlock()

    for (txId, transaction) in cachedSnapshot {
      if transaction.revocationDate != nil {
        continue
      }
      restoredSet.insert(transaction.productID)
      unfinishedToFinish[txId] = transaction
      if firstTxId == nil {
        firstTxId = String(transaction.id)
      }
    }
  }

  /// 判断商品 ID 是否为目录中声明的消耗品。
  private static func isCatalogConsumable(_ productId: String) -> Bool {
    return productId == "com.cadencekin.app.shards_pouch"
      || productId == "com.cadencekin.app.shards_vault"
  }

  /// 构造同时满足 `brief.md` 与 Dart `PurchaseOutcome.fromPlatformPayload` 的购买返回字典。
  private static func outcomeMap(
    status: String,
    productId: String?,
    transactionId: String?,
    message: String,
    isSuccess: Bool
  ) -> [String: Any] {
    return [
      "status": status,
      "productId": productId ?? NSNull(),
      "transactionId": transactionId ?? NSNull(),
      "restoredProductIds": [String](),
      "message": message,
      "errorMessage": isSuccess ? NSNull() : message,
    ]
  }

  /// 构造同时满足 `brief.md` 与 Dart `PurchaseOutcome.fromPlatformPayload` 的恢复购买返回字典。
  private static func restoreOutcomeMap(
    status: String,
    restoredIds: [String],
    firstTransactionId: String?,
    message: String,
    isSuccess: Bool
  ) -> [String: Any] {
    return [
      "status": status,
      "productId": restoredIds.first ?? NSNull(),
      "transactionId": firstTransactionId ?? NSNull(),
      "restoredProductIds": restoredIds,
      "message": message,
      "errorMessage": isSuccess ? NSNull() : message,
    ]
  }
}

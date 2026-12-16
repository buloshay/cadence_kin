import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 全球双端内购商品标识目录常量类。
///
/// 【职责说明】集中维护 Apple StoreKit 2 与 Google Play Billing 共用的四个全球标准商品 ID 与消耗品分类规则。
/// 【设计模式】常量目录值对象（Catalog Constants）。
/// 【设计原则】单一职责原则（SRP），避免商品 ID 硬编码散落在商店 UI 与原生账单桥接之间。
class BillingProductCatalog {
  /// 私有构造器，禁止外部实例化纯静态商品目录。
  const BillingProductCatalog._();

  /// 创始人通行证非消耗品商品 ID。
  static const String founderPass = 'com.cadencekin.app.founder_pass';

  /// 星穹旋律曲包非消耗品商品 ID。
  static const String astralMelodyPack =
      'com.cadencekin.app.astral_melody_pack';

  /// 共鸣碎片小袋消耗品商品 ID。
  static const String shardsPouch = 'com.cadencekin.app.shards_pouch';

  /// 共鸣碎片宝库消耗品商品 ID。
  static const String shardsVault = 'com.cadencekin.app.shards_vault';

  /// 商店默认查询的全部四个全球商品 ID 有序列表。
  static const List<String> allProductIds = <String>[
    founderPass,
    astralMelodyPack,
    shardsPouch,
    shardsVault,
  ];

  /// 判断指定商品 ID 是否属于可重复购买的消耗型商品。
  static bool isConsumableProduct(String productId) {
    return productId == shardsPouch || productId == shardsVault;
  }
}

/// 内购交易状态结果枚举。
///
/// 【职责说明】规范化描述一次内购支付或历史权益恢复请求在双端商店中的终态或中间态。
/// 【设计模式】状态结果值对象枚举（Result Status Enum）。
/// 【设计原则】接口隔离原则（ISP），屏蔽 StoreKit 与 Play Billing 底层错误码差异。
enum PurchaseStatus {
  /// 交易扣款成功并已确认交付。
  purchased('purchased'),

  /// 历史非消耗型购买权益已成功恢复。
  restored('restored'),

  /// 玩家在系统支付弹窗中主动取消交易。
  cancelled('cancelled'),

  /// 交易处于家长审批或延迟扣款挂起确认状态。
  pending('pending'),

  /// 当前设备商店不可用、网络离线或未接入原生账单宿主。
  unavailable('unavailable'),

  /// 交易过程发生商店校验失败或未知异常。
  error('error');

  /// 构造交易状态枚举项并绑定原生通道协议键值。
  const PurchaseStatus(this.wireKey);

  /// 原生通道返回字典中的字符串状态键名。
  final String wireKey;

  /// 从原生返回字符串安全解析状态枚举，无法识别时回退至 `unavailable`。
  static PurchaseStatus fromWireKey(
    String? raw, {
    PurchaseStatus fallback = PurchaseStatus.unavailable,
  }) {
    if (raw == null || raw.isEmpty) {
      return fallback;
    }
    for (final PurchaseStatus item in PurchaseStatus.values) {
      if (item.wireKey == raw || item.name == raw) {
        return item;
      }
    }
    return fallback;
  }
}

/// 商店商品展示元数据模型。
///
/// 【职责说明】承载从原生应用商店查询得到的商品标题、简介、本地化价格文本、数值价格、货币代码与上架可用状态。
/// 【设计模式】不可变数据传输值对象（Immutable DTO / Value Object）。
/// 【设计原则】单一职责原则（SRP）与类型安全反序列化，杜绝动态类型调用风险。
@immutable
class StoreProductInfo {
  /// 构造商店商品展示信息对象。
  const StoreProductInfo({
    required this.productId,
    required this.title,
    required this.description,
    required this.formattedPrice,
    required this.rawPrice,
    required this.currencyCode,
    required this.isConsumable,
    this.available = true,
  });

  /// 商店唯一商品标识符。
  final String productId;

  /// 面向玩家展示的英文商品名称。
  final String title;

  /// 面向玩家展示的英文商品内容说明。
  final String description;

  /// 含货币符号的本地化价格字符串（如 `$4.99`）。
  final String formattedPrice;

  /// 便于排序或统计的浮点原始价格数值。
  final double rawPrice;

  /// ISO 4217 三位货币代码（如 `USD`）。
  final String currencyCode;

  /// 是否为可重复购买的消耗型商品。
  final bool isConsumable;

  /// 该商品在当前原生商店宿主中是否真实上架可售。
  final bool available;

  /// 将商品信息编码为纯基本类型映射表，便于跨通道传输与测试桩构造。
  Map<String, Object> toMap() {
    return <String, Object>{
      'productId': productId,
      'title': title,
      'description': description,
      'formattedPrice': formattedPrice,
      'rawPrice': rawPrice,
      'currencyCode': currencyCode,
      'isConsumable': isConsumable,
      'available': available,
    };
  }

  /// 从平台返回的原始映射安全解析商品信息，缺少核心 `productId` 时返回空值。
  static StoreProductInfo? tryFromMap(Map<Object?, Object?> raw) {
    final Object? idVal = raw['productId'];
    if (idVal is! String || idVal.trim().isEmpty) {
      return null;
    }
    final String productId = idVal.trim();
    final Object? titleVal = raw['title'];
    final Object? descVal = raw['description'];
    final Object? formattedVal = raw['formattedPrice'];
    final Object? priceVal = raw['rawPrice'] ?? raw['price'];
    final Object? currencyVal = raw['currencyCode'];
    final Object? consumableVal = raw['isConsumable'];
    final Object? availableVal = raw['available'];

    final double parsedPrice = priceVal is num ? priceVal.toDouble() : 0.0;
    final String currency = currencyVal is String && currencyVal.isNotEmpty
        ? currencyVal
        : 'USD';

    return StoreProductInfo(
      productId: productId,
      title: titleVal is String && titleVal.isNotEmpty ? titleVal : productId,
      description: descVal is String ? descVal : '',
      formattedPrice: formattedVal is String && formattedVal.isNotEmpty
          ? formattedVal
          : '$currency ${parsedPrice.toStringAsFixed(2)}',
      rawPrice: parsedPrice,
      currencyCode: currency,
      isConsumable: consumableVal is bool
          ? consumableVal
          : BillingProductCatalog.isConsumableProduct(productId),
      available: availableVal is bool ? availableVal : true,
    );
  }
}

/// 内购购买或恢复操作结果模型。
///
/// 【职责说明】统一封装购买或恢复调用后的状态码、目标商品 ID、订单流水号、已恢复商品列表与错误诊断说明。
/// 【设计模式】结果信封值对象（Result Envelope Value Object）。
/// 【设计原则】单一职责原则（SRP），用显式状态对象替代不受控异常流。
@immutable
class PurchaseOutcome {
  /// 构造内购操作结果信封。
  const PurchaseOutcome({
    required this.status,
    this.productId,
    this.transactionId,
    this.restoredProductIds = const <String>[],
    this.errorMessage,
  });

  /// 快速构造商店不可用降级结果。
  factory PurchaseOutcome.unavailable({
    String? productId,
    String? errorMessage,
  }) {
    return PurchaseOutcome(
      status: PurchaseStatus.unavailable,
      productId: productId,
      errorMessage: errorMessage ?? 'Billing service is unavailable on host',
    );
  }

  /// 本次购买或恢复的最终状态枚举。
  final PurchaseStatus status;

  /// 关联的单个商品标识符（恢复多笔交易时可为首笔商品或空值）。
  final String? productId;

  /// 平台商店返回的交易凭证或订单流水号。
  final String? transactionId;

  /// 恢复购买流程中确认有效的全部商品 ID 只读列表。
  final List<String> restoredProductIds;

  /// 失败、取消或不可用时的英文诊断说明。
  final String? errorMessage;

  /// 标识本次结果是否代表已成功获得或恢复权益。
  bool get isSuccess {
    return status == PurchaseStatus.purchased ||
        status == PurchaseStatus.restored;
  }

  /// 从原生平台通道返回的任意载荷安全反序列化购买或恢复结果。
  static PurchaseOutcome fromPlatformPayload(
    Object? payload, {
    String? fallbackProductId,
    PurchaseStatus defaultStatus = PurchaseStatus.unavailable,
  }) {
    if (payload is Map<Object?, Object?>) {
      final Object? rawStatus = payload['status'];
      final PurchaseStatus status = PurchaseStatus.fromWireKey(
        rawStatus is String ? rawStatus : null,
        fallback: defaultStatus,
      );
      final Object? rawProductId = payload['productId'];
      final Object? rawTxId = payload['transactionId'];
      final Object? rawError = payload['errorMessage'] ?? payload['error'];
      final Object? rawRestored = payload['restoredProductIds'];

      final List<String> restoredIds = <String>[];
      if (rawRestored is List<Object?>) {
        for (final Object? entry in rawRestored) {
          if (entry is String && entry.isNotEmpty) {
            restoredIds.add(entry);
          }
        }
      }

      return PurchaseOutcome(
        status: status,
        productId: rawProductId is String ? rawProductId : fallbackProductId,
        transactionId: rawTxId is String ? rawTxId : null,
        restoredProductIds: List<String>.unmodifiable(restoredIds),
        errorMessage: rawError is String ? rawError : null,
      );
    }

    if (payload is List<Object?>) {
      final List<String> restoredIds = <String>[];
      for (final Object? item in payload) {
        if (item is String && item.isNotEmpty) {
          restoredIds.add(item);
        } else if (item is Map<Object?, Object?>) {
          final Object? nestedId = item['productId'];
          if (nestedId is String && nestedId.isNotEmpty) {
            restoredIds.add(nestedId);
          }
        }
      }
      return PurchaseOutcome(
        status: PurchaseStatus.restored,
        productId: restoredIds.isNotEmpty ? restoredIds.first : fallbackProductId,
        restoredProductIds: List<String>.unmodifiable(restoredIds),
      );
    }

    return PurchaseOutcome.unavailable(
      productId: fallbackProductId,
      errorMessage: 'Empty or unrecognized billing payload from native host',
    );
  }
}

/// 全球双端内购账单桥接抽象接口。
///
/// 【职责说明】定义查询商店商品详情、发起单品购买与恢复历史非消耗型购买权益的跨平台契约。
/// 【设计模式】桥接模式（Bridge Pattern）实现端契约（Implementor）。
/// 【设计原则】依赖倒置原则（DIP），使商业化商店模块可在真机原生通道与离线模拟器替身间无缝切换。
abstract interface class INativeBillingBridge {
  /// 按商品 ID 列表查询商店当前可售商品的价格与本地化信息。
  Future<List<StoreProductInfo>> queryProducts({
    List<String> productIds = BillingProductCatalog.allProductIds,
  });

  /// 针对指定商品 ID 发起系统级应用内购买流程并返回结构化结果。
  Future<PurchaseOutcome> purchaseProduct(String productId);

  /// 向应用商店请求恢复当前账号已拥有的全部非消耗型商品权益。
  Future<PurchaseOutcome> restorePurchases();
}

/// 基于 `MethodChannel` 的原生双端内购账单桥接实现。
///
/// 【职责说明】通过 `com.cadencekin.app/billing` 通道调用 StoreKit 2 与 Play Billing 原生宿主，异常或无可用商品时安全回退为空列表或 `unavailable`。
/// 【设计模式】桥接模式（Bridge Pattern）具体平台实现与防腐层（Anti-Corruption Layer）。
/// 【设计原则】里氏替换原则（LSP）与防御式容错，严格对齐模拟账单桥接在商店不可用时的返回契约。
class MethodChannelBillingBridge implements INativeBillingBridge {
  /// 构造绑定到指定或默认账单通道名的原生内购桥接器。
  MethodChannelBillingBridge({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  /// 与 Wave 2B iOS/Android 原生账单插件严格对齐的通道名常量。
  static const String channelName = 'com.cadencekin.app/billing';

  /// 底层平台方法通道实例。
  final MethodChannel _channel;

  /// 最近一次通道通信观测到的商店可用性标志。
  bool _isStoreAvailable = true;

  /// 最近一次捕获到的平台异常说明。
  String? _lastErrorMessage;

  /// 查询最近一次调用后的原生商店可用状态。
  bool get isStoreAvailable => _isStoreAvailable;

  /// 查询最近一次平台异常消息，正常时为空值。
  String? get lastErrorMessage => _lastErrorMessage;

  /// 调用原生 `queryProducts` 查询真实可售商品列表，无可用商品或异常时安全返回空列表。
  @override
  Future<List<StoreProductInfo>> queryProducts({
    List<String> productIds = BillingProductCatalog.allProductIds,
  }) async {
    try {
      final Object? rawResponse = await _channel.invokeMethod<Object?>(
        'queryProducts',
        <String, Object>{'productIds': productIds},
      );
      final List<StoreProductInfo> parsed = _parseProductList(rawResponse);
      _isStoreAvailable = parsed.any((StoreProductInfo p) => p.available);
      if (!_isStoreAvailable) {
        _lastErrorMessage =
            'No available store products returned from native host';
        return const <StoreProductInfo>[];
      }
      _lastErrorMessage = null;
      final List<StoreProductInfo> availableProducts = parsed
          .where((StoreProductInfo p) => p.available)
          .toList();
      return List<StoreProductInfo>.unmodifiable(availableProducts);
    } on MissingPluginException {
      _isStoreAvailable = false;
      _lastErrorMessage = 'Billing plugin not registered on current host';
      return const <StoreProductInfo>[];
    } on PlatformException catch (error) {
      _isStoreAvailable = false;
      _lastErrorMessage = error.message ?? error.code;
      return const <StoreProductInfo>[];
    }
  }

  /// 调用原生 `purchaseProduct` 购买单个商品，缺失插件或报错时安全回退至 `unavailable`。
  @override
  Future<PurchaseOutcome> purchaseProduct(String productId) async {
    try {
      final Object? rawResponse = await _channel.invokeMethod<Object?>(
        'purchaseProduct',
        <String, Object>{'productId': productId},
      );
      final PurchaseOutcome outcome = PurchaseOutcome.fromPlatformPayload(
        rawResponse,
        fallbackProductId: productId,
      );
      _isStoreAvailable = outcome.status != PurchaseStatus.unavailable;
      _lastErrorMessage = outcome.errorMessage;
      return outcome;
    } on MissingPluginException {
      _isStoreAvailable = false;
      _lastErrorMessage = 'Billing plugin missing during purchaseProduct';
      return PurchaseOutcome.unavailable(
        productId: productId,
        errorMessage: _lastErrorMessage,
      );
    } on PlatformException catch (error) {
      _isStoreAvailable = false;
      _lastErrorMessage = error.message ?? error.code;
      return PurchaseOutcome.unavailable(
        productId: productId,
        errorMessage: _lastErrorMessage,
      );
    }
  }

  /// 调用原生 `restorePurchases` 恢复已购项目，缺失插件或报错时安全回退至 `unavailable`。
  @override
  Future<PurchaseOutcome> restorePurchases() async {
    try {
      final Object? rawResponse = await _channel.invokeMethod<Object?>(
        'restorePurchases',
      );
      final PurchaseOutcome outcome = PurchaseOutcome.fromPlatformPayload(
        rawResponse,
        defaultStatus: PurchaseStatus.restored,
      );
      _isStoreAvailable = outcome.status != PurchaseStatus.unavailable;
      _lastErrorMessage = outcome.errorMessage;
      return outcome;
    } on MissingPluginException {
      _isStoreAvailable = false;
      _lastErrorMessage = 'Billing plugin missing during restorePurchases';
      return PurchaseOutcome.unavailable(errorMessage: _lastErrorMessage);
    } on PlatformException catch (error) {
      _isStoreAvailable = false;
      _lastErrorMessage = error.message ?? error.code;
      return PurchaseOutcome.unavailable(errorMessage: _lastErrorMessage);
    }
  }

  /// 从原生返回的列表或字典结构中提取合法的商品元数据列表。
  List<StoreProductInfo> _parseProductList(Object? payload) {
    List<Object?>? items;
    if (payload is List<Object?>) {
      items = payload;
    } else if (payload is Map<Object?, Object?>) {
      final Object? nested = payload['products'];
      if (nested is List<Object?>) {
        items = nested;
      }
    }

    if (items == null) {
      return const <StoreProductInfo>[];
    }

    final List<StoreProductInfo> parsed = <StoreProductInfo>[];
    for (final Object? entry in items) {
      if (entry is Map<Object?, Object?>) {
        final StoreProductInfo? info = StoreProductInfo.tryFromMap(entry);
        if (info != null) {
          parsed.add(info);
        }
      }
    }
    return List<StoreProductInfo>.unmodifiable(parsed);
  }
}

/// 支持模拟器预览与离线单元测试的内存态内购账单桥接器。
///
/// 【职责说明】内置四个全球商品模拟目录，支持按测试需求注入商店可用性、购买成功、取消、挂起、不可用、报错及历史恢复场景。
/// 【设计模式】测试替身模式（Configurable Fake / Simulator Adapter）。
/// 【设计原则】里氏替换原则（LSP）与开闭原则（OCP），无需连网或登录商店沙盒账号即可验证完整内购状态机。
class SimulatedBillingBridge implements INativeBillingBridge {
  /// 构造可注入初始目录、商店可用状态、默认购买状态与预置已购权益的模拟账单桥接器。
  SimulatedBillingBridge({
    List<StoreProductInfo>? catalog,
    this.nextPurchaseStatus = PurchaseStatus.purchased,
    this.storeAvailable = true,
    Iterable<String>? initialOwnedNonConsumables,
  }) {
    final List<StoreProductInfo> seeds = catalog ?? defaultCatalog;
    for (final StoreProductInfo item in seeds) {
      _catalog[item.productId] = item;
    }
    if (initialOwnedNonConsumables != null) {
      _ownedNonConsumables.addAll(initialOwnedNonConsumables);
    }
  }

  /// 官方四个全球商品的默认英文模拟目录常量。
  static const List<StoreProductInfo> defaultCatalog = <StoreProductInfo>[
    StoreProductInfo(
      productId: BillingProductCatalog.founderPass,
      title: 'Founder Sanctuary Pass',
      description: 'Unlocks radiant conservatory crest and golden tuner skin.',
      formattedPrice: r'$4.99',
      rawPrice: 4.99,
      currencyCode: 'USD',
      isConsumable: false,
    ),
    StoreProductInfo(
      productId: BillingProductCatalog.astralMelodyPack,
      title: 'Astral Melody Encore Pack',
      description: 'Unlocks bonus celestial ensemble arrangements and aura.',
      formattedPrice: r'$2.99',
      rawPrice: 2.99,
      currencyCode: 'USD',
      isConsumable: false,
    ),
    StoreProductInfo(
      productId: BillingProductCatalog.shardsPouch,
      title: 'Resonance Shards Pouch',
      description: 'Grants 250 Resonance Shards for sanctuary treats.',
      formattedPrice: r'$0.99',
      rawPrice: 0.99,
      currencyCode: 'USD',
      isConsumable: true,
    ),
    StoreProductInfo(
      productId: BillingProductCatalog.shardsVault,
      title: 'Resonance Shards Vault',
      description:
          'Grants 1200 Resonance Shards for sanctuary treats and relic forging.',
      formattedPrice: r'$6.99',
      rawPrice: 6.99,
      currencyCode: 'USD',
      isConsumable: true,
    ),
  ];

  /// 内存商品目录映射表。
  final Map<String, StoreProductInfo> _catalog = <String, StoreProductInfo>{};

  /// 已成功购买或预置的非消耗型商品 ID 集合。
  final Set<String> _ownedNonConsumables = <String>{};

  /// 历史交易结果记录列表。
  final List<PurchaseOutcome> _history = <PurchaseOutcome>[];

  /// 下一次调用 `purchaseProduct` 时模拟返回的目标状态（如 `purchased`、`cancelled`、`error`）。
  PurchaseStatus nextPurchaseStatus;

  /// 模拟当前应用商店宿主整体是否可用（为 `false` 时查询返回空列表且购买/恢复返回 `unavailable`）。
  bool storeAvailable;

  /// 下一次调用 `restorePurchases` 时的可选覆盖状态，为空则正常返回 `restored`。
  PurchaseStatus? _nextRestoreOverrideStatus;

  /// 自增模拟交易流水计数器。
  int _transactionCounter = 0;

  /// 设置下一次恢复购买调用的可选异常覆盖状态，传入空值恢复正常恢复逻辑。
  set nextRestoreOverrideStatus(PurchaseStatus? value) {
    _nextRestoreOverrideStatus = value;
  }

  /// 获取当前模拟账号已拥有的非消耗型商品 ID 只读集合。
  Set<String> get ownedNonConsumables {
    return Set<String>.unmodifiable(_ownedNonConsumables);
  }

  /// 获取累计产生的模拟购买与恢复结果只读列表。
  List<PurchaseOutcome> get history {
    return List<PurchaseOutcome>.unmodifiable(_history);
  }

  /// 向模拟账号预置已拥有的非消耗型商品 ID，用于测试跨设备恢复场景。
  void seedOwnedNonConsumables(Iterable<String> productIds) {
    _ownedNonConsumables.addAll(productIds);
  }

  /// 按传入的商品 ID 顺序筛选并返回模拟目录中的可用商品元数据。
  @override
  Future<List<StoreProductInfo>> queryProducts({
    List<String> productIds = BillingProductCatalog.allProductIds,
  }) async {
    if (!storeAvailable || nextPurchaseStatus == PurchaseStatus.unavailable) {
      return const <StoreProductInfo>[];
    }
    final List<StoreProductInfo> matched = <StoreProductInfo>[];
    for (final String id in productIds) {
      final StoreProductInfo? info = _catalog[id];
      if (info != null && info.available) {
        matched.add(info);
      }
    }
    return List<StoreProductInfo>.unmodifiable(matched);
  }

  /// 按当前配置的模拟状态执行单品购买，并在成功时记录非消耗品所有权。
  @override
  Future<PurchaseOutcome> purchaseProduct(String productId) async {
    if (!storeAvailable) {
      final PurchaseOutcome unavailable = PurchaseOutcome.unavailable(
        productId: productId,
        errorMessage: 'Simulated store is unavailable',
      );
      _history.add(unavailable);
      return unavailable;
    }

    final StoreProductInfo? product = _catalog[productId];
    if (product == null || !product.available) {
      final PurchaseOutcome missing = PurchaseOutcome(
        status: product == null
            ? PurchaseStatus.error
            : PurchaseStatus.unavailable,
        productId: productId,
        errorMessage: product == null
            ? 'Unknown product identifier: $productId'
            : 'Requested product is marked unavailable: $productId',
      );
      _history.add(missing);
      return missing;
    }

    if (nextPurchaseStatus == PurchaseStatus.purchased) {
      _transactionCounter += 1;
      if (!product.isConsumable) {
        _ownedNonConsumables.add(productId);
      }
      final PurchaseOutcome success = PurchaseOutcome(
        status: PurchaseStatus.purchased,
        productId: productId,
        transactionId: 'sim_tx_${_transactionCounter.toString().padLeft(4, '0')}',
      );
      _history.add(success);
      return success;
    }

    final PurchaseOutcome nonSuccess = PurchaseOutcome(
      status: nextPurchaseStatus,
      productId: productId,
      errorMessage: 'Simulated purchase status: ${nextPurchaseStatus.wireKey}',
    );
    _history.add(nonSuccess);
    return nonSuccess;
  }

  /// 返回当前模拟账号已拥有的全部非消耗品恢复结果，支持商店不可用与强制异常覆盖。
  @override
  Future<PurchaseOutcome> restorePurchases() async {
    if (!storeAvailable) {
      final PurchaseOutcome unavailable = PurchaseOutcome.unavailable(
        errorMessage: 'Simulated store is unavailable',
      );
      _history.add(unavailable);
      return unavailable;
    }

    final PurchaseStatus? overrideStatus = _nextRestoreOverrideStatus;
    if (overrideStatus != null && overrideStatus != PurchaseStatus.restored) {
      final PurchaseOutcome overridden = PurchaseOutcome(
        status: overrideStatus,
        errorMessage: 'Simulated restore status: ${overrideStatus.wireKey}',
      );
      _history.add(overridden);
      return overridden;
    }

    final List<String> restoredList = _ownedNonConsumables.toList()..sort();
    _transactionCounter += 1;
    final PurchaseOutcome outcome = PurchaseOutcome(
      status: PurchaseStatus.restored,
      productId: restoredList.isNotEmpty ? restoredList.first : null,
      transactionId:
          'sim_restore_${_transactionCounter.toString().padLeft(4, '0')}',
      restoredProductIds: List<String>.unmodifiable(restoredList),
    );
    _history.add(outcome);
    return outcome;
  }
}

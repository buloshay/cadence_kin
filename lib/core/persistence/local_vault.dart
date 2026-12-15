import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// 本地持久化存储仓库抽象接口。
///
/// 【职责说明】为存档、设置、引导状态与成就进度提供带模式版本号与损坏回退保障的键值存取契约。
/// 【设计模式】仓储模式（Repository）抽象接口。
/// 【设计原则】依赖倒置原则（DIP）与里氏替换原则（LSP），磁盘实现与内存实现可无缝互换。
abstract interface class ILocalVault {
  /// 当前持久化数据包使用的模式版本号。
  int get schemaVersion;

  /// 读取指定键对应的 JSON 映射，若缺失、格式损坏或版本不匹配则安全返回回退默认值副本。
  Future<Map<String, Object?>> readJson(
    String key, {
    required Map<String, Object?> fallback,
  });

  /// 以带版本号信封序列化并持久化写入 JSON 映射。
  Future<void> writeJson(String key, Map<String, Object?> data);

  /// 读取指定键存储的原始字符串，不存在时返回 null。
  Future<String?> readString(String key);

  /// 持久化写入原始字符串键值。
  Future<void> writeString(String key, String value);

  /// 删除指定键对应的持久化条目。
  Future<void> remove(String key);

  /// 清空当前仓库命名空间下的全部数据。
  Future<void> clearAll();
}

/// 持久化信封编解码内部工具，统一封装版本校验与深拷贝逻辑。
class _VaultEnvelopeCodec {
  /// 当前持久化信封版本号。
  static const int currentSchemaVersion = 1;

  /// 命名空间键名前缀。
  static const String keyPrefix = 'cadence_kin.v1.';

  /// 为业务键名附加版本化命名空间前缀。
  static String qualifyKey(String key) => '$keyPrefix$key';

  /// 将数据封装为带版本号的 JSON 字符串。
  static String encodeEnvelope(Map<String, Object?> data) {
    return jsonEncode(<String, Object?>{
      'v': currentSchemaVersion,
      'data': data,
    });
  }

  /// 解析带版本号的 JSON 信封并在损坏或版本不匹配时回退默认值副本。
  static Map<String, Object?> decodeEnvelope(String? raw, Map<String, Object?> fallback) {
    if (raw == null || raw.isEmpty) {
      return _cloneMap(fallback);
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return _cloneMap(fallback);
      }
      final Object? version = decoded['v'];
      final Object? payload = decoded['data'];
      if (version != currentSchemaVersion || payload is! Map<String, dynamic>) {
        return _cloneMap(fallback);
      }
      return _cloneMap(Map<String, Object?>.from(payload));
    } on FormatException {
      return _cloneMap(fallback);
    } catch (_) {
      return _cloneMap(fallback);
    }
  }

  /// 递归深拷贝 JSON 映射以防止调用方意外修改回退常量。
  static Map<String, Object?> _cloneMap(Map<String, Object?> source) {
    final Map<String, Object?> copy = <String, Object?>{};
    source.forEach((String k, Object? v) {
      copy[k] = _cloneValue(v);
    });
    return copy;
  }

  static Object? _cloneValue(Object? value) {
    if (value is Map<String, Object?>) {
      return _cloneMap(value);
    }
    if (value is Map<String, dynamic>) {
      return _cloneMap(Map<String, Object?>.from(value));
    }
    if (value is List<Object?>) {
      return value.map<Object?>(_cloneValue).toList();
    }
    return value;
  }
}

/// 基于 SharedPreferences 的本地持久化存储实现。
///
/// 【职责说明】通过串行写队列避免并发写入竞态，为移动端提供版本化且容错的键值持久化能力。
/// 【设计模式】仓储模式（Repository）与串行队列适配器（Serial Queue Adapter）。
/// 【设计原则】里氏替换原则（LSP）与单一职责原则（SRP），严格隔离平台存储细节与异常处理。
class SharedPrefsLocalVault implements ILocalVault {
  /// 使用已初始化的 SharedPreferences 实例构造本地仓库。
  SharedPrefsLocalVault(this._prefs);

  /// 异步获取平台 SharedPreferences 并创建仓库实例的工厂方法。
  static Future<SharedPrefsLocalVault> open() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return SharedPrefsLocalVault(prefs);
  }

  final SharedPreferences _prefs;

  /// 串行写任务队列尾部句柄。
  Future<void> _writeChain = Future<void>.value();

  @override
  int get schemaVersion => _VaultEnvelopeCodec.currentSchemaVersion;

  /// 将写操作依次追加至串行队列末尾以避免并发覆盖。
  Future<T> _enqueueWrite<T>(Future<T> Function() action) {
    final Completer<T> completer = Completer<T>();
    _writeChain = _writeChain.then((_) async {
      try {
        final T result = await action();
        completer.complete(result);
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  @override
  Future<Map<String, Object?>> readJson(
    String key, {
    required Map<String, Object?> fallback,
  }) async {
    await _writeChain;
    final String? raw = _prefs.getString(_VaultEnvelopeCodec.qualifyKey(key));
    return _VaultEnvelopeCodec.decodeEnvelope(raw, fallback);
  }

  @override
  Future<void> writeJson(String key, Map<String, Object?> data) {
    final String encoded = _VaultEnvelopeCodec.encodeEnvelope(data);
    return _enqueueWrite<void>(() async {
      await _prefs.setString(_VaultEnvelopeCodec.qualifyKey(key), encoded);
    });
  }

  @override
  Future<String?> readString(String key) async {
    await _writeChain;
    return _prefs.getString(_VaultEnvelopeCodec.qualifyKey(key));
  }

  @override
  Future<void> writeString(String key, String value) {
    return _enqueueWrite<void>(() async {
      await _prefs.setString(_VaultEnvelopeCodec.qualifyKey(key), value);
    });
  }

  @override
  Future<void> remove(String key) {
    return _enqueueWrite<void>(() async {
      await _prefs.remove(_VaultEnvelopeCodec.qualifyKey(key));
    });
  }

  @override
  Future<void> clearAll() {
    return _enqueueWrite<void>(() async {
      final List<String> matchingKeys = _prefs
          .getKeys()
          .where((String k) => k.startsWith(_VaultEnvelopeCodec.keyPrefix))
          .toList();
      for (final String k in matchingKeys) {
        await _prefs.remove(k);
      }
    });
  }
}

/// 基于内存映射的离线与测试专用存储实现。
///
/// 【职责说明】在单元测试、预渲染或磁盘不可用场景提供与磁盘仓库语义完全一致的快速内存存取。
/// 【设计模式】仓储模式（Repository）内存替身（In-Memory Fake）。
/// 【设计原则】里氏替换原则（LSP），完整复现版本信封校验与损坏 JSON 安全回退行为。
class InMemoryLocalVault implements ILocalVault {
  /// 构造空的内存持久化仓库。
  InMemoryLocalVault();

  /// 内存键值存储映射。
  final Map<String, String> _storage = <String, String>{};

  @override
  int get schemaVersion => _VaultEnvelopeCodec.currentSchemaVersion;

  /// 当前已存储的原始键数量，便于测试断言。
  int get entryCount => _storage.length;

  /// 仅用于测试场景：直接向底层映射注入原始字符串以模拟磁盘数据损坏。
  void injectRawForTesting(String key, String rawPayload) {
    _storage[_VaultEnvelopeCodec.qualifyKey(key)] = rawPayload;
  }

  @override
  Future<Map<String, Object?>> readJson(
    String key, {
    required Map<String, Object?> fallback,
  }) async {
    final String? raw = _storage[_VaultEnvelopeCodec.qualifyKey(key)];
    return _VaultEnvelopeCodec.decodeEnvelope(raw, fallback);
  }

  @override
  Future<void> writeJson(String key, Map<String, Object?> data) async {
    _storage[_VaultEnvelopeCodec.qualifyKey(key)] =
        _VaultEnvelopeCodec.encodeEnvelope(data);
  }

  @override
  Future<String?> readString(String key) async {
    return _storage[_VaultEnvelopeCodec.qualifyKey(key)];
  }

  @override
  Future<void> writeString(String key, String value) async {
    _storage[_VaultEnvelopeCodec.qualifyKey(key)] = value;
  }

  @override
  Future<void> remove(String key) async {
    _storage.remove(_VaultEnvelopeCodec.qualifyKey(key));
  }

  @override
  Future<void> clearAll() async {
    _storage.clear();
  }
}

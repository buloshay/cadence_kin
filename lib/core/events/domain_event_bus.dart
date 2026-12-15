import 'dart:async';

import 'domain_event.dart';

/// 领域事件总线抽象接口。
///
/// 【职责说明】定义发布领域事件、按类型过滤订阅与安全释放资源的核心契约。
/// 【设计模式】观察者模式（Observer）主题接口。
/// 【设计原则】依赖倒置原则（DIP）与接口隔离原则（ISP），业务层仅依赖事件总线抽象。
abstract interface class IDomainEventBus {
  /// 向所有匹配的订阅者发布一条领域事件。
  void publish(DomainEvent event);

  /// 订阅特定子类型的领域事件流。
  Stream<T> on<T extends DomainEvent>();

  /// 获取包含全部领域事件的只读广播流。
  Stream<DomainEvent> get stream;

  /// 标识当前事件总线是否已释放。
  bool get isDisposed;

  /// 释放底层流控制器，避免测试环境 FakeAsync 或内存泄漏。
  Future<void> dispose();
}

/// 基于广播流实现的领域事件总线。
///
/// 【职责说明】提供支持同步与异步派发模式的事件总线实现，并在释放后安全吞掉迟到发布。
/// 【设计模式】观察者模式（Observer）具体发布者。
/// 【设计原则】里氏替换原则（LSP）与单一职责原则（SRP），严格管理广播流生命周期。
class StreamDomainEventBus implements IDomainEventBus {
  /// 构造流式领域事件总线，默认使用同步派发以保证战斗帧内即时响应与测试可控。
  StreamDomainEventBus({bool sync = true})
      : _controller = StreamController<DomainEvent>.broadcast(sync: sync);

  /// 底层广播流控制器实例。
  final StreamController<DomainEvent> _controller;
  bool _isDisposed = false;
  int _publishedCount = 0;

  /// 已成功派发的事件累计数量，便于诊断与测试断言。
  int get publishedCount => _publishedCount;

  @override
  bool get isDisposed => _isDisposed;

  @override
  Stream<DomainEvent> get stream => _controller.stream;

  @override
  void publish(DomainEvent event) {
    if (_isDisposed || _controller.isClosed) {
      return;
    }
    _publishedCount += 1;
    _controller.add(event);
  }

  @override
  Stream<T> on<T extends DomainEvent>() {
    return _controller.stream
        .where((DomainEvent event) => event is T)
        .cast<T>();
  }

  @override
  Future<void> dispose() async {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    await _controller.close();
  }
}

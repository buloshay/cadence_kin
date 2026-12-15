import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get_it/get_it.dart';

import '../commands/game_command.dart';
import '../events/domain_event_bus.dart';
import '../models/core_types.dart';
import '../persistence/local_vault.dart';

/// 核心服务定位与依赖注入管理器。
///
/// 【职责说明】封装 GetIt 容器注册、查询与重置流程，为非 Widget 领域服务提供统一装配入口。
/// 【设计模式】服务定位器模式（Service Locator）与组合根（Composition Root）。
/// 【设计原则】依赖倒置原则（DIP）与单一职责原则（SRP），仅按抽象接口暴露核心单例。
class ServiceLocator {
  /// 构造绑定到指定 GetIt 实例的服务定位器，默认使用全局实例。
  ServiceLocator({GetIt? container}) : _container = container ?? GetIt.instance;

  /// 全局默认服务定位器单例。
  static final ServiceLocator instance = ServiceLocator();

  final GetIt _container;

  /// 注册核心基础设施服务，支持注入自定义替身并可选重置既有注册表。
  Future<void> registerCoreServices({
    ILocalVault? vault,
    IDomainEventBus? eventBus,
    CommandHistoryStack? commandHistory,
    bool resetExisting = false,
  }) async {
    if (resetExisting) {
      await reset();
    }

    if (!_container.isRegistered<ILocalVault>()) {
      _container.registerSingleton<ILocalVault>(
        vault ?? InMemoryLocalVault(),
      );
    }

    if (!_container.isRegistered<IDomainEventBus>()) {
      _container.registerSingleton<IDomainEventBus>(
        eventBus ?? StreamDomainEventBus(),
        dispose: (IDomainEventBus bus) => bus.dispose(),
      );
    }

    if (!_container.isRegistered<CommandHistoryStack>()) {
      _container.registerSingleton<CommandHistoryStack>(
        commandHistory ?? CommandHistoryStack(),
      );
    }
  }

  /// 检查指定抽象类型是否已在容器中完成注册。
  bool isRegistered<T extends Object>() => _container.isRegistered<T>();

  /// 按类型解析已注册的核心服务实例。
  T get<T extends Object>() => _container.get<T>();

  /// 若容器内已存在该类型则先注销，再重新注册新单例。
  Future<void> replaceSingleton<T extends Object>(T instance) async {
    if (_container.isRegistered<T>()) {
      await _container.unregister<T>();
    }
    _container.registerSingleton<T>(instance);
  }

  /// 重置容器并安全触发已注册单例的释放钩子。
  Future<void> reset() async {
    await _container.reset();
  }
}

/// 提供全局领域事件总线的 Riverpod Provider。
final Provider<IDomainEventBus> domainEventBusProvider =
    Provider<IDomainEventBus>((Ref ref) {
  if (ServiceLocator.instance.isRegistered<IDomainEventBus>()) {
    return ServiceLocator.instance.get<IDomainEventBus>();
  }
  /// 在未注册全局单例时创建按容器生命周期管理的独立事件总线。
  final StreamDomainEventBus bus = StreamDomainEventBus();
  ref.onDispose(() {
    unawaited(bus.dispose());
  });
  return bus;
});

/// 提供本地持久化仓库的 Riverpod Provider。
final Provider<ILocalVault> localVaultProvider = Provider<ILocalVault>((Ref ref) {
  if (ServiceLocator.instance.isRegistered<ILocalVault>()) {
    return ServiceLocator.instance.get<ILocalVault>();
  }
  return InMemoryLocalVault();
});

/// 提供命令撤销重做历史栈的 Riverpod Provider。
final Provider<CommandHistoryStack> commandHistoryProvider =
    Provider<CommandHistoryStack>((Ref ref) {
  if (ServiceLocator.instance.isRegistered<CommandHistoryStack>()) {
    return ServiceLocator.instance.get<CommandHistoryStack>();
  }
  return CommandHistoryStack();
});

/// 管理玩家声画延迟与节奏辅助配置的状态 Provider。
final StateProvider<AudioLatencyProfile> audioLatencyProfileProvider =
    StateProvider<AudioLatencyProfile>((Ref ref) {
  return AudioLatencyProfile.defaults;
});

/// 管理当前双极视觉主题模式的状态 Provider。
final StateProvider<ThemeModeId> themeModeProvider =
    StateProvider<ThemeModeId>((Ref ref) {
  return ThemeModeId.twilightConservatory;
});

/// 管理当前战斗操控方案的状态 Provider。
final StateProvider<ControlScheme> controlSchemeProvider =
    StateProvider<ControlScheme>((Ref ref) {
  return ControlScheme.oneThumbHybrid;
});

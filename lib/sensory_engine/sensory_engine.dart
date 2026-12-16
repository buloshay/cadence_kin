import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/core.dart';
import 'channels/native_billing_bridge.dart';
import 'channels/native_sensory_bridge.dart';
import 'dispatcher/sensory_feedback_dispatcher.dart';
import 'playback/midi_playback_controller.dart';
import 'strategies/sensory_material_strategy.dart';

export 'channels/native_billing_bridge.dart';
export 'channels/native_sensory_bridge.dart';
export 'dispatcher/sensory_feedback_dispatcher.dart';
export 'midi/midi_engine.dart';
export 'playback/midi_playback_controller.dart';
export 'strategies/sensory_material_strategy.dart';

/// 多感官音频、触觉与账单引擎层元数据描述符。
///
/// 【职责说明】集中声明多感官引擎版本号、双端原生通道名称、可用音色策略标识与全球内购商品清单。
/// 【设计模式】外观模式（Facade）聚合导出入口与不可变引擎清单描述符。
/// 【设计原则】单一职责原则（SRP）与迪米特法则（LoD），上层业务只需导入 `sensory_engine.dart` 即可获得完整多感官能力。
class SensoryEngineManifest {
  /// 私有构造器，防止外部实例化纯静态元数据描述符。
  const SensoryEngineManifest._();

  /// 多感官引擎语义化版本号。
  static const String engineVersion = '1.0.0';

  /// 原生音频与触觉方法通道名称。
  static const String sensoryChannel = MethodChannelSensoryBridge.channelName;

  /// 原生全球内购账单方法通道名称。
  static const String billingChannel = MethodChannelBillingBridge.channelName;

  /// 官方内置的全部音色材质策略英文标识列表。
  static const List<String> availableStrategies = <String>[
    SolarHarpStrategy.id,
    TideFluteStrategy.id,
    AstralCarillonStrategy.id,
    EmberDrumStrategy.id,
    PercussionKitStrategy.id,
  ];

  /// 生成用于启动自检与诊断面板的结构化摘要映射。
  static Map<String, Object> describe() {
    return <String, Object>{
      'layer': 'sensory_engine',
      'version': engineVersion,
      'sensoryChannel': sensoryChannel,
      'billingChannel': billingChannel,
      'availableStrategies': availableStrategies,
      'billingProductCount': BillingProductCatalog.allProductIds.length,
    };
  }
}

/// 内部 Riverpod 依赖装配工厂，统一管理多感官桥接、策略、分发器与回放控制器的构建与销毁生命周期。
class _SensoryProviderWiring {
  /// 私有构造器，禁止外部实例化内部装配工厂。
  const _SensoryProviderWiring._();

  /// 解析原生音频与触觉桥接实例，优先复用 `ServiceLocator` 已注册替身。
  static INativeSensoryBridge resolveSensoryBridge(Ref ref) {
    if (ServiceLocator.instance.isRegistered<INativeSensoryBridge>()) {
      return ServiceLocator.instance.get<INativeSensoryBridge>();
    }
    return MethodChannelSensoryBridge();
  }

  /// 解析原生内购账单桥接实例，优先复用 `ServiceLocator` 已注册替身。
  static INativeBillingBridge resolveBillingBridge(Ref ref) {
    if (ServiceLocator.instance.isRegistered<INativeBillingBridge>()) {
      return ServiceLocator.instance.get<INativeBillingBridge>();
    }
    return MethodChannelBillingBridge();
  }

  /// 解析音色与触觉材质策略注册表实例。
  static SensoryMaterialRegistry resolveMaterialRegistry(Ref ref) {
    if (ServiceLocator.instance.isRegistered<SensoryMaterialRegistry>()) {
      return ServiceLocator.instance.get<SensoryMaterialRegistry>();
    }
    return SensoryMaterialRegistry();
  }

  /// 构建并绑定多感官反馈分发器，自动监听 `audioLatencyProfileProvider` 更新与容器销毁。
  static SensoryFeedbackDispatcher buildDispatcher(Ref ref) {
    final IDomainEventBus eventBus = ref.watch(domainEventBusProvider);
    final INativeSensoryBridge sensoryBridge = ref.watch(
      nativeSensoryBridgeProvider,
    );
    final SensoryMaterialRegistry registry = ref.watch(
      sensoryMaterialRegistryProvider,
    );
    final AudioLatencyProfile initialProfile = ref.read(
      audioLatencyProfileProvider,
    );

    final SensoryFeedbackDispatcher dispatcher = SensoryFeedbackDispatcher(
      eventBus: eventBus,
      sensoryBridge: sensoryBridge,
      materialRegistry: registry,
      initialProfile: initialProfile,
    );

    ref.listen<AudioLatencyProfile>(
      audioLatencyProfileProvider,
      (AudioLatencyProfile? previous, AudioLatencyProfile next) {
        dispatcher.updateLatencyProfile(next);
      },
    );

    ref.onDispose(() {
      unawaited(dispatcher.dispose());
    });

    return dispatcher;
  }

  /// 构建并绑定多声部 MIDI 回放控制器，自动同步延迟变速配置并在销毁时安全停止。
  static MidiPlaybackController buildPlaybackController(Ref ref) {
    final IDomainEventBus eventBus = ref.watch(domainEventBusProvider);
    final INativeSensoryBridge sensoryBridge = ref.watch(
      nativeSensoryBridgeProvider,
    );
    final SensoryMaterialRegistry registry = ref.watch(
      sensoryMaterialRegistryProvider,
    );
    final AudioLatencyProfile initialProfile = ref.read(
      audioLatencyProfileProvider,
    );

    final MidiPlaybackController controller = MidiPlaybackController(
      eventBus: eventBus,
      sensoryBridge: sensoryBridge,
      materialRegistry: registry,
      latencyProfile: initialProfile,
    );

    ref.listen<AudioLatencyProfile>(
      audioLatencyProfileProvider,
      (AudioLatencyProfile? previous, AudioLatencyProfile next) {
        controller.applyLatencyProfile(next);
      },
    );

    ref.onDispose(() {
      unawaited(controller.stop());
    });

    return controller;
  }
}

/// 提供双端原生音频与触觉桥接器的 Riverpod Provider。
final Provider<INativeSensoryBridge> nativeSensoryBridgeProvider =
    Provider<INativeSensoryBridge>(_SensoryProviderWiring.resolveSensoryBridge);

/// 提供全球双端内购账单桥接器的 Riverpod Provider。
final Provider<INativeBillingBridge> nativeBillingBridgeProvider =
    Provider<INativeBillingBridge>(_SensoryProviderWiring.resolveBillingBridge);

/// 提供音色与触觉材质策略注册表的 Riverpod Provider。
final Provider<SensoryMaterialRegistry> sensoryMaterialRegistryProvider =
    Provider<SensoryMaterialRegistry>(
      _SensoryProviderWiring.resolveMaterialRegistry,
    );

/// 提供自动订阅领域事件总线并联动声画延迟配置的多感官反馈分发器 Provider。
final Provider<SensoryFeedbackDispatcher> sensoryDispatcherProvider =
    Provider<SensoryFeedbackDispatcher>(_SensoryProviderWiring.buildDispatcher);

/// 提供支持 Live Ensemble Mixer 单声部静音/独奏与延迟配置联动的 MIDI 回放调度器 Provider。
final Provider<MidiPlaybackController> midiPlaybackControllerProvider =
    Provider<MidiPlaybackController>(
      _SensoryProviderWiring.buildPlaybackController,
    );

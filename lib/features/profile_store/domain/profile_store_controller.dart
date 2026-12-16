import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/core.dart';
import '../../../sensory_engine/sensory_engine.dart';
import 'profile_store_models.dart';

/// 个人档案成就追踪与全球应用内购买状态控制器。
///
/// 【职责说明】订阅 `IDomainEventBus` 实时累积 18 项全球成就进度并在首次达标时广播 `AchievementUnlockedEvent`；
/// 桥接 `INativeBillingBridge` 完成 StoreKit 2 / Play Billing 7 商品加载、购买发放、非消耗品恢复及 `ILocalVault` 持久化。
/// 【设计模式】观察者模式（Observer 事件订阅与解锁广播）结合桥接模式（Bridge 跨端账单调用）。
/// 【设计原则】单一职责原则（SRP）、依赖倒置原则（DIP）与迪米特法则（LoD），通过显式回调发放碎片与曲包而不耦合养成或战斗模块。
class ProfileStoreController extends StateNotifier<VaultEntitlementState> {
  /// 构造档案与商店控制器，立即建立领域事件总线观察者订阅。
  ProfileStoreController({
    required ILocalVault vault,
    required IDomainEventBus eventBus,
    required INativeBillingBridge billingBridge,
    this.onShardsGranted,
    this.onAstralPackChanged,
    DateTime Function()? clock,
  })  : _vault = vault,
        _eventBus = eventBus,
        _billingBridge = billingBridge,
        _clock = clock ?? DateTime.now,
        super(VaultEntitlementState.initial()) {
    _eventSubscription = _eventBus.stream.listen(_handleDomainEvent);
  }

  /// 本地持久化存储仓库抽象依赖。
  final ILocalVault _vault;

  /// 全局领域事件总线抽象依赖。
  final IDomainEventBus _eventBus;

  /// 原生或模拟内购账单桥接抽象依赖。
  final INativeBillingBridge _billingBridge;

  /// 可选时钟注入函数，便于测试确定性生成解锁时间戳。
  final DateTime Function() _clock;

  /// 发放共鸣碎片奖励（购买碎片袋或手动领取成就奖励）时的外部通知回调。
  final ValueChanged<int>? onShardsGranted;

  /// 星穹旋律曲包解锁状态变更时的外部通知回调。
  final ValueChanged<bool>? onAstralPackChanged;

  /// 领域事件总线订阅句柄。
  StreamSubscription<DomainEvent>? _eventSubscription;

  /// 从 `ILocalVault` 异步读取并合并已保存的内购权益与 18 项成就进度。
  Future<void> hydrateFromVault() async {
    final Map<String, Object?> fallback = VaultEntitlementState.initial().toJson();
    final Map<String, Object?> stored = await _vault.readJson(
      VaultEntitlementState.vaultStorageKey,
      fallback: fallback,
    );
    if (!mounted) {
      return;
    }
    final bool hadAstral = state.hasAstralMelodyPack;
    final VaultEntitlementState hydrated = VaultEntitlementState.fromJson(
      stored,
      products: state.products,
      storeAvailable: state.storeAvailable,
      billingInFlight: state.billingInFlight,
      lastBillingNotice: state.lastBillingNotice,
    );
    state = hydrated;
    if (!hadAstral && hydrated.hasAstralMelodyPack) {
      onAstralPackChanged?.call(true);
    }
  }

  /// 将当前非消耗品权益、消耗品计数与全部成就进度持久化写入 `ILocalVault`。
  Future<void> persistToVault() async {
    await _vault.writeJson(
      VaultEntitlementState.vaultStorageKey,
      state.toJson(),
    );
  }

  /// 向原生或模拟商店查询全部 4 项全球商品详情，商店离线或异常时安全降级不崩溃。
  Future<void> loadStoreCatalog() async {
    if (!mounted) {
      return;
    }
    state = state.copyWith(billingInFlight: true);
    try {
      final List<StoreProductInfo> queried = await _billingBridge.queryProducts(
        productIds: BillingProductCatalog.allProductIds,
      );
      if (!mounted) {
        return;
      }
      final List<StoreProductInfo> availableProducts = queried
          .where((StoreProductInfo item) => item.available)
          .toList();
      if (availableProducts.isEmpty) {
        state = state.copyWith(
          products: const <StoreProductInfo>[],
          storeAvailable: false,
          billingInFlight: false,
          lastBillingNotice:
              'Store offline preview active. Connect to App Store or Google Play for live checkout.',
        );
        return;
      }
      state = state.copyWith(
        products: availableProducts,
        storeAvailable: true,
        billingInFlight: false,
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        products: const <StoreProductInfo>[],
        storeAvailable: false,
        billingInFlight: false,
        lastBillingNotice:
            'Store service is currently unavailable on this device.',
      );
    }
  }

  /// 发起指定商品 ID 的内购流程，处理购买成功发放、取消、挂起、离线与报错全分支。
  Future<PurchaseOutcome> purchaseProduct(String productId) async {
    if (state.billingInFlight) {
      return PurchaseOutcome(
        status: PurchaseStatus.pending,
        productId: productId,
        errorMessage: 'A store request is already in progress.',
      );
    }
    if (state.isProductOwned(productId)) {
      const String ownedNotice =
          'This permanent conservatory pass is already active on your vault.';
      state = state.copyWith(lastBillingNotice: ownedNotice);
      return PurchaseOutcome(
        status: PurchaseStatus.restored,
        productId: productId,
      );
    }

    state = state.copyWith(billingInFlight: true, clearBillingNotice: true);
    PurchaseOutcome outcome;
    try {
      outcome = await _billingBridge.purchaseProduct(productId);
    } catch (error) {
      outcome = PurchaseOutcome.unavailable(
        productId: productId,
        errorMessage: 'Billing bridge error: $error',
      );
    }

    if (!mounted) {
      return outcome;
    }

    switch (outcome.status) {
      case PurchaseStatus.purchased:
      case PurchaseStatus.restored:
        final String resolvedId = outcome.productId ?? productId;
        _applySuccessfulProductDelivery(
          productId: resolvedId,
          isRestore: outcome.status == PurchaseStatus.restored,
        );
        await persistToVault();
      case PurchaseStatus.cancelled:
        state = state.copyWith(
          billingInFlight: false,
          lastBillingNotice: 'Purchase cancelled. No charges were made.',
        );
      case PurchaseStatus.pending:
        state = state.copyWith(
          billingInFlight: false,
          lastBillingNotice:
              'Purchase is pending store approval and will unlock once verified.',
        );
      case PurchaseStatus.unavailable:
        state = state.copyWith(
          storeAvailable: false,
          billingInFlight: false,
          lastBillingNotice:
              'Store Offline: live purchases are unavailable in this environment.',
        );
      case PurchaseStatus.error:
        state = state.copyWith(
          billingInFlight: false,
          lastBillingNotice: outcome.errorMessage ??
              'Purchase could not be completed. Please try again.',
        );
    }
    return outcome;
  }

  /// 调用应用商店恢复当前账号的历史购买权益（符合 Apple App Store 审核条款 3.1.1）。
  Future<PurchaseOutcome> restorePurchases() async {
    if (state.billingInFlight) {
      return const PurchaseOutcome(
        status: PurchaseStatus.pending,
        errorMessage: 'A store request is already in progress.',
      );
    }

    state = state.copyWith(billingInFlight: true, clearBillingNotice: true);
    PurchaseOutcome outcome;
    try {
      outcome = await _billingBridge.restorePurchases();
    } catch (error) {
      outcome = PurchaseOutcome.unavailable(
        errorMessage: 'Unable to reach store for restore: $error',
      );
    }

    if (!mounted) {
      return outcome;
    }

    switch (outcome.status) {
      case PurchaseStatus.restored:
      case PurchaseStatus.purchased:
        final Set<String> restoredIds = <String>{
          ...outcome.restoredProductIds,
          if (outcome.productId != null && outcome.productId!.isNotEmpty)
            outcome.productId!,
        };

        if (restoredIds.isEmpty) {
          state = state.copyWith(
            billingInFlight: false,
            lastBillingNotice: 'No previous non-consumable purchases found.',
          );
          return outcome;
        }

        bool nextFounder = state.hasFounderPass;
        bool nextAstral = state.hasAstralMelodyPack;
        int nextConsumables = state.consumablePurchaseCount;
        final bool hadAstral = state.hasAstralMelodyPack;
        int grantedShardsTotal = 0;

        for (final String id in restoredIds) {
          if (id == BillingProductCatalog.founderPass) {
            nextFounder = true;
          } else if (id == BillingProductCatalog.astralMelodyPack) {
            nextAstral = true;
          } else if (BillingProductCatalog.isConsumableProduct(id)) {
            final int grant = StoreCatalogSpec.shardGrantFor(id);
            if (grant > 0) {
              nextConsumables += 1;
              grantedShardsTotal += grant;
            }
          }
        }

        state = state.copyWith(
          hasFounderPass: nextFounder,
          hasAstralMelodyPack: nextAstral,
          consumablePurchaseCount: nextConsumables,
          storeAvailable: true,
          billingInFlight: false,
          lastBillingNotice: 'Purchases restored.',
        );

        if (!hadAstral && nextAstral) {
          onAstralPackChanged?.call(true);
        }
        if (grantedShardsTotal > 0) {
          onShardsGranted?.call(grantedShardsTotal);
        }

        _advanceAchievements(
          increments: const <String, int>{
            AchievementCatalog.founderSupporter: 1,
          },
          timestampMs: _clock().millisecondsSinceEpoch,
          persistImmediately: false,
        );
        await persistToVault();

      case PurchaseStatus.unavailable:
        state = state.copyWith(
          storeAvailable: false,
          billingInFlight: false,
          lastBillingNotice:
              'Store Offline: unable to restore purchases without store connection.',
        );
      case PurchaseStatus.cancelled:
        state = state.copyWith(
          billingInFlight: false,
          lastBillingNotice: 'Restore purchases cancelled.',
        );
      case PurchaseStatus.pending:
        state = state.copyWith(
          billingInFlight: false,
          lastBillingNotice: 'Restore request is pending store verification.',
        );
      case PurchaseStatus.error:
        state = state.copyWith(
          billingInFlight: false,
          lastBillingNotice: outcome.errorMessage ??
              'Could not restore purchases at this time.',
        );
    }

    return outcome;
  }

  /// 领取指定已解锁成就的共鸣碎片奖励，保证幂等单次发放并立即落盘。
  bool claimAchievementReward(String achievementId) {
    final AchievementDefinition? definition =
        AchievementCatalog.byId(achievementId);
    if (definition == null) {
      return false;
    }
    final AchievementProgress current = state.progressFor(achievementId);
    if (!current.unlocked || current.claimed) {
      return false;
    }

    final Map<String, AchievementProgress> updatedMap =
        Map<String, AchievementProgress>.of(state.progressById);
    updatedMap[achievementId] = current.copyWith(claimed: true);

    state = state.copyWith(
      progressById: updatedMap,
      lastBillingNotice:
          'Claimed +${definition.rewardShards} Resonance Shards: ${definition.title}.',
    );
    onShardsGranted?.call(definition.rewardShards);
    unawaited(persistToVault());
    return true;
  }

  /// 供战役与无尽回响模块确定性同步通关数、总星数与无尽最高波次里程碑。
  void recordCampaignMilestones({
    int? clearedStages,
    int? totalStars,
    int? bestEncoreWave,
  }) {
    final Map<String, int> highWaterTargets = <String, int>{};
    if (clearedStages != null && clearedStages > 0) {
      highWaterTargets[AchievementCatalog.stageClear1] = clearedStages;
      highWaterTargets[AchievementCatalog.stageClear10] = clearedStages;
    }
    if (totalStars != null && totalStars > 0) {
      highWaterTargets[AchievementCatalog.stageStars30] = totalStars;
    }
    if (bestEncoreWave != null && bestEncoreWave > 0) {
      highWaterTargets[AchievementCatalog.encoreWave3] = bestEncoreWave;
    }
    if (highWaterTargets.isEmpty) {
      return;
    }
    _advanceAchievements(
      highWaterMarks: highWaterTargets,
      timestampMs: _clock().millisecondsSinceEpoch,
    );
  }

  /// 手动关闭顶部商店或领奖提示横幅。
  void dismissBillingNotice() {
    state = state.copyWith(clearBillingNotice: true);
  }

  /// 处理单品购买成功或单品恢复后的权益落地、碎片回调及赞助者成就推进。
  void _applySuccessfulProductDelivery({
    required String productId,
    required bool isRestore,
  }) {
    bool nextFounder = state.hasFounderPass;
    bool nextAstral = state.hasAstralMelodyPack;
    final bool hadAstral = state.hasAstralMelodyPack;
    int nextConsumables = state.consumablePurchaseCount;
    int shardGrant = 0;
    String notice = isRestore ? 'Purchases restored.' : 'Purchase complete.';

    if (productId == BillingProductCatalog.founderPass) {
      nextFounder = true;
      notice = 'Founder Sanctuary Pass unlocked permanently.';
    } else if (productId == BillingProductCatalog.astralMelodyPack) {
      nextAstral = true;
      notice = 'Astral Melody Encore Pack unlocked permanently.';
    } else if (productId == BillingProductCatalog.shardsPouch) {
      shardGrant = StoreCatalogSpec.shardsPouchGrant;
      nextConsumables += 1;
      notice = '+250 Resonance Shards delivered to your sanctuary.';
    } else if (productId == BillingProductCatalog.shardsVault) {
      shardGrant = StoreCatalogSpec.shardsVaultGrant;
      nextConsumables += 1;
      notice = '+1200 Resonance Shards delivered to your sanctuary.';
    }

    state = state.copyWith(
      hasFounderPass: nextFounder,
      hasAstralMelodyPack: nextAstral,
      consumablePurchaseCount: nextConsumables,
      storeAvailable: true,
      billingInFlight: false,
      lastBillingNotice: notice,
    );

    if (!hadAstral && nextAstral) {
      onAstralPackChanged?.call(true);
    }
    if (shardGrant > 0) {
      onShardsGranted?.call(shardGrant);
    }

    _advanceAchievements(
      increments: const <String, int>{
        AchievementCatalog.founderSupporter: 1,
      },
      timestampMs: _clock().millisecondsSinceEpoch,
      persistImmediately: false,
    );
  }

  /// 响应领域事件总线广播，将战斗、庇护所与新手引导事件映射为成就进度增量。
  void _handleDomainEvent(DomainEvent event) {
    if (!mounted) {
      return;
    }
    switch (event) {
      case CombatStrikeEvent():
        final Map<String, int> delta = <String, int>{
          AchievementCatalog.firstStrike: 1,
          if (event.judgment == BeatJudgment.perfect) ...<String, int>{
            AchievementCatalog.perfect25: 1,
            AchievementCatalog.perfect150: 1,
          },
        };
        _advanceAchievements(
          increments: delta,
          timestampMs: event.timestampMs,
        );

      case ParrySuccessEvent():
        _advanceAchievements(
          increments: const <String, int>{
            AchievementCatalog.parry5: 1,
            AchievementCatalog.parry40: 1,
          },
          timestampMs: event.timestampMs,
        );

      case DashEvadeEvent():
        _advanceAchievements(
          increments: const <String, int>{
            AchievementCatalog.dash15: 1,
          },
          timestampMs: event.timestampMs,
        );

      case BossPhaseShiftEvent():
        _advanceAchievements(
          increments: const <String, int>{
            AchievementCatalog.bossPhases4: 1,
          },
          timestampMs: event.timestampMs,
        );

      case KinPettedEvent():
        _advanceAchievements(
          increments: const <String, int>{
            AchievementCatalog.pet10: 1,
          },
          timestampMs: event.timestampMs,
        );

      case KinFedEvent():
        _advanceAchievements(
          increments: const <String, int>{
            AchievementCatalog.feed5: 1,
            AchievementCatalog.feed20: 1,
          },
          timestampMs: event.timestampMs,
        );

      case KinEvolvedEvent():
        final Map<String, int> marks = <String, int>{};
        if (event.toTier == KinEvolutionTier.resonant ||
            event.toTier == KinEvolutionTier.ascended) {
          marks[AchievementCatalog.evolveResonant] = 1;
        }
        if (event.toTier == KinEvolutionTier.ascended) {
          marks[AchievementCatalog.evolveAscended] = 1;
        }
        if (marks.isNotEmpty) {
          _advanceAchievements(
            highWaterMarks: marks,
            timestampMs: event.timestampMs,
          );
        }

      case OnboardingStepCompletedEvent():
        final String stepKey = event.stepId.toLowerCase();
        final bool isGraduation = !event.skipped &&
            (stepKey == 'graduation' ||
                stepKey == 'calibration' ||
                stepKey == 'completed' ||
                event.stepIndex >= 5);
        if (isGraduation) {
          _advanceAchievements(
            highWaterMarks: const <String, int>{
              AchievementCatalog.onboardingGrad: 1,
            },
            timestampMs: event.timestampMs,
          );
        }

      case BeatTickEvent():
      case AchievementUnlockedEvent():
      case MidiStemNoteEvent():
        break;
    }
  }

  /// 原子更新一项或多项成就进度，首次跨过阈值时落盘并广播唯一一次 `AchievementUnlockedEvent`。
  void _advanceAchievements({
    Map<String, int> increments = const <String, int>{},
    Map<String, int> highWaterMarks = const <String, int>{},
    required int timestampMs,
    bool persistImmediately = true,
  }) {
    if (increments.isEmpty && highWaterMarks.isEmpty) {
      return;
    }

    final Map<String, AchievementProgress> nextMap =
        Map<String, AchievementProgress>.of(state.progressById);
    final List<AchievementDefinition> newlyUnlocked =
        <AchievementDefinition>[];
    bool anyMutated = false;
    final String nowIso = _clock().toUtc().toIso8601String();

    final Set<String> touchedIds = <String>{
      ...increments.keys,
      ...highWaterMarks.keys,
    };

    for (final String id in touchedIds) {
      final AchievementDefinition? def = AchievementCatalog.byId(id);
      if (def == null) {
        continue;
      }
      final AchievementProgress prev = state.progressFor(id);
      int candidateValue = prev.currentValue;
      final int? inc = increments[id];
      if (inc != null && inc > 0) {
        candidateValue += inc;
      }
      final int? mark = highWaterMarks[id];
      if (mark != null) {
        candidateValue = math.max(candidateValue, mark);
      }

      final bool crossesTarget = candidateValue >= def.targetValue;
      final bool nextUnlocked = prev.unlocked || crossesTarget;

      if (candidateValue == prev.currentValue &&
          nextUnlocked == prev.unlocked) {
        continue;
      }

      anyMutated = true;
      final bool firstTimeUnlock = !prev.unlocked && nextUnlocked;
      nextMap[id] = prev.copyWith(
        currentValue: candidateValue,
        unlocked: nextUnlocked,
        unlockedAtIso: firstTimeUnlock ? nowIso : prev.unlockedAtIso,
      );
      if (firstTimeUnlock) {
        newlyUnlocked.add(def);
      }
    }

    if (!anyMutated) {
      return;
    }

    state = state.copyWith(progressById: nextMap);
    if (persistImmediately) {
      unawaited(persistToVault());
    }

    if (newlyUnlocked.isNotEmpty) {
      scheduleMicrotask(() {
        if (!mounted) {
          return;
        }
        for (final AchievementDefinition unlockedDef in newlyUnlocked) {
          _eventBus.publish(
            AchievementUnlockedEvent(
              timestampMs: timestampMs,
              achievementId: unlockedDef.id,
              title: unlockedDef.title,
              rewardShards: unlockedDef.rewardShards,
            ),
          );
        }
      });
    }
  }

  @override
  void dispose() {
    final StreamSubscription<DomainEvent>? sub = _eventSubscription;
    _eventSubscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    super.dispose();
  }
}

/// 玩家全局偏好设置（主题极性、操控方案、延迟校准与音量震动）持久化协调器。
///
/// 【职责说明】将 `themeModeProvider`、`controlSchemeProvider` 与 `audioLatencyProfileProvider` 的变更
/// 统一序列化到 `ILocalVault`，并支持冷启动时无损回填。
/// 【设计模式】仓储门面模式（Persistence Facade）。
/// 【设计原则】单一职责原则（SRP）与依赖倒置原则（DIP），使设置视图无需直接拼接底层存储字典。
class ProfileSettingsVaultCoordinator {
  /// 构造绑定到指定 `ILocalVault` 的偏好设置持久化协调器。
  const ProfileSettingsVaultCoordinator(this._vault);

  /// 本地持久化存储仓库实例。
  final ILocalVault _vault;

  /// 将当前主题、操控方案与音频触觉配置写入本地仓库。
  Future<void> saveSettings({
    required ThemeModeId themeMode,
    required ControlScheme controlScheme,
    required AudioLatencyProfile audioProfile,
  }) async {
    await _vault.writeJson(
      VaultEntitlementState.settingsStorageKey,
      <String, Object?>{
        'themeMode': themeMode.storageKey,
        'controlScheme': controlScheme.storageKey,
        'audioProfile': audioProfile.toJson(),
      },
    );
  }

  /// 从本地仓库读取已保存的设置快照并同步回 Riverpod 状态容器。
  Future<void> restoreIntoRef(WidgetRef ref) async {
    final Map<String, Object?> raw = await _vault.readJson(
      VaultEntitlementState.settingsStorageKey,
      fallback: const <String, Object?>{},
    );
    if (raw.isEmpty) {
      return;
    }
    final Object? rawTheme = raw['themeMode'];
    if (rawTheme is String && rawTheme.isNotEmpty) {
      ref.read(themeModeProvider.notifier).state =
          ThemeModeId.fromStorageKey(rawTheme);
    }
    final Object? rawScheme = raw['controlScheme'];
    if (rawScheme is String && rawScheme.isNotEmpty) {
      ref.read(controlSchemeProvider.notifier).state =
          ControlScheme.fromStorageKey(rawScheme);
    }
    final Object? rawAudio = raw['audioProfile'];
    if (rawAudio is Map<Object?, Object?>) {
      final Map<String, Object?> typedAudio = <String, Object?>{};
      rawAudio.forEach((Object? key, Object? value) {
        if (key is String) {
          typedAudio[key] = value;
        }
      });
      ref.read(audioLatencyProfileProvider.notifier).state =
          AudioLatencyProfile.fromJson(typedAudio);
    }
  }
}

/// 提供发放共鸣碎片外部回调的可覆盖 Riverpod Provider。
final Provider<ValueChanged<int>?> profileShardsGrantedCallbackProvider =
    Provider<ValueChanged<int>?>((Ref ref) => null);

/// 提供星穹旋律曲包状态变更外部回调的可覆盖 Riverpod Provider。
final Provider<ValueChanged<bool>?> profileAstralPackCallbackProvider =
    Provider<ValueChanged<bool>?>((Ref ref) => null);

/// 内部 Riverpod 装配辅助类，封装 `ProfileStoreController` 的依赖注入与冷启动仓库恢复。
class _ProfileStoreProviderWiring {
  /// 私有构造器，禁止外部实例化内部装配类。
  const _ProfileStoreProviderWiring._();

  /// 从 `Ref` 解析依赖并构建自动从 `ILocalVault` 回填状态的控制器实例。
  static ProfileStoreController buildController(Ref ref) {
    final ILocalVault vault = ref.watch(localVaultProvider);
    final IDomainEventBus eventBus = ref.watch(domainEventBusProvider);
    final INativeBillingBridge billingBridge = ref.watch(
      nativeBillingBridgeProvider,
    );
    final ValueChanged<int>? onShards = ref.watch(
      profileShardsGrantedCallbackProvider,
    );
    final ValueChanged<bool>? onAstral = ref.watch(
      profileAstralPackCallbackProvider,
    );

    final ProfileStoreController controller = ProfileStoreController(
      vault: vault,
      eventBus: eventBus,
      billingBridge: billingBridge,
      onShardsGranted: onShards,
      onAstralPackChanged: onAstral,
    );
    unawaited(
      Future<void>(() {
        if (!controller.mounted) {
          return Future<void>.value();
        }
        return controller.hydrateFromVault();
      }),
    );
    return controller;
  }
}

/// 提供个人档案成就与全球商店状态控制器的 Riverpod StateNotifierProvider。
final StateNotifierProvider<ProfileStoreController, VaultEntitlementState>
    profileStoreControllerProvider =
    StateNotifierProvider<ProfileStoreController, VaultEntitlementState>(
  _ProfileStoreProviderWiring.buildController,
);

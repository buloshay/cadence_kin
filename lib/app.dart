import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/core.dart';
import 'design_system/design_system.dart';
import 'features/campaign/campaign.dart';
import 'features/combat/combat.dart';
import 'features/onboarding/onboarding.dart';
import 'features/profile_store/profile_store.dart';
import 'features/sanctuary/sanctuary.dart';
import 'sensory_engine/sensory_engine.dart';

/// 模拟器截图验收与端到端集成测试支持的十条确定性直达路由枚举。
///
/// 【职责说明】枚举从冷启动孵蛋、渐进微试炼、暗色/浅色庇护所、遗物熔炉、四幕星图、实时战斗、首领多相激战、无尽安可到档案商店的全部十个标准视觉锚点。
/// 【设计模式】策略路由键枚举（Route Discriminator Enum）。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），仅在显式指定预览路由时激活确定性种子，绝不污染正常玩家冷启动流程。
enum CadenceCaptureRoute {
  /// 第 1 层 76 BPM 零表单心跳孵蛋唤醒界面。
  awakening('awakening'),

  /// 第 2 层 `00a` 首场实战节拍打击微试炼交锋帧。
  guidedTrial('guided_trial'),

  /// 暗夜星穹主题下的四声部进化合唱庇护所主舞台。
  sanctuaryDark('sanctuary_dark'),

  /// 晨光草甸浅色主题下的四声部进化合唱庇护所主舞台。
  sanctuaryLight('sanctuary_light'),

  /// 展开元素遗物熔炉与四件套共鸣抽屉的庇护所界面。
  sanctuaryEvolutionRelics('sanctuary_evolution_relics'),

  /// 暗夜星穹主题下已解锁多幕进度的战役星图与变速练习室。
  campaignAtlasDark('campaign_atlas_dark'),

  /// 96 BPM 首关多敌人预警与连击实时 360 度战斗舞台帧。
  liveCombatArena('live_combat_arena'),

  /// 发条巨钟首领多阶段护盾、环形预警与过载激战帧。
  bossPhaseAction('boss_phase_action'),

  /// 无尽安可挑战、混音曲库选择器与战地百科图鉴入口页。
  encoreAndCodex('encore_and_codex'),

  /// 全球合规内购商店、可领奖成就徽标与双极设置中心页。
  vaultStoreSettings('vault_store_settings');

  /// 构造确定性预览路由枚举常量。
  const CadenceCaptureRoute(this.routeKey);

  /// 对应环境变量 `CADENCE_CAPTURE_ROUTE` 或测试覆盖入参的稳定字符串键名。
  final String routeKey;

  /// 从原始字符串安全解析预览路由枚举，空串或未知键名返回空值。
  static CadenceCaptureRoute? tryParse(String? raw) {
    if (raw == null) {
      return null;
    }
    final String normalized = raw.trim().toLowerCase();
    if (normalized.isEmpty) {
      return null;
    }
    for (final CadenceCaptureRoute candidate in CadenceCaptureRoute.values) {
      if (candidate.routeKey == normalized) {
        return candidate;
      }
    }
    return null;
  }
}

/// 根组合壳层跨模块依赖注入装配器与元数据清单。
///
/// 【职责说明】集中构建根级 `ProviderScope` 的持久化仓库、感官/账单桥接与跨特性碎片/曲包发放回调覆盖项，并提供壳层诊断清单。
/// 【设计模式】组合根工厂模式（Composition Root Factory）与外观模式（Facade）。
/// 【设计原则】依赖倒置原则（DIP）与迪米特法则（LoD），通过抽象回调桥接档案商店、庇护所与战役模块而不引入双向强耦合。
class CadenceAppComposition {
  /// 私有构造器，禁止外部实例化纯静态装配工厂。
  const CadenceAppComposition._();

  /// 应用根组合壳层语义化版本号。
  static const String shellVersion = '1.0.0';

  /// 底部四标签非标导航坞固定英文页签名称列表。
  static const List<String> primaryTabs = <String>[
    'Sanctuary',
    'Campaign',
    'Encore',
    'Vault',
  ];

  /// 构建供 `main.dart` 与集成测试复用的根级 Riverpod `Override` 列表。
  static List<Override> buildOverrides({
    required ILocalVault vault,
    INativeSensoryBridge? sensoryBridge,
    INativeBillingBridge? billingBridge,
    IDomainEventBus? eventBus,
    CommandHistoryStack? commandHistory,
  }) {
    final INativeSensoryBridge resolvedSensory =
        sensoryBridge ?? MethodChannelSensoryBridge();
    final INativeBillingBridge resolvedBilling =
        billingBridge ?? MethodChannelBillingBridge();

    return <Override>[
      localVaultProvider.overrideWith((Ref ref) => vault),
      nativeSensoryBridgeProvider.overrideWith((Ref ref) => resolvedSensory),
      nativeBillingBridgeProvider.overrideWith((Ref ref) => resolvedBilling),
      if (eventBus != null)
        domainEventBusProvider.overrideWith((Ref ref) => eventBus),
      if (commandHistory != null)
        commandHistoryProvider.overrideWith((Ref ref) => commandHistory),
      profileShardsGrantedCallbackProvider.overrideWith((Ref ref) {
        return (int amount) {
          if (amount > 0) {
            ref.read(sanctuaryControllerProvider.notifier).grantShards(amount);
          }
        };
      }),
      profileAstralPackCallbackProvider.overrideWith((Ref ref) {
        return (bool unlocked) {
          ref
              .read(campaignControllerProvider.notifier)
              .setAstralPackUnlocked(unlocked);
        };
      }),
    ];
  }

  /// 生成根组合壳层运行时自检摘要映射。
  static Map<String, Object> describe() {
    return <String, Object>{
      'layer': 'root_composition_shell',
      'version': shellVersion,
      'primaryTabs': primaryTabs,
      'captureRouteCount': CadenceCaptureRoute.values.length,
    };
  }
}

/// 构建 Cadence Kin 根级 `ProviderScope` 跨模块依赖注入覆盖列表的便捷顶层入口。
List<Override> buildCadenceAppOverrides({
  required ILocalVault vault,
  INativeSensoryBridge? sensoryBridge,
  INativeBillingBridge? billingBridge,
  IDomainEventBus? eventBus,
  CommandHistoryStack? commandHistory,
}) =>
    CadenceAppComposition.buildOverrides(
      vault: vault,
      sensoryBridge: sensoryBridge,
      billingBridge: billingBridge,
      eventBus: eventBus,
      commandHistory: commandHistory,
    );

/// 单场已启动全屏战斗舞台的会话上下文快照。
class _ActiveBattleSession {
  /// 构造单场激活战斗会话快照。
  _ActiveBattleSession({
    required this.launchId,
    required this.settlementAttemptId,
    required this.stage,
    required this.config,
    required this.tempoScale,
    required this.isDailyTrial,
    required this.isEncore,
    required this.encoreWave,
    this.autoSimulatePreviewMs,
    this.skipCountdown = false,
    this.preloadedSong,
  });

  /// 战斗会话视图固定编号（用于驱动 `CombatScreen` 稳定 `ValueKey`，重开时不变）。
  final int launchId;

  /// 当前挑战尝试次数对应的唯一结算编号（同一关点击 `Replay` 时递增，保证重开胜利正常发奖）。
  int settlementAttemptId;

  /// 当前挑战的战役或混音关卡静态规格。
  final CampaignStageSpec stage;

  /// 已完成防双算桥接的战斗舞台配置。
  final CombatStageConfig config;

  /// 本局生效的临时练习曲速倍率（0.75x..1.15x）。
  final double tempoScale;

  /// 本局是否属于每日谐音试炼悬赏。
  final bool isDailyTrial;

  /// 本局是否属于无尽安可波次挑战。
  final bool isEncore;

  /// 无尽安可当前挑战波次编号（常规关卡恒为 1）。
  final int encoreWave;

  /// 可选首帧自动快进模拟毫秒数（仅在确定性预览路由中使用）。
  final double? autoSimulatePreviewMs;

  /// 是否跳过开局三拍倒计时直接进入活跃交战态。
  final bool skipCountdown;

  /// 可选从磁盘同步预解析的真实 SMF 曲目数据（加速无束测试首帧渲染）。
  final MidiSongData? preloadedSong;
}

/// 无尽安可（Endless Encore）单波胜出后的下一波递进决策提示快照。
class _EncoreContinuationPrompt {
  /// 构造无尽安可波次递进提示快照。
  const _EncoreContinuationPrompt({
    required this.stage,
    required this.clearedWave,
    required this.nextWave,
    required this.tempoScale,
  });

  /// 本次安可挑战基础关卡规格。
  final CampaignStageSpec stage;

  /// 刚刚通关完成的波次编号。
  final int clearedWave;

  /// 即将迎战的下一波次编号。
  final int nextWave;

  /// 当前安可局生效的曲速倍率。
  final double tempoScale;
}

/// Cadence Kin 零 Material / Cupertino 根应用组合壳层组件。
///
/// 【职责说明】基于纯 `WidgetsApp` 与 `KinThemeScope` 统筹双极主题热切换、多感官事件分发器挂载、冷启动存档恢复、四层渐进新手引导、四标签主舞台导航坞、全屏战斗结算发奖桥接、第 4 层庇护所聚光灯微教练及全局成就解锁轻提示横幅。
/// 【设计模式】中介者模式（Mediator Shell）结合外观模式（Application Facade）与观察者模式（EventBus & Riverpod Subscriber）。
/// 【设计原则】单一职责原则（SRP）、依赖倒置原则（DIP）与开闭原则（OCP），严格维持零 Material 组件依赖与真实冷启动纯净性。
class CadenceKinApp extends ConsumerStatefulWidget {
  /// 构造 Cadence Kin 根组合壳层应用组件。
  const CadenceKinApp({
    this.captureRouteOverride,
    this.enableLiveTickers,
    this.autoBootstrapVault = true,
    super.key,
  });

  /// 可选显式注入的确定性预览/测试直达路由键名（生产默认空值）。
  final String? captureRouteOverride;

  /// 是否启用各子舞台连续 120Hz `Ticker` 帧循环（Widget 测试传 `false` 可直接 `pumpAndSettle`）。
  final bool? enableLiveTickers;

  /// 无预览路由时是否在启动微任务中自动从 `ILocalVault` 恢复全部模块存档。
  final bool autoBootstrapVault;

  /// 创建根组合壳层内部会话与路由编排状态实例。
  @override
  ConsumerState<CadenceKinApp> createState() => _CadenceKinAppState();
}

/// `CadenceKinApp` 内部会话编排、路由切换与跨模块事件桥接状态类。
class _CadenceKinAppState extends ConsumerState<CadenceKinApp> {
  /// 当前底部四标签导航坞选中的页签索引（0=Sanctuary, 1=Campaign, 2=Encore, 3=Vault）。
  int _selectedTabIndex = 0;

  /// 庇护所页签初始展开的功能抽屉（常规为 `none`，遗物预览路由为 `relics`）。
  SanctuaryOverlayTab _initialSanctuaryOverlay = SanctuaryOverlayTab.none;

  /// 当前正在全屏运行的战斗会话，为空时展示引导流或四标签主壳层。
  _ActiveBattleSession? _activeBattle;

  /// 已完成结算发奖的战斗会话编号集合，防止同一局重复发放碎片与星数。
  final Set<int> _settledBattleIds = <int>{};

  /// 单调递增的战斗启动序号计数器。
  int _battleLaunchSequence = 0;

  /// 单调递增的异步启动代数令牌，防止组件更新或销毁后旧异步任务写脏状态。
  int _bootstrapGeneration = 0;

  /// 冷启动仓库恢复或预览路由种子注入是否已就绪。
  bool _sessionReady = false;

  /// 是否正在注入预览种子（期间静默初始化引导事件以免弹出干扰横幅）。
  bool _seedingPreviewRoute = false;

  /// 是否正在主壳层上方展示独立声画延迟校准实验室浮层。
  bool _showCalibrationOverlay = false;

  /// 是否正在主壳层上方展示战术与养成百科图鉴弹窗。
  bool _showCodexModal = false;

  /// 无尽安可胜出并退出结算页后挂起的“挑战下一波”递进弹层快照。
  _EncoreContinuationPrompt? _pendingEncorePrompt;

  /// 最新已通关待继续递进的无尽安可胜出快照（仅在 `summary.victory && isEncore` 时写入）。
  _EncoreContinuationPrompt? _clearedEncoreReadyToAdvance;

  /// 预览 `guided_trial` 路由预缓存的稳定 MIDI 曲目对象（防止 `build` 内重复解析触发控制器重建）。
  MidiSongData? _captureGuidedTrialSong;

  /// 当前顶部悬浮展示的最新成就解锁事件，为空时不渲染横幅。
  AchievementUnlockedEvent? _activeAchievementToast;

  /// 控制成就解锁横幅自动隐藏的计时器句柄。
  Timer? _toastAutoHideTimer;

  /// 领域事件总线成就解锁流订阅句柄。
  StreamSubscription<AchievementUnlockedEvent>? _achievementSubscription;

  /// 解析当前是否开启实时 120Hz 动画与后台自动隐藏计时器。
  bool get _liveTickersEnabled => widget.enableLiveTickers ?? true;

  /// 初始化成就事件监听并排入冷启动存档恢复或预览路由引导微任务。
  @override
  void initState() {
    super.initState();
    _bindAchievementToastSubscription();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_bootstrapSession());
      }
    });
  }

  /// 当测试或宿主切换 `captureRouteOverride` 时重置瞬态浮层并重新引导对应场景。
  @override
  void didUpdateWidget(covariant CadenceKinApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.captureRouteOverride != oldWidget.captureRouteOverride) {
      _dismissAchievementToast();
      setState(() {
        _sessionReady = false;
        _activeBattle = null;
        _captureGuidedTrialSong = null;
        _showCalibrationOverlay = false;
        _showCodexModal = false;
        _pendingEncorePrompt = null;
        _clearedEncoreReadyToAdvance = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_bootstrapSession());
        }
      });
    }
  }

  /// 释放成就流订阅与提示横幅计时器，防止生命周期结束后泄漏回调。
  @override
  void dispose() {
    _bootstrapGeneration += 1;
    _toastAutoHideTimer?.cancel();
    _toastAutoHideTimer = null;
    unawaited(_achievementSubscription?.cancel());
    _achievementSubscription = null;
    super.dispose();
  }

  /// 解析当前生效的可选预览路由（仅接受显式 `captureRouteOverride` 或 `kDebugMode` 下的环境变量）。
  CadenceCaptureRoute? _resolveActiveCaptureRoute() {
    final String? explicit = widget.captureRouteOverride;
    if (explicit != null && explicit.trim().isNotEmpty) {
      return CadenceCaptureRoute.tryParse(explicit);
    }
    if (!kDebugMode) {
      return null;
    }
    String? envRoute;
    try {
      envRoute = Platform.environment['CADENCE_CAPTURE_ROUTE'];
    } catch (_) {
      envRoute = null;
    }
    return CadenceCaptureRoute.tryParse(envRoute);
  }

  /// 建立对全局 `AchievementUnlockedEvent` 的观察者订阅以弹出顶部奖励提示横幅。
  void _bindAchievementToastSubscription() {
    final IDomainEventBus bus = ref.read(domainEventBusProvider);
    _achievementSubscription = bus
        .on<AchievementUnlockedEvent>()
        .listen(_handleAchievementUnlocked);
  }

  /// 接收成就解锁广播并刷新顶部悬浮提示横幅（在实时运行模式下 4 秒后自动收起；预览路由期间静默屏蔽）。
  void _handleAchievementUnlocked(AchievementUnlockedEvent event) {
    if (!mounted ||
        _seedingPreviewRoute ||
        _resolveActiveCaptureRoute() != null) {
      return;
    }
    _toastAutoHideTimer?.cancel();
    _toastAutoHideTimer = null;
    setState(() {
      _activeAchievementToast = event;
    });
    if (_liveTickersEnabled) {
      _toastAutoHideTimer = Timer(
        const Duration(seconds: 4),
        _dismissAchievementToast,
      );
    }
  }

  /// 关闭当前显示的成就解锁悬浮提示横幅并清理关联计时器。
  void _dismissAchievementToast() {
    _toastAutoHideTimer?.cancel();
    _toastAutoHideTimer = null;
    if (!mounted || _activeAchievementToast == null) {
      return;
    }
    setState(() {
      _activeAchievementToast = null;
    });
  }

  /// 执行应用会话引导：无预览路由时严格从 `ILocalVault` 恢复真实冷启动状态；有预览路由时注入对应确定性场景。
  Future<void> _bootstrapSession() async {
    if (!mounted) {
      return;
    }
    final int generation = ++_bootstrapGeneration;
    final CadenceCaptureRoute? captureRoute = _resolveActiveCaptureRoute();

    if (captureRoute != null) {
      _seedingPreviewRoute = true;
      try {
        await _applyCaptureRoute(captureRoute, generation: generation);
      } finally {
        _seedingPreviewRoute = false;
      }
      if (!mounted || generation != _bootstrapGeneration) {
        return;
      }
      setState(() {
        _activeAchievementToast = null;
        _sessionReady = true;
      });
      return;
    }

    if (widget.autoBootstrapVault) {
      final ILocalVault vault = ref.read(localVaultProvider);
      await ProfileSettingsVaultCoordinator(vault).restoreIntoRef(ref);
      if (!mounted || generation != _bootstrapGeneration) {
        return;
      }
      await ref.read(onboardingControllerProvider.notifier).hydrateFromVault();
      await ref.read(sanctuaryControllerProvider.notifier).hydrateFromVault();
      await ref.read(campaignControllerProvider.notifier).hydrateFromVault();
      await ref.read(profileStoreControllerProvider.notifier).hydrateFromVault();
      if (!mounted || generation != _bootstrapGeneration) {
        return;
      }
      if (ref.read(profileStoreControllerProvider).hasAstralMelodyPack) {
        ref
            .read(campaignControllerProvider.notifier)
            .setAstralPackUnlocked(true);
      }
    }

    ref.read(sensoryDispatcherProvider).activeCompanion =
        ref.read(sanctuaryControllerProvider).selectedSpecies;

    if (!_liveTickersEnabled) {
      final SanctuaryController sanctuary =
          ref.read(sanctuaryControllerProvider.notifier);
      if (!sanctuary.hasLoadedEnsembleSong) {
        sanctuary.loadEnsembleSong(
          SanctuaryController.buildFallbackEnsembleSong(),
          autoPlay: false,
        );
      }
    }

    if (!mounted || generation != _bootstrapGeneration) {
      return;
    }
    setState(() {
      _sessionReady = true;
    });
  }

  /// 按指定的确定性预览路由配置主题极性、引导状态、进化灵宠合唱团、星图或首帧战斗快照。
  Future<void> _applyCaptureRoute(
    CadenceCaptureRoute route, {
    required int generation,
  }) async {
    final ILocalVault vault = ref.read(localVaultProvider);
    final OnboardingController onboarding =
        ref.read(onboardingControllerProvider.notifier);
    final SanctuaryController sanctuary =
        ref.read(sanctuaryControllerProvider.notifier);
    final CampaignController campaign =
        ref.read(campaignControllerProvider.notifier);
    final ProfileStoreController profileStore =
        ref.read(profileStoreControllerProvider.notifier);

    final ThemeModeId targetTheme = route == CadenceCaptureRoute.sanctuaryLight
        ? ThemeModeId.sunlitMeadow
        : ThemeModeId.twilightConservatory;
    await ProfileSettingsVaultCoordinator(vault).saveSettings(
      themeMode: targetTheme,
      controlScheme: ref.read(controlSchemeProvider),
      audioProfile: ref.read(audioLatencyProfileProvider),
    );
    if (!mounted || generation != _bootstrapGeneration) {
      return;
    }
    ref.read(themeModeProvider.notifier).state = targetTheme;

    if (route == CadenceCaptureRoute.awakening) {
      onboarding.restartOnboarding();
      _selectedTabIndex = 0;
      _initialSanctuaryOverlay = SanctuaryOverlayTab.none;
      _activeBattle = null;
      return;
    }

    if (route == CadenceCaptureRoute.guidedTrial) {
      onboarding.jumpToStage(OnboardingStageId.trial00a);
      _captureGuidedTrialSong = _tryReadDiskMidiSong(
        OnboardingTrialId.pulseStrike.midiAssetPath,
      );
      _selectedTabIndex = 0;
      _initialSanctuaryOverlay = SanctuaryOverlayTab.none;
      _activeBattle = null;
      return;
    }
    _captureGuidedTrialSong = null;

    // 其余 8 条主舞台/战斗预览路由均静默恢复为已完成引导且已读微教练聚光灯状态。
    final OnboardingState completedOnboarding = OnboardingState(
      stage: OnboardingStageId.completed,
      awakeningTaps: OnboardingState.requiredAwakeningTaps,
      hasSeenSanctuaryCoachmark: true,
      completedAtIso: '2026-12-16T00:00:00Z',
    );
    await vault.writeJson(
      OnboardingState.vaultStorageKey,
      completedOnboarding.toJson(),
    );
    if (!mounted || generation != _bootstrapGeneration) {
      return;
    }
    await onboarding.hydrateFromVault();
    if (!mounted || generation != _bootstrapGeneration) {
      return;
    }

    _seedEvolvedSanctuaryChoir(sanctuary);
    _initialSanctuaryOverlay = SanctuaryOverlayTab.none;
    _activeBattle = null;

    switch (route) {
      case CadenceCaptureRoute.sanctuaryDark:
      case CadenceCaptureRoute.sanctuaryLight:
        _selectedTabIndex = 0;
      case CadenceCaptureRoute.sanctuaryEvolutionRelics:
        _selectedTabIndex = 0;
        _initialSanctuaryOverlay = SanctuaryOverlayTab.relics;
      case CadenceCaptureRoute.campaignAtlasDark:
        await _seedPreviewCampaignAtlas(vault, campaign);
        _selectedTabIndex = 1;
      case CadenceCaptureRoute.liveCombatArena:
        await _seedPreviewCampaignAtlas(vault, campaign);
        if (!mounted || generation != _bootstrapGeneration) {
          return;
        }
        final CampaignStageSpec gladeSpec =
            CampaignCatalog.stageByIdOrFirst('01_sunlit_glade');
        final SanctuaryState sanctuarySnap =
            ref.read(sanctuaryControllerProvider);
        final CombatStageConfig gladeConfig = campaign.buildStageConfig(
          stageId: gladeSpec.stageId,
          sanctuaryState: sanctuarySnap,
          sanctuaryBonus: sanctuarySnap.computeCombatBonus(),
        );
        _selectedTabIndex = 1;
        final int nextId = ++_battleLaunchSequence;
        _activeBattle = _ActiveBattleSession(
          launchId: nextId,
          settlementAttemptId: nextId,
          stage: gladeSpec,
          config: gladeConfig,
          tempoScale: 1.0,
          isDailyTrial: false,
          isEncore: false,
          encoreWave: 1,
          autoSimulatePreviewMs: 4200.0,
          skipCountdown: true,
          preloadedSong: _tryReadDiskMidiSong(gladeSpec.midiAssetPath),
        );
      case CadenceCaptureRoute.bossPhaseAction:
        await _seedPreviewCampaignAtlas(vault, campaign);
        if (!mounted || generation != _bootstrapGeneration) {
          return;
        }
        final CampaignStageSpec bossSpec =
            CampaignCatalog.stageByIdOrFirst('10_boss_clockwork_bell');
        final SanctuaryState sanctuarySnap =
            ref.read(sanctuaryControllerProvider);
        const CombatCompanionLoadout bossPreviewLoadout = CombatCompanionLoadout(
          species: KinSpecies.lyra,
          evolutionTier: KinEvolutionTier.resonant,
          mood: KinMood.harmonious,
          level: 8,
          baseMaxHp: 140,
          baseAttack: 26,
          attackBonusRatio: 0.20,
          maxHpBonus: 30,
          shieldBonus: 48,
          synergyChargeMultiplier: 1.15,
          timingWindowBonusMs: 12.0,
          activeSetSynergies: <String>['solar_2'],
        );
        final CombatStageConfig baseBossConfig = campaign.buildStageConfig(
          stageId: bossSpec.stageId,
          sanctuaryState: sanctuarySnap,
          sanctuaryBonus: sanctuarySnap.computeCombatBonus(),
        );
        final CombatStageConfig bossConfig = CombatStageConfig(
          stageId: baseBossConfig.stageId,
          stageTitle: baseBossConfig.stageTitle,
          actNumber: baseBossConfig.actNumber,
          companion: bossPreviewLoadout,
          bossArchetype: baseBossConfig.bossArchetype,
          allowedRegularArchetypes: baseBossConfig.allowedRegularArchetypes,
          draftMilestones: baseBossConfig.draftMilestones,
          enableResonanceDraft: baseBossConfig.enableResonanceDraft,
          guidedTrialGoal: baseBossConfig.guidedTrialGoal,
          hesitationThresholdSec: baseBossConfig.hesitationThresholdSec,
          difficultyMultiplier: 1.55,
          maxConcurrentRegularEnemies:
              baseBossConfig.maxConcurrentRegularEnemies,
          randomSeed: baseBossConfig.randomSeed,
        );
        _selectedTabIndex = 1;
        final int nextId = ++_battleLaunchSequence;
        _activeBattle = _ActiveBattleSession(
          launchId: nextId,
          settlementAttemptId: nextId,
          stage: bossSpec,
          config: bossConfig,
          tempoScale: 1.0,
          isDailyTrial: false,
          isEncore: false,
          encoreWave: 1,
          autoSimulatePreviewMs: 4600.0,
          skipCountdown: true,
          preloadedSong: _tryReadDiskMidiSong(bossSpec.midiAssetPath),
        );
      case CadenceCaptureRoute.encoreAndCodex:
        await _seedPreviewEncoreHub(vault, campaign);
        _selectedTabIndex = 2;
      case CadenceCaptureRoute.vaultStoreSettings:
        await _seedPreviewVaultStore(vault, profileStore);
        _selectedTabIndex = 3;
      case CadenceCaptureRoute.awakening:
      case CadenceCaptureRoute.guidedTrial:
        break;
    }
  }

  /// 为预览路由注入全四宠已孵化、含三阶升华与日耀四件套共鸣的饱满庇护所状态。
  void _seedEvolvedSanctuaryChoir(SanctuaryController sanctuary) {
    final Map<KinSpecies, KinCompanionState> choir =
        <KinSpecies, KinCompanionState>{
      KinSpecies.lyra: KinCompanionState(
        species: KinSpecies.lyra,
        customName: 'Lyra',
        unlocked: true,
        level: 20,
        xp: 280,
        affection: 94,
        happiness: 96,
        mood: KinMood.harmonious,
        unlockedTraitIds: const <String>[
          'lyra_origin_chord',
          'lyra_cadence_overtone',
          'lyra_cadence_flare',
          'lyra_bastion_grace',
        ],
        equippedRelicIds: const <String>[
          'solar_dawn_pick',
          'solar_sunburst_bridge',
          'solar_zenith_diadem',
        ],
      ),
      KinSpecies.taiko: KinCompanionState(
        species: KinSpecies.taiko,
        customName: 'Taiko',
        unlocked: true,
        level: 12,
        xp: 120,
        affection: 86,
        happiness: 90,
        mood: KinMood.focused,
        unlockedTraitIds: const <String>[
          'taiko_origin_pulse',
          'taiko_cadence_tremor',
        ],
        equippedRelicIds: const <String>[
          'solar_aureole_plume',
          'ember_anvil_mallet',
          'ember_cinder_skin',
        ],
      ),
      KinSpecies.vesper: KinCompanionState(
        species: KinSpecies.vesper,
        customName: 'Vesper',
        unlocked: true,
        level: 10,
        xp: 90,
        affection: 82,
        happiness: 88,
        mood: KinMood.harmonious,
        unlockedTraitIds: const <String>[
          'vesper_origin_breath',
          'vesper_bastion_mist',
        ],
        equippedRelicIds: const <String>[
          'tide_coral_reed',
          'tide_pearl_valve',
        ],
      ),
      KinSpecies.chime: KinCompanionState(
        species: KinSpecies.chime,
        customName: 'Chime',
        unlocked: true,
        level: 5,
        xp: 60,
        affection: 76,
        happiness: 84,
        mood: KinMood.playful,
        unlockedTraitIds: const <String>[
          'chime_origin_spark',
        ],
        equippedRelicIds: const <String>[
          'astral_prism_fork',
        ],
      ),
    };

    final SanctuaryState seeded = SanctuaryState(
      companions: choir,
      selectedSpecies: KinSpecies.lyra,
      resonanceShards: 680,
      ingredientInventory: const <SanctuaryIngredient, int>{
        SanctuaryIngredient.sungrain: 12,
        SanctuaryIngredient.dewdrop: 10,
        SanctuaryIngredient.cinderberry: 9,
        SanctuaryIngredient.stardust: 8,
      },
      treatInventory: const <String, int>{
        'tempo_tart': 3,
        'resonance_dew': 2,
        'guard_biscuit': 2,
        'aegis_berry': 1,
        'harmony_nectar': 2,
        'starlight_ambrosia': 1,
      },
      forgedRelicIds: const <String>{
        'solar_dawn_pick',
        'solar_sunburst_bridge',
        'solar_aureole_plume',
        'solar_zenith_diadem',
        'ember_anvil_mallet',
        'ember_cinder_skin',
        'tide_coral_reed',
        'tide_pearl_valve',
        'astral_prism_fork',
        'astral_nebula_bell',
      },
    );

    sanctuary.commitCommandState(seeded);
    final MidiSongData ensembleSong =
        _tryReadDiskMidiSong(SanctuaryController.defaultEnsembleMidiAsset) ??
            SanctuaryController.buildFallbackEnsembleSong();
    sanctuary.loadEnsembleSong(ensembleSong, autoPlay: _liveTickersEnabled);
    sanctuary.advanceFrame(260.0);
  }

  /// 通过公开持久化接口为星图预览路由注入前三幕星级与特殊拍号聚焦进度。
  Future<void> _seedPreviewCampaignAtlas(
    ILocalVault vault,
    CampaignController campaign,
  ) async {
    final Map<String, StageProgressRecord> records =
        <String, StageProgressRecord>{};
    for (final CampaignStageSpec spec in CampaignCatalog.stages) {
      if (spec.actNumber <= 3) {
        final bool isAct3Boss = spec.stageIndex == 15;
        final int stars = isAct3Boss
            ? 0
            : (spec.actNumber == 1 ? 3 : (spec.stageIndex.isEven ? 3 : 2));
        records[spec.stageId] = StageProgressRecord(
          stageId: spec.stageId,
          unlocked: true,
          cleared: !isAct3Boss,
          bestStars: stars,
          bestScore: isAct3Boss ? 0 : 3400 + spec.stageIndex * 280,
          bestAccuracyRatio: isAct3Boss ? 0.0 : 0.92,
          clearCount: isAct3Boss ? 0 : 1,
        );
      }
    }
    final CampaignState seeded = CampaignState(
      records: records,
      selectedAct: 3,
      selectedStageId: '12_abyssal_tide',
      practiceTempoScale: 1.0,
      dailyTrial: DailyHarmonicTrialSpec.forDate(DateTime.utc(2026, 12, 16)),
      encore: const EncoreRunState(
        bestWave: 6,
        bestScore: 18400,
        bestCombo: 96,
        totalRunsCompleted: 4,
        selectedRemixStageId: '12_abyssal_tide',
      ),
    );
    await vault.writeJson(CampaignState.vaultStorageKey, seeded.toJson());
    await campaign.hydrateFromVault();
  }

  /// 为无尽安可预览路由注入 Wave 6 / 18400 分生涯纪录与多曲风混音可选池。
  Future<void> _seedPreviewEncoreHub(
    ILocalVault vault,
    CampaignController campaign,
  ) async {
    final Map<String, StageProgressRecord> records =
        <String, StageProgressRecord>{};
    for (final CampaignStageSpec spec in CampaignCatalog.stages) {
      if (spec.stageIndex <= 8) {
        records[spec.stageId] = StageProgressRecord(
          stageId: spec.stageId,
          unlocked: true,
          cleared: true,
          bestStars: spec.stageIndex <= 5 ? 3 : 2,
          bestScore: 3600 + spec.stageIndex * 240,
          bestAccuracyRatio: 0.91,
          clearCount: 1,
        );
      }
    }
    final CampaignState seeded = CampaignState(
      records: records,
      selectedAct: 2,
      selectedStageId: '07_copper_waltz',
      practiceTempoScale: 1.0,
      dailyTrial: DailyHarmonicTrialSpec.forDate(DateTime.utc(2026, 12, 16)),
      encore: const EncoreRunState(
        bestWave: 6,
        bestScore: 18400,
        bestCombo: 96,
        totalRunsCompleted: 4,
        selectedRemixStageId: '07_copper_waltz',
      ),
    );
    await vault.writeJson(CampaignState.vaultStorageKey, seeded.toJson());
    await campaign.hydrateFromVault();
  }

  /// 为档案与商店预览路由解锁 5 项代表性待领奖成就并加载商店目录价格。
  Future<void> _seedPreviewVaultStore(
    ILocalVault vault,
    ProfileStoreController profileStore,
  ) async {
    final Map<String, AchievementProgress> progress =
        Map<String, AchievementProgress>.of(
          AchievementCatalog.initialProgressMap(),
        );
    const List<String> unlockedIds = <String>[
      AchievementCatalog.firstStrike,
      AchievementCatalog.perfect25,
      AchievementCatalog.parry5,
      AchievementCatalog.pet10,
      AchievementCatalog.evolveResonant,
    ];
    for (final String id in unlockedIds) {
      final AchievementDefinition? def = AchievementCatalog.byId(id);
      if (def != null) {
        progress[id] = AchievementProgress(
          achievementId: id,
          currentValue: def.targetValue,
          unlocked: true,
          claimed: false,
          unlockedAtIso: '2026-12-16T00:00:00Z',
        );
      }
    }
    final VaultEntitlementState seeded = VaultEntitlementState(
      progressById: progress,
    );
    await vault.writeJson(
      VaultEntitlementState.vaultStorageKey,
      seeded.toJson(),
    );
    await profileStore.hydrateFromVault();
    await profileStore.loadStoreCatalog();
  }

  /// 在宿主机文件系统可读时同步解析真实磁盘 `.mid` 资产，不可读时返回空值交由 `rootBundle` 异步加载。
  MidiSongData? _tryReadDiskMidiSong(String assetPath) {
    try {
      final File file = File(assetPath);
      if (!file.existsSync()) {
        return null;
      }
      return const SmfMidiParser().parse(file.readAsBytesSync());
    } catch (_) {
      return null;
    }
  }

  /// 处理四层新手引导全部完成或点击跳过后的主舞台切入逻辑。
  void _handleOnboardingFinished() {
    if (!mounted) {
      return;
    }
    setState(() {
      _selectedTabIndex = 0;
      _initialSanctuaryOverlay = SanctuaryOverlayTab.none;
    });
  }

  /// 切换底部 `KinNavDock` 主页签索引。
  void _handleTabSelected(int nextIndex) {
    final int clamped = nextIndex.clamp(0, 3);
    if (_selectedTabIndex == clamped &&
        _initialSanctuaryOverlay == SanctuaryOverlayTab.none) {
      return;
    }
    setState(() {
      _selectedTabIndex = clamped;
      if (clamped != 0) {
        _initialSanctuaryOverlay = SanctuaryOverlayTab.none;
      }
    });
  }

  /// 响应战役星图、每日试炼或无尽安可点击开战：暂停庇护所背景合奏、应用练习倍速并切入全屏 `CombatScreen`。
  void _handleLaunchBattle(
    CampaignStageSpec stage,
    CombatStageConfig config,
    double tempoScale,
    bool isDailyTrial,
    bool isEncore,
    int encoreWave,
  ) {
    unawaited(
      ref.read(sanctuaryControllerProvider.notifier).playbackController.pause(),
    );
    final double safeTempo = tempoScale.clamp(
      AudioLatencyProfile.minTempoScale,
      AudioLatencyProfile.maxTempoScale,
    );
    final AudioLatencyProfile currentAudio =
        ref.read(audioLatencyProfileProvider);
    ref.read(audioLatencyProfileProvider.notifier).state =
        currentAudio.copyWith(tempoScale: safeTempo);

    setState(() {
      _showCalibrationOverlay = false;
      _showCodexModal = false;
      _pendingEncorePrompt = null;
      _clearedEncoreReadyToAdvance = null;
      final int nextId = ++_battleLaunchSequence;
      _activeBattle = _ActiveBattleSession(
        launchId: nextId,
        settlementAttemptId: nextId,
        stage: stage,
        config: config,
        tempoScale: safeTempo,
        isDailyTrial: isDailyTrial,
        isEncore: isEncore,
        encoreWave: encoreWave,
        preloadedSong: _tryReadDiskMidiSong(stage.midiAssetPath),
      );
    });
  }

  /// 响应战斗内点击 `Replay`：保持组件稳定键值不变的同时分配新的结算会话序号，确保重开胜利完整计分发奖。
  void _handleReplayBattle(_ActiveBattleSession session) {
    session.settlementAttemptId = ++_battleLaunchSequence;
    if (session.isEncore) {
      _clearedEncoreReadyToAdvance = null;
    }
  }

  /// 响应单局战斗进入胜利或失利终态：单次幂等结算星图战果、把碎片与食材注入庇护所并同步成就里程碑。
  void _handleBattleFinished(
    _ActiveBattleSession session,
    CombatResultSummary summary,
  ) {
    if (!_settledBattleIds.add(session.settlementAttemptId)) {
      return;
    }
    final CampaignController campaign =
        ref.read(campaignControllerProvider.notifier);
    final StageRewardGrant grant = campaign.recordBattleResult(
      stageId: session.stage.stageId,
      summary: summary,
      isDailyTrial: session.isDailyTrial,
      isEncore: session.isEncore,
      encoreWave: session.encoreWave,
    );

    final SanctuaryController sanctuary =
        ref.read(sanctuaryControllerProvider.notifier);
    if (grant.shardsAwarded > 0) {
      sanctuary.grantShards(grant.shardsAwarded);
    }
    if (grant.ingredientsAwarded.isNotEmpty) {
      sanctuary.grantIngredients(grant.ingredientsAwarded);
    }

    final CampaignState updatedCampaign = ref.read(campaignControllerProvider);
    ref.read(profileStoreControllerProvider.notifier).recordCampaignMilestones(
          clearedStages: updatedCampaign.clearedStageCount,
          totalStars: updatedCampaign.totalStarsEarned,
          bestEncoreWave: updatedCampaign.encore.bestWave,
        );

    if (session.isEncore) {
      _clearedEncoreReadyToAdvance = summary.victory
          ? _EncoreContinuationPrompt(
              stage: session.stage,
              clearedWave: session.encoreWave,
              nextWave: session.encoreWave + 1,
              tempoScale: session.tempoScale,
            )
          : null;
    }
  }

  /// 响应玩家从战斗暂停菜单或结算面板返回主壳层，并恢复全局标准 1.0x 曲速倍率。
  void _handleExitBattle() {
    final AudioLatencyProfile currentAudio =
        ref.read(audioLatencyProfileProvider);
    if ((currentAudio.tempoScale - 1.0).abs() > 0.0005) {
      ref.read(audioLatencyProfileProvider.notifier).state =
          currentAudio.copyWith(tempoScale: 1.0);
    }
    if (!mounted) {
      return;
    }
    final _EncoreContinuationPrompt? nextEncore = _clearedEncoreReadyToAdvance;
    _clearedEncoreReadyToAdvance = null;
    setState(() {
      _activeBattle = null;
      _pendingEncorePrompt = nextEncore;
    });
  }

  /// 从无尽安可递进提示卡立即发起下一波次（第 5 / 10 / 15... 波自动出现幕末首领）。
  void _advanceEncoreWave(_EncoreContinuationPrompt prompt) {
    final CampaignController campaign =
        ref.read(campaignControllerProvider.notifier);
    final SanctuaryState sanctuarySnap = ref.read(sanctuaryControllerProvider);
    final CombatStageConfig nextConfig = campaign.buildStageConfig(
      stageId: prompt.stage.stageId,
      sanctuaryState: sanctuarySnap,
      sanctuaryBonus: sanctuarySnap.computeCombatBonus(),
      isEncore: true,
      encoreWave: prompt.nextWave,
    );
    _handleLaunchBattle(
      prompt.stage,
      nextConfig,
      prompt.tempoScale,
      false,
      true,
      prompt.nextWave,
    );
  }

  /// 结束本次无尽安可连续挑战并关闭波次递进弹层。
  void _dismissEncorePrompt() {
    setState(() {
      _pendingEncorePrompt = null;
    });
  }

  /// 打开独立声画延迟校准实验室全屏浮层。
  void _openCalibrationOverlay() {
    setState(() {
      _showCodexModal = false;
      _showCalibrationOverlay = true;
    });
  }

  /// 关闭独立声画延迟校准实验室浮层。
  void _closeCalibrationOverlay() {
    setState(() {
      _showCalibrationOverlay = false;
    });
  }

  /// 打开战术与养成百科图鉴弹窗。
  void _openCodexOverlay() {
    setState(() {
      _showCalibrationOverlay = false;
      _showCodexModal = true;
    });
  }

  /// 关闭战术与养成百科图鉴弹窗。
  void _closeCodexOverlay() {
    setState(() {
      _showCodexModal = false;
    });
  }

  /// 从设置中心触发重玩唤醒试炼引导流程并重置回庇护所首标签。
  void _handleReplayOnboarding() {
    ref.read(onboardingControllerProvider.notifier).restartOnboarding();
    setState(() {
      _showCalibrationOverlay = false;
      _showCodexModal = false;
      _activeBattle = null;
      _selectedTabIndex = 0;
    });
  }

  /// 为纯 `WidgetsApp` 提供零 Material 依赖的基础页面路由构建器。
  static PageRoute<T> _buildZeroMaterialPageRoute<T>(
    RouteSettings settings,
    WidgetBuilder builder,
  ) {
    return PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (
        BuildContext routeContext,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
      ) {
        return builder(routeContext);
      },
    );
  }

  /// 在常规会话就绪期间自动将主题、操控与音频偏好持久化到本地仓库（排除战斗内临时练习变速）。
  void _persistLivePreferencesSnapshot({
    ThemeModeId? themeOverride,
    ControlScheme? schemeOverride,
    AudioLatencyProfile? audioOverride,
  }) {
    if (!_sessionReady ||
        _seedingPreviewRoute ||
        _resolveActiveCaptureRoute() != null) {
      return;
    }
    final AudioLatencyProfile resolvedAudio =
        audioOverride ?? ref.read(audioLatencyProfileProvider);
    final AudioLatencyProfile persistentAudio = _activeBattle != null
        ? resolvedAudio.copyWith(tempoScale: 1.0)
        : resolvedAudio;
    unawaited(
      ProfileSettingsVaultCoordinator(ref.read(localVaultProvider)).saveSettings(
        themeMode: themeOverride ?? ref.read(themeModeProvider),
        controlScheme: schemeOverride ?? ref.read(controlSchemeProvider),
        audioProfile: persistentAudio,
      ),
    );
  }

  /// 构建双极主题作用域、零 Material `WidgetsApp` 与全栈多感官主界面。
  @override
  Widget build(BuildContext context) {
    // 保持多感官事件分发器在整个应用会话期间常驻监听 IDomainEventBus。
    final SensoryFeedbackDispatcher sensoryDispatcher =
        ref.watch(sensoryDispatcherProvider);

    ref.listen<SanctuaryState>(
      sanctuaryControllerProvider,
      (SanctuaryState? prev, SanctuaryState next) {
        if (prev?.selectedSpecies != next.selectedSpecies) {
          sensoryDispatcher.activeCompanion = next.selectedSpecies;
        }
      },
    );
    ref.listen<ThemeModeId>(
      themeModeProvider,
      (ThemeModeId? prev, ThemeModeId next) {
        if (prev != null && prev != next) {
          _persistLivePreferencesSnapshot(themeOverride: next);
        }
      },
    );
    ref.listen<ControlScheme>(
      controlSchemeProvider,
      (ControlScheme? prev, ControlScheme next) {
        if (prev != null && prev != next) {
          _persistLivePreferencesSnapshot(schemeOverride: next);
        }
      },
    );
    ref.listen<AudioLatencyProfile>(
      audioLatencyProfileProvider,
      (AudioLatencyProfile? prev, AudioLatencyProfile next) {
        if (prev != null &&
            (prev.offsetMs != next.offsetMs ||
                prev.cadenceAssist != next.cadenceAssist ||
                prev.hapticsEnabled != next.hapticsEnabled ||
                prev.masterVolume != next.masterVolume)) {
          _persistLivePreferencesSnapshot(audioOverride: next);
        }
      },
    );

    final ThemeModeId activeThemeMode = ref.watch(themeModeProvider);
    final OnboardingState onboardingState =
        ref.watch(onboardingControllerProvider);
    final VaultEntitlementState vaultState =
        ref.watch(profileStoreControllerProvider);
    final AudioLatencyProfile audioProfile =
        ref.watch(audioLatencyProfileProvider);

    final KinThemePolarity polarity =
        activeThemeMode == ThemeModeId.sunlitMeadow
            ? KinThemePolarity.sunlitMeadow
            : KinThemePolarity.twilightConservatory;
    final KinThemeData activeTheme = KinThemeFactoryRegistry.buildFor(polarity);

    return KinThemeScope(
      theme: activeTheme,
      child: WidgetsApp(
        title: 'Cadence Kin',
        color: activeTheme.colors.canvas,
        debugShowCheckedModeBanner: false,
        pageRouteBuilder: _buildZeroMaterialPageRoute,
        home: ColoredBox(
          key: const Key('cadence_root_canvas_backdrop'),
          color: activeTheme.colors.canvas,
          child: _buildRootOverlayStack(
            activeTheme: activeTheme,
            onboardingState: onboardingState,
            vaultState: vaultState,
            audioProfile: audioProfile,
          ),
        ),
      ),
    );
  }

  /// 构建包含主业务舞台、第 4 层庇护所聚光灯微教练、校准/图鉴浮层与全局成就横幅的顶层叠层栈。
  Widget _buildRootOverlayStack({
    required KinThemeData activeTheme,
    required OnboardingState onboardingState,
    required VaultEntitlementState vaultState,
    required AudioLatencyProfile audioProfile,
  }) {
    final _ActiveBattleSession? battle = _activeBattle;
    final AchievementUnlockedEvent? toast = _activeAchievementToast;
    final bool showSanctuaryCoachmark = _sessionReady &&
        onboardingState.isCompleted &&
        !onboardingState.hasSeenSanctuaryCoachmark &&
        _selectedTabIndex == 0 &&
        battle == null &&
        !_showCalibrationOverlay &&
        !_showCodexModal &&
        _initialSanctuaryOverlay == SanctuaryOverlayTab.none;

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        _buildPrimarySurface(
          activeTheme: activeTheme,
          onboardingState: onboardingState,
          vaultState: vaultState,
          audioProfile: audioProfile,
          battle: battle,
        ),
        if (showSanctuaryCoachmark)
          _buildSanctuaryCoachmarkLayer(),
        if (_showCalibrationOverlay)
          Positioned.fill(
            child: CalibrationLabScreen(
              key: const Key('root_standalone_calibration_lab'),
              standaloneMode: true,
              enableLiveTicker: widget.enableLiveTickers,
              onComplete: _closeCalibrationOverlay,
              onBack: _closeCalibrationOverlay,
              onSkip: null,
            ),
          ),
        if (_pendingEncorePrompt != null)
          _buildEncoreContinuationModal(
            activeTheme: activeTheme,
            prompt: _pendingEncorePrompt!,
          ),
        if (_showCodexModal)
          Positioned.fill(
            child: FieldCodexPanel(
              key: const Key('root_field_codex_modal'),
              asModalSheet: true,
              onClose: _closeCodexOverlay,
            ),
          ),
        if (toast != null)
          SafeArea(
            bottom: false,
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  activeTheme.spacing.md,
                  activeTheme.spacing.xs,
                  activeTheme.spacing.md,
                  0.0,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560.0),
                  child: KinToastBanner(
                    key: const Key('global_achievement_toast_banner'),
                    message:
                        'Achievement Unlocked: ${toast.title} (+${toast.rewardShards} Shards)',
                    tone: KinToastTone.success,
                    onDismiss: _dismissAchievementToast,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// 按优先级切换全屏战斗舞台、四层渐进新手引导流或四标签庇护所主壳层。
  Widget _buildPrimarySurface({
    required KinThemeData activeTheme,
    required OnboardingState onboardingState,
    required VaultEntitlementState vaultState,
    required AudioLatencyProfile audioProfile,
    required _ActiveBattleSession? battle,
  }) {
    final bool liveTickers = _liveTickersEnabled;
    final bool capturePreviewActive = _resolveActiveCaptureRoute() != null;

    if (battle != null) {
      return CombatScreen(
        key: ValueKey<String>('root_combat_session_${battle.launchId}'),
        song: battle.preloadedSong,
        midiAssetPath: battle.stage.midiAssetPath,
        config: battle.config,
        latencyProfile: audioProfile.copyWith(tempoScale: battle.tempoScale),
        enableTicker: liveTickers && !capturePreviewActive,
        loadShaderAsset: liveTickers,
        skipCountdown: battle.skipCountdown || !liveTickers,
        autoSimulatePreviewMs: battle.autoSimulatePreviewMs,
        onCombatFinished: (CombatResultSummary summary) =>
            _handleBattleFinished(battle, summary),
        onExitRequested: _handleExitBattle,
        onReplayRequested: () => _handleReplayBattle(battle),
      );
    }

    if (!_sessionReady) {
      return Center(
        child: SizedBox(
          width: 72.0,
          height: 72.0,
          child: CustomPaint(
            painter: CadenceEmblemPainter(
              primaryColor: activeTheme.colors.primary,
              accentColor: activeTheme.colors.accent,
              surfaceColor: activeTheme.colors.surface,
              beatPhase: 0.25,
            ),
          ),
        ),
      );
    }

    if (!onboardingState.isCompleted) {
      final CadenceCaptureRoute? route = _resolveActiveCaptureRoute();
      if (route == CadenceCaptureRoute.guidedTrial &&
          onboardingState.stage.isGuidedTrial) {
        return GuidedTrialFlowScreen(
          key: const Key('root_capture_guided_trial_screen'),
          trialOverride: OnboardingTrialId.pulseStrike,
          enableLiveTicker: false,
          autoAdvanceOnGoal: false,
          autoSimulatePreviewMs: 1200.0,
          songOverride: _captureGuidedTrialSong,
          onSkipped: _handleOnboardingFinished,
        );
      }

      return OnboardingFlowScreen(
        key: const Key('root_onboarding_flow_screen'),
        enableLiveTicker: widget.enableLiveTickers,
        onFinished: _handleOnboardingFinished,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: IndexedStack(
            key: const Key('root_tab_indexed_stack'),
            index: _selectedTabIndex,
            children: <Widget>[
              SanctuaryScreen(
                key: ValueKey<String>(
                  'root_sanctuary_tab_${_initialSanctuaryOverlay.id}',
                ),
                initialOverlayTab: _initialSanctuaryOverlay,
                autoLoadDefaultSong: liveTickers,
                enableLiveTicker: widget.enableLiveTickers,
              ),
              CampaignAtlasScreen(
                key: const Key('root_campaign_tab'),
                onLaunchStage: _handleLaunchBattle,
              ),
              EncoreHubScreen(
                key: const Key('root_encore_tab'),
                onLaunchStage: _handleLaunchBattle,
                onOpenCodex: _openCodexOverlay,
                onOpenCalibration: _openCalibrationOverlay,
              ),
              VaultStoreScreen(
                key: const Key('root_vault_tab'),
                onOpenCalibration: _openCalibrationOverlay,
                onOpenCodex: _openCodexOverlay,
                onReplayOnboarding: _handleReplayOnboarding,
                onShardsGranted: (int shards) => ref
                    .read(sanctuaryControllerProvider.notifier)
                    .grantShards(shards),
                onAstralPackChanged: (bool unlocked) => ref
                    .read(campaignControllerProvider.notifier)
                    .setAstralPackUnlocked(unlocked),
              ),
            ],
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(color: activeTheme.colors.canvas),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                activeTheme.spacing.sm,
                activeTheme.spacing.xxs,
                activeTheme.spacing.sm,
                activeTheme.spacing.xs,
              ),
              child: KinNavDock(
                key: const Key('cadence_root_nav_dock'),
                selectedIndex: _selectedTabIndex,
                onSelected: _handleTabSelected,
                items: <KinNavDockItem>[
                  const KinNavDockItem(
                    label: 'Sanctuary',
                    icon: KinIconGlyph.sanctuary,
                  ),
                  const KinNavDockItem(
                    label: 'Campaign',
                    icon: KinIconGlyph.campaign,
                  ),
                  const KinNavDockItem(
                    label: 'Encore',
                    icon: KinIconGlyph.musicNote,
                  ),
                  KinNavDockItem(
                    label: 'Vault',
                    icon: KinIconGlyph.profile,
                    badgeCount: vaultState.claimableCount,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 构建首次抵达庇护所时可穿透高亮顶部灵宠合唱台座的第 4 层 `CoachmarkSpotlight`。
  Widget _buildSanctuaryCoachmarkLayer() {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double maxW =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 390.0;
        final double maxH =
            constraints.maxHeight.isFinite ? constraints.maxHeight : 844.0;
        final double targetW = math.min(math.max(160.0, maxW - 32.0), 520.0);
        final double targetLeft = (maxW - targetW) * 0.5;
        final double targetTop = math.min(84.0, maxH * 0.11);
        final double targetHeight =
            math.min(210.0, math.max(120.0, maxH * 0.27));

        return CoachmarkSpotlight(
          key: const Key('sanctuary_first_arrival_coachmark'),
          targetRect: Rect.fromLTWH(
            targetLeft,
            targetTop,
            targetW,
            targetHeight,
          ),
          title: 'Pet & Harmonize Your Choir',
          description:
              'Drag across Lyra on beat to raise Affection, bake treats, and forge elemental relics.',
          onDismiss: () => ref
              .read(onboardingControllerProvider.notifier)
              .markSanctuaryCoachmarkSeen(),
        );
      },
    );
  }

  /// 构建无尽安可波次胜出后的下一波递进挑战浮层卡片（支持第 5/10/... 波首领升级与 `Wave 3` 成就解锁）。
  Widget _buildEncoreContinuationModal({
    required KinThemeData activeTheme,
    required _EncoreContinuationPrompt prompt,
  }) {
    final bool nextIsBossWave = prompt.nextWave % 5 == 0;
    return Positioned.fill(
      child: ColoredBox(
        color: activeTheme.colors.canvas.withValues(alpha: 0.78),
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(activeTheme.spacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420.0),
              child: KinCard(
                key: const Key('encore_next_wave_overlay'),
                elevated: true,
                decorators: <IKinSurfaceDecorator>[
                  HardBevelDecorator(borderColor: activeTheme.colors.primary),
                ],
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    KinBadge(
                      label: nextIsBossWave
                          ? 'BOSS ESCALATION · WAVE ${prompt.nextWave}'
                          : 'WAVE ${prompt.clearedWave} CLEARED',
                      tone: nextIsBossWave
                          ? KinBadgeTone.warning
                          : KinBadgeTone.success,
                      icon: KinIconGlyph.sparkle,
                    ),
                    SizedBox(height: activeTheme.spacing.sm),
                    Text(
                      'Endless Encore Continues',
                      style: activeTheme.typography.headline,
                    ),
                    SizedBox(height: activeTheme.spacing.xs),
                    Text(
                      nextIsBossWave
                          ? 'Prepare for a Conductor Boss clash at Wave ${prompt.nextWave} on ${prompt.stage.title}.'
                          : 'Push into Wave ${prompt.nextWave} on ${prompt.stage.title} for escalating shard streaks.',
                      style: activeTheme.typography.bodySmall,
                    ),
                    SizedBox(height: activeTheme.spacing.md),
                    KinButton(
                      key: const Key('encore_advance_wave_btn'),
                      label: 'Launch Wave ${prompt.nextWave}',
                      leadingIcon: KinIconGlyph.play,
                      expanded: true,
                      onPressed: () => _advanceEncoreWave(prompt),
                    ),
                    SizedBox(height: activeTheme.spacing.xs),
                    KinButton(
                      key: const Key('encore_finish_run_btn'),
                      label: 'Finish Encore Run',
                      variant: KinButtonVariant.secondary,
                      expanded: true,
                      onPressed: _dismissEncorePrompt,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/core.dart';
import '../../../design_system/design_system.dart';
import '../../../sensory_engine/sensory_engine.dart';
import '../domain/profile_store_controller.dart';
import '../domain/profile_store_models.dart';
import 'achievements_ledger_tab.dart';
import 'conservatory_settings_tab.dart';
import 'store_catalog_tab.dart';

/// 个人档案成就、全球合规内购商店与圣殿设置一体化主屏幕。
///
/// 【职责说明】聚合顶部通行证与待领奖徽标摘要栏、实时账单反馈 `KinToastBanner`、
/// 零截断比例分段选择器（`Store / Achievements / Settings`）及响应式滚动内容区，联动 Riverpod 状态与 `ILocalVault` 落盘。
/// 【设计模式】外观组合视图（Composite Screen Facade）结合观察者状态订阅（Riverpod Consumer）。
/// 【设计原则】单一职责原则（SRP）、依赖倒置原则（DIP）与迪米特法则（LoD），跨模块能力全部通过事件总线与可选回调解耦。
class VaultStoreScreen extends ConsumerStatefulWidget {
  /// 构造个人档案、全球商店与设置主屏幕。
  const VaultStoreScreen({
    this.initialSectionIndex = 0,
    this.onOpenCalibration,
    this.onOpenCodex,
    this.onReplayOnboarding,
    this.onShardsGranted,
    this.onAstralPackChanged,
    super.key,
  });

  /// 初始激活的顶部分段页签索引（`0 = Store`，`1 = Achievements`，`2 = Settings`）。
  final int initialSectionIndex;

  /// 打开声画延迟校准实验室的可选外部路由回调。
  final VoidCallback? onOpenCalibration;

  /// 打开战地百科图鉴的可选外部路由回调。
  final VoidCallback? onOpenCodex;

  /// 重播唤醒试炼新手引导的可选外部路由回调。
  final VoidCallback? onReplayOnboarding;

  /// 当控制器未通过 Provider 注入碎片回调时的可选视图级兜底碎片发放回调。
  final ValueChanged<int>? onShardsGranted;

  /// 当控制器未通过 Provider 注入曲包回调时的可选视图级兜底曲包变更回调。
  final ValueChanged<bool>? onAstralPackChanged;

  @override
  ConsumerState<VaultStoreScreen> createState() => _VaultStoreScreenState();
}

class _VaultStoreScreenState extends ConsumerState<VaultStoreScreen> {
  /// 顶部分段栏固定英文标签集合。
  static const List<String> _sectionLabels = <String>[
    'Store',
    'Achievements',
    'Settings',
  ];

  /// 顶部分段栏自适应字长弹性权重（确保 390px iPhone 上 `Achievements` 完整显示零省略号）。
  static const List<int> _sectionFlexWeights = <int>[9, 14, 10];

  /// 当前选中的分段页签索引（钳位在 `0..2`）。
  late int _sectionIndex;

  /// 标记玩家是否已在当前视图生命周期内主动点击切换过主题极性。
  bool _userToggledTheme = false;

  @override
  void initState() {
    super.initState();
    _sectionIndex = widget.initialSectionIndex.clamp(0, 2);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_bootstrapStoreAndSettings());
      }
    });
  }

  @override
  void didUpdateWidget(VaultStoreScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSectionIndex != widget.initialSectionIndex) {
      _sectionIndex = widget.initialSectionIndex.clamp(0, 2);
    }
  }

  /// 触发首次商店目录查询（设置与档案状态由根壳层冷启动统一从仓库恢复，避免切回标签覆盖内存中的最新调校）。
  Future<void> _bootstrapStoreAndSettings() async {
    if (!mounted) {
      return;
    }
    final ProfileStoreController controller =
        ref.read(profileStoreControllerProvider.notifier);
    final VaultEntitlementState current = ref.read(
      profileStoreControllerProvider,
    );
    if (current.products.isEmpty) {
      await controller.loadStoreCatalog();
    }
  }

  /// 切换顶部 `Store / Achievements / Settings` 分段索引。
  void _selectSection(int index) {
    final int clamped = index.clamp(0, 2);
    if (_sectionIndex == clamped) {
      return;
    }
    setState(() {
      _sectionIndex = clamped;
    });
  }

  /// 处理购买按钮点击，并在控制器未注入全局回调时转发视图级兜底回调。
  Future<void> _handlePurchase(String productId) async {
    final ProfileStoreController controller =
        ref.read(profileStoreControllerProvider.notifier);
    final bool hadAstral =
        ref.read(profileStoreControllerProvider).hasAstralMelodyPack;
    final PurchaseOutcome outcome = await controller.purchaseProduct(productId);
    if (!mounted || !outcome.isSuccess) {
      return;
    }
    final String resolvedId = outcome.productId ?? productId;
    if (controller.onShardsGranted == null && widget.onShardsGranted != null) {
      final int grant = StoreCatalogSpec.shardGrantFor(resolvedId);
      if (grant > 0) {
        widget.onShardsGranted!(grant);
      }
    }
    if (controller.onAstralPackChanged == null &&
        widget.onAstralPackChanged != null &&
        !hadAstral &&
        ref.read(profileStoreControllerProvider).hasAstralMelodyPack) {
      widget.onAstralPackChanged!(true);
    }
  }

  /// 处理恢复购买点击，并在曲包首次恢复时按需转发视图级兜底回调。
  Future<void> _handleRestorePurchases() async {
    final ProfileStoreController controller =
        ref.read(profileStoreControllerProvider.notifier);
    final bool hadAstral =
        ref.read(profileStoreControllerProvider).hasAstralMelodyPack;
    final PurchaseOutcome outcome = await controller.restorePurchases();
    if (!mounted || !outcome.isSuccess) {
      return;
    }
    if (controller.onAstralPackChanged == null &&
        widget.onAstralPackChanged != null &&
        !hadAstral &&
        ref.read(profileStoreControllerProvider).hasAstralMelodyPack) {
      widget.onAstralPackChanged!(true);
    }
  }

  /// 处理成就碎片奖励领取，按需触发视图级兜底碎片通知。
  void _handleClaimAchievement(String achievementId) {
    final ProfileStoreController controller =
        ref.read(profileStoreControllerProvider.notifier);
    final AchievementDefinition? def = AchievementCatalog.byId(achievementId);
    final bool claimed = controller.claimAchievementReward(achievementId);
    if (claimed &&
        def != null &&
        controller.onShardsGranted == null &&
        widget.onShardsGranted != null) {
      widget.onShardsGranted!(def.rewardShards);
    }
  }

  /// 更新双极主题模式并持久化写入 `ILocalVault`。
  void _handleThemeChanged(ThemeModeId nextMode) {
    setState(() {
      _userToggledTheme = true;
    });
    ref.read(themeModeProvider.notifier).state = nextMode;
    _persistCurrentSettings(themeOverride: nextMode);
  }

  /// 更新战斗操控方案并持久化写入 `ILocalVault`。
  void _handleControlSchemeChanged(ControlScheme nextScheme) {
    ref.read(controlSchemeProvider.notifier).state = nextScheme;
    _persistCurrentSettings(schemeOverride: nextScheme);
  }

  /// 更新音频延迟、节奏辅助、震动或主音量配置并持久化写入 `ILocalVault`。
  void _handleAudioProfileChanged(AudioLatencyProfile nextProfile) {
    ref.read(audioLatencyProfileProvider.notifier).state = nextProfile;
    _persistCurrentSettings(audioOverride: nextProfile);
  }

  /// 将三项全局玩家设置统一异步写入 `ILocalVault`。
  void _persistCurrentSettings({
    ThemeModeId? themeOverride,
    ControlScheme? schemeOverride,
    AudioLatencyProfile? audioOverride,
  }) {
    final ILocalVault vault = ref.read(localVaultProvider);
    final ThemeModeId mode = themeOverride ?? ref.read(themeModeProvider);
    final ControlScheme scheme =
        schemeOverride ?? ref.read(controlSchemeProvider);
    final AudioLatencyProfile audio =
        audioOverride ?? ref.read(audioLatencyProfileProvider);

    unawaited(
      ProfileSettingsVaultCoordinator(vault).saveSettings(
        themeMode: mode,
        controlScheme: scheme,
        audioProfile: audio,
      ),
    );
  }

  /// 根据外部 `KinThemeScope` 与 `themeModeProvider` 综合解析当前生效的双极主题。
  (KinThemeData, ThemeModeId) _resolveEffectiveTheme(
    BuildContext context,
    ThemeModeId providerMode,
  ) {
    final KinThemeData? ancestorTheme = KinThemeScope.maybeOf(context);
    if (!_userToggledTheme &&
        providerMode == ThemeModeId.twilightConservatory &&
        ancestorTheme != null &&
        ancestorTheme.polarity == KinThemePolarity.sunlitMeadow) {
      return (ancestorTheme, ThemeModeId.sunlitMeadow);
    }

    final KinThemePolarity targetPolarity =
        providerMode == ThemeModeId.sunlitMeadow
            ? KinThemePolarity.sunlitMeadow
            : KinThemePolarity.twilightConservatory;
    if (ancestorTheme != null && ancestorTheme.polarity == targetPolarity) {
      return (ancestorTheme, providerMode);
    }
    return (KinThemeFactoryRegistry.buildFor(targetPolarity), providerMode);
  }

  @override
  Widget build(BuildContext context) {
    final VaultEntitlementState entitlementState = ref.watch(
      profileStoreControllerProvider,
    );
    final ThemeModeId providerThemeMode = ref.watch(themeModeProvider);
    final ControlScheme controlScheme = ref.watch(controlSchemeProvider);
    final AudioLatencyProfile audioProfile = ref.watch(
      audioLatencyProfileProvider,
    );

    final (KinThemeData effectiveTheme, ThemeModeId effectiveMode) =
        _resolveEffectiveTheme(context, providerThemeMode);
    final KinSpacing sp = effectiveTheme.spacing;

    Widget contentTree = KinThemeScope(
      theme: effectiveTheme,
      child: ColoredBox(
        color: effectiveTheme.colors.canvas,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Positioned.fill(
              child: IgnorePointer(
                child: Image.asset(
                  KinAssetCatalog.sanctuaryBackdrop(effectiveTheme.isLight),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (
                    BuildContext context,
                    Object error,
                    StackTrace? stackTrace,
                  ) =>
                      const SizedBox.shrink(),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  color: effectiveTheme.colors.canvas.withValues(
                    alpha: effectiveTheme.isLight ? 0.84 : 0.78,
                  ),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960.0),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(sp.md, sp.sm, sp.md, 0.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _VaultSummaryHeader(entitlementState: entitlementState),
                        if (entitlementState.lastBillingNotice != null &&
                            entitlementState
                                .lastBillingNotice!.isNotEmpty) ...<Widget>[
                          SizedBox(height: sp.xs),
                          KinToastBanner(
                            key: const Key('vault_billing_toast_banner'),
                            message: entitlementState.lastBillingNotice!,
                            tone: entitlementState.storeAvailable
                                ? KinToastTone.info
                                : KinToastTone.warning,
                            onDismiss: () => ref
                                .read(profileStoreControllerProvider.notifier)
                                .dismissBillingNotice(),
                          ),
                        ],
                        SizedBox(height: sp.sm),
                        _VaultProportionalSegmentedBar(
                          key: const Key('vault_section_segmented_bar'),
                          segments: _sectionLabels,
                          flexWeights: _sectionFlexWeights,
                          selectedIndex: _sectionIndex,
                          minHeight: 54.0,
                          onSelected: _selectSection,
                        ),
                        SizedBox(height: sp.sm),
                        Expanded(
                          child: ShaderMask(
                            shaderCallback: (Rect bounds) =>
                                const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: <Color>[
                                Color(0xFFFFFFFF),
                                Color(0xFFFFFFFF),
                                Color(0x00FFFFFF),
                              ],
                              stops: <double>[0.0, 0.90, 1.0],
                            ).createShader(bounds),
                            blendMode: BlendMode.dstIn,
                            child: SingleChildScrollView(
                              key: Key('vault_scroll_section_$_sectionIndex'),
                              padding: EdgeInsets.only(bottom: sp.xl + sp.lg),
                              child: _buildActiveSection(
                                entitlementState: entitlementState,
                                effectiveMode: effectiveMode,
                                controlScheme: controlScheme,
                                audioProfile: audioProfile,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (Directionality.maybeOf(context) == null) {
      contentTree = Directionality(
        textDirection: TextDirection.ltr,
        child: contentTree,
      );
    }
    return contentTree;
  }

  /// 根据当前分段索引构建对应的商店、成就或设置子视图。
  Widget _buildActiveSection({
    required VaultEntitlementState entitlementState,
    required ThemeModeId effectiveMode,
    required ControlScheme controlScheme,
    required AudioLatencyProfile audioProfile,
  }) {
    switch (_sectionIndex) {
      case 0:
        return StoreCatalogTab(
          entitlementState: entitlementState,
          onPurchaseProduct: (String id) => unawaited(_handlePurchase(id)),
          onRestorePurchases: () => unawaited(_handleRestorePurchases()),
          onRefreshCatalog: () => unawaited(
            ref
                .read(profileStoreControllerProvider.notifier)
                .loadStoreCatalog(),
          ),
        );
      case 1:
        return AchievementsLedgerTab(
          entitlementState: entitlementState,
          onClaimReward: _handleClaimAchievement,
        );
      default:
        return ConservatorySettingsTab(
          themeMode: effectiveMode,
          controlScheme: controlScheme,
          audioProfile: audioProfile,
          onThemeModeSelected: _handleThemeChanged,
          onControlSchemeSelected: _handleControlSchemeChanged,
          onAudioProfileChanged: _handleAudioProfileChanged,
          onOpenCalibration: widget.onOpenCalibration,
          onOpenCodex: widget.onOpenCodex,
          onReplayOnboarding: widget.onReplayOnboarding,
        );
    }
  }
}

/// 档案页专属零截断比例分段选择器（赋予 `Achievements` 更宽弹性比例并配合 `FittedBox(scaleDown)` 防省略号）。
class _VaultProportionalSegmentedBar extends StatelessWidget {
  /// 构造档案页专属比例分段选择器。
  const _VaultProportionalSegmentedBar({
    required this.segments,
    required this.flexWeights,
    required this.selectedIndex,
    required this.onSelected,
    this.minHeight = 54.0,
    super.key,
  });

  /// 分段英文标签列表。
  final List<String> segments;

  /// 各分段对应的横向弹性宽度权重。
  final List<int> flexWeights;

  /// 当前激活的分段索引。
  final int selectedIndex;

  /// 点击切换分段回调。
  final ValueChanged<int> onSelected;

  /// 控件最小触控高度（强制 >= 48dp）。
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final double enforcedHeight =
        math.max(minHeight, theme.spacing.minTouchTarget);

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: enforcedHeight),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colors.surface,
          borderRadius: BorderRadius.circular(theme.surface.controlRadius),
          border: Border.all(
            color: theme.colors.borderStrong,
            width: theme.surface.strokeWidth,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(3.0),
          child: Row(
            children: <Widget>[
              for (int i = 0; i < segments.length; i++)
                Expanded(
                  flex: i < flexWeights.length ? flexWeights[i] : 10,
                  child: _VaultSegmentCell(
                    label: segments[i],
                    selected: i == selectedIndex,
                    minHeight: math.max(enforcedHeight - 6.0, 48.0),
                    onTap: () => onSelected(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 档案页比例分段栏单项触控单元（>= 48x48dp，内置 `FittedBox(scaleDown)` 零省略号）。
class _VaultSegmentCell extends StatelessWidget {
  /// 构造比例分段栏单项触控单元。
  const _VaultSegmentCell({
    required this.label,
    required this.selected,
    required this.minHeight,
    required this.onTap,
  });

  /// 分段英文标题。
  final String label;

  /// 是否处于激活态。
  final bool selected;

  /// 子项最小触控高度。
  final double minHeight;

  /// 点击回调。
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final Color bg =
        selected ? theme.colors.primary : const Color(0x00000000);
    final Color fg =
        selected ? theme.colors.onPrimary : theme.colors.inkSecondary;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: theme.spacing.minTouchTarget,
            minHeight: minHeight,
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: bg,
              borderRadius:
                  BorderRadius.circular(theme.surface.controlRadius - 2.0),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 6.0),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: theme.typography.label.copyWith(
                  color: fg,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VaultSummaryHeader extends StatelessWidget {
  /// 构造顶部权益徽标与待领奖成就汇总栏。
  const _VaultSummaryHeader({
    required this.entitlementState,
  });

  /// 当前档案与商店聚合状态。
  final VaultEntitlementState entitlementState;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final KinSpacing sp = theme.spacing;
    final int claimable = entitlementState.claimableCount;
    final int unlocked = entitlementState.unlockedCount;
    final int total = AchievementCatalog.definitions.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            KinGlyphIcon(
              glyph: KinIconGlyph.profile,
              size: 22.0,
              color: theme.colors.primary,
            ),
            SizedBox(width: sp.xs),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Profile & Vault',
                    maxLines: 1,
                    style: theme.typography.displayMedium,
                  ),
                ),
              ),
            ),
            SizedBox(width: sp.xs),
            KinBadge(
              key: const Key('vault_header_claimable_badge'),
              label: claimable > 0
                  ? '$claimable Claimable'
                  : '$unlocked / $total Honors',
              tone:
                  claimable > 0 ? KinBadgeTone.success : KinBadgeTone.neutral,
              icon: claimable > 0 ? KinIconGlyph.sparkle : KinIconGlyph.check,
              compact: true,
            ),
          ],
        ),
        SizedBox(height: sp.xs),
        Wrap(
          spacing: sp.xs,
          runSpacing: sp.xxs,
          children: <Widget>[
            KinBadge(
              key: const Key('vault_founder_entitlement_badge'),
              label: entitlementState.hasFounderPass
                  ? "Founder's Pass: Active"
                  : "Founder's Pass: Locked",
              tone: entitlementState.hasFounderPass
                  ? KinBadgeTone.primary
                  : KinBadgeTone.neutral,
              icon: KinIconGlyph.sanctuary,
              compact: true,
            ),
            KinBadge(
              key: const Key('vault_astral_entitlement_badge'),
              label: entitlementState.hasAstralMelodyPack
                  ? 'Astral Pack: Active'
                  : 'Astral Pack: Locked',
              tone: entitlementState.hasAstralMelodyPack
                  ? KinBadgeTone.accent
                  : KinBadgeTone.neutral,
              icon: KinIconGlyph.musicNote,
              compact: true,
            ),
          ],
        ),
      ],
    );
  }
}

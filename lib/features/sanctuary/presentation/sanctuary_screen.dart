import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/core.dart';
import '../../../design_system/design_system.dart';
import '../sanctuary.dart';

/// 音律灵宠庇护所全屏透景温室主页面组件。
///
/// 【职责说明】以跨安全区全出血手绘温室背景（`KinAssetCatalog.sanctuaryBackdrop`）与校准透光渐变遮罩为基底，组装开放式琉璃温室四声部合奏舞台、带 `KinSpriteAvatar` 精灵立绘的磨砂玻璃伙伴检视卡与三工坊入口，以及 `width >= 760` iPad 原生 54:46 双栏温室展台与进化仪式浮层。
/// 【设计模式】响应式容器视图模式（Reactive Container View）与自适应双布局策略（Adaptive Layout Strategy）。
/// 【设计原则】单一职责原则（SRP）、依赖倒置原则（DIP）与迪米特法则（LoD），通过 Riverpod 订阅 `SanctuaryController`，零 Material/Cupertino 依赖且零 `IntrinsicHeight`。
class SanctuaryScreen extends ConsumerStatefulWidget {
  /// 创建音律灵宠庇护所主页面。
  const SanctuaryScreen({
    this.initialOverlayTab = SanctuaryOverlayTab.none,
    this.autoLoadDefaultSong = true,
    this.autoHydrateFromVault = false,
    this.enableLiveTicker,
    super.key,
  });

  /// 初始默认打开的抽屉或仪式页签（便于集成跳转与 Gauntlet 视觉截图直达）。
  final SanctuaryOverlayTab initialOverlayTab;

  /// 是否在首帧挂载后自动加载默认多声部合奏曲目。
  final bool autoLoadDefaultSong;

  /// 是否在挂载时自动从 `ILocalVault` 异步读取历史存档。
  final bool autoHydrateFromVault;

  /// 是否开启连续 120Hz `Ticker` 帧循环；缺省在真实运行环境开启、在自动化测试环境按需手动步进以避免 `pumpAndSettle` 阻塞。
  final bool? enableLiveTicker;

  @override
  ConsumerState<SanctuaryScreen> createState() => _SanctuaryScreenState();
}

class _SanctuaryScreenState extends ConsumerState<SanctuaryScreen>
    with SingleTickerProviderStateMixin {
  /// iPad 与宽屏平板双栏温室并排工作台触发宽度阈值（760 逻辑像素，覆盖 820x1180 竖屏 iPad）。
  static const double wideBreakpoint = 760.0;

  /// 当前激活的抽屉页签（窄屏控制弹窗开关，宽屏同步右侧工坊页签）。
  late SanctuaryOverlayTab _activeTab;

  /// 宽屏双栏模式下右侧温室工作台当前聚焦的功能站点。
  late SanctuaryOverlayTab _wideWorkbenchTab;

  /// 是否正在显示灵宠重命名弹窗。
  bool _showRenameDialog = false;

  /// 可选异步编译成功的 Impeller `sanctuary_aura.frag` 着色器实例。
  ui.FragmentShader? _auraShader;

  /// 驱动真机 120Hz 物理弹簧回弹与 MIDI 时间轴推进的帧计时器。
  Ticker? _ticker;

  /// 上一帧回调到达时的流逝微秒数。
  Duration? _lastTickElapsed;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialOverlayTab;
    _wideWorkbenchTab = (widget.initialOverlayTab == SanctuaryOverlayTab.none ||
            widget.initialOverlayTab == SanctuaryOverlayTab.evolution)
        ? SanctuaryOverlayTab.treats
        : widget.initialOverlayTab;

    _tryLoadAuraShader();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final SanctuaryController controller =
          ref.read(sanctuaryControllerProvider.notifier);
      if (widget.autoHydrateFromVault) {
        unawaited(controller.hydrateFromVault());
      }
      if (widget.autoLoadDefaultSong && !controller.hasLoadedEnsembleSong) {
        unawaited(controller.loadDefaultEnsembleSong());
      }
    });

    final bool shouldRunTicker = widget.enableLiveTicker ??
        !WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (shouldRunTicker) {
      _ticker = createTicker(_onTick)..start();
    }
  }

  /// 尝试加载 `shaders/sanctuary_aura.frag` 片元着色器，不支持时静默降级程序化颗粒光场。
  void _tryLoadAuraShader() {
    ui.FragmentProgram.fromAsset('shaders/sanctuary_aura.frag').then(
      (ui.FragmentProgram program) {
        if (!mounted) {
          return;
        }
        setState(() {
          _auraShader = program.fragmentShader();
        });
      },
      onError: (Object _) {
        // 测试无着色器环境下安全保留空值，交由 GrainAuraDecorator 执行程序化渐变渲染
      },
    );
  }

  /// 处理 120Hz 帧推进回调。
  void _onTick(Duration elapsed) {
    final Duration? prev = _lastTickElapsed;
    _lastTickElapsed = elapsed;
    if (prev == null || !mounted) {
      return;
    }
    final double deltaMs = (elapsed - prev).inMicroseconds / 1000.0;
    ref.read(sanctuaryControllerProvider.notifier).advanceFrame(deltaMs);
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _auraShader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final SanctuaryState state = ref.watch(sanctuaryControllerProvider);
    final SanctuaryController controller =
        ref.read(sanctuaryControllerProvider.notifier);

    final List<Color> scrimStops = theme.isLight
        ? const <Color>[
            Color(0x70F7F3EA),
            Color(0x24F7F3EA),
            Color(0x36F7F3EA),
            Color(0xA8F7F3EA),
          ]
        : const <Color>[
            Color(0x5E070B18),
            Color(0x280A1124),
            Color(0x3E0A1124),
            Color(0x9E070B18),
          ];

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Positioned.fill(
          child: Image.asset(
            KinAssetCatalog.sanctuaryBackdrop(theme.isLight),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            errorBuilder: (
              BuildContext context,
              Object err,
              StackTrace? st,
            ) =>
                ColoredBox(color: theme.colors.canvas),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const <double>[0.0, 0.24, 0.56, 1.0],
                  colors: scrimStops,
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool isWide = constraints.maxWidth >= wideBreakpoint;
              final double maxH = constraints.maxHeight.isFinite
                  ? constraints.maxHeight
                  : 760.0;

              return ValueListenableBuilder<SanctuaryStageRuntimeFrame>(
                valueListenable: controller.runtimeFrame,
                builder: (
                  BuildContext context,
                  SanctuaryStageRuntimeFrame frame,
                  Widget? _,
                ) {
                  final EvolutionCeremonySnapshot? activeCeremony =
                      state.pendingCeremony ??
                          (_activeTab == SanctuaryOverlayTab.evolution
                              ? _buildPreviewCeremony(state.selectedCompanion)
                              : null);

                  return Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              theme.spacing.sm,
                              2.0,
                              theme.spacing.sm,
                              4.0,
                            ),
                            child: _buildTopHeader(theme, state, controller),
                          ),
                          Expanded(
                            child: isWide
                                ? _buildWideDualColumnBody(
                                    theme: theme,
                                    state: state,
                                    controller: controller,
                                    frame: frame,
                                    viewportHeight: maxH - 56.0,
                                  )
                                : _buildCompactPortraitBody(
                                    theme: theme,
                                    state: state,
                                    controller: controller,
                                    frame: frame,
                                  ),
                          ),
                        ],
                      ),
                      if (!isWide && _isDrawerOpen)
                        _buildCompactModalDrawer(
                          theme: theme,
                          state: state,
                          controller: controller,
                          viewportHeight: maxH,
                        ),
                      if (_showRenameDialog &&
                          state.selectedCompanion.unlocked)
                        KinModalSheet(
                          title: 'Rename Companion',
                          subtitle:
                              'Bestow an inspiring stage name upon ${state.selectedCompanion.species.displayName}.',
                          presentation: KinModalPresentation.centerDialog,
                          onClose: () =>
                              setState(() => _showRenameDialog = false),
                          child: SanctuaryRenameDialogContent(
                            initialName: state.selectedCompanion.customName,
                            species: state.selectedCompanion.species,
                            onSubmitName: (String nextName) {
                              controller.renameCompanion(newName: nextName);
                              setState(() => _showRenameDialog = false);
                            },
                          ),
                        ),
                      if (activeCeremony != null)
                        SanctuaryEvolutionCeremonyOverlay(
                          ceremony: activeCeremony,
                          beatPhase: frame.beatPhase,
                          elapsedTimeSec: frame.elapsedTimeSec,
                          onDismiss: () {
                            controller.dismissEvolutionCeremony();
                            if (_activeTab == SanctuaryOverlayTab.evolution) {
                              setState(
                                () => _activeTab = SanctuaryOverlayTab.none,
                              );
                            }
                          },
                        ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  /// 当前在窄屏模式下是否打开了底部功能抽屉。
  bool get _isDrawerOpen =>
      _activeTab == SanctuaryOverlayTab.treats ||
      _activeTab == SanctuaryOverlayTab.traits ||
      _activeTab == SanctuaryOverlayTab.relics;

  /// 为 `initialOverlayTab == evolution` 预览模式构造形态进化演示快照。
  EvolutionCeremonySnapshot _buildPreviewCeremony(KinCompanionState kin) {
    final KinEvolutionTier from = kin.evolutionTier == KinEvolutionTier.ascended
        ? KinEvolutionTier.resonant
        : KinEvolutionTier.hatchling;
    final KinEvolutionTier to = from == KinEvolutionTier.hatchling
        ? KinEvolutionTier.resonant
        : KinEvolutionTier.ascended;
    return EvolutionCeremonySnapshot(
      species: kin.species,
      companionName: kin.customName,
      fromTier: from,
      toTier: to,
      reachedLevel: math.max(kin.level, to.minLevel),
    );
  }

  /// 构建庇护所磨砂透景顶栏（曲目播放/暂停、清晰无截断标题、碎片徽章与一键 Undo/Redo）。
  Widget _buildTopHeader(
    KinThemeData theme,
    SanctuaryState state,
    SanctuaryController controller,
  ) {
    final String songTitle = controller.currentSongTitle;
    final bool playing = controller.isEnsemblePlaying;
    final Color titlePillBg = theme.isLight
        ? const Color(0xADFFFDF8)
        : const Color(0x780B1224);

    return Row(
      children: <Widget>[
        KinIconButton(
          key: const ValueKey<String>('sanctuary_toggle_play'),
          icon: playing ? KinIconGlyph.pause : KinIconGlyph.play,
          semanticLabel: playing ? 'Pause Ensemble' : 'Play Ensemble',
          variant:
              playing ? KinButtonVariant.primary : KinButtonVariant.secondary,
          onPressed: () {
            unawaited(controller.toggleEnsemblePlayback());
            setState(() {});
          },
        ),
        const SizedBox(width: 6.0),
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: titlePillBg,
              borderRadius: BorderRadius.circular(theme.surface.controlRadius),
              border: Border.all(
                color: theme.colors.primary.withValues(alpha: 0.28),
                width: 0.9,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 9.0,
                vertical: 4.5,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    'SANCTUARY',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typography.title.copyWith(height: 1.15),
                  ),
                  Text(
                    songTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typography.caption.copyWith(
                      color: theme.colors.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 6.0),
        KinBadge(
          key: const ValueKey<String>('sanctuary_shard_badge'),
          label: '${state.resonanceShards}',
          icon: KinIconGlyph.sparkle,
          tone: KinBadgeTone.primary,
          compact: true,
        ),
        const SizedBox(width: 6.0),
        KinIconButton(
          key: const ValueKey<String>('sanctuary_undo_btn'),
          icon: KinIconGlyph.undo,
          semanticLabel: 'Undo',
          enabled: controller.canUndo,
          onPressed: controller.canUndo
              ? () {
                  controller.undoLastCommand();
                  setState(() {});
                }
              : null,
        ),
        const SizedBox(width: 6.0),
        KinIconButton(
          key: const ValueKey<String>('sanctuary_redo_btn'),
          icon: KinIconGlyph.redo,
          semanticLabel: 'Redo',
          enabled: controller.canRedo,
          onPressed: controller.canRedo
              ? () {
                  controller.redoLastCommand();
                  setState(() {});
                }
              : null,
        ),
      ],
    );
  }

  /// 构建 iPhone 竖屏紧凑首屏视图：开放式温室舞台 + 磨砂玻璃伙伴状态卡 + 三工坊动作条完整落入首屏。
  Widget _buildCompactPortraitBody({
    required KinThemeData theme,
    required SanctuaryState state,
    required SanctuaryController controller,
    required SanctuaryStageRuntimeFrame frame,
  }) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        theme.spacing.sm,
        0.0,
        theme.spacing.sm,
        theme.spacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SanctuaryEnsembleStageWidget(
            sanctuaryState: state,
            runtimeFrame: frame,
            isPlaying: controller.isEnsemblePlaying,
            auraShader: _auraShader,
            expandedStage: false,
            onSelectSpecies: controller.selectSpecies,
            onHatchSpecies: controller.hatchCompanion,
            onToggleMute: controller.toggleCompanionMute,
            onToggleSolo: controller.toggleCompanionSolo,
            onPetStroke: (
              KinSpecies species,
              Offset delta,
              double elapsedMs,
            ) {
              controller.petCompanion(
                species: species,
                delta: delta,
                elapsedMs: elapsedMs,
              );
            },
            onPetEnd: controller.commitPettingSession,
          ),
          const SizedBox(height: 6.0),
          _buildSelectedCompanionInspectorCard(theme, state, frame),
          const SizedBox(height: 6.0),
          Row(
            children: <Widget>[
              Expanded(
                child: KinButton(
                  key: const ValueKey<String>('sanctuary_tab_treats'),
                  label: 'Bakery',
                  compact: true,
                  leadingIcon: KinIconGlyph.heart,
                  variant: _activeTab == SanctuaryOverlayTab.treats
                      ? KinButtonVariant.primary
                      : KinButtonVariant.secondary,
                  onPressed: () =>
                      setState(() => _activeTab = SanctuaryOverlayTab.treats),
                ),
              ),
              const SizedBox(width: 6.0),
              Expanded(
                child: KinButton(
                  key: const ValueKey<String>('sanctuary_tab_traits'),
                  label: 'Traits',
                  compact: true,
                  leadingIcon: KinIconGlyph.campaign,
                  variant: _activeTab == SanctuaryOverlayTab.traits
                      ? KinButtonVariant.primary
                      : KinButtonVariant.secondary,
                  onPressed: () =>
                      setState(() => _activeTab = SanctuaryOverlayTab.traits),
                ),
              ),
              const SizedBox(width: 6.0),
              Expanded(
                child: KinButton(
                  key: const ValueKey<String>('sanctuary_tab_relics'),
                  label: 'Relics',
                  compact: true,
                  leadingIcon: KinIconGlyph.shield,
                  variant: _activeTab == SanctuaryOverlayTab.relics
                      ? KinButtonVariant.primary
                      : KinButtonVariant.secondary,
                  onPressed: () =>
                      setState(() => _activeTab = SanctuaryOverlayTab.relics),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 构建 `width >= 760` iPad 原生 54:46 双栏温室布局（左栏开放式多声部舞台与合唱精灵台账，右栏光环伙伴展台与三层工坊站）。
  Widget _buildWideDualColumnBody({
    required KinThemeData theme,
    required SanctuaryState state,
    required SanctuaryController controller,
    required SanctuaryStageRuntimeFrame frame,
    required double viewportHeight,
  }) {
    final bool tallTablet = viewportHeight >= 820.0;
    final double cleanHeight = math.max(520.0, viewportHeight - 12.0);
    final double panelListHeight = math.max(210.0, cleanHeight - 430.0);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        theme.spacing.sm,
        0.0,
        theme.spacing.sm,
        theme.spacing.xs,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            flex: 54,
            child: SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: tallTablet ? cleanHeight : 0.0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    SanctuaryEnsembleStageWidget(
                      sanctuaryState: state,
                      runtimeFrame: frame,
                      isPlaying: controller.isEnsemblePlaying,
                      auraShader: _auraShader,
                      expandedStage: tallTablet,
                      onSelectSpecies: controller.selectSpecies,
                      onHatchSpecies: controller.hatchCompanion,
                      onToggleMute: controller.toggleCompanionMute,
                      onToggleSolo: controller.toggleCompanionSolo,
                      onPetStroke: (
                        KinSpecies species,
                        Offset delta,
                        double elapsedMs,
                      ) {
                        controller.petCompanion(
                          species: species,
                          delta: delta,
                          elapsedMs: elapsedMs,
                        );
                      },
                      onPetEnd: controller.commitPettingSession,
                    ),
                    const SizedBox(height: 10.0),
                    _buildWideChoirHarmonyLedgerCard(
                      theme: theme,
                      state: state,
                      frame: frame,
                      onSelectSpecies: controller.selectSpecies,
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(width: theme.spacing.sm),
          Expanded(
            flex: 46,
            child: ShaderMask(
              shaderCallback: (Rect bounds) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Color(0xFFFFFFFF),
                  Color(0xFFFFFFFF),
                  Color(0x00FFFFFF),
                ],
                stops: <double>[0.0, 0.92, 1.0],
              ).createShader(bounds),
              blendMode: BlendMode.dstIn,
              child: SingleChildScrollView(
                padding: EdgeInsets.only(bottom: theme.spacing.lg),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: tallTablet ? cleanHeight : 0.0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _buildWideSelectedKinShowcaseCard(
                        theme: theme,
                        state: state,
                        frame: frame,
                      ),
                      const SizedBox(height: 8.0),
                      _buildWideConservatoryStationsCard(
                        theme: theme,
                        state: state,
                        controller: controller,
                        maxListHeight: panelListHeight,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建宽屏左栏下方的磨砂玻璃合唱团四声部均衡与已镶嵌遗物总览卡。
  Widget _buildWideChoirHarmonyLedgerCard({
    required KinThemeData theme,
    required SanctuaryState state,
    required SanctuaryStageRuntimeFrame frame,
    required ValueChanged<KinSpecies> onSelectSpecies,
  }) {
    final Map<RelicElement, int> setCounts =
        state.countEquippedElementsAcrossChoir();

    return KinCard(
      translucent: true,
      padding: EdgeInsets.all(theme.spacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              KinGlyphIcon(
                glyph: KinIconGlyph.sanctuary,
                size: 15.0,
                color: theme.colors.primary,
              ),
              const SizedBox(width: 6.0),
              Expanded(
                child: Text(
                  'CHOIR ACOUSTIC LEDGER & RELIC MATRIX',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.typography.caption.copyWith(
                    color: theme.colors.inkPrimary,
                  ),
                ),
              ),
            ],
          ),
          if (setCounts.values.any((int count) => count > 0)) ...<Widget>[
            const SizedBox(height: 6.0),
            Wrap(
              spacing: 6.0,
              runSpacing: 6.0,
              children: <Widget>[
                for (final RelicElement elem in RelicElement.values)
                  if ((setCounts[elem] ?? 0) > 0)
                    KinBadge(
                      label: '${elem.displayName} x${setCounts[elem]}',
                      tone: (setCounts[elem] ?? 0) >= 2
                          ? KinBadgeTone.primary
                          : KinBadgeTone.neutral,
                      compact: true,
                    ),
              ],
            ),
          ],
          const SizedBox(height: 8.0),
          for (final KinSpecies species in KinSpecies.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 6.0),
              child: _buildChoirLedgerRow(
                theme: theme,
                state: state,
                frame: frame,
                species: species,
                stemGlow: frame.stemGlowFor(species),
                onTap: () => onSelectSpecies(species),
              ),
            ),
        ],
      ),
    );
  }

  /// 构建宽屏合唱团台账中的单行 `KinSpriteAvatar` 精灵头像、声部状态与镶嵌纹章微缩预览。
  Widget _buildChoirLedgerRow({
    required KinThemeData theme,
    required SanctuaryState state,
    required SanctuaryStageRuntimeFrame frame,
    required KinSpecies species,
    required double stemGlow,
    required VoidCallback onTap,
  }) {
    final KinCompanionState kin = state.companionOf(species);
    final Color stemColor =
        SanctuaryVisualBridge.stemAuraColor(species, theme);
    final bool selected = state.selectedSpecies == species;
    final Color rowFill = selected
        ? theme.colors.surfaceElevated.withValues(
            alpha: theme.isLight ? 0.88 : 0.78,
          )
        : theme.colors.surface.withValues(
            alpha: theme.isLight ? 0.76 : 0.62,
          );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: rowFill,
          borderRadius:
              BorderRadius.circular(theme.surface.controlRadius - 2.0),
          border: Border.all(
            color: selected
                ? theme.colors.primary
                : Color.lerp(theme.colors.borderSubtle, stemColor, 0.25)!,
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 5.0),
          child: Row(
            children: <Widget>[
              KinSpriteAvatar(
                species: SanctuaryVisualBridge.toVisualSpecies(species),
                size: 34.0,
                tierIndex:
                    SanctuaryVisualBridge.toTierIndex(kin.evolutionTier),
                mood: SanctuaryVisualBridge.toVisualMood(kin.mood),
                beatPhase: kin.unlocked ? frame.beatPhase : 0.0,
                stemGlow: kin.unlocked ? stemGlow : 0.0,
                accentColor: stemColor,
                dimmed: !kin.unlocked,
                showEvolutionHalo: false,
              ),
              const SizedBox(width: 8.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      kin.unlocked
                          ? '${kin.customName} · ${species.instrumentName}'
                          : '${species.displayName} Egg · Dormant',
                      softWrap: true,
                      style: theme.typography.caption.copyWith(
                        color: theme.colors.inkPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 1.5),
                    Text(
                      kin.unlocked
                          ? 'Lv.${kin.level} ${kin.evolutionTier.displayName} · Mood ${kin.mood.displayName} · Traits ${kin.unlockedTraitIds.length}/6'
                          : 'Hatch for ${SanctuaryCatalog.hatchCostFor(species)} Shards',
                      softWrap: true,
                      style: theme.typography.caption.copyWith(fontSize: 10.4),
                    ),
                  ],
                ),
              ),
              for (final String relicId in kin.equippedRelicIds)
                Padding(
                  padding: const EdgeInsets.only(left: 4.0),
                  child: SizedBox(
                    width: 24.0,
                    height: 24.0,
                    child: CustomPaint(
                      painter: RelicEmblemPainter(
                        element: SanctuaryCatalog.findRelic(relicId)?.element ??
                            kin.favoriteRelicElement,
                        slotTitle:
                            SanctuaryCatalog.findRelic(relicId)?.slotTitle ??
                                'Crest',
                        rarityCost: SanctuaryCatalog.findRelic(relicId)
                                ?.forgeCostShards ??
                            60,
                        isLight: theme.isLight,
                        isEquipped: true,
                      ),
                    ),
                  ),
                ),
              if (kin.equippedRelicIds.isEmpty)
                Text(
                  kin.unlocked
                      ? '${(0.65 + stemGlow * 0.35).toStringAsFixed(2)}x'
                      : 'Locked',
                  style: theme.typography.caption,
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建宽屏右栏上方的磨砂玻璃聚焦灵宠展示台卡片（大尺寸 `KinSpriteAvatar` 谐音光环 + 计量条 + 出战词条）。
  Widget _buildWideSelectedKinShowcaseCard({
    required KinThemeData theme,
    required SanctuaryState state,
    required SanctuaryStageRuntimeFrame frame,
  }) {
    final KinCompanionState companion = state.selectedCompanion;
    final SanctuaryCombatBonus bonus = state.computeCombatBonus();
    final Color stemColor =
        SanctuaryVisualBridge.stemAuraColor(companion.species, theme);

    return KinCard(
      translucent: true,
      elevated: true,
      padding: EdgeInsets.all(theme.spacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              SizedBox(
                width: 84.0,
                height: 84.0,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _SelectedKinHaloPainter(
                          auraColor: stemColor,
                          primaryColor: theme.colors.primary,
                          beatPhase: frame.beatPhase,
                          time: frame.elapsedTimeSec,
                          isLight: theme.isLight,
                        ),
                      ),
                    ),
                    KinSpriteAvatar(
                      species: SanctuaryVisualBridge.toVisualSpecies(
                        companion.species,
                      ),
                      size: 76.0,
                      tierIndex: SanctuaryVisualBridge.toTierIndex(
                        companion.evolutionTier,
                      ),
                      mood: SanctuaryVisualBridge.toVisualMood(
                        companion.mood,
                      ),
                      beatPhase: companion.unlocked ? frame.beatPhase : 0.0,
                      stemGlow: companion.unlocked
                          ? frame.stemGlowFor(companion.species)
                          : 0.0,
                      accentColor: stemColor,
                      dimmed: !companion.unlocked,
                      showEvolutionHalo: companion.unlocked,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      companion.unlocked
                          ? '${companion.customName} · ${companion.species.instrumentName}'
                          : '${companion.species.displayName} Egg · ${companion.species.instrumentName}',
                      softWrap: true,
                      style: theme.typography.title,
                    ),
                    const SizedBox(height: 2.0),
                    Text(
                      companion.unlocked
                          ? '${companion.evolutionTier.displayName} Tier · Mood: ${companion.mood.displayName}'
                          : 'Dormant Sanctuary Egg · Hatch to unlock stem',
                      softWrap: true,
                      style: theme.typography.caption.copyWith(
                        color: theme.colors.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 4.0),
                    KinBadge(
                      label:
                          'Fav ${companion.favoriteRelicElement.displayName} · Lv.${companion.level}',
                      tone: KinBadgeTone.primary,
                      compact: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6.0),
              KinButton(
                key: const ValueKey<String>('sanctuary_open_rename'),
                label: 'Rename',
                compact: true,
                enabled: companion.unlocked,
                variant: KinButtonVariant.secondary,
                onPressed: companion.unlocked
                    ? () => setState(() => _showRenameDialog = true)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 6.0),
          _buildCompanionGaugesAndStats(theme, companion, bonus),
        ],
      ),
    );
  }

  /// 构建宽屏右栏下方的三层磨砂玻璃叠置温室工坊站（Treat Bakery / Trait Tree / Relic Forge）与当前激活工坊工作台。
  Widget _buildWideConservatoryStationsCard({
    required KinThemeData theme,
    required SanctuaryState state,
    required SanctuaryController controller,
    required double maxListHeight,
  }) {
    final KinCompanionState companion = state.selectedCompanion;
    final List<({
      SanctuaryOverlayTab tab,
      KinIconGlyph icon,
      String status,
      String keyId,
    })> stations = <({
      SanctuaryOverlayTab tab,
      KinIconGlyph icon,
      String status,
      String keyId,
    })>[
      (
        tab: SanctuaryOverlayTab.treats,
        icon: KinIconGlyph.heart,
        status:
            '6 Recipes · Likes ${SanctuaryCatalog.findTreat(companion.favoriteTreatId)?.name ?? 'Nectar'}',
        keyId: 'sanctuary_tab_treats',
      ),
      (
        tab: SanctuaryOverlayTab.traits,
        icon: KinIconGlyph.campaign,
        status: '${companion.unlockedTraitIds.length}/6 Nodes Unlocked',
        keyId: 'sanctuary_tab_traits',
      ),
      (
        tab: SanctuaryOverlayTab.relics,
        icon: KinIconGlyph.shield,
        status:
            '${companion.equippedRelicIds.length}/3 Sockets · ${state.forgedRelicIds.length}/16 Forged',
        keyId: 'sanctuary_tab_relics',
      ),
    ];

    final String activeStationHeadline = switch (_wideWorkbenchTab) {
      SanctuaryOverlayTab.treats => 'Treat Kitchen & Bakery',
      SanctuaryOverlayTab.traits => 'Constellation Trait Tree',
      SanctuaryOverlayTab.relics => 'Elemental Relic Forge',
      _ => 'Conservatory Station',
    };

    return KinCard(
      translucent: true,
      elevated: true,
      padding: EdgeInsets.all(theme.spacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (int i = 0; i < stations.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 5.0),
            _buildStackedStationRow(
              theme: theme,
              tab: stations[i].tab,
              icon: stations[i].icon,
              statusSummary: stations[i].status,
              selected: _wideWorkbenchTab == stations[i].tab,
              buttonKey: ValueKey<String>(stations[i].keyId),
              onTap: () {
                setState(() {
                  _wideWorkbenchTab = stations[i].tab;
                });
              },
            ),
          ],
          const SizedBox(height: 8.0),
          Text(
            activeStationHeadline,
            style: theme.typography.title.copyWith(fontSize: 15.0),
          ),
          const SizedBox(height: 6.0),
          _buildActivePanelBody(
            tab: _wideWorkbenchTab,
            state: state,
            controller: controller,
            maxListHeight: maxListHeight,
          ),
        ],
      ),
    );
  }

  /// 构建宽屏右栏单条 >=48dp 触控高度的叠置温室工坊切换卡。
  Widget _buildStackedStationRow({
    required KinThemeData theme,
    required SanctuaryOverlayTab tab,
    required KinIconGlyph icon,
    required String statusSummary,
    required bool selected,
    required Key buttonKey,
    required VoidCallback onTap,
  }) {
    final Color bg = selected
        ? theme.colors.primary
        : theme.colors.surface.withValues(alpha: theme.isLight ? 0.82 : 0.68);
    final Color fg =
        selected ? theme.colors.onPrimary : theme.colors.inkPrimary;
    final Color subFg = selected
        ? theme.colors.onPrimary.withValues(alpha: 0.86)
        : theme.colors.inkSecondary;

    return Semantics(
      button: true,
      selected: selected,
      label: tab.displayName,
      child: GestureDetector(
        key: buttonKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48.0, minWidth: 48.0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(theme.surface.controlRadius),
              border: Border.all(
                color: selected
                    ? theme.colors.primary
                    : theme.colors.borderStrong,
                width: selected ? 1.8 : 1.15,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 10.0,
                vertical: 6.0,
              ),
              child: Row(
                children: <Widget>[
                  KinGlyphIcon(glyph: icon, size: 17.0, color: fg),
                  const SizedBox(width: 8.0),
                  Expanded(
                    child: Text(
                      tab.displayName,
                      softWrap: true,
                      style: theme.typography.label.copyWith(color: fg),
                    ),
                  ),
                  const SizedBox(width: 6.0),
                  Flexible(
                    child: Text(
                      statusSummary,
                      textAlign: TextAlign.right,
                      softWrap: true,
                      style: theme.typography.caption.copyWith(
                        color: subFg,
                        fontSize: 10.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 构建 iPhone 首屏磨砂玻璃聚焦灵宠检查卡（带 `KinSpriteAvatar` 精灵缩略图、零截断标题、三计量条与单行紧凑增益徽章）。
  Widget _buildSelectedCompanionInspectorCard(
    KinThemeData theme,
    SanctuaryState state,
    SanctuaryStageRuntimeFrame frame,
  ) {
    final KinCompanionState companion = state.selectedCompanion;
    final SanctuaryCombatBonus bonus = state.computeCombatBonus();
    final Color stemColor =
        SanctuaryVisualBridge.stemAuraColor(companion.species, theme);

    return KinCard(
      translucent: true,
      elevated: true,
      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 7.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              KinSpriteAvatar(
                species: SanctuaryVisualBridge.toVisualSpecies(
                  companion.species,
                ),
                size: 46.0,
                tierIndex: SanctuaryVisualBridge.toTierIndex(
                  companion.evolutionTier,
                ),
                mood: SanctuaryVisualBridge.toVisualMood(companion.mood),
                beatPhase: companion.unlocked ? frame.beatPhase : 0.0,
                stemGlow: companion.unlocked
                    ? frame.stemGlowFor(companion.species)
                    : 0.0,
                accentColor: stemColor,
                dimmed: !companion.unlocked,
                showEvolutionHalo: companion.unlocked,
              ),
              const SizedBox(width: 8.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      companion.unlocked
                          ? '${companion.customName} · ${companion.species.instrumentName}'
                          : '${companion.species.displayName} Egg · ${companion.species.instrumentName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.typography.title.copyWith(
                        fontSize: 14.8,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 1.5),
                    Text(
                      companion.unlocked
                          ? '${companion.evolutionTier.displayName} Tier · Mood: ${companion.mood.displayName}'
                          : 'Dormant Sanctuary Egg · Hatch to unlock stem & rename',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.typography.caption.copyWith(
                        color: theme.colors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6.0),
              KinButton(
                key: const ValueKey<String>('sanctuary_open_rename'),
                label: 'Rename',
                compact: true,
                enabled: companion.unlocked,
                variant: KinButtonVariant.secondary,
                onPressed: companion.unlocked
                    ? () => setState(() => _showRenameDialog = true)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 4.0),
          _buildCompanionGaugesAndStats(theme, companion, bonus),
        ],
      ),
    );
  }

  /// 构建窄屏与宽屏复用的经验条、亲密度/快乐度双计量条及紧凑战斗属性胶囊条。
  Widget _buildCompanionGaugesAndStats(
    KinThemeData theme,
    KinCompanionState companion,
    SanctuaryCombatBonus bonus,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        KinProgressGauge(
          progress: companion.levelProgress,
          label: 'Lv.${companion.level} Experience',
          valueText: '${companion.xp}/${companion.nextLevelXp} XP',
          fillColor: theme.colors.primary,
          thickness: 7.5,
        ),
        const SizedBox(height: 4.0),
        Row(
          children: <Widget>[
            Expanded(
              child: KinProgressGauge(
                progress: companion.affection / 100.0,
                label: 'Affection',
                valueText: '${companion.affection}%',
                fillColor: theme.colors.danger,
                thickness: 7.5,
              ),
            ),
            SizedBox(width: theme.spacing.xs),
            Expanded(
              child: KinProgressGauge(
                progress: companion.happiness / 100.0,
                label: 'Happiness',
                valueText: '${companion.happiness}%',
                fillColor: theme.colors.accent,
                thickness: 7.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5.0),
        Wrap(
          spacing: 5.0,
          runSpacing: 4.0,
          children: <Widget>[
            _buildCompactStatChip(
              theme: theme,
              label: 'ATK x${bonus.attackMultiplier.toStringAsFixed(2)}',
              bg: theme.colors.primary,
              fg: theme.colors.onPrimary,
              border: theme.colors.primary,
            ),
            _buildCompactStatChip(
              theme: theme,
              label: 'Parry +${bonus.parryWindowBonusMs.round()}ms',
              bg: theme.colors.accent,
              fg: theme.colors.onAccent,
              border: theme.colors.accent,
            ),
            _buildCompactStatChip(
              theme: theme,
              label: 'Shield +${bonus.maxShieldBonus}',
              bg: theme.colors.surfaceElevated,
              fg: theme.colors.inkPrimary,
              border: theme.colors.borderStrong,
            ),
            _buildCompactStatChip(
              theme: theme,
              label:
                  'Synergy x${bonus.synergyGainMultiplier.toStringAsFixed(2)}',
              bg: theme.colors.success,
              fg: theme.colors.onSuccess,
              border: theme.colors.success,
            ),
            if (bonus.extraDashCharges > 0)
              _buildCompactStatChip(
                theme: theme,
                label: 'Dash +${bonus.extraDashCharges}',
                bg: theme.colors.warning,
                fg: theme.colors.onWarning,
                border: theme.colors.warning,
              ),
          ],
        ),
      ],
    );
  }

  /// 构建在 390px 屏宽下四项属性可单行并排显示的紧凑数值胶囊。
  Widget _buildCompactStatChip({
    required KinThemeData theme,
    required String label,
    required Color bg,
    required Color fg,
    required Color border,
  }) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(theme.surface.pillRadius),
        border: Border.all(color: border, width: 1.0),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2.5),
        child: Text(
          label,
          softWrap: true,
          style: theme.typography.caption.copyWith(
            color: fg,
            fontSize: 10.6,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.25,
          ),
        ),
      ),
    );
  }

  /// 构建窄屏半屏弹窗抽屉容器。
  Widget _buildCompactModalDrawer({
    required KinThemeData theme,
    required SanctuaryState state,
    required SanctuaryController controller,
    required double viewportHeight,
  }) {
    final String title = switch (_activeTab) {
      SanctuaryOverlayTab.treats => 'Treat Kitchen & Bakery',
      SanctuaryOverlayTab.traits => 'Constellation Trait Tree',
      SanctuaryOverlayTab.relics => 'Elemental Relic Forge',
      _ => 'Sanctuary',
    };
    final double safeListHeight =
        (viewportHeight * 0.40).clamp(196.0, 310.0);

    return KinModalSheet(
      title: title,
      onClose: () => setState(() => _activeTab = SanctuaryOverlayTab.none),
      child: _buildActivePanelBody(
        tab: _activeTab,
        state: state,
        controller: controller,
        maxListHeight: safeListHeight,
      ),
    );
  }

  /// 根据页签类型渲染对应的厨房、天赋或插画遗物熔炉面板。
  Widget _buildActivePanelBody({
    required SanctuaryOverlayTab tab,
    required SanctuaryState state,
    required SanctuaryController controller,
    required double maxListHeight,
  }) {
    return switch (tab) {
      SanctuaryOverlayTab.treats => SanctuaryTreatBakeryPanel(
          sanctuaryState: state,
          maxListHeight: maxListHeight,
          onBakeTreat: controller.bakeTreat,
          onFeedTreat: (String treatId) =>
              controller.feedCompanion(treatId: treatId),
          onHarvestIngredients: controller.harvestGardenIngredients,
        ),
      SanctuaryOverlayTab.traits => SanctuaryTraitConstellationPanel(
          sanctuaryState: state,
          canUnlockTrait: (String traitId) => controller.canUnlockTrait(
            species: state.selectedSpecies,
            traitId: traitId,
          ),
          onUnlockTrait: (String traitId) =>
              controller.unlockTrait(traitId: traitId),
        ),
      SanctuaryOverlayTab.relics => SanctuaryRelicForgePanel(
          sanctuaryState: state,
          maxListHeight: maxListHeight,
          onForgeRelic: controller.forgeRelic,
          onEquipRelic: (String relicId) =>
              controller.equipRelic(relicId: relicId),
          onUnequipSlot: (int slot) =>
              controller.unequipRelic(slotIndex: slot),
        ),
      _ => const SizedBox.shrink(),
    };
  }
}

/// 宽屏 iPad 聚焦灵宠展台专属双层旋转谐音光环绘制器。
class _SelectedKinHaloPainter extends CustomPainter {
  /// 构造宽屏聚焦灵宠谐音光环绘制器。
  const _SelectedKinHaloPainter({
    required this.auraColor,
    required this.primaryColor,
    required this.beatPhase,
    required this.time,
    required this.isLight,
  });

  /// 当前灵宠声部专属色彩。
  final Color auraColor;

  /// 主题主金辉强调色。
  final Color primaryColor;

  /// 当前节拍相位。
  final double beatPhase;

  /// 连续动画时间（秒）。
  final double time;

  /// 是否为浅色极性主题。
  final bool isLight;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Offset center = Offset(size.width * 0.5, size.height * 0.5);
    final double r = math.min(size.width, size.height) * 0.47;
    final double pulse = math.exp(-3.6 * (beatPhase % 1.0));

    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          r,
          <Color>[
            auraColor.withValues(alpha: (isLight ? 0.22 : 0.28) + 0.08 * pulse),
            auraColor.withValues(alpha: 0.03),
          ],
        ),
    );
    canvas.drawCircle(
      center,
      r * 0.96,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = auraColor.withValues(alpha: isLight ? 0.68 : 0.60),
    );

    const int ticks = 12;
    for (int i = 0; i < ticks; i++) {
      final double a = time * 0.4 + (i / ticks) * math.pi * 2.0;
      canvas.drawCircle(
        Offset(
          center.dx + math.cos(a) * r * 0.85,
          center.dy + math.sin(a) * r * 0.85,
        ),
        i.isEven ? 1.9 : 1.1,
        Paint()
          ..color = (i.isEven ? primaryColor : auraColor)
              .withValues(alpha: isLight ? 0.78 : 0.72),
      );
    }
  }

  @override
  bool shouldRepaint(_SelectedKinHaloPainter oldDelegate) {
    return oldDelegate.auraColor != auraColor ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.beatPhase != beatPhase ||
        oldDelegate.time != time ||
        oldDelegate.isLight != isLight;
  }
}

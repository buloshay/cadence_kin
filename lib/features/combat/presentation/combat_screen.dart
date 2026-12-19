import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/core.dart';
import '../../../design_system/design_system.dart';
import '../../../sensory_engine/sensory_engine.dart';
import '../domain/combat_engine_controller.dart';
import '../domain/combat_models.dart';
import '../domain/combat_phase_state.dart';
import 'combat_arena_painter.dart';
import 'combat_hud_widgets.dart';

/// 360° 节拍动作战斗主舞台屏幕组件（零 Material / Cupertino 依赖）。
///
/// 【职责说明】装配 120Hz `Ticker` 帧调度器、`CombatEngineController`、`shaders/arena_pulse.frag` 片元着色器、
/// `CombatArenaPainter` 星盘画布、`ConvergingBeatBar` 汇聚节拍条、双模式响应式操控台及三选一共鸣卡/暂停/结算浮层，
/// 并支持 `initialPreviewState` 与 `autoSimulatePreviewMs` 实战首帧预览钩子。
/// 【设计模式】中介视图容器（Mediator View）结合观察者模式（`ListenableBuilder`）与依赖可选回退解析。
/// 【设计原则】单一职责原则（SRP）、依赖倒置原则（DIP）与开闭原则（OCP），同时兼容 `ProviderScope` 托管与独立无容器挂载。
class CombatScreen extends StatefulWidget {
  /// 创建 360° 节拍动作战斗舞台屏幕。
  const CombatScreen({
    this.song,
    this.midiAssetPath = 'assets/midi/01_sunlit_glade.mid',
    this.config = const CombatStageConfig(),
    this.controller,
    this.controlScheme,
    this.latencyProfile,
    this.initialPreviewState,
    this.autoSimulatePreviewMs,
    this.skipCountdown = false,
    this.enableTicker = true,
    this.loadShaderAsset = true,
    this.onCombatFinished,
    this.onExitRequested,
    this.onReplayRequested,
    this.onGuidedGoalReached,
    super.key,
  });

  /// 可选预解析完成的 SMF MIDI 曲目对象；为空时自动从 `midiAssetPath` 异步加载。
  final MidiSongData? song;

  /// 当未直接注入 `song` 或 `controller` 时加载的磁盘/Bundle MIDI 资产路径。
  final String midiAssetPath;

  /// 当前关卡战斗配置（含出战灵宠属性、首领原型、三选一里程碑与引导钩子）。
  final CombatStageConfig config;

  /// 可选外部托管的战斗引擎控制器实例；非空时组件卸载不会销毁该外部控制器。
  final CombatEngineController? controller;

  /// 可选显式指定的战斗操控方案，缺省自动读取 `controlSchemeProvider` 或回退单指混合模式。
  final ControlScheme? controlScheme;

  /// 可选显式指定的声画延迟配置，缺省自动读取 `audioLatencyProfileProvider`。
  final AudioLatencyProfile? latencyProfile;

  /// 可选首帧静态实战快照预览钩子（默认不启用；非空时直接渲染该饱满战局快照）。
  final CombatArenaSnapshot? initialPreviewState;

  /// 可选首帧自动快进模拟毫秒数钩子（默认不启用；非空时初始化自动步进至交锋高潮帧）。
  final double? autoSimulatePreviewMs;

  /// 是否跳过开局预备倒计时直接进入激战状态。
  final bool skipCountdown;

  /// 是否启用内部 120Hz `Ticker` 自动推进物理帧。
  final bool enableTicker;

  /// 是否尝试加载 `shaders/arena_pulse.frag` 片元着色器资产。
  final bool loadShaderAsset;

  /// 单局战斗进入胜利或失利终态时触发一次的结算回调。
  final ValueChanged<CombatResultSummary>? onCombatFinished;

  /// 玩家点击撤退或结算继续时触发的导航退出回调。
  final VoidCallback? onExitRequested;

  /// 玩家在结算或暂停菜单点击重开本关时触发的回调（便于外层分配新的结算会话标识）。
  final VoidCallback? onReplayRequested;

  /// 渐进新手试炼目标达成时的回调。
  final VoidCallback? onGuidedGoalReached;

  /// 创建战斗主舞台有状态控制器宿主。
  @override
  State<CombatScreen> createState() => _CombatScreenState();
}

/// 战斗主舞台内部状态类，管理 120Hz Ticker、控制器生命周期与片元着色器加载。
class _CombatScreenState extends State<CombatScreen>
    with SingleTickerProviderStateMixin {
  /// 驱动 120Hz 实时步进的垂直同步 Ticker。
  Ticker? _ticker;

  /// 当前生效的战斗引擎控制器。
  CombatEngineController? _controller;

  /// 标记当前 `_controller` 是否由本组件内部创建并负责销毁。
  bool _ownsController = false;

  /// 可选加载成功的舞台星盘片元着色器。
  ui.FragmentShader? _arenaShader;

  /// 上一帧 Ticker 回调时间戳，用于计算精确帧间隔 `dtMs`。
  Duration? _lastTickElapsed;

  /// 是否已向外部通知过本局结算完成事件，防止重复派发。
  bool _notifiedOutcome = false;

  /// 单调递增异步资产加载代数令牌（彻底消除快速切换 `midiAssetPath` 引起的竞态覆盖）。
  int _assetLoadGeneration = 0;

  /// 单调递增异步 `ui.Image` 解码代数令牌（防止快速切换关卡或物种时旧回调覆盖新状态）。
  int _uiImageLoadGeneration = 0;

  /// 已解码的 360° 战斗星盘手绘石质底图实例。
  ui.Image? _stageImage;

  /// 已解码的当前出战灵宠手绘精灵位图实例。
  ui.Image? _companionImage;

  /// 已解码的发条巨钟首领俯视手绘精灵位图实例。
  ui.Image? _bossImage;

  /// 最近一次同步灵宠位图对应的物种枚举，用于检测物种切换并按需重绑。
  KinSpecies? _loadedCompanionSpecies;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _syncUiImages();
    if (widget.loadShaderAsset) {
      unawaited(_loadArenaShader());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller == null && widget.initialPreviewState == null) {
      _initializeController();
    }
  }

  @override
  void didUpdateWidget(covariant CombatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialPreviewState != oldWidget.initialPreviewState &&
        widget.initialPreviewState != null) {
      _assetLoadGeneration += 1;
      _ticker?.stop();
      _lastTickElapsed = null;
      _releaseCurrentController();
    }
    if (widget.controller != oldWidget.controller ||
        (oldWidget.initialPreviewState != null &&
            widget.initialPreviewState == null)) {
      if (widget.controller != null) {
        _bindController(widget.controller!, owns: false);
      } else if (widget.initialPreviewState == null) {
        _initializeController();
      }
    } else if (widget.controller == null &&
        widget.initialPreviewState == null &&
        (widget.song != oldWidget.song ||
            widget.config != oldWidget.config ||
            (widget.song == null &&
                widget.midiAssetPath != oldWidget.midiAssetPath))) {
      _initializeController();
    }
    if (widget.config.companion.species != oldWidget.config.companion.species ||
        widget.initialPreviewState != oldWidget.initialPreviewState ||
        widget.controller != oldWidget.controller) {
      _syncUiImages();
    }
    if (widget.controlScheme != null &&
        widget.controlScheme != oldWidget.controlScheme) {
      _controller?.setControlScheme(widget.controlScheme!);
    }
    if (widget.latencyProfile != null &&
        widget.latencyProfile != oldWidget.latencyProfile) {
      _controller?.updateLatencyProfile(widget.latencyProfile!);
    }
    if (widget.enableTicker != oldWidget.enableTicker && _controller != null) {
      _syncTickerState(_controller!.snapshot);
    }
  }

  @override
  void dispose() {
    _assetLoadGeneration += 1;
    _uiImageLoadGeneration += 1;
    _ticker?.dispose();
    _releaseCurrentController();
    _arenaShader?.dispose();
    super.dispose();
  }

  /// 解析当前战斗舞台实际生效的出战灵宠物种。
  KinSpecies _resolveActiveCompanionSpecies() {
    return widget.initialPreviewState?.stageConfig.companion.species ??
        _controller?.snapshot.stageConfig.companion.species ??
        widget.config.companion.species;
  }

  /// 同步读取内存图像缓存并在非测试绑定环境下按需触发异步位图解码。
  void _syncUiImages() {
    final KinSpecies companionSpecies = _resolveActiveCompanionSpecies();
    const String stagePath = KinAssetCatalog.combatArenaStage;
    final String companionPath = KinAssetCatalog.kinSpriteFor(
      KinVisualSpecies.fromIndex(companionSpecies.index),
    );
    const String bossPath = KinAssetCatalog.bossClockworkBell;

    _loadedCompanionSpecies = companionSpecies;
    _stageImage = KinUiImageCache.getCached(stagePath);
    _companionImage = KinUiImageCache.getCached(companionPath);
    _bossImage = KinUiImageCache.getCached(bossPath);

    if (WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      return;
    }
    if (_stageImage != null && _companionImage != null && _bossImage != null) {
      return;
    }

    _uiImageLoadGeneration += 1;
    final int loadGen = _uiImageLoadGeneration;
    unawaited(
      _loadMissingUiImages(
        loadGen: loadGen,
        stagePath: stagePath,
        companionPath: companionPath,
        bossPath: bossPath,
      ),
    );
  }

  /// 异步并行加载缺失的舞台、灵宠与首领手绘位图并在完成后刷新画布。
  Future<void> _loadMissingUiImages({
    required int loadGen,
    required String stagePath,
    required String companionPath,
    required String bossPath,
  }) async {
    final List<ui.Image?> decoded = await Future.wait<ui.Image?>(
      <Future<ui.Image?>>[
        KinUiImageCache.load(stagePath),
        KinUiImageCache.load(companionPath),
        KinUiImageCache.load(bossPath),
      ],
    );
    if (!mounted || loadGen != _uiImageLoadGeneration) {
      return;
    }
    final ui.Image? nextStage = decoded[0] ?? _stageImage;
    final ui.Image? nextCompanion = decoded[1] ?? _companionImage;
    final ui.Image? nextBoss = decoded[2] ?? _bossImage;
    if (!identical(nextStage, _stageImage) ||
        !identical(nextCompanion, _companionImage) ||
        !identical(nextBoss, _bossImage)) {
      setState(() {
        _stageImage = nextStage;
        _companionImage = nextCompanion;
        _bossImage = nextBoss;
      });
    }
  }

  /// 初始化或绑定战斗引擎控制器，并在未注入 `MidiSongData` 时异步读取资产曲目。
  void _initializeController() {
    _assetLoadGeneration += 1;
    final int loadGen = _assetLoadGeneration;
    final CombatEngineController? external = widget.controller;
    if (external != null) {
      _bindController(external, owns: false);
      return;
    }

    final MidiSongData? directSong = widget.song;
    if (directSong != null) {
      _bindController(_createInternalController(directSong), owns: true);
      return;
    }

    // 先以合成节拍骨架曲即时挂载零白屏首帧，随后异步替换为真实资产 MIDI。
    _bindController(
      _createInternalController(_buildBootstrapFallbackSong()),
      owns: true,
    );
    unawaited(_loadSongAssetAndRebind(loadGen));
  }

  /// 从 `rootBundle` 加载目标 `.mid` 二进制并重建确定性编舞控制器。
  Future<void> _loadSongAssetAndRebind(int loadGen) async {
    final String requestedAssetPath = widget.midiAssetPath;
    try {
      final ByteData byteData = await rootBundle.load(requestedAssetPath);
      if (!mounted ||
          loadGen != _assetLoadGeneration ||
          widget.controller != null ||
          widget.song != null ||
          widget.initialPreviewState != null ||
          widget.midiAssetPath != requestedAssetPath) {
        return;
      }
      final Uint8List bytes = byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
      final MidiSongData parsed = const SmfMidiParser().parse(bytes);
      _bindController(_createInternalController(parsed), owns: true);
      if (mounted) {
        setState(() {});
      }
    } catch (_) {
      // 若测试环境未打包对应资产文件，则安全保留合成节拍回退曲继续运行。
    }
  }

  /// 异步加载 `shaders/arena_pulse.frag` 片元着色器，失败时静默回退至纯 Canvas 绘制。
  Future<void> _loadArenaShader() async {
    try {
      final ui.FragmentProgram program =
          await ui.FragmentProgram.fromAsset('shaders/arena_pulse.frag');
      if (!mounted) {
        return;
      }
      setState(() {
        _arenaShader = program.fragmentShader();
      });
    } catch (_) {
      // 无 GPU 着色器资产编译支持时由 CombatArenaPainter 程序化光场兜底。
    }
  }

  /// 构建内部托管的 `CombatEngineController`，自动兼容可选的 Riverpod `ProviderContainer`。
  CombatEngineController _createInternalController(
    MidiSongData songData, {
    CombatStageConfig? configOverride,
  }) {
    IDomainEventBus? resolvedBus;
    INativeSensoryBridge? resolvedBridge;
    ControlScheme resolvedScheme =
        widget.controlScheme ?? ControlScheme.oneThumbHybrid;
    AudioLatencyProfile resolvedLatency =
        widget.latencyProfile ?? AudioLatencyProfile.defaults;

    try {
      final ProviderContainer container =
          ProviderScope.containerOf(context, listen: false);
      resolvedBus = container.read(domainEventBusProvider);
      resolvedBridge = container.read(nativeSensoryBridgeProvider);
      if (widget.controlScheme == null) {
        resolvedScheme = container.read(controlSchemeProvider);
      }
      if (widget.latencyProfile == null) {
        resolvedLatency = container.read(audioLatencyProfileProvider);
      }
    } catch (_) {
      // 未包裹 ProviderScope 时安全使用控制器默认独立依赖。
    }

    final double? previewSimMs = widget.autoSimulatePreviewMs;
    final bool shouldSkipCountdown =
        widget.skipCountdown || (previewSimMs != null && previewSimMs > 0.0);

    final CombatEngineController created = CombatEngineController(
      song: songData,
      config: configOverride ?? widget.config,
      eventBus: resolvedBus,
      sensoryBridge: resolvedBridge,
      latencyProfile: resolvedLatency,
      initialControlScheme: resolvedScheme,
      skipCountdown: shouldSkipCountdown,
      onGuidedGoalReached: widget.onGuidedGoalReached,
    );

    if (previewSimMs != null && previewSimMs > 0.0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !identical(_controller, created)) {
          return;
        }
        created.simulatePreviewMs(previewSimMs);
      });
    }
    return created;
  }

  /// 解绑并在组件持有所有权时销毁当前控制器引用。
  void _releaseCurrentController() {
    final CombatEngineController? previous = _controller;
    if (previous != null) {
      previous.removeListener(_handleControllerChanged);
      if (_ownsController) {
        previous.dispose();
      }
    }
    _controller = null;
    _ownsController = false;
  }

  /// 绑定控制器监听并同步启停 120Hz `Ticker`。
  void _bindController(
    CombatEngineController next, {
    required bool owns,
  }) {
    _releaseCurrentController();
    _controller = next;
    _ownsController = owns;
    _notifiedOutcome = false;
    next.addListener(_handleControllerChanged);
    if (next.snapshot.stageConfig.companion.species !=
        _loadedCompanionSpecies) {
      _syncUiImages();
    }
    _syncTickerState(next.snapshot);
  }

  /// 响应控制器状态更新：同步 Ticker 运行态并在进入结算终态时派发一次回调。
  void _handleControllerChanged() {
    final CombatEngineController? ctrl = _controller;
    if (ctrl == null || !mounted) {
      return;
    }
    final CombatArenaSnapshot snap = ctrl.snapshot;
    _syncTickerState(snap);

    final CombatResultSummary? summary = snap.resultSummary;
    if (summary != null && !_notifiedOutcome) {
      _notifiedOutcome = true;
      widget.onCombatFinished?.call(summary);
    }
  }

  /// 根据当前阶段智能启停 `Ticker`，确保暂停/选卡/结算弹窗期间不空转且兼容 `pumpAndSettle`。
  void _syncTickerState(CombatArenaSnapshot snap) {
    final Ticker? ticker = _ticker;
    if (ticker == null) {
      return;
    }
    final bool shouldRun = widget.enableTicker &&
        widget.initialPreviewState == null &&
        (snap.phaseId == CombatPhaseId.countdown.stateKey ||
            snap.phaseId == CombatPhaseId.active.stateKey ||
            snap.phaseId == CombatPhaseId.bossShift.stateKey);

    if (shouldRun && !ticker.isActive) {
      _lastTickElapsed = null;
      unawaited(ticker.start());
    } else if (!shouldRun && ticker.isActive) {
      ticker.stop();
      _lastTickElapsed = null;
    }
  }

  /// 120Hz Ticker 帧推进回调，对异常大间隔钳位至 `50ms` 以保障后台切回稳定性。
  void _onTick(Duration elapsed) {
    final CombatEngineController? ctrl = _controller;
    if (ctrl == null) {
      return;
    }
    final Duration? previous = _lastTickElapsed;
    _lastTickElapsed = elapsed;
    if (previous == null) {
      return;
    }
    final double rawDtMs = (elapsed - previous).inMicroseconds / 1000.0;
    if (rawDtMs <= 0.0) {
      return;
    }
    ctrl.tick(rawDtMs.clamp(0.5, 50.0));
  }

  /// 重新开始当前关卡并优先复用当前激活的 `stageConfig` 重置全新战斗引擎状态。
  void _replayStage() {
    _assetLoadGeneration += 1;
    widget.onReplayRequested?.call();
    final CombatStageConfig activeConfig =
        _controller?.snapshot.stageConfig ?? widget.config;
    final MidiSongData songData = widget.song ??
        _controller?.playbackController.song ??
        _buildBootstrapFallbackSong();
    setState(() {
      _bindController(
        _createInternalController(songData, configOverride: activeConfig),
        owns: true,
      );
    });
  }

  /// 在单指混合与双指动作操控方案间即时切换。
  void _toggleControlScheme() {
    final CombatEngineController? ctrl = _controller;
    if (ctrl == null) {
      return;
    }
    final ControlScheme next =
        ctrl.controlScheme == ControlScheme.oneThumbHybrid
            ? ControlScheme.twinThumbAction
            : ControlScheme.oneThumbHybrid;
    ctrl.setControlScheme(next);
    try {
      ProviderScope.containerOf(context, listen: false)
          .read(controlSchemeProvider.notifier)
          .state = next;
    } catch (_) {
      // 无 ProviderScope 环境仅更新本地控制器。
    }
  }

  /// 生成一首紧凑的 120 BPM 四声部回退引导曲（用于异步加载过渡或纯无资产组件测试）。
  MidiSongData _buildBootstrapFallbackSong() {
    const int ppqn = 480;
    final List<MidiNote> notes = <MidiNote>[];
    for (int beat = 0; beat < 16; beat++) {
      final int start = beat * ppqn;
      notes.add(
        MidiNote(
          trackIndex: 1,
          channel: 0,
          pitch: 64 + (beat % 4) * 2,
          velocity: 100,
          startTick: start,
          endTick: start + 240,
        ),
      );
      if (beat.isEven) {
        notes.add(
          MidiNote(
            trackIndex: 2,
            channel: 3,
            pitch: 40,
            velocity: 104,
            startTick: start,
            endTick: start + 240,
          ),
        );
      }
      if (beat % 4 == 0) {
        notes.add(
          MidiNote(
            trackIndex: 3,
            channel: 1,
            pitch: 60,
            velocity: 92,
            startTick: start,
            endTick: start + 360,
          ),
        );
      }
    }
    return MidiSongData(
      format: 1,
      ticksPerQuarterNote: ppqn,
      title: widget.config.stageTitle,
      totalTicks: 16 * ppqn,
      tracks: <MidiTrackData>[
        MidiTrackData(
          index: 0,
          name: widget.config.stageTitle,
          notes: notes,
          programChanges: const <MidiProgramChangeEvent>[],
          endTick: 16 * ppqn,
        ),
      ],
      notes: notes,
      tempoEvents: const <MidiTempoEvent>[
        MidiTempoEvent(tick: 0, microsecondsPerQuarter: 500000),
      ],
      timeSignatures: const <MidiTimeSignatureEvent>[
        MidiTimeSignatureEvent(tick: 0, numerator: 4, denominator: 4),
      ],
      markers: const <MidiMarkerEvent>[
        MidiMarkerEvent(tick: 0, label: 'PHASE_1'),
      ],
      programChanges: const <MidiProgramChangeEvent>[],
    );
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final CombatArenaSnapshot? preview = widget.initialPreviewState;

    if (preview != null) {
      return _buildStageScaffold(
        context: context,
        theme: theme,
        snapshot: preview,
        controller: null,
      );
    }

    final CombatEngineController? ctrl = _controller;
    if (ctrl == null) {
      return ColoredBox(color: theme.colors.canvas);
    }

    return ListenableBuilder(
      listenable: ctrl,
      builder: (BuildContext context, Widget? _) {
        return _buildStageScaffold(
          context: context,
          theme: theme,
          snapshot: ctrl.snapshot,
          controller: ctrl,
        );
      },
    );
  }

  /// 构建完整的零 Material 响应式战斗舞台与动态状态浮层。
  Widget _buildStageScaffold({
    required BuildContext context,
    required KinThemeData theme,
    required CombatArenaSnapshot snapshot,
    required CombatEngineController? controller,
  }) {
    return ColoredBox(
      color: theme.colors.canvas,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints outerConstraints) {
            final bool isWideStage = outerConstraints.maxWidth >= 700.0;
            final double horizontalPad =
                isWideStage ? theme.spacing.lg : theme.spacing.sm;
            final double verticalGap = isWideStage ? theme.spacing.xs : 6.0;

            return Stack(
              children: <Widget>[
                Positioned.fill(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPad,
                      vertical: theme.spacing.xs,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        CombatTopHud(
                          snapshot: snapshot,
                          onPausePressed: () => controller?.pauseCombat(),
                        ),
                        SizedBox(height: verticalGap),
                        Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth:
                                  isWideStage ? 620.0 : double.infinity,
                            ),
                            child: ConvergingBeatBar(
                              beatPhase: snapshot.beatPhase,
                              timingReadoutText: snapshot.timingReadoutText,
                              lastJudgment: snapshot.lastJudgment,
                              bpm: snapshot.bpm,
                            ),
                          ),
                        ),
                        SizedBox(height: verticalGap),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (
                              BuildContext context,
                              BoxConstraints arenaConstraints,
                            ) {
                              final Size arenaSize = Size(
                                arenaConstraints.maxWidth,
                                arenaConstraints.maxHeight,
                              );
                              return GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTapUp: (TapUpDetails details) {
                                  if (controller == null) {
                                    return;
                                  }
                                  final Offset center = Offset(
                                    arenaSize.width * 0.5,
                                    arenaSize.height * 0.5,
                                  );
                                  final Offset aim =
                                      details.localPosition - center;
                                  controller.performStrike(
                                    aimDirection:
                                        aim.distance > 4.0 ? aim : null,
                                  );
                                },
                                child: RepaintBoundary(
                                  child: CustomPaint(
                                    size: arenaSize,
                                    painter: CombatArenaPainter(
                                      snapshot: snapshot,
                                      theme: theme,
                                      arenaShader: _arenaShader,
                                      stageImage: _stageImage,
                                      companionImage: _companionImage,
                                      bossImage: _bossImage,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        SizedBox(height: verticalGap),
                        CombatControlDeck(
                          snapshot: snapshot,
                          onMoveChanged: (Offset vec) =>
                              controller?.setMoveIntent(vec),
                          onStrike: () => controller?.performStrike(),
                          onDash: () => controller?.performDash(),
                          onFlickDash: (Offset dir) =>
                              controller?.performDash(direction: dir),
                          onParry: () => controller?.performParry(),
                          onSynergyBurst: () =>
                              controller?.triggerSynergyBurst(),
                          onToggleAutoSynergy: () {
                            if (controller != null) {
                              controller.setAutoSynergy(
                                !snapshot.autoSynergyEnabled,
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                if (snapshot.phaseId == CombatPhaseId.countdown.stateKey)
                  Center(
                    child: IgnorePointer(
                      child: KinCard(
                        elevated: true,
                        decorators: <IKinSurfaceDecorator>[
                          HardBevelDecorator(borderColor: theme.colors.primary),
                          BeatGlowDecorator(beatPhase: snapshot.beatPhase),
                        ],
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              'SYNC TO THE BEAT',
                              style: theme.typography.caption.copyWith(
                                color: theme.colors.accent,
                              ),
                            ),
                            const SizedBox(height: 4.0),
                            Text(
                              '${(snapshot.countdownRemainingMs / 300.0).ceil().clamp(1, 3)}',
                              style: theme.typography.displayLarge.copyWith(
                                color: theme.colors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (snapshot.phaseId == CombatPhaseId.draftPause.stateKey &&
                    snapshot.draftChoices.isNotEmpty)
                  Positioned.fill(
                    child: ResonanceDraftOverlay(
                      choices: snapshot.draftChoices,
                      beatPhase: snapshot.beatPhase,
                      onSelectCard: (int index) =>
                          controller?.selectDraftCard(index),
                    ),
                  ),
                if (snapshot.phaseId == CombatPhaseId.paused.stateKey)
                  Positioned.fill(
                    child: CombatPauseOverlay(
                      controlScheme: snapshot.controlScheme,
                      autoSynergyEnabled: snapshot.autoSynergyEnabled,
                      onResume: () => controller?.resumeCombat(),
                      onToggleControlScheme: _toggleControlScheme,
                      onToggleAutoSynergy: () {
                        if (controller != null) {
                          controller.setAutoSynergy(
                            !snapshot.autoSynergyEnabled,
                          );
                        }
                      },
                      onExit: widget.onExitRequested,
                    ),
                  ),
                if ((snapshot.phaseId == CombatPhaseId.victory.stateKey ||
                        snapshot.phaseId == CombatPhaseId.defeat.stateKey) &&
                    snapshot.resultSummary != null)
                  Positioned.fill(
                    child: CombatOutcomeOverlay(
                      summary: snapshot.resultSummary!,
                      onReplay: _replayStage,
                      onContinue: widget.onExitRequested,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

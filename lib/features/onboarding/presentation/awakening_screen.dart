import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/core.dart';
import '../../../design_system/design_system.dart';
import '../../../sensory_engine/sensory_engine.dart';
import '../domain/onboarding_controller.dart';
import '../domain/onboarding_models.dart';

/// 第 1 层零表单心跳孵蛋唤醒仪式屏幕（Layer 1: Zero-Form Egg Awakening）。
///
/// 【职责说明】以穿透状态栏与底部安全区的全屏手绘圣殿主视觉插画（`KinAssetCatalog.awakeningEggScene`）为底幕，叠加双极高对比度氛围渐晕遮罩、天窗 76 BPM 旋转神圣光束、环绕手绘晶石音律蛋的纯透明星盘共鸣特效层及磨砂鎏金温室玻璃仪式台座，引导玩家轻点三次唤醒首只灵宠 Lyra，支持一键跳过且零文本表单阻塞。
/// 【设计模式】状态化响应式视图（Stateful View）结合全出血分层画布合成（Full-Bleed Layered `CustomPainter`）与观察者状态订阅。
/// 【设计原则】单一职责原则（SRP）与依赖倒置原则（DIP），兼容 `ProviderScope` 注入与独立控制器挂载，无位图环境下自动优雅回退至纯矢量圣殿背景，并严格保障明暗双极 WCAG AA >= 4.5:1 可读性。
class AwakeningScreen extends StatefulWidget {
  /// 创建零表单心跳孵蛋唤醒仪式屏幕。
  const AwakeningScreen({
    this.controller,
    this.enableLiveTicker,
    this.onCompleted,
    this.onSkipped,
    super.key,
  });

  /// 可选显式注入的新手引导控制器；缺省自动从 `ProviderScope` 解析或创建内存回退实例。
  final OnboardingController? controller;

  /// 是否启用 76 BPM 实时呼吸动画 Ticker（组件测试传 `false` 可避免 `pumpAndSettle` 无限等待）。
  final bool? enableLiveTicker;

  /// 完成全部 3 次心跳轻点并切入试炼 `00a` 时的回调。
  final VoidCallback? onCompleted;

  /// 玩家点击右上角 `Skip` 跳过新手引导时的回调。
  final VoidCallback? onSkipped;

  @override
  State<AwakeningScreen> createState() => _AwakeningScreenState();
}

/// 孵蛋唤醒屏幕内部状态管理类。
class _AwakeningScreenState extends State<AwakeningScreen>
    with SingleTickerProviderStateMixin {
  /// 76 BPM 基准节拍周期秒数（60 / 76）。
  static const double _heartbeatPeriodSec = 60.0 / 76.0;

  /// 驱动 76 BPM 星环与极光呼吸动画的垂直同步 Ticker。
  Ticker? _ticker;

  /// 当前绑定的新手引导领域控制器。
  OnboardingController? _controller;

  /// StateNotifier 状态变更取消订阅回调。
  RemoveListener? _removeListener;

  /// 若无外部与 ProviderScope 控制器，内部兜底持有的独立事件总线。
  StreamDomainEventBus? _ownedFallbackBus;

  /// 标记当前控制器是否由本组件内部兜底创建并负责释放。
  bool _ownsFallbackController = false;

  /// 当前连续呼吸动画时间（秒）。
  double _elapsedSec = 0.22;

  /// 最近一次点击触发的瞬态涟漪强度（0.0 到 1.0）。
  double _tapRippleEnergy = 0.0;

  /// 是否已触发过唤醒完成回调，防止重复通知。
  bool _notifiedCompleted = false;

  /// 当前是否应当运行实时呼吸动画 Ticker。
  bool get _shouldRunTicker => widget.enableLiveTicker ?? true;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_handleTick);
    if (_shouldRunTicker) {
      unawaited(_ticker!.start());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _attachAwakeningController();
  }

  @override
  void didUpdateWidget(covariant AwakeningScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      _attachAwakeningController(forceRebind: true);
    }
    if (_shouldRunTicker != (oldWidget.enableLiveTicker ?? true)) {
      if (_shouldRunTicker && !(_ticker?.isActive ?? false)) {
        unawaited(_ticker!.start());
      } else if (!_shouldRunTicker && (_ticker?.isActive ?? false)) {
        _ticker?.stop();
      }
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _detachAwakeningController();
    super.dispose();
  }

  /// 解析并订阅引导控制器，优先使用显式入参，其次读取 `ProviderScope`，最后回退内存实例。
  void _attachAwakeningController({bool forceRebind = false}) {
    if (_controller != null && !forceRebind) {
      return;
    }
    _detachAwakeningController();

    OnboardingController? target = widget.controller;
    bool createdLocally = false;
    if (target == null) {
      try {
        target = ProviderScope.containerOf(
          context,
          listen: false,
        ).read(onboardingControllerProvider.notifier);
      } catch (_) {
        target = null;
      }
    }
    if (target == null) {
      final StreamDomainEventBus localBus = StreamDomainEventBus();
      _ownedFallbackBus = localBus;
      target = OnboardingController(
        vault: InMemoryLocalVault(),
        eventBus: localBus,
        sensoryBridge: FakeSensoryBridge(),
      );
      createdLocally = true;
    }

    _controller = target;
    _ownsFallbackController = createdLocally;
    _removeListener = target.addListener(
      _onControllerStateChanged,
      fireImmediately: false,
    );
  }

  /// 解除控制器状态监听并按所有权清理兜底实例。
  void _detachAwakeningController() {
    _removeListener?.call();
    _removeListener = null;
    if (_ownsFallbackController) {
      _controller?.dispose();
      unawaited(_ownedFallbackBus?.dispose());
    }
    _controller = null;
    _ownedFallbackBus = null;
    _ownsFallbackController = false;
    _notifiedCompleted = false;
  }

  /// 响应引导状态变更并刷新界面，当推进离开 `awakening` 时触发完成回调。
  void _onControllerStateChanged(OnboardingState nextState) {
    if (!mounted) {
      return;
    }
    setState(() {});
    if (!_notifiedCompleted &&
        nextState.stage != OnboardingStageId.awakening &&
        !nextState.hasSkippedOnboarding) {
      _notifiedCompleted = true;
      widget.onCompleted?.call();
    }
  }

  /// 推进 76 BPM 呼吸相位与轻点波纹能量衰减。
  void _handleTick(Duration elapsed) {
    if (!mounted) {
      return;
    }
    final double nextSec = elapsed.inMicroseconds / 1000000.0;
    final double dt = math.max(0.0, nextSec - _elapsedSec);
    setState(() {
      _elapsedSec = nextSec;
      _tapRippleEnergy = math.max(0.0, _tapRippleEnergy - dt * 2.2);
    });
  }

  /// 处理玩家点击发光晶石音律蛋或主唤醒按钮的交互。
  void _handleEggTap() {
    final OnboardingController? ctrl = _controller;
    if (ctrl == null) {
      return;
    }
    setState(() {
      _tapRippleEnergy = 1.0;
      if (!_shouldRunTicker) {
        _elapsedSec += 0.18;
      }
    });
    ctrl.tapAwakeningEgg();
  }

  /// 处理玩家点击右上角跳过按钮的交互。
  void _handleSkip() {
    final OnboardingController? ctrl = _controller;
    ctrl?.skipOnboarding();
    widget.onSkipped?.call();
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final OnboardingState state =
        _controller?.currentState ?? OnboardingState.initial();
    final int taps = state.awakeningTaps;
    final double beatPhase = (_elapsedSec / _heartbeatPeriodSec) % 1.0;

    return ColoredBox(
      color: theme.colors.canvas,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          // 第 1 层（SafeArea 之外全出血铺满）：手绘圣殿音律蛋主视觉场景，异常时无损回退矢量星云
          Positioned.fill(
            child: Image.asset(
              KinAssetCatalog.awakeningEggScene,
              fit: BoxFit.cover,
              alignment: const Alignment(0.0, -0.18),
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              errorBuilder: (
                BuildContext context,
                Object error,
                StackTrace? stackTrace,
              ) {
                return CustomPaint(
                  painter: _AwakeningBackdropPainter(
                    theme: theme,
                    beatPhase: beatPhase,
                    taps: taps,
                    paintFullFallbackNebula: true,
                  ),
                );
              },
            ),
          ),

          // 第 2 层（SafeArea 之外全出血叠加）：明暗双极可读性渐晕遮罩 + 穹顶 76 BPM 神圣光束与上浮星尘
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _AwakeningBackdropPainter(
                    theme: theme,
                    beatPhase: beatPhase,
                    taps: taps,
                    paintFullFallbackNebula: false,
                  ),
                ),
              ),
            ),
          ),

          // 第 3 层（SafeArea 之内）：磨砂玻璃顶栏、中上部全透明留白晶石蛋共鸣光环舞台与紧凑底部仪式台座
          SafeArea(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final double maxW =
                    constraints.maxWidth.isFinite ? constraints.maxWidth : 390.0;
                final double maxH = constraints.maxHeight.isFinite
                    ? constraints.maxHeight
                    : 844.0;
                final bool isTablet = maxW >= 620.0;
                final double stageMaxWidth = isTablet ? 520.0 : 432.0;
                final double eggStageWidth = math
                    .min(
                      maxW - theme.spacing.md * 2.0,
                      isTablet ? 440.0 : 348.0,
                    )
                    .clamp(220.0, 440.0);
                final double eggStageHeight =
                    (maxH * (isTablet ? 0.38 : 0.40)).clamp(240.0, 420.0);
                final double bodyMinHeight =
                    math.max(0.0, maxH - 68.0 - theme.spacing.xs * 2.0);

                return Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: theme.spacing.md,
                    vertical: theme.spacing.xs,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _AwakeningEntranceTopBar(
                        taps: taps,
                        onSkip: _handleSkip,
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: bodyMinHeight,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Padding(
                                  padding: EdgeInsets.only(
                                    top: isTablet
                                        ? theme.spacing.sm
                                        : theme.spacing.xxs,
                                  ),
                                  child: Center(
                                    child: Semantics(
                                      button: true,
                                      label: 'Tap the Beat Egg',
                                      child: GestureDetector(
                                        key: const Key('awakening_egg_tap'),
                                        behavior: HitTestBehavior.opaque,
                                        onTap: _handleEggTap,
                                        child: SizedBox(
                                          width: eggStageWidth,
                                          height: eggStageHeight,
                                          child: CustomPaint(
                                            painter: _AwakeningEggPainter(
                                              theme: theme,
                                              beatPhase: beatPhase,
                                              taps: taps,
                                              rippleEnergy: _tapRippleEnergy,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Center(
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxWidth: stageMaxWidth,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        _AwakeningMeasurePlinth(
                                          taps: taps,
                                          beatPhase: beatPhase,
                                          onTapEgg: _handleEggTap,
                                        ),
                                        SizedBox(height: theme.spacing.xs),
                                        _AwakeningChamberFooter(theme: theme),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// 唤醒仪式顶部磨砂温室玻璃迎宾栏组件。
class _AwakeningEntranceTopBar extends StatelessWidget {
  /// 构造唤醒仪式顶部圣殿迎宾栏。
  const _AwakeningEntranceTopBar({
    required this.taps,
    required this.onSkip,
  });

  /// 当前已完成的心跳唤醒点击次数。
  final int taps;

  /// 点击右侧 `Skip` 按钮触发的跳过回调。
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final KinColorTokens c = theme.colors;
    final int remaining =
        (OnboardingState.requiredAwakeningTaps - taps).clamp(0, 3);
    final String sanctuaryTag = remaining == 0
        ? 'SHELL RESONANCE FULL'
        : 'CONSERVATORY · LYRA EGG';

    final Color pillBg = theme.isLight
        ? c.surface.withValues(alpha: 0.88)
        : c.surfaceElevated.withValues(alpha: 0.72);
    final Color pillBorder = Color.lerp(
      c.borderStrong,
      c.primary,
      theme.isLight ? 0.24 : 0.28,
    )!;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: pillBg,
                borderRadius:
                    BorderRadius.circular(theme.surface.controlRadius),
                border: Border.all(
                  color: pillBorder.withValues(alpha: 0.85),
                  width: 1.0,
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: c.bevelShadow.withValues(
                      alpha: theme.isLight ? 0.14 : 0.34,
                    ),
                    blurRadius: 10.0,
                    offset: const Offset(0.0, 3.0),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8.0, 6.0, 11.0, 6.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const KinBadge(
                      label: '76 BPM · AWAKENING RITUAL',
                      tone: KinBadgeTone.accent,
                      icon: KinIconGlyph.musicNote,
                      compact: true,
                    ),
                    const SizedBox(height: 3.0),
                    Padding(
                      padding: const EdgeInsets.only(left: 3.0),
                      child: Text(
                        sanctuaryTag,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.typography.caption.copyWith(
                          color: c.inkPrimary,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.85,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        SizedBox(width: theme.spacing.xs),
        KinButton(
          key: const ValueKey<String>('onboarding_skip_btn'),
          label: 'Skip',
          variant: KinButtonVariant.secondary,
          compact: true,
          onPressed: onSkip,
        ),
      ],
    );
  }
}

/// 晶石音律蛋下方的紧凑磨砂鎏金温室玻璃仪式台座面板（让中上部主视觉音律蛋占据约 45-50% 画面呼吸空间）。
class _AwakeningMeasurePlinth extends StatelessWidget {
  /// 构造共鸣乐句台座面板。
  const _AwakeningMeasurePlinth({
    required this.taps,
    required this.beatPhase,
    required this.onTapEgg,
  });

  /// 当前已完成的唤醒轻点次数（0 到 3）。
  final int taps;

  /// 当前 76 BPM 节拍归一化相位（0.0 到 1.0）。
  final double beatPhase;

  /// 点击主按钮触发的敲击音律蛋回调。
  final VoidCallback onTapEgg;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    const int requiredTaps = OnboardingState.requiredAwakeningTaps;
    final String measureStatus = taps >= requiredTaps
        ? 'HARMONY LOCKED · 3/3'
        : 'RESONANCE $taps/$requiredTaps';

    return KinCard(
      elevated: true,
      translucent: true,
      padding: EdgeInsets.fromLTRB(
        theme.spacing.md,
        theme.spacing.sm,
        theme.spacing.md,
        theme.spacing.sm + 2.0,
      ),
      decorators: <IKinSurfaceDecorator>[
        if (taps > 0)
          BeatGlowDecorator(
            beatPhase: beatPhase,
            glowColor: theme.colors.glowPrimary,
            intensity: 0.35 + taps * 0.18,
          ),
        HardBevelDecorator(
          bevelCut: theme.surface.bevelCut,
          borderColor: taps > 0
              ? theme.colors.primary
              : Color.lerp(
                  theme.colors.borderStrong,
                  theme.colors.primary,
                  0.28,
                ),
          accentCorners: taps > 0,
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8.0,
            runSpacing: 4.0,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  KinGlyphIcon(
                    glyph: KinIconGlyph.sparkle,
                    size: 14.0,
                    color: theme.colors.primary,
                  ),
                  const SizedBox(width: 5.0),
                  Text(
                    'SOLAR HARP EMBRYO · LYRA',
                    style: theme.typography.caption.copyWith(
                      color: theme.colors.primary,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _HarmonicPulseMeter(
                    theme: theme,
                    beatPhase: beatPhase,
                    taps: taps,
                  ),
                  const SizedBox(width: 7.0),
                  KinBadge(
                    label: measureStatus,
                    tone: taps >= requiredTaps
                        ? KinBadgeTone.success
                        : (taps > 0
                            ? KinBadgeTone.primary
                            : KinBadgeTone.neutral),
                    compact: true,
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: theme.spacing.xs + 2.0),
          Text(
            'Three heartbeats awaken your first Kin.',
            textAlign: TextAlign.center,
            style: theme.typography.headline,
          ),
          const SizedBox(height: 4.0),
          Text(
            'Feel the 76 BPM pulse and strike the luminous shell.',
            textAlign: TextAlign.center,
            style: theme.typography.bodySmall.copyWith(
              color: theme.colors.inkSecondary,
            ),
          ),
          SizedBox(height: theme.spacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              for (int i = 0; i < requiredTaps; i++) ...<Widget>[
                if (i > 0)
                  _HarmonicStaffConnector(
                    active: i <= taps,
                    pulsing: i == taps,
                    beatPhase: beatPhase,
                  ),
                _HeartbeatPipIndicator(
                  key: Key('awakening_pip_$i'),
                  illuminated: i < taps,
                  isNextTarget: i == taps,
                  index: i,
                  beatPhase: beatPhase,
                ),
              ],
            ],
          ),
          SizedBox(height: theme.spacing.sm),
          KinButton(
            label: 'Tap the Beat Egg',
            leadingIcon: KinIconGlyph.sparkle,
            expanded: true,
            onPressed: onTapEgg,
          ),
        ],
      ),
    );
  }
}

/// 实时 76 BPM 五柱音律脉动指示器组件。
class _HarmonicPulseMeter extends StatelessWidget {
  /// 构造五柱音律脉动指示器。
  const _HarmonicPulseMeter({
    required this.theme,
    required this.beatPhase,
    required this.taps,
  });

  /// 当前主题令牌包。
  final KinThemeData theme;

  /// 当前 76 BPM 节拍归一化相位。
  final double beatPhase;

  /// 当前已完成的心跳唤醒点击次数。
  final int taps;

  @override
  Widget build(BuildContext context) {
    final double pulse = math.exp(-3.6 * (beatPhase % 1.0));
    const List<double> weights = <double>[0.48, 0.78, 1.0, 0.74, 0.44];

    return SizedBox(
      width: 24.0,
      height: 14.0,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          for (int i = 0; i < weights.length; i++)
            DecoratedBox(
              decoration: BoxDecoration(
                color: i == 2 ? theme.colors.primary : theme.colors.accent,
                borderRadius: BorderRadius.circular(2.0),
              ),
              child: SizedBox(
                width: 3.0,
                height: (4.0 +
                        10.0 *
                            weights[i] *
                            (0.38 + 0.45 * pulse + 0.06 * taps))
                    .clamp(4.0, 14.0),
              ),
            ),
        ],
      ),
    );
  }
}

/// 连接相邻心跳节拍印记的发光五线谱横梁组件。
class _HarmonicStaffConnector extends StatelessWidget {
  /// 构造节拍印记间的五线谱发光连接横梁。
  const _HarmonicStaffConnector({
    required this.active,
    required this.pulsing,
    required this.beatPhase,
  });

  /// 该连接段是否已被点亮贯通。
  final bool active;

  /// 该连接段是否正处于下一拍充能脉动态。
  final bool pulsing;

  /// 当前 76 BPM 节拍归一化相位。
  final double beatPhase;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final double pulse = math.exp(-3.8 * (beatPhase % 1.0));
    final Color barColor = active
        ? theme.colors.primary
        : pulsing
            ? Color.lerp(
                theme.colors.borderStrong,
                theme.colors.accent,
                (0.35 + 0.55 * pulse).clamp(0.0, 1.0),
              )!
            : theme.colors.borderSubtle;

    return Padding(
      padding: const EdgeInsets.only(bottom: 15.0, left: 4.0, right: 4.0),
      child: SizedBox(
        width: 24.0,
        height: 6.0,
        child: Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: barColor,
              borderRadius: BorderRadius.circular(2.0),
              boxShadow: active
                  ? <BoxShadow>[
                      BoxShadow(
                        color: theme.colors.glowPrimary.withValues(alpha: 0.42),
                        blurRadius: 6.0,
                      ),
                    ]
                  : const <BoxShadow>[],
            ),
            child: SizedBox(
              width: 24.0,
              height: active ? 2.6 : 1.6,
            ),
          ),
        ),
      ),
    );
  }
}

/// 单颗心跳唤醒节拍印记指示器组件（含双环共鸣宝石光晕与拍序铭文）。
class _HeartbeatPipIndicator extends StatelessWidget {
  /// 构造单颗心跳唤醒印记组件。
  const _HeartbeatPipIndicator({
    required this.illuminated,
    required this.isNextTarget,
    required this.index,
    required this.beatPhase,
    super.key,
  });

  /// 当前印记是否已被心跳点亮。
  final bool illuminated;

  /// 当前印记是否为下一个待敲击的目标拍点。
  final bool isNextTarget;

  /// 印记序号（0 到 2）。
  final int index;

  /// 当前 76 BPM 节拍归一化相位。
  final double beatPhase;

  /// 返回对应拍序的罗马数字英文铭文。
  static String _beatRomanLabel(int idx) {
    return switch (idx) {
      0 => 'BEAT I',
      1 => 'BEAT II',
      _ => 'BEAT III',
    };
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final double pulse = math.exp(-3.8 * (beatPhase % 1.0));

    final Color fill = illuminated
        ? theme.colors.primary
        : isNextTarget
            ? Color.lerp(
                theme.colors.surface,
                theme.colors.accent,
                theme.isLight ? 0.16 : 0.24,
              )!
            : theme.colors.surface.withValues(alpha: 0.88);
    final Color border = illuminated
        ? theme.colors.primary
        : isNextTarget
            ? Color.lerp(
                theme.colors.accent,
                theme.colors.primary,
                0.38 * pulse,
              )!
            : theme.colors.borderStrong;
    final Color iconColor = illuminated
        ? theme.colors.onPrimary
        : isNextTarget
            ? theme.colors.accent
            : theme.colors.inkMuted;
    final Color labelColor = illuminated
        ? theme.colors.primary
        : isNextTarget
            ? theme.colors.inkPrimary
            : theme.colors.inkSecondary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: illuminated
                  ? theme.colors.primary.withValues(alpha: 0.65)
                  : isNextTarget
                      ? theme.colors.accent.withValues(
                          alpha: (0.32 + 0.48 * pulse).clamp(0.18, 0.88),
                        )
                      : theme.colors.borderSubtle,
              width: 1.4,
            ),
            boxShadow: illuminated || isNextTarget
                ? <BoxShadow>[
                    BoxShadow(
                      color: (illuminated
                              ? theme.colors.glowPrimary
                              : theme.colors.glowAccent)
                          .withValues(
                        alpha: illuminated
                            ? (theme.isLight ? 0.30 : 0.48)
                            : (0.16 + 0.26 * pulse),
                      ),
                      blurRadius: illuminated ? 13.0 : 9.0,
                      spreadRadius: 0.6,
                    ),
                  ]
                : const <BoxShadow>[],
          ),
          child: Padding(
            padding: const EdgeInsets.all(3.0),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 40.0,
              height: 40.0,
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                border: Border.all(
                  color: border,
                  width: theme.surface.strongStrokeWidth,
                ),
              ),
              alignment: Alignment.center,
              child: KinGlyphIcon(
                glyph: illuminated
                    ? KinIconGlyph.heart
                    : isNextTarget
                        ? KinIconGlyph.sparkle
                        : KinIconGlyph.musicNote,
                size: 16.5,
                color: iconColor,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4.0),
        Text(
          _beatRomanLabel(index),
          style: theme.typography.caption.copyWith(
            color: labelColor,
            fontSize: 10.2,
            fontWeight: illuminated || isNextTarget
                ? FontWeight.w700
                : FontWeight.w600,
            letterSpacing: 0.75,
          ),
        ),
      ],
    );
  }
}

/// 唤醒圣殿底部节拍铭文边饰条组件（保留 `Flexible + FittedBox` 零溢出防护并强化双极可读性）。
class _AwakeningChamberFooter extends StatelessWidget {
  /// 构造底部节拍铭文边饰条。
  const _AwakeningChamberFooter({required this.theme});

  /// 当前主题令牌包。
  final KinThemeData theme;

  @override
  Widget build(BuildContext context) {
    final Color lineColor = theme.colors.borderStrong.withValues(alpha: 0.60);
    final Color pillFill = theme.isLight
        ? theme.colors.surface.withValues(alpha: 0.82)
        : theme.colors.surfaceElevated.withValues(alpha: 0.64);

    return Row(
      children: <Widget>[
        Expanded(
          child: SizedBox(
            height: 1.0,
            child: ColoredBox(color: lineColor),
          ),
        ),
        Flexible(
          flex: 7,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: pillFill,
                borderRadius:
                    BorderRadius.circular(theme.surface.pillRadius),
                border: Border.all(
                  color: theme.colors.borderSubtle.withValues(alpha: 0.75),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10.0,
                  vertical: 3.5,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      KinGlyphIcon(
                        glyph: KinIconGlyph.sanctuary,
                        size: 12.5,
                        color: theme.colors.accent,
                      ),
                      const SizedBox(width: 6.0),
                      Text(
                        '4/4 ADAGIO · INSTANT ZERO-FORM PLAY',
                        style: theme.typography.caption.copyWith(
                          color: theme.colors.inkPrimary,
                          fontSize: 10.2,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: SizedBox(
            height: 1.0,
            child: ColoredBox(color: lineColor),
          ),
        ),
      ],
    );
  }
}

/// 孵蛋唤醒全屏双极可读性渐晕遮罩、天窗 76 BPM 神圣光束与无资产回退星云绘制器。
class _AwakeningBackdropPainter extends CustomPainter {
  /// 构造孵蛋唤醒背景氛围遮罩与神圣光束绘制器。
  const _AwakeningBackdropPainter({
    required this.theme,
    required this.beatPhase,
    required this.taps,
    this.paintFullFallbackNebula = false,
  });

  /// 当前双极主题令牌包。
  final KinThemeData theme;

  /// 当前 76 BPM 节拍归一化相位（0.0 到 1.0）。
  final double beatPhase;

  /// 当前已完成的心跳唤醒点击次数（0 到 3）。
  final int taps;

  /// 当图片资源未命中时是否绘制完整矢量圣殿星云底幕。
  final bool paintFullFallbackNebula;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final double phase = beatPhase % 1.0;
    final double pulse = math.exp(-3.6 * phase);
    final bool isLight = theme.isLight;
    final Offset skylightOrigin = Offset(size.width * 0.5, size.height * 0.16);
    final Offset eggFocal = Offset(size.width * 0.5, size.height * 0.34);
    final double reach = size.longestSide * 0.82;

    if (paintFullFallbackNebula) {
      _paintFallbackSanctuaryVault(canvas, size, eggFocal, reach, pulse);
    }

    // 1. 双极可读性氛围渐晕遮罩：保留中上部手绘晶石蛋完全通透鲜亮，同时确保顶栏与底坞 >= 4.5:1 高对比度
    final List<Color> scrimColors = isLight
        ? const <Color>[
            Color(0xB4F7F3EA),
            Color(0x52F7F3EA),
            Color(0x18F7F3EA),
            Color(0x1CF7F3EA),
            Color(0xACF7F3EA),
            Color(0xDAF7F3EA),
          ]
        : const <Color>[
            Color(0x7A070B18),
            Color(0x22070B18),
            Color(0x00070B18),
            Color(0x0A070B18),
            Color(0x90070B18),
            Color(0xC2070B18),
          ];

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0.0, size.height),
          scrimColors,
          const <double>[0.0, 0.14, 0.31, 0.52, 0.72, 1.0],
        ),
    );

    // 2. 穹顶天窗轻盈 76 BPM 旋转神圣光束与柔和极光薄纱（低透明度增强手绘光影层次，绝不遮盖原画）
    const int rayCount = 10;
    const double rayPitch = (math.pi * 2.0) / rayCount;
    final double godRayRotation = phase * rayPitch;
    _paintSkylightGodRays(
      canvas: canvas,
      origin: skylightOrigin,
      maxRadius: size.height * 0.62,
      rotation: godRayRotation,
      halfSpreadRad: 0.055 + 0.010 * pulse,
      innerColor: theme.colors.particleGold.withValues(
        alpha: (isLight ? 0.10 : 0.14) + taps * 0.02 + 0.04 * pulse,
      ),
      midColor: theme.colors.particleCyan.withValues(
        alpha: (isLight ? 0.04 : 0.06) + taps * 0.01,
      ),
    );

    _paintAuroraVeil(
      canvas: canvas,
      size: size,
      anchorY: size.height * 0.18,
      amplitude: size.height * 0.036,
      thickness: size.height * 0.11,
      phaseAngle: phase * math.pi * 2.0,
      colorA: theme.colors.particleCyan.withValues(
        alpha: (isLight ? 0.07 : 0.11) + taps * 0.015,
      ),
      colorB: theme.colors.particleGold.withValues(
        alpha: (isLight ? 0.06 : 0.10) + taps * 0.015,
      ),
    );

    // 3. 沿穹顶天窗缓缓上浮的微缩音律星尘微粒
    for (int s = 0; s < 14; s++) {
      final double normX = (s * 0.618034 + 0.09) % 1.0;
      final double baseNormY = (s * 0.381966 + 0.05) % 0.62;
      final double driftY = (baseNormY - phase * 0.06 + 1.0) % 0.62;
      final double twinkle =
          0.5 + 0.5 * math.sin(phase * math.pi * 2.0 + s * 1.4);
      final Offset motePos = Offset(
        size.width * (0.08 + normX * 0.84),
        size.height * (0.05 + driftY),
      );
      final double starR = (1.8 + (s % 3) * 1.1) * (0.75 + 0.35 * twinkle);
      final Color starColor = s.isEven
          ? theme.colors.particleGold
          : theme.colors.particleCyan;
      _drawFourPointStar(
        canvas,
        motePos,
        starR,
        starColor.withValues(
          alpha: ((isLight ? 0.18 : 0.30) * twinkle + taps * 0.03)
              .clamp(0.06, 0.56),
        ),
      );
    }
  }

  /// 在无图片资产的极端回退环境下绘制深邃温室拱顶与中心能量光晕。
  void _paintFallbackSanctuaryVault(
    Canvas canvas,
    Size size,
    Offset focal,
    double reach,
    double pulse,
  ) {
    final bool isLight = theme.isLight;
    final double tapBoost = taps * 0.04;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.radial(
          focal,
          reach,
          <Color>[
            theme.colors.particleGold.withValues(
              alpha: (isLight ? 0.24 : 0.32) + tapBoost + 0.06 * pulse,
            ),
            theme.colors.particleCyan.withValues(
              alpha: (isLight ? 0.14 : 0.22) + tapBoost * 0.7,
            ),
            theme.colors.surfaceElevated,
            theme.colors.canvas,
          ],
          const <double>[0.0, 0.28, 0.64, 1.0],
        ),
    );
  }

  /// 绘制从顶部天窗向下倾泻的半透明旋转神圣光束。
  void _paintSkylightGodRays({
    required Canvas canvas,
    required Offset origin,
    required double maxRadius,
    required double rotation,
    required double halfSpreadRad,
    required Color innerColor,
    required Color midColor,
  }) {
    const int beamCount = 7;
    final Paint rayPaint = Paint()
      ..shader = ui.Gradient.radial(
        origin,
        maxRadius,
        <Color>[
          innerColor,
          midColor,
          midColor.withValues(alpha: 0.0),
        ],
        const <double>[0.0, 0.56, 1.0],
      );

    for (int i = 0; i < beamCount; i++) {
      final double spreadFactor = (i - (beamCount - 1) * 0.5) * 0.22;
      final double a =
          math.pi * 0.5 + spreadFactor + math.sin(rotation + i) * 0.04;
      final Path beam = Path()
        ..moveTo(origin.dx, origin.dy)
        ..lineTo(
          origin.dx + math.cos(a - halfSpreadRad) * maxRadius,
          origin.dy + math.sin(a - halfSpreadRad) * maxRadius,
        )
        ..lineTo(
          origin.dx + math.cos(a + halfSpreadRad) * maxRadius,
          origin.dy + math.sin(a + halfSpreadRad) * maxRadius,
        )
        ..close();
      canvas.drawPath(beam, rayPaint);
    }
  }

  /// 绘制穹顶高处轻柔起伏的半透明极光薄纱。
  void _paintAuroraVeil({
    required Canvas canvas,
    required Size size,
    required double anchorY,
    required double amplitude,
    required double thickness,
    required double phaseAngle,
    required Color colorA,
    required Color colorB,
  }) {
    final double w = size.width;
    final double y0 = anchorY + math.sin(phaseAngle) * amplitude * 0.6;
    final double y1 = anchorY - math.cos(phaseAngle * 0.8) * amplitude;
    final double y2 = anchorY + math.sin(phaseAngle + 1.4) * amplitude;
    final double y3 = anchorY - math.sin(phaseAngle * 0.9) * amplitude * 0.5;

    final Path ribbon = Path()
      ..moveTo(0.0, y0 - thickness * 0.5)
      ..cubicTo(
        w * 0.33,
        y1 - thickness * 0.5,
        w * 0.66,
        y2 - thickness * 0.5,
        w,
        y3 - thickness * 0.5,
      )
      ..lineTo(w, y3 + thickness * 0.5)
      ..cubicTo(
        w * 0.66,
        y2 + thickness * 0.5,
        w * 0.33,
        y1 + thickness * 0.5,
        0.0,
        y0 + thickness * 0.5,
      )
      ..close();

    canvas.drawPath(
      ribbon,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0.0, anchorY - thickness),
          Offset(w, anchorY + thickness),
          <Color>[
            colorA.withValues(alpha: 0.0),
            colorA,
            colorB,
            colorB.withValues(alpha: 0.0),
          ],
          const <double>[0.0, 0.28, 0.72, 1.0],
        ),
    );
  }

  /// 绘制四角菱形星芒装饰。
  void _drawFourPointStar(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
  ) {
    final double waist = radius * 0.34;
    final Path star = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..lineTo(center.dx + waist, center.dy - waist)
      ..lineTo(center.dx + radius, center.dy)
      ..lineTo(center.dx + waist, center.dy + waist)
      ..lineTo(center.dx, center.dy + radius)
      ..lineTo(center.dx - waist, center.dy + waist)
      ..lineTo(center.dx - radius, center.dy)
      ..lineTo(center.dx - waist, center.dy - waist)
      ..close();
    canvas.drawPath(star, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_AwakeningBackdropPainter oldDelegate) {
    return oldDelegate.theme != theme ||
        oldDelegate.beatPhase != beatPhase ||
        oldDelegate.taps != taps ||
        oldDelegate.paintFullFallbackNebula != paintFullFallbackNebula;
  }
}

/// 叠加于手绘晶石音律蛋之上的纯透明 76 BPM 星盘花丝光环、节拍声波激波、点击裂变星芒与环轨音符特效绘制器（绝不绘制不透明几何蛋壳遮挡原画）。
class _AwakeningEggPainter extends CustomPainter {
  /// 构造纯透明 76 BPM 谐音光环与共鸣特效绘制器。
  const _AwakeningEggPainter({
    required this.theme,
    required this.beatPhase,
    required this.taps,
    required this.rippleEnergy,
  });

  /// 当前双极主题令牌包。
  final KinThemeData theme;

  /// 当前 76 BPM 节拍归一化相位（0.0 到 1.0）。
  final double beatPhase;

  /// 已完成的心跳唤醒点击次数（0 到 3）。
  final int taps;

  /// 点击瞬态扩散涟漪强度（0.0 到 1.0）。
  final double rippleEnergy;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final double phase = beatPhase % 1.0;
    final double pulse = math.exp(-3.8 * phase);
    final Offset center = Offset(size.width * 0.5, size.height * 0.48);
    final double unit = size.shortestSide * 0.45;

    // 1. 中空环形体积光晕（中心完全透明不遮挡手绘晶石蛋，仅在外围形成随点击 0->3 递进的金青辉光环）
    _paintAnnularResonanceHalo(canvas, center, unit, pulse);

    // 2. 缓缓旋转的双层同心天体星盘花丝圆弧与 24 拍精密刻度
    _paintRotatingAstrolabeFiligree(canvas, center, unit, phase, pulse);

    // 3. 与 beatPhase 严格同步向外扩散的金青双色 76 BPM 节拍冲击波环
    _paintBeatShockwaveRings(canvas, center, unit, phase, pulse);

    // 4. 随点击次数 0 -> 1 -> 2 -> 3 逐级点亮的顶冠圣冕弧与环绕公转音符火花
    _paintProgressiveCrownAura(canvas, center, unit, phase, pulse);
    _paintOrbitingHarmonicSparks(canvas, center, unit, phase, pulse);

    // 5. 点击瞬态（rippleEnergy > 0）黄金星暴光矛与晶裂流光射线
    if (rippleEnergy > 0.01) {
      _paintTapStarburstAndFractureRays(canvas, center, unit);
    }
  }

  /// 绘制中心完全透明的中空环形辉光带，衬托手绘晶石音律蛋轮廓而不产生任何白雾遮蔽。
  void _paintAnnularResonanceHalo(
    Canvas canvas,
    Offset center,
    double unit,
    double pulse,
  ) {
    final double outerR = unit * (1.06 + taps * 0.04 + 0.04 * pulse);
    final double ringAlpha =
        ((theme.isLight ? 0.20 : 0.28) + taps * 0.08 + 0.08 * pulse)
            .clamp(0.12, 0.65);

    canvas.drawCircle(
      center,
      outerR,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          outerR,
          <Color>[
            const Color(0x00000000),
            const Color(0x00000000),
            theme.colors.particleGold.withValues(alpha: ringAlpha),
            theme.colors.particleCyan.withValues(alpha: ringAlpha * 0.68),
            const Color(0x00000000),
          ],
          const <double>[0.0, 0.44, 0.64, 0.82, 1.0],
        ),
    );
  }

  /// 绘制围绕手绘音律蛋轻柔旋转的同心星盘花丝分段圆弧与节拍刻度。
  void _paintRotatingAstrolabeFiligree(
    Canvas canvas,
    Offset center,
    double unit,
    double phase,
    double pulse,
  ) {
    final double innerR = unit * (0.70 + 0.018 * pulse);
    final double outerR = unit * (0.88 + taps * 0.025);
    final double rotA = phase * (math.pi * 0.5);
    final double rotB = -phase * (math.pi * 0.5) + 0.38;

    final double baseAlpha =
        ((theme.isLight ? 0.34 : 0.44) + taps * 0.10 + 0.12 * pulse)
            .clamp(0.20, 0.86);

    final Paint goldArcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4 + taps * 0.18
      ..strokeCap = StrokeCap.round
      ..color = theme.colors.primary.withValues(alpha: baseAlpha);

    final Paint cyanArcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..strokeCap = StrokeCap.round
      ..color = theme.colors.accent.withValues(alpha: baseAlpha * 0.86);

    final Rect innerRect = Rect.fromCircle(center: center, radius: innerR);
    final Rect outerRect = Rect.fromCircle(center: center, radius: outerR);

    for (int seg = 0; seg < 4; seg++) {
      final double startA = rotA + seg * (math.pi * 0.5) + 0.14;
      canvas.drawArc(innerRect, startA, math.pi * 0.34, false, goldArcPaint);

      final double startB = rotB + seg * (math.pi * 0.5) + 0.10;
      canvas.drawArc(outerRect, startB, math.pi * 0.30, false, cyanArcPaint);
    }

    // 24 颗星盘拍点精密刻度线与四象限菱形星铆钉
    const int ticks = 24;
    for (int i = 0; i < ticks; i++) {
      final double a = rotA * 0.6 + (i * math.pi * 2.0 / ticks);
      final bool major = i % 6 == 0;
      final double r0 = outerR - (major ? 4.5 : 2.2);
      final double r1 = outerR + (major ? 4.5 : 2.2);
      canvas.drawLine(
        Offset(center.dx + math.cos(a) * r0, center.dy + math.sin(a) * r0),
        Offset(center.dx + math.cos(a) * r1, center.dy + math.sin(a) * r1),
        Paint()
          ..strokeWidth = major ? 1.6 : 0.9
          ..strokeCap = StrokeCap.round
          ..color = (major ? theme.colors.primary : theme.colors.accent)
              .withValues(alpha: major ? baseAlpha : baseAlpha * 0.52),
      );
      if (major) {
        _paintDiamondSpark(
          canvas,
          Offset(
            center.dx + math.cos(a) * (innerR - 1.0),
            center.dy + math.sin(a) * (innerR - 1.0),
          ),
          3.4 + taps * 0.4,
          theme.colors.particleGold.withValues(alpha: baseAlpha),
        );
      }
    }
  }

  /// 绘制与 `beatPhase` 同步向外扩散的金青双色节拍脉冲波环及底部台座水波共鸣椭圆。
  void _paintBeatShockwaveRings(
    Canvas canvas,
    Offset center,
    double unit,
    double phase,
    double pulse,
  ) {
    final int ringCount = 2 + (taps >= 2 ? 1 : 0);
    for (int w = 0; w < ringCount; w++) {
      final double waveProgress = (phase + w / ringCount) % 1.0;
      final double fade = (1.0 - waveProgress).clamp(0.0, 1.0);
      final double r = unit * (0.62 + waveProgress * (0.44 + taps * 0.05));
      final Color waveColor =
          w.isEven ? theme.colors.particleGold : theme.colors.particleCyan;

      canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3 + 1.4 * fade + taps * 0.22
          ..color = waveColor.withValues(
            alpha: (fade * (0.34 + taps * 0.09 + 0.18 * pulse))
                .clamp(0.0, 0.85),
          ),
      );
    }

    // 底部晶石台座水平声波椭圆光环（贴合原画祭坛透视平面）
    final Offset plinthAnchor = Offset(center.dx, center.dy + unit * 0.74);
    canvas.drawOval(
      Rect.fromCenter(
        center: plinthAnchor,
        width: unit * (1.28 + 0.20 * phase),
        height: unit * (0.24 + 0.05 * phase),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = theme.colors.primary.withValues(
          alpha: ((1.0 - phase) * (0.44 + taps * 0.10)).clamp(0.0, 0.82),
        ),
    );
  }

  /// 绘制随 `taps` 从 `0 -> 1 -> 2 -> 3` 逐级升华的蛋顶鎏金冠冕光弧与星辉宝石。
  void _paintProgressiveCrownAura(
    Canvas canvas,
    Offset center,
    double unit,
    double phase,
    double pulse,
  ) {
    final double crownRadius = unit * (0.78 + 0.025 * pulse);
    final double crownAlpha =
        (0.24 + taps * 0.22 + 0.14 * pulse).clamp(0.20, 0.96);

    if (taps >= 1) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: crownRadius),
        -math.pi * 0.76,
        math.pi * 0.52,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 + taps * 0.3
          ..strokeCap = StrokeCap.round
          ..color = theme.colors.particleGold.withValues(alpha: crownAlpha),
      );
    }

    if (taps >= 2) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: crownRadius * 1.12),
        -math.pi * 0.84,
        math.pi * 0.68,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..color = theme.colors.particleCyan.withValues(
            alpha: crownAlpha * 0.88,
          ),
      );
    }

    // 蛋顶皇冠星钻：0 次微光单星预告，1..3 次逐颗点亮三联皇家星冠
    final int activeJewels = taps.clamp(0, 3);
    final Offset apex = Offset(center.dx, center.dy - crownRadius * 1.02);
    for (int j = 0; j < 3; j++) {
      final int offsetIndex = j == 0 ? 0 : (j == 1 ? -1 : 1);
      final bool lit = j < activeJewels;
      final Offset jewelPos = Offset(
        apex.dx + offsetIndex * unit * 0.22,
        apex.dy + (offsetIndex == 0 ? -unit * 0.04 : unit * 0.05) +
            math.sin(phase * math.pi * 2.0 + j) * 1.8,
      );
      final double jewelR =
          (offsetIndex == 0 ? 6.2 : 4.6) * (lit ? (1.0 + 0.20 * pulse) : 0.68);
      final Color jewelColor = lit
          ? (offsetIndex == 0
              ? theme.colors.particleGold
              : theme.colors.particleCyan)
          : theme.colors.primary.withValues(alpha: 0.30);

      if (lit) {
        canvas.drawCircle(
          jewelPos,
          jewelR * 1.8,
          Paint()..color = jewelColor.withValues(alpha: 0.26),
        );
      }
      _paintDiamondSpark(canvas, jewelPos, jewelR, jewelColor);
    }
  }

  /// 绘制环绕手绘音律蛋外围立体倾斜轨道旋转的八分音符与星火微粒（数量与辉度随 `taps` 递增）。
  void _paintOrbitingHarmonicSparks(
    Canvas canvas,
    Offset center,
    double unit,
    double phase,
    double pulse,
  ) {
    final int moteCount = 8 + taps * 3;
    final double orbitRx = unit * (0.86 + taps * 0.045);
    final double orbitRy = unit * 0.30;
    const double tiltRad = -0.22;
    final double cosTilt = math.cos(tiltRad);
    final double sinTilt = math.sin(tiltRad);

    // 前景半透明星轨细弧
    canvas.save();
    canvas.translate(center.dx, center.dy + unit * 0.06);
    canvas.rotate(tiltRad);
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset.zero,
        width: orbitRx * 2.0,
        height: orbitRy * 2.0,
      ),
      0.06 * math.pi,
      0.88 * math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 + taps * 0.15
        ..color = theme.colors.accent.withValues(
          alpha: (0.28 + 0.22 * pulse + taps * 0.08).clamp(0.18, 0.72),
        ),
    );
    canvas.restore();

    for (int i = 0; i < moteCount; i++) {
      final double angle =
          phase * (math.pi * 2.0 / 8.0) * 2.0 +
          (i * math.pi * 2.0 / moteCount);
      final double sinA = math.sin(angle);
      final double cosA = math.cos(angle);
      // 仅当粒子处于蛋体背面的中心窄区时柔化透明度，保持原画蛋面干净通透
      final bool behindEggCore = sinA < -0.15 && cosA.abs() < 0.56;
      if (behindEggCore) {
        continue;
      }

      final double localX = cosA * orbitRx;
      final double localY = sinA * orbitRy;
      final double bob =
          math.sin(phase * math.pi * 2.0 + i * 0.95) * unit * 0.04;
      final Offset pos = Offset(
        center.dx + localX * cosTilt - localY * sinTilt,
        center.dy +
            unit * 0.06 +
            localX * sinTilt +
            localY * cosTilt +
            bob,
      );

      final double depthScale =
          sinA >= 0.0 ? (0.90 + 0.26 * sinA) : (0.66 + 0.20 * (1.0 + sinA));
      final Color moteColor = switch (i % 3) {
        0 => theme.colors.particleGold,
        1 => theme.colors.particleCyan,
        _ => theme.colors.particleEmber,
      };
      final double alpha =
          ((sinA >= 0.0 ? 0.84 : 0.50) + 0.14 * pulse + taps * 0.05)
              .clamp(0.28, 1.0);

      canvas.drawCircle(
        pos,
        unit * 0.052 * depthScale * (1.0 + 0.22 * pulse),
        Paint()..color = moteColor.withValues(alpha: alpha * 0.28),
      );

      if (i % 3 == 0) {
        _drawMiniEighthNote(
          canvas: canvas,
          origin: pos,
          scale: unit * 0.054 * depthScale,
          color: moteColor.withValues(alpha: alpha),
        );
      } else {
        _paintDiamondSpark(
          canvas,
          pos,
          unit * 0.036 * depthScale * (1.0 + 0.20 * pulse),
          moteColor.withValues(alpha: alpha),
        );
      }
    }
  }

  /// 在玩家敲击音律蛋瞬间（`rippleEnergy > 0`）迸发黄金星暴光矛、双色激波环与发光破壳裂变射线。
  void _paintTapStarburstAndFractureRays(
    Canvas canvas,
    Offset center,
    double unit,
  ) {
    final double e = rippleEnergy.clamp(0.0, 1.0);
    final double expand = 1.0 - e;
    final double shockR = unit * (0.58 + expand * 0.56);

    // 双层高能扩散冲击环
    canvas.drawCircle(
      center,
      shockR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6 * e
        ..color = theme.colors.particleGold.withValues(
          alpha: (0.90 * e).clamp(0.0, 1.0),
        ),
    );
    canvas.drawCircle(
      center,
      shockR * 0.86,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * e
        ..color = theme.colors.particleCyan.withValues(
          alpha: (0.76 * e).clamp(0.0, 1.0),
        ),
    );

    // 12 道沿蛋壳外缘向外迸射的黄金星暴光矛与折线晶裂电弧
    const int burstRays = 12;
    for (int i = 0; i < burstRays; i++) {
      final double a = (i * math.pi * 2.0 / burstRays) + expand * 0.16;
      final bool isMajor = i.isEven;
      final double innerR = unit * (0.44 + expand * 0.10);
      final double outerR =
          unit * ((isMajor ? 0.98 : 0.82) + expand * 0.30 + taps * 0.04);

      final Offset p0 = Offset(
        center.dx + math.cos(a) * innerR,
        center.dy + math.sin(a) * innerR,
      );
      final Offset pMid = Offset(
        center.dx + math.cos(a + (isMajor ? 0.06 : -0.05)) *
            ((innerR + outerR) * 0.52),
        center.dy + math.sin(a + (isMajor ? 0.06 : -0.05)) *
            ((innerR + outerR) * 0.52),
      );
      final Offset p1 = Offset(
        center.dx + math.cos(a) * outerR,
        center.dy + math.sin(a) * outerR,
      );

      final Path fractureRay = Path()
        ..moveTo(p0.dx, p0.dy)
        ..lineTo(pMid.dx, pMid.dy)
        ..lineTo(p1.dx, p1.dy);

      final Color rayColor = isMajor
          ? theme.colors.particleGold
          : theme.colors.particleCyan;

      canvas.drawPath(
        fractureRay,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (isMajor ? 2.6 : 1.7) * e
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = rayColor.withValues(alpha: (0.88 * e).clamp(0.0, 1.0)),
      );
    }
  }

  /// 绘制四角收腰星钻火花。
  void _paintDiamondSpark(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
  ) {
    final double waist = radius * 0.36;
    final Path spark = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..lineTo(center.dx + waist, center.dy - waist)
      ..lineTo(center.dx + radius, center.dy)
      ..lineTo(center.dx + waist, center.dy + waist)
      ..lineTo(center.dx, center.dy + radius)
      ..lineTo(center.dx - waist, center.dy + waist)
      ..lineTo(center.dx - radius, center.dy)
      ..lineTo(center.dx - waist, center.dy - waist)
      ..close();
    canvas.drawPath(spark, Paint()..color = color);
  }

  /// 绘制一颗精致的微缩发光八分音符粒子。
  void _drawMiniEighthNote({
    required Canvas canvas,
    required Offset origin,
    required double scale,
    required Color color,
  }) {
    final Offset head = Offset(
      origin.dx - scale * 0.25,
      origin.dy + scale * 0.35,
    );
    canvas.drawOval(
      Rect.fromCenter(center: head, width: scale * 0.95, height: scale * 0.72),
      Paint()..color = color,
    );
    final Paint stemPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.3, scale * 0.22)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final Path stemAndFlag = Path()
      ..moveTo(head.dx + scale * 0.38, head.dy)
      ..lineTo(head.dx + scale * 0.38, head.dy - scale * 1.45)
      ..quadraticBezierTo(
        head.dx + scale * 1.15,
        head.dy - scale * 1.15,
        head.dx + scale * 0.96,
        head.dy - scale * 0.62,
      );
    canvas.drawPath(stemAndFlag, stemPaint);
  }

  @override
  bool shouldRepaint(_AwakeningEggPainter oldDelegate) {
    return oldDelegate.theme != theme ||
        oldDelegate.beatPhase != beatPhase ||
        oldDelegate.taps != taps ||
        oldDelegate.rippleEnergy != rippleEnergy;
  }
}

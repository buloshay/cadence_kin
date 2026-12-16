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
/// 【职责说明】以多层随拍旋转极光星芒天幕、半透明体积光晶石音律蛋、随拍脉动的金青裂纹脉络、环绕音符星尘及蛋内渐亮幼灵剪影，引导玩家以 76 BPM 轻点三次唤醒首只灵宠 Lyra，支持一键跳过且零文本表单阻塞。
/// 【设计模式】状态化响应式视图（Stateful View）结合分层自定义画布绘制器（`CustomPainter`）与观察者状态订阅。
/// 【设计原则】单一职责原则（SRP）与依赖倒置原则（DIP），兼容 `ProviderScope` 注入与独立控制器挂载，同时保持双极主题高对比度。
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
        unawaited(_ticker?.start());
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
      child: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double maxW =
                constraints.maxWidth.isFinite ? constraints.maxWidth : 390.0;
            final double maxH =
                constraints.maxHeight.isFinite ? constraints.maxHeight : 844.0;
            final bool isTablet = maxW >= 620.0;
            final double stageMaxWidth = isTablet ? 540.0 : 440.0;
            final double eggStageWidth = math
                .min(maxW - theme.spacing.md * 2.0, isTablet ? 430.0 : 336.0)
                .clamp(220.0, 430.0);
            final double eggStageHeight = (maxH * (isTablet ? 0.36 : 0.365))
                .clamp(236.0, isTablet ? 392.0 : 316.0);

            return Stack(
              children: <Widget>[
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _AwakeningBackdropPainter(
                          theme: theme,
                          beatPhase: beatPhase,
                          taps: taps,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Padding(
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
                          child: Center(
                            child: SingleChildScrollView(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: stageMaxWidth,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Semantics(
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
                                    SizedBox(height: theme.spacing.xs),
                                    _AwakeningMeasurePlinth(
                                      taps: taps,
                                      beatPhase: beatPhase,
                                      onTapEgg: _handleEggTap,
                                    ),
                                    SizedBox(height: theme.spacing.sm),
                                    _AwakeningChamberFooter(theme: theme),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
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

/// 唤醒仪式顶部圣殿迎宾栏组件。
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
    final int remaining =
        (OnboardingState.requiredAwakeningTaps - taps).clamp(0, 3);
    final String sanctuaryTag = remaining == 0
        ? 'SHELL RESONANCE FULL'
        : 'CONSERVATORY · LYRA EGG';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const KinBadge(
                label: '76 BPM · AWAKENING RITUAL',
                tone: KinBadgeTone.accent,
                icon: KinIconGlyph.musicNote,
              ),
              const SizedBox(height: 4.0),
              Padding(
                padding: const EdgeInsets.only(left: 4.0),
                child: Text(
                  sanctuaryTag,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.typography.caption.copyWith(
                    color: theme.colors.inkSecondary,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(width: theme.spacing.xs),
        KinButton(
          key: const ValueKey<String>('onboarding_skip_btn'),
          label: 'Skip',
          variant: KinButtonVariant.ghost,
          compact: true,
          onPressed: onSkip,
        ),
      ],
    );
  }
}

/// 晶石音律蛋下方的共鸣乐句台座面板（承载灵宠谱号状态、主副标题、三联节拍印记与主召唤按钮）。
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
      padding: EdgeInsets.fromLTRB(
        theme.spacing.md,
        theme.spacing.sm + 2.0,
        theme.spacing.md,
        theme.spacing.md,
      ),
      decorators: <IKinSurfaceDecorator>[
        HardBevelDecorator(
          bevelCut: theme.surface.bevelCut,
          borderColor: taps > 0
              ? theme.colors.primary
              : theme.colors.borderStrong,
        ),
        GrainAuraDecorator(
          beatPhase: beatPhase,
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
            runSpacing: 6.0,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  KinGlyphIcon(
                    glyph: KinIconGlyph.sparkle,
                    size: 14.0,
                    color: theme.colors.primary,
                  ),
                  const SizedBox(width: 6.0),
                  Text(
                    'SOLAR HARP EMBRYO · LYRA',
                    style: theme.typography.caption.copyWith(
                      color: theme.colors.primary,
                      letterSpacing: 0.85,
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
                  const SizedBox(width: 8.0),
                  KinBadge(
                    label: measureStatus,
                    tone: taps >= requiredTaps
                        ? KinBadgeTone.success
                        : KinBadgeTone.neutral,
                    compact: true,
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: theme.spacing.sm),
          Text(
            'Three heartbeats awaken your first Kin.',
            textAlign: TextAlign.center,
            style: theme.typography.headline,
          ),
          const SizedBox(height: 6.0),
          Text(
            'Feel the 76 BPM pulse and strike the luminous shell.',
            textAlign: TextAlign.center,
            style: theme.typography.bodySmall,
          ),
          SizedBox(height: theme.spacing.md),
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
          SizedBox(height: theme.spacing.md),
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
            Container(
              width: 3.0,
              height: (4.0 +
                      10.0 *
                          weights[i] *
                          (0.38 + 0.45 * pulse + 0.06 * taps))
                  .clamp(4.0, 14.0),
              decoration: BoxDecoration(
                color: i == 2 ? theme.colors.primary : theme.colors.accent,
                borderRadius: BorderRadius.circular(2.0),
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
      padding: const EdgeInsets.only(bottom: 16.0, left: 4.0, right: 4.0),
      child: SizedBox(
        width: 22.0,
        height: 6.0,
        child: Center(
          child: Container(
            height: active ? 2.5 : 1.6,
            decoration: BoxDecoration(
              color: barColor,
              borderRadius: BorderRadius.circular(2.0),
            ),
          ),
        ),
      ),
    );
  }
}

/// 单颗心跳唤醒节拍印记指示器组件（含双环共鸣光晕与拍序铭文）。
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
                theme.isLight ? 0.14 : 0.20,
              )!
            : theme.colors.surface;
    final Color border = illuminated
        ? theme.colors.primary
        : isNextTarget
            ? Color.lerp(
                theme.colors.accent,
                theme.colors.primary,
                0.35 * pulse,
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
            : theme.colors.inkMuted;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 52.0,
          height: 52.0,
          padding: const EdgeInsets.all(3.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: illuminated
                  ? theme.colors.primary.withValues(alpha: 0.55)
                  : isNextTarget
                      ? theme.colors.accent.withValues(
                          alpha: (0.28 + 0.46 * pulse).clamp(0.15, 0.85),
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
                            ? (theme.isLight ? 0.26 : 0.42)
                            : (0.14 + 0.24 * pulse),
                      ),
                      blurRadius: illuminated ? 12.0 : 9.0,
                      spreadRadius: 0.5,
                    ),
                  ]
                : const <BoxShadow>[],
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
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
              size: 18.0,
              color: iconColor,
            ),
          ),
        ),
        const SizedBox(height: 5.0),
        Text(
          _beatRomanLabel(index),
          style: theme.typography.caption.copyWith(
            color: labelColor,
            fontSize: 10.5,
            letterSpacing: 0.75,
          ),
        ),
      ],
    );
  }
}

/// 唤醒圣殿底部节拍铭文边饰条组件。
class _AwakeningChamberFooter extends StatelessWidget {
  /// 构造底部节拍铭文边饰条。
  const _AwakeningChamberFooter({required this.theme});

  /// 当前主题令牌包。
  final KinThemeData theme;

  @override
  Widget build(BuildContext context) {
    final Color lineColor = theme.colors.borderStrong.withValues(alpha: 0.55);

    return Row(
      children: <Widget>[
        Expanded(
          child: Container(height: 1.0, color: lineColor),
        ),
        Flexible(
          flex: 6,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10.0),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  KinGlyphIcon(
                    glyph: KinIconGlyph.sanctuary,
                    size: 13.0,
                    color: theme.colors.accent,
                  ),
                  const SizedBox(width: 6.0),
                  Text(
                    '4/4 ADAGIO · INSTANT ZERO-FORM PLAY',
                    style: theme.typography.caption.copyWith(
                      color: theme.colors.inkSecondary,
                      fontSize: 10.5,
                      letterSpacing: 0.85,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: Container(height: 1.0, color: lineColor),
        ),
      ],
    );
  }
}

/// 孵蛋唤醒背景多层极光帷幕与随拍旋转谐音光芒绘制器。
class _AwakeningBackdropPainter extends CustomPainter {
  /// 构造孵蛋唤醒背景极光与星芒绘制器。
  const _AwakeningBackdropPainter({
    required this.theme,
    required this.beatPhase,
    required this.taps,
  });

  /// 当前双极主题令牌包。
  final KinThemeData theme;

  /// 当前 76 BPM 节拍归一化相位（0.0 到 1.0）。
  final double beatPhase;

  /// 当前已完成的心跳唤醒点击次数（0 到 3）。
  final int taps;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final double phase = beatPhase % 1.0;
    final double pulse = math.exp(-3.6 * phase);
    final Offset focal = Offset(size.width * 0.5, size.height * 0.34);
    final double reach = size.longestSide * 0.78;
    final bool isLight = theme.isLight;

    // 1. 圣殿星云多层径向体积底光，消除暗夜空洞感
    final double tapGlowBoost = taps * 0.045;
    final Rect nebulaBounds = Rect.fromCircle(center: focal, radius: reach);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.radial(
          focal,
          reach,
          <Color>[
            theme.colors.particleGold.withValues(
              alpha: (isLight ? 0.20 : 0.28) + tapGlowBoost + 0.06 * pulse,
            ),
            theme.colors.particleCyan.withValues(
              alpha: (isLight ? 0.13 : 0.20) + tapGlowBoost * 0.7,
            ),
            theme.colors.surfaceElevated.withValues(
              alpha: isLight ? 0.45 : 0.55,
            ),
            theme.colors.canvas,
          ],
          const <double>[0.0, 0.30, 0.64, 1.0],
        ),
    );
    if (nebulaBounds.isEmpty) {
      return;
    }

    // 2. 上下双层流动宇宙极光丝带（随节拍相位平滑起伏）
    _paintAuroraRibbon(
      canvas: canvas,
      size: size,
      anchorY: size.height * 0.20,
      amplitude: size.height * 0.055,
      thickness: size.height * 0.15,
      phaseAngle: phase * math.pi * 2.0,
      colorA: theme.colors.particleCyan.withValues(
        alpha: (isLight ? 0.12 : 0.19) + taps * 0.025,
      ),
      colorB: theme.colors.particleGold.withValues(
        alpha: (isLight ? 0.10 : 0.16) + taps * 0.025,
      ),
    );
    _paintAuroraRibbon(
      canvas: canvas,
      size: size,
      anchorY: size.height * 0.52,
      amplitude: size.height * 0.045,
      thickness: size.height * 0.13,
      phaseAngle: -phase * math.pi * 2.0 + 1.1,
      colorA: theme.colors.particleGold.withValues(
        alpha: (isLight ? 0.09 : 0.15) + taps * 0.02,
      ),
      colorB: theme.colors.particleEmber.withValues(
        alpha: (isLight ? 0.07 : 0.13) + taps * 0.02,
      ),
    );

    // 3. 随节拍相位（0..1）平滑旋转的双层谐音放射光芒扇束
    const int primaryRayCount = 12;
    const double rayPitch = (math.pi * 2.0) / primaryRayCount;
    final double primaryRotation = phase * rayPitch;
    final double secondaryRotation = -phase * rayPitch + rayPitch * 0.5;

    _paintHarmonicRayFan(
      canvas: canvas,
      origin: focal,
      maxRadius: reach * 0.92,
      rayCount: primaryRayCount,
      rotation: primaryRotation,
      halfSpreadRad: 0.075 + 0.012 * pulse,
      innerColor: theme.colors.particleGold.withValues(
        alpha: (isLight ? 0.18 : 0.24) + taps * 0.03 + 0.06 * pulse,
      ),
      midColor: theme.colors.particleCyan.withValues(
        alpha: (isLight ? 0.06 : 0.10) + taps * 0.015,
      ),
    );
    _paintHarmonicRayFan(
      canvas: canvas,
      origin: focal,
      maxRadius: reach * 0.78,
      rayCount: primaryRayCount,
      rotation: secondaryRotation,
      halfSpreadRad: 0.052,
      innerColor: theme.colors.particleCyan.withValues(
        alpha: (isLight ? 0.14 : 0.20) + taps * 0.025 + 0.04 * pulse,
      ),
      midColor: theme.colors.particleGold.withValues(
        alpha: isLight ? 0.04 : 0.07,
      ),
    );

    // 4. 音乐温室穹顶星盘刻度环与星座微尘
    final double baseR = size.shortestSide * 0.36;
    for (int ring = 1; ring <= 4; ring++) {
      final double radius = baseR * (0.58 + ring * 0.30 + pulse * 0.035);
      final Color ringColor =
          ring.isOdd ? theme.colors.primary : theme.colors.accent;
      canvas.drawCircle(
        focal,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = ring == 2 ? 1.5 : 1.0
          ..color = ringColor.withValues(
            alpha: ((isLight ? 0.12 : 0.16) + taps * 0.03 + 0.05 * pulse)
                .clamp(0.06, 0.36),
          ),
      );
    }

    // 星盘拍号刻度线与星芒节点
    const int tickCount = 24;
    final double tickRingR = baseR * 1.18;
    for (int i = 0; i < tickCount; i++) {
      final double angle =
          primaryRotation * 0.5 + (i * math.pi * 2.0 / tickCount);
      final bool isDownbeatTick = i % 6 == 0;
      final double inner = tickRingR - (isDownbeatTick ? 8.0 : 4.0);
      final double outer = tickRingR + (isDownbeatTick ? 8.0 : 4.0);
      final Offset p0 = Offset(
        focal.dx + math.cos(angle) * inner,
        focal.dy + math.sin(angle) * inner,
      );
      final Offset p1 = Offset(
        focal.dx + math.cos(angle) * outer,
        focal.dy + math.sin(angle) * outer,
      );
      canvas.drawLine(
        p0,
        p1,
        Paint()
          ..strokeWidth = isDownbeatTick ? 1.8 : 1.0
          ..strokeCap = StrokeCap.round
          ..color = (isDownbeatTick
                  ? theme.colors.primary
                  : theme.colors.accent)
              .withValues(alpha: isDownbeatTick ? 0.36 : 0.18),
      );
    }

    // 远景漂浮星座菱星
    for (int s = 0; s < 14; s++) {
      final double normX = ((s * 0.618034 + 0.11) % 1.0);
      final double normY = ((s * 0.381966 + 0.07) % 0.86);
      final double twinkle =
          0.5 + 0.5 * math.sin(phase * math.pi * 2.0 + s * 1.3);
      final Offset starCenter = Offset(
        size.width * (0.06 + normX * 0.88),
        size.height * (0.08 + normY * 0.82),
      );
      final double starR = (2.2 + (s % 3) * 1.3) * (0.75 + 0.35 * twinkle);
      final Color starColor = s.isEven
          ? theme.colors.particleGold
          : theme.colors.particleCyan;
      _drawFourPointStar(
        canvas,
        starCenter,
        starR,
        starColor.withValues(
          alpha: ((isLight ? 0.22 : 0.34) * twinkle + taps * 0.04)
              .clamp(0.08, 0.68),
        ),
      );
    }
  }

  /// 绘制单条横向柔和极光波浪帷幕。
  void _paintAuroraRibbon({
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

  /// 绘制一圈围绕核心平滑旋转的锥形谐音光芒扇束。
  void _paintHarmonicRayFan({
    required Canvas canvas,
    required Offset origin,
    required double maxRadius,
    required int rayCount,
    required double rotation,
    required double halfSpreadRad,
    required Color innerColor,
    required Color midColor,
  }) {
    final double step = (math.pi * 2.0) / rayCount;
    final Paint rayPaint = Paint()
      ..shader = ui.Gradient.radial(
        origin,
        maxRadius,
        <Color>[
          innerColor,
          midColor,
          midColor.withValues(alpha: 0.0),
        ],
        const <double>[0.0, 0.52, 1.0],
      );

    for (int i = 0; i < rayCount; i++) {
      final double a = rotation + i * step;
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
        oldDelegate.taps != taps;
  }
}

/// 76 BPM 半透明体积光晶石音律蛋、内部幼灵剪影、发光脉络裂纹与环绕音符星尘绘制器。
class _AwakeningEggPainter extends CustomPainter {
  /// 构造半透明晶石音律蛋与共鸣舞台自绘器。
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
    final double breathScale =
        1.0 + 0.032 * pulse + 0.042 * rippleEnergy + taps * 0.012;
    final Offset center = Offset(size.width * 0.5, size.height * 0.465);
    final double unit = size.shortestSide * 0.44;

    // 1. 底部圣殿共鸣祭坛基座与上射聚光束
    _paintResonatorPedestal(canvas, size, center, unit, phase, pulse);

    // 2. 随拍扩散的谐音声波环与点击瞬态激波环
    _paintHarmonicSoundwaveRings(canvas, center, unit, phase, pulse);

    // 3. 后景半圈（远端遮挡）环绕音符微尘粒子
    _paintOrbitingMusicalMotes(
      canvas: canvas,
      center: center,
      unit: unit,
      phase: phase,
      pulse: pulse,
      frontHemisphere: false,
    );

    // 4. 晶石音律蛋外层柔光体积辉光
    final double eggW = unit * 0.62 * breathScale;
    final double eggH = unit * 0.80 * breathScale;
    canvas.drawOval(
      Rect.fromCenter(
        center: center,
        width: eggW * 2.35,
        height: eggH * 2.25,
      ),
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          eggH * 1.18,
          <Color>[
            theme.colors.particleGold.withValues(
              alpha: (theme.isLight ? 0.28 : 0.42) +
                  taps * 0.08 +
                  0.10 * pulse,
            ),
            theme.colors.particleCyan.withValues(
              alpha: (theme.isLight ? 0.14 : 0.24) + taps * 0.05,
            ),
            theme.colors.particleCyan.withValues(alpha: 0.0),
          ],
          const <double>[0.0, 0.58, 1.0],
        ),
    );

    // 5. 半透明多层体积光晶石蛋壳、晶面折射、内部幼灵剪影与随拍发光脉络
    final Path eggPath = _buildCrystallineEggPath(center, eggW, eggH);
    _paintTranslucentCrystalEgg(
      canvas: canvas,
      center: center,
      eggW: eggW,
      eggH: eggH,
      eggPath: eggPath,
      phase: phase,
      pulse: pulse,
    );

    // 6. 前景半圈（近端掠过蛋体前方）环绕音符与星尘粒子
    _paintOrbitingMusicalMotes(
      canvas: canvas,
      center: center,
      unit: unit,
      phase: phase,
      pulse: pulse,
      frontHemisphere: true,
    );
  }

  /// 构建饱满有机的晶石灵宠蛋轮廓路径。
  Path _buildCrystallineEggPath(Offset c, double eggW, double eggH) {
    return Path()
      ..moveTo(c.dx, c.dy - eggH)
      ..cubicTo(
        c.dx + eggW * 0.86,
        c.dy - eggH * 0.64,
        c.dx + eggW * 1.08,
        c.dy + eggH * 0.42,
        c.dx,
        c.dy + eggH * 0.90,
      )
      ..cubicTo(
        c.dx - eggW * 1.08,
        c.dy + eggH * 0.42,
        c.dx - eggW * 0.86,
        c.dy - eggH * 0.64,
        c.dx,
        c.dy - eggH,
      )
      ..close();
  }

  /// 绘制托举灵宠蛋的立体谐音共鸣台座与上升聚光雾锥。
  void _paintResonatorPedestal(
    Canvas canvas,
    Size size,
    Offset eggCenter,
    double unit,
    double phase,
    double pulse,
  ) {
    final Offset plinthCenter = Offset(
      eggCenter.dx,
      eggCenter.dy + unit * 0.82,
    );
    final double outerW = unit * 1.56;
    final double outerH = unit * 0.34;
    final bool isLight = theme.isLight;

    // 自底座向上托举蛋体的柔和体积聚光锥
    final Path uplightCone = Path()
      ..moveTo(plinthCenter.dx - outerW * 0.46, plinthCenter.dy)
      ..lineTo(eggCenter.dx - unit * 0.76, eggCenter.dy - unit * 0.45)
      ..lineTo(eggCenter.dx + unit * 0.76, eggCenter.dy - unit * 0.45)
      ..lineTo(plinthCenter.dx + outerW * 0.46, plinthCenter.dy)
      ..close();
    canvas.drawPath(
      uplightCone,
      Paint()
        ..shader = ui.Gradient.linear(
          plinthCenter,
          Offset(eggCenter.dx, eggCenter.dy - unit * 0.45),
          <Color>[
            theme.colors.particleGold.withValues(
              alpha: (isLight ? 0.18 : 0.26) + taps * 0.05 + 0.06 * pulse,
            ),
            theme.colors.particleCyan.withValues(
              alpha: (isLight ? 0.06 : 0.10) + taps * 0.02,
            ),
            theme.colors.particleCyan.withValues(alpha: 0.0),
          ],
          const <double>[0.0, 0.55, 1.0],
        ),
    );

    // 底座椭圆石盘暗层与金属描边
    final Rect baseDisc = Rect.fromCenter(
      center: Offset(plinthCenter.dx, plinthCenter.dy + unit * 0.05),
      width: outerW * 1.04,
      height: outerH * 1.08,
    );
    canvas.drawOval(
      baseDisc,
      Paint()
        ..color = theme.colors.surfaceElevated.withValues(
          alpha: isLight ? 0.88 : 0.92,
        ),
    );
    canvas.drawOval(
      baseDisc,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = theme.colors.borderStrong,
    );

    // 底座上层发光谐音环与呼吸涟漪
    final Rect innerDisc = Rect.fromCenter(
      center: plinthCenter,
      width: outerW * (0.84 + 0.04 * pulse),
      height: outerH * (0.76 + 0.04 * pulse),
    );
    canvas.drawOval(
      innerDisc,
      Paint()
        ..shader = ui.Gradient.radial(
          plinthCenter,
          outerW * 0.5,
          <Color>[
            theme.colors.particleGold.withValues(
              alpha: (isLight ? 0.34 : 0.46) + taps * 0.08,
            ),
            theme.colors.particleCyan.withValues(
              alpha: (isLight ? 0.16 : 0.26) + taps * 0.05,
            ),
            theme.colors.surface.withValues(alpha: 0.15),
          ],
          const <double>[0.0, 0.62, 1.0],
        ),
    );
    canvas.drawOval(
      innerDisc,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = theme.colors.primary.withValues(
          alpha: (0.55 + 0.35 * pulse).clamp(0.0, 1.0),
        ),
    );

    // 底座环周 12 颗节拍符文刻度点
    const int plinthNodes = 12;
    for (int i = 0; i < plinthNodes; i++) {
      final double a = phase * (math.pi * 2.0 / plinthNodes) +
          (i * math.pi * 2.0 / plinthNodes);
      final Offset dot = Offset(
        plinthCenter.dx + math.cos(a) * outerW * 0.46,
        plinthCenter.dy + math.sin(a) * outerH * 0.44,
      );
      canvas.drawCircle(
        dot,
        i % 3 == 0 ? 2.4 : 1.5,
        Paint()
          ..color = (i % 3 == 0 ? theme.colors.primary : theme.colors.accent)
              .withValues(alpha: i % 3 == 0 ? 0.82 : 0.48),
      );
    }
  }

  /// 绘制围绕音律蛋随 76 BPM 节拍与点击次数响应的多层声波共鸣环。
  void _paintHarmonicSoundwaveRings(
    Canvas canvas,
    Offset center,
    double unit,
    double phase,
    double pulse,
  ) {
    final int waveCount = 2 + (taps > 0 ? 1 : 0);
    for (int w = 0; w < waveCount; w++) {
      final double waveProgress = (phase + w / waveCount) % 1.0;
      final double fade = (1.0 - waveProgress).clamp(0.0, 1.0);
      final double ringRadius = unit * (0.76 + waveProgress * (0.36 + taps * 0.05));
      final Color waveColor =
          w.isEven ? theme.colors.accent : theme.colors.primary;

      canvas.drawCircle(
        center,
        ringRadius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4 + 1.2 * fade + taps * 0.25
          ..color = waveColor.withValues(
            alpha: (fade * (0.34 + taps * 0.08 + 0.18 * pulse))
                .clamp(0.0, 0.82),
          ),
      );
    }

    // 紧贴蛋体外周的 76 BPM 节拍准星环
    final double beatHaloR = unit * (0.86 + 0.04 * pulse);
    canvas.drawCircle(
      center,
      beatHaloR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = theme.colors.primary.withValues(
          alpha: (0.28 + 0.42 * pulse + taps * 0.06).clamp(0.15, 0.90),
        ),
    );

    // 玩家点击瞬态冲击扩散环
    if (rippleEnergy > 0.01) {
      final double shockR = unit * (0.68 + (1.0 - rippleEnergy) * 0.52);
      canvas.drawCircle(
        center,
        shockR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.4 * rippleEnergy
          ..color = theme.colors.particleGold.withValues(
            alpha: (0.82 * rippleEnergy).clamp(0.0, 1.0),
          ),
      );
      canvas.drawCircle(
        center,
        shockR * 0.88,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * rippleEnergy
          ..color = theme.colors.particleCyan.withValues(
            alpha: (0.65 * rippleEnergy).clamp(0.0, 1.0),
          ),
      );
    }
  }

  /// 绘制半透明晶石音律蛋主体、内部折射晶面、渐亮幼灵剪影与随拍脉动裂纹。
  void _paintTranslucentCrystalEgg({
    required Canvas canvas,
    required Offset center,
    required double eggW,
    required double eggH,
    required Path eggPath,
    required double phase,
    required double pulse,
  }) {
    final bool isLight = theme.isLight;
    final Offset lightOrigin = Offset(
      center.dx - eggW * 0.34,
      center.dy - eggH * 0.44,
    );

    // 蛋体多段体积透光基底渐变（琥珀高光 -> 晶蓝透射层 -> 深邃底座折射）
    final Color crownTint = isLight
        ? const Color(0xFFFFF7DC)
        : const Color(0xFFFFE59E);
    final Color upperCrystal = Color.lerp(
      isLight ? const Color(0xFFF7D07A) : const Color(0xFF42598C),
      theme.colors.particleGold,
      0.32 + taps * 0.12,
    )!;
    final Color midCrystal = Color.lerp(
      isLight ? const Color(0xFFD6EFE8) : const Color(0xFF1A2D4F),
      theme.colors.particleCyan,
      0.24 + taps * 0.08,
    )!;
    final Color deepCrystal = isLight
        ? const Color(0xFFB9965B)
        : const Color(0xFF10182E);

    canvas.drawPath(
      eggPath,
      Paint()
        ..shader = ui.Gradient.radial(
          lightOrigin,
          eggH * 1.65,
          <Color>[
            crownTint,
            upperCrystal,
            midCrystal,
            deepCrystal,
          ],
          const <double>[0.0, 0.28, 0.66, 1.0],
        ),
    );

    canvas.save();
    canvas.clipPath(eggPath);

    // 内部几何晶面折射光斑
    _paintInternalCrystalFacets(canvas, center, eggW, eggH, pulse);

    // 随点击次数（0..3）与 76 BPM 脉动逐级苏醒点亮的幼灵（Lyra）胚胎剪影与心光
    _paintEmbryonicKinSilhouette(canvas, center, eggW, eggH, phase, pulse);

    // 随 76 BPM 每拍脉动且随点击次数扩张分支的发光裂纹与能量脉络
    _paintPulsingFractureVeins(canvas, center, eggW, eggH, pulse);

    // 左上弧形玻璃高光反射与右下青色次表面边缘反光
    final Path topLeftSpecular = Path()
      ..moveTo(center.dx - eggW * 0.16, center.dy - eggH * 0.84)
      ..cubicTo(
        center.dx - eggW * 0.68,
        center.dy - eggH * 0.52,
        center.dx - eggW * 0.78,
        center.dy - eggH * 0.04,
        center.dx - eggW * 0.54,
        center.dy + eggH * 0.24,
      )
      ..cubicTo(
        center.dx - eggW * 0.58,
        center.dy - eggH * 0.08,
        center.dx - eggW * 0.44,
        center.dy - eggH * 0.46,
        center.dx - eggW * 0.05,
        center.dy - eggH * 0.74,
      )
      ..close();
    canvas.drawPath(
      topLeftSpecular,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(center.dx - eggW * 0.65, center.dy - eggH * 0.82),
          Offset(center.dx - eggW * 0.40, center.dy + eggH * 0.26),
          <Color>[
            const Color(0xFFFFFFFF).withValues(alpha: isLight ? 0.72 : 0.60),
            const Color(0xFFFFFFFF).withValues(alpha: 0.04),
          ],
        ),
    );

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx + eggW * 0.46, center.dy + eggH * 0.44),
        width: eggW * 0.85,
        height: eggH * 0.75,
      ),
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(center.dx + eggW * 0.48, center.dy + eggH * 0.48),
          eggW * 0.52,
          <Color>[
            theme.colors.particleCyan.withValues(alpha: 0.34 + 0.12 * pulse),
            theme.colors.particleCyan.withValues(alpha: 0.0),
          ],
        ),
    );

    canvas.restore();

    // 双色体积晶石边缘描边（顶部流金 -> 侧缘松石青 -> 底部暖珀）
    canvas.drawPath(
      eggPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..shader = ui.Gradient.linear(
          Offset(center.dx - eggW * 0.6, center.dy - eggH),
          Offset(center.dx + eggW * 0.6, center.dy + eggH * 0.9),
          <Color>[
            const Color(0xFFFFF6D6),
            theme.colors.primary,
            theme.colors.accent,
            theme.colors.primary,
          ],
          const <double>[0.0, 0.34, 0.72, 1.0],
        ),
    );
  }

  /// 绘制晶石蛋壳内部多边形棱镜折射切面。
  void _paintInternalCrystalFacets(
    Canvas canvas,
    Offset c,
    double eggW,
    double eggH,
    double pulse,
  ) {
    final Path upperFacet = Path()
      ..moveTo(c.dx, c.dy - eggH * 0.96)
      ..lineTo(c.dx + eggW * 0.56, c.dy - eggH * 0.34)
      ..lineTo(c.dx + eggW * 0.06, c.dy - eggH * 0.16)
      ..lineTo(c.dx - eggW * 0.48, c.dy - eggH * 0.42)
      ..close();
    canvas.drawPath(
      upperFacet,
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(
          alpha: 0.10 + 0.05 * pulse,
        ),
    );

    final Path rightPrism = Path()
      ..moveTo(c.dx + eggW * 0.56, c.dy - eggH * 0.34)
      ..lineTo(c.dx + eggW * 0.92, c.dy + eggH * 0.22)
      ..lineTo(c.dx + eggW * 0.28, c.dy + eggH * 0.52)
      ..lineTo(c.dx + eggW * 0.06, c.dy - eggH * 0.16)
      ..close();
    canvas.drawPath(
      rightPrism,
      Paint()
        ..color = theme.colors.particleCyan.withValues(
          alpha: 0.11 + taps * 0.03,
        ),
    );

    final Path lowerFacet = Path()
      ..moveTo(c.dx - eggW * 0.78, c.dy + eggH * 0.18)
      ..lineTo(c.dx + eggW * 0.28, c.dy + eggH * 0.52)
      ..lineTo(c.dx, c.dy + eggH * 0.90)
      ..lineTo(c.dx - eggW * 0.52, c.dy + eggH * 0.68)
      ..close();
    canvas.drawPath(
      lowerFacet,
      Paint()
        ..color = theme.colors.particleGold.withValues(
          alpha: 0.12 + taps * 0.04,
        ),
    );
  }

  /// 绘制蛋体核心随每次点击逐级增亮舒展的日耀竖琴幼灵（Lyra）胚胎发光剪影。
  void _paintEmbryonicKinSilhouette(
    Canvas canvas,
    Offset c,
    double eggW,
    double eggH,
    double phase,
    double pulse,
  ) {
    // 随点击次数 0..3 平滑递进的胚胎觉醒亮度（0 次亦清晰可见温暖睡姿，每点一次显著提亮）
    final double awakenRatio =
        (taps / OnboardingState.requiredAwakeningTaps).clamp(0.0, 1.0);
    final double luminosity =
        (0.42 + awakenRatio * 0.46 + 0.12 * pulse + 0.12 * rippleEnergy)
            .clamp(0.35, 1.0);
    final Offset spiritCenter = Offset(
      c.dx,
      c.dy + eggH * (0.08 - 0.03 * math.sin(phase * math.pi * 2.0)),
    );
    final double s = math.min(eggW, eggH) * (0.64 + awakenRatio * 0.10);

    // 胚胎核心温暖心光球体
    canvas.drawCircle(
      spiritCenter,
      s * (1.05 + 0.10 * pulse),
      Paint()
        ..shader = ui.Gradient.radial(
          spiritCenter,
          s * 1.12,
          <Color>[
            const Color(0xFFFFF8DC).withValues(alpha: 0.78 * luminosity),
            theme.colors.particleGold.withValues(alpha: 0.52 * luminosity),
            theme.colors.particleCyan.withValues(alpha: 0.22 * luminosity),
            theme.colors.particleCyan.withValues(alpha: 0.0),
          ],
          const <double>[0.0, 0.38, 0.72, 1.0],
        ),
    );

    // 双侧环抱/渐次舒展的竖琴羽翼胚胎光影
    final double wingSpread = 0.58 + awakenRatio * 0.34 + pulse * 0.06;
    for (final double dir in const <double>[-1.0, 1.0]) {
      canvas.save();
      canvas.translate(spiritCenter.dx, spiritCenter.dy);
      canvas.scale(dir, 1.0);
      final Path wing = Path()
        ..moveTo(s * 0.16, s * 0.05)
        ..cubicTo(
          s * (0.58 * wingSpread),
          -s * (0.56 + awakenRatio * 0.22),
          s * (0.98 * wingSpread),
          -s * 0.08,
          s * (0.66 * wingSpread),
          s * 0.38,
        )
        ..quadraticBezierTo(
          s * 0.36,
          s * 0.34,
          s * 0.14,
          s * 0.22,
        )
        ..close();

      canvas.drawPath(
        wing,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(s * 0.12, -s * 0.45),
            Offset(s * 0.85, s * 0.36),
            <Color>[
              const Color(0xFFFFF3C4).withValues(alpha: 0.64 * luminosity),
              theme.colors.particleCyan.withValues(alpha: 0.48 * luminosity),
            ],
          ),
      );

      // 羽翼内部三根发光竖琴音弦
      final Paint harpStringPaint = Paint()
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFFBEB).withValues(alpha: 0.62 * luminosity);
      for (int st = 1; st <= 3; st++) {
        final double sx = s * (0.24 + st * 0.13) * wingSpread;
        canvas.drawLine(
          Offset(sx, -s * 0.20),
          Offset(sx * 0.88, s * 0.22),
          harpStringPaint,
        );
      }
      canvas.restore();
    }

    // 幼灵圆润蜷伏躯干与头冠羽翎剪影
    final Path embryoBody = Path()
      ..moveTo(spiritCenter.dx, spiritCenter.dy - s * 0.56)
      ..cubicTo(
        spiritCenter.dx + s * 0.46,
        spiritCenter.dy - s * 0.46,
        spiritCenter.dx + s * 0.50,
        spiritCenter.dy + s * 0.26,
        spiritCenter.dx + s * 0.28,
        spiritCenter.dy + s * 0.48,
      )
      ..quadraticBezierTo(
        spiritCenter.dx,
        spiritCenter.dy + s * 0.60,
        spiritCenter.dx - s * 0.28,
        spiritCenter.dy + s * 0.48,
      )
      ..cubicTo(
        spiritCenter.dx - s * 0.50,
        spiritCenter.dy + s * 0.26,
        spiritCenter.dx - s * 0.46,
        spiritCenter.dy - s * 0.46,
        spiritCenter.dx,
        spiritCenter.dy - s * 0.56,
      )
      ..close();

    canvas.drawPath(
      embryoBody,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(spiritCenter.dx - s * 0.12, spiritCenter.dy - s * 0.22),
          s * 0.92,
          <Color>[
            const Color(0xFFFFFFFF).withValues(alpha: 0.86 * luminosity),
            const Color(0xFFFFDF85).withValues(alpha: 0.72 * luminosity),
            theme.colors.particleGold.withValues(alpha: 0.45 * luminosity),
          ],
          const <double>[0.0, 0.54, 1.0],
        ),
    );

    // 头顶音叉翎羽冠芽
    final Path crestPlume = Path()
      ..moveTo(spiritCenter.dx, spiritCenter.dy - s * 0.54)
      ..quadraticBezierTo(
        spiritCenter.dx + s * 0.16,
        spiritCenter.dy - s * 0.84,
        spiritCenter.dx + s * 0.03,
        spiritCenter.dy - s * 0.94,
      )
      ..quadraticBezierTo(
        spiritCenter.dx - s * 0.15,
        spiritCenter.dy - s * 0.78,
        spiritCenter.dx,
        spiritCenter.dy - s * 0.54,
      )
      ..close();
    canvas.drawPath(
      crestPlume,
      Paint()
        ..color = const Color(0xFFFFF6D2).withValues(alpha: 0.80 * luminosity),
    );

    // 安详呼吸弯月眼弧（随点击渐现微光）
    final Paint eyePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF5C3506).withValues(alpha: 0.58 * luminosity);
    for (final double dir in const <double>[-1.0, 1.0]) {
      final Rect eyeRect = Rect.fromCenter(
        center: Offset(
          spiritCenter.dx + dir * s * 0.15,
          spiritCenter.dy - s * 0.10,
        ),
        width: s * 0.14,
        height: s * 0.08,
      );
      canvas.drawArc(eyeRect, 0.1 * math.pi, 0.8 * math.pi, false, eyePaint);
    }

    // 胸口随 76 BPM 跳动的谐音星钻核心
    final Offset heartCore = Offset(
      spiritCenter.dx,
      spiritCenter.dy + s * 0.16,
    );
    final double coreR = s * (0.14 + 0.04 * pulse + awakenRatio * 0.04);
    final Path heartDiamond = Path()
      ..moveTo(heartCore.dx, heartCore.dy - coreR)
      ..lineTo(heartCore.dx + coreR * 0.68, heartCore.dy)
      ..lineTo(heartCore.dx, heartCore.dy + coreR)
      ..lineTo(heartCore.dx - coreR * 0.68, heartCore.dy)
      ..close();
    canvas.drawPath(
      heartDiamond,
      Paint()
        ..color = theme.colors.particleCyan.withValues(
          alpha: (0.72 + 0.25 * pulse).clamp(0.0, 1.0),
        ),
    );
    canvas.drawCircle(
      heartCore,
      coreR * 0.42,
      Paint()..color = const Color(0xFFFFFFFF),
    );
  }

  /// 绘制随 76 BPM 节拍呼吸闪烁、并随点击次数逐层裂变点亮的晶石能量脉络。
  void _paintPulsingFractureVeins(
    Canvas canvas,
    Offset c,
    double eggW,
    double eggH,
    double pulse,
  ) {
    final double baseGlowAlpha =
        (0.30 + 0.42 * pulse + taps * 0.12 + 0.20 * rippleEnergy)
            .clamp(0.22, 1.0);

    // 基础晶脉（0 次点击即随 76 BPM 柔和搏动，呈现活体音律能量）
    final List<Offset> primaryVein = <Offset>[
      Offset(c.dx - eggW * 0.06, c.dy - eggH * 0.72),
      Offset(c.dx + eggW * 0.12, c.dy - eggH * 0.36),
      Offset(c.dx - eggW * 0.08, c.dy - eggH * 0.04),
      Offset(c.dx + eggW * 0.10, c.dy + eggH * 0.32),
      Offset(c.dx - eggW * 0.04, c.dy + eggH * 0.66),
    ];
    _drawLuminousVeinPolyline(
      canvas: canvas,
      points: primaryVein,
      glowColor: theme.colors.particleGold.withValues(alpha: baseGlowAlpha),
      coreColor: const Color(0xFFFFFAEA).withValues(
        alpha: (0.48 + 0.38 * pulse + taps * 0.08).clamp(0.35, 1.0),
      ),
      strokeWidth: 1.8 + taps * 0.35,
    );

    // 侧翼共鸣细脉（0 次起微亮，点击后显著增强）
    final List<Offset> harmonicSideVein = <Offset>[
      Offset(c.dx + eggW * 0.12, c.dy - eggH * 0.36),
      Offset(c.dx + eggW * 0.38, c.dy - eggH * 0.16),
      Offset(c.dx + eggW * 0.46, c.dy + eggH * 0.12),
    ];
    _drawLuminousVeinPolyline(
      canvas: canvas,
      points: harmonicSideVein,
      glowColor: theme.colors.particleCyan.withValues(
        alpha: (baseGlowAlpha * (taps >= 1 ? 0.95 : 0.62)).clamp(0.18, 1.0),
      ),
      coreColor: const Color(0xFFE6FFFA).withValues(
        alpha: taps >= 1 ? 0.88 : (0.36 + 0.30 * pulse),
      ),
      strokeWidth: taps >= 1 ? 2.1 : 1.3,
    );

    // 第 1 次点击后点亮的左翼破壳裂纹分支
    if (taps >= 1) {
      _drawLuminousVeinPolyline(
        canvas: canvas,
        points: <Offset>[
          Offset(c.dx - eggW * 0.08, c.dy - eggH * 0.04),
          Offset(c.dx - eggW * 0.42, c.dy + eggH * 0.14),
          Offset(c.dx - eggW * 0.56, c.dy + eggH * 0.40),
        ],
        glowColor: theme.colors.particleGold.withValues(alpha: 0.88),
        coreColor: const Color(0xFFFFFFFF),
        strokeWidth: 2.3,
      );
    }

    // 第 2 次点击后点亮的顶冠与右下晶裂星芒脉络
    if (taps >= 2) {
      _drawLuminousVeinPolyline(
        canvas: canvas,
        points: <Offset>[
          Offset(c.dx - eggW * 0.06, c.dy - eggH * 0.72),
          Offset(c.dx - eggW * 0.36, c.dy - eggH * 0.46),
          Offset(c.dx - eggW * 0.54, c.dy - eggH * 0.18),
        ],
        glowColor: theme.colors.particleCyan.withValues(alpha: 0.92),
        coreColor: const Color(0xFFFFFFFF),
        strokeWidth: 2.4,
      );
      _drawLuminousVeinPolyline(
        canvas: canvas,
        points: <Offset>[
          Offset(c.dx + eggW * 0.10, c.dy + eggH * 0.32),
          Offset(c.dx + eggW * 0.48, c.dy + eggH * 0.48),
        ],
        glowColor: theme.colors.particleGold.withValues(alpha: 0.92),
        coreColor: const Color(0xFFFFFFFF),
        strokeWidth: 2.3,
      );
    }

    // 第 3 次点击满共鸣破壳迸发光耀支脉
    if (taps >= 3) {
      _drawLuminousVeinPolyline(
        canvas: canvas,
        points: <Offset>[
          Offset(c.dx + eggW * 0.38, c.dy - eggH * 0.16),
          Offset(c.dx + eggW * 0.72, c.dy - eggH * 0.02),
        ],
        glowColor: theme.colors.particleEmber.withValues(alpha: 0.95),
        coreColor: const Color(0xFFFFFFFF),
        strokeWidth: 2.6,
      );
    }
  }

  /// 以双通道（柔光外晕 + 高亮晶芯 + 节点星火）绘制单条发光裂纹折线。
  void _drawLuminousVeinPolyline({
    required Canvas canvas,
    required List<Offset> points,
    required Color glowColor,
    required Color coreColor,
    required double strokeWidth,
  }) {
    if (points.length < 2) {
      return;
    }
    final Path path = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth * 2.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = glowColor.withValues(alpha: glowColor.a * 0.42)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 4.5),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = coreColor,
    );

    // 脉络折点晶芒光珠
    for (int i = 1; i < points.length - 1; i++) {
      canvas.drawCircle(
        points[i],
        strokeWidth * 0.85,
        Paint()..color = coreColor,
      );
    }
  }

  /// 分前后半球绘制环绕晶石蛋公转的立体音符与星尘光粒。
  void _paintOrbitingMusicalMotes({
    required Canvas canvas,
    required Offset center,
    required double unit,
    required double phase,
    required double pulse,
    required bool frontHemisphere,
  }) {
    const int moteCount = 10;
    final double orbitRx = unit * (0.94 + taps * 0.04);
    final double orbitRy = unit * 0.34;
    const double tiltRad = -0.24;
    final double cosTilt = math.cos(tiltRad);
    final double sinTilt = math.sin(tiltRad);

    // 当处于前景层且为正面轨道时轻绘一条半透明星轨弧线增强空间纵深
    if (frontHemisphere) {
      canvas.save();
      canvas.translate(center.dx, center.dy + unit * 0.04);
      canvas.rotate(tiltRad);
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset.zero,
          width: orbitRx * 2.0,
          height: orbitRy * 2.0,
        ),
        0.08 * math.pi,
        0.84 * math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = theme.colors.accent.withValues(
            alpha: (0.24 + 0.22 * pulse + taps * 0.05).clamp(0.12, 0.62),
          ),
      );
      canvas.restore();
    }

    for (int i = 0; i < moteCount; i++) {
      final double angle =
          phase * (math.pi * 2.0 / moteCount) * 2.0 +
          (i * math.pi * 2.0 / moteCount);
      final double sinA = math.sin(angle);
      final bool isFront = sinA >= 0.0;
      if (isFront != frontHemisphere) {
        continue;
      }

      final double localX = math.cos(angle) * orbitRx;
      final double localY = sinA * orbitRy;
      final double verticalBob =
          math.sin(phase * math.pi * 2.0 + i * 0.9) * unit * 0.045;
      final Offset pos = Offset(
        center.dx + localX * cosTilt - localY * sinTilt,
        center.dy +
            unit * 0.04 +
            localX * sinTilt +
            localY * cosTilt +
            verticalBob -
            (i % 3 == 0 ? unit * 0.16 : 0.0),
      );

      final double depthScale = isFront
          ? (0.88 + 0.26 * sinA)
          : (0.58 + 0.22 * (1.0 + sinA));
      final Color moteColor = switch (i % 3) {
        0 => theme.colors.particleGold,
        1 => theme.colors.particleCyan,
        _ => theme.colors.particleEmber,
      };
      final double alpha =
          ((isFront ? 0.78 : 0.42) + 0.16 * pulse + taps * 0.04)
              .clamp(0.25, 1.0);

      // 柔和粒子外发光
      canvas.drawCircle(
        pos,
        unit * 0.055 * depthScale * (1.0 + 0.25 * pulse),
        Paint()..color = moteColor.withValues(alpha: alpha * 0.28),
      );

      if (i % 3 == 0) {
        // 漂浮微缩八分音符光粒
        _drawMiniEighthNote(
          canvas: canvas,
          origin: pos,
          scale: unit * 0.055 * depthScale,
          color: moteColor.withValues(alpha: alpha),
        );
      } else {
        // 闪烁菱形音尘核心
        final double r = unit * 0.028 * depthScale * (1.0 + 0.20 * pulse);
        final Path spark = Path()
          ..moveTo(pos.dx, pos.dy - r * 1.4)
          ..lineTo(pos.dx + r, pos.dy)
          ..lineTo(pos.dx, pos.dy + r * 1.4)
          ..lineTo(pos.dx - r, pos.dy)
          ..close();
        canvas.drawPath(
          spark,
          Paint()..color = moteColor.withValues(alpha: alpha),
        );
      }
    }
  }

  /// 绘制一颗精致的微缩发光八分音符粒子。
  void _drawMiniEighthNote({
    required Canvas canvas,
    required Offset origin,
    required double scale,
    required Color color,
  }) {
    final Offset head = Offset(origin.dx - scale * 0.25, origin.dy + scale * 0.35);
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

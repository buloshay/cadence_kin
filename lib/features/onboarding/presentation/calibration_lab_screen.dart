import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/core.dart';
import '../../../design_system/design_system.dart';
import '../../../sensory_engine/sensory_engine.dart';
import '../domain/onboarding_controller.dart';
import '../domain/onboarding_models.dart';

/// 声画延迟校准实验室屏幕（Latency Calibration Lab，`-120ms .. +120ms`）。
///
/// 【职责说明】提供 96 BPM 实时可视化钟摆节拍器、8 次踩拍截尾均值自动测算、`-120ms..+120ms` 滑块微调与一键归零，并将结果同步至 `AudioLatencyProfile`。
/// 【设计模式】状态化交互视图（Stateful View）配合自定义矢量节拍器绘制器（`CustomPainter`）。
/// 【设计原则】单一职责原则（SRP）、依赖倒置原则（DIP）与无障碍触控设计（全部交互控件 >= 48x48dp）。
class CalibrationLabScreen extends StatefulWidget {
  /// 创建声画延迟校准实验室屏幕。
  const CalibrationLabScreen({
    this.controller,
    this.enableLiveTicker,
    this.standaloneMode = false,
    this.simulatedTapOffsetMs = 0.0,
    this.onComplete,
    this.onBack,
    this.onSkip,
    super.key,
  });

  /// 可选显式注入的引导控制器；缺省自动从 `ProviderScope` 解析或创建内存实例。
  final OnboardingController? controller;

  /// 是否启动 96 BPM 实时视觉节拍器 Ticker（组件测试传 `false` 可直接 `pumpAndSettle`）。
  final bool? enableLiveTicker;

  /// 是否作为设置页独立打开模式（按钮文案切换为 `Apply & Return`，不强制改写已完成阶段）。
  final bool standaloneMode;

  /// 当 `enableLiveTicker == false` 时点击 `Tap on the Pulse` 注入的确定性模拟毫秒偏差。
  final double simulatedTapOffsetMs;

  /// 点击底部 `Continue` 或 `Apply & Return` 完成校准时的回调。
  final VoidCallback? onComplete;

  /// 可选左上角返回按钮回调（从设置页打开时传入）。
  final VoidCallback? onBack;

  /// 可选右上角跳过校准按钮回调。
  final VoidCallback? onSkip;

  @override
  State<CalibrationLabScreen> createState() => _CalibrationLabScreenState();
}

/// 声画延迟校准实验室内部状态类。
class _CalibrationLabScreenState extends State<CalibrationLabScreen>
    with SingleTickerProviderStateMixin {
  /// 校准节拍器基准周期毫秒数（96 BPM 对应 625ms 每拍）。
  static const double _metronomePeriodMs = 625.0;

  /// 驱动视觉钟摆节拍器的垂直同步 Ticker。
  Ticker? _metronomeTicker;

  /// 当前绑定的新手引导控制器实例。
  OnboardingController? _boundController;

  /// 状态变更监听器注销句柄。
  RemoveListener? _cancelSubscription;

  /// 内部兜底模式创建的领域事件总线。
  StreamDomainEventBus? _localEventBus;

  /// 是否拥有兜底控制器销毁权。
  bool _disposeBoundController = false;

  /// 节拍器累计运行毫秒数。
  double _clockMs = 0.0;

  /// 最近一次点击拍点产生的视觉高亮衰减（0.0 到 1.0）。
  double _tapFlash = 0.0;

  /// 当前是否开启实时节拍器 Ticker。
  bool get _liveTickerActive => widget.enableLiveTicker ?? true;

  @override
  void initState() {
    super.initState();
    _metronomeTicker = createTicker(_onMetronomeTick);
    if (_liveTickerActive) {
      unawaited(_metronomeTicker!.start());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_boundController == null) {
      _attachController();
    }
  }

  @override
  void didUpdateWidget(covariant CalibrationLabScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      _detachController();
      _attachController();
    }
    if (_liveTickerActive != (oldWidget.enableLiveTicker ?? true)) {
      if (_liveTickerActive && !(_metronomeTicker?.isActive ?? false)) {
        unawaited(_metronomeTicker?.start());
      } else if (!_liveTickerActive && (_metronomeTicker?.isActive ?? false)) {
        _metronomeTicker?.stop();
      }
    }
  }

  @override
  void dispose() {
    _metronomeTicker?.dispose();
    _detachController();
    super.dispose();
  }

  /// 关联引导控制器实例并注册状态刷新监听。
  void _attachController() {
    final OnboardingController? explicit = widget.controller;
    final OnboardingController target;
    bool localOwned = false;
    if (explicit != null) {
      target = explicit;
    } else {
      OnboardingController? fromScope;
      try {
        fromScope = ProviderScope.containerOf(context, listen: false)
            .read(onboardingControllerProvider.notifier);
      } catch (_) {
        fromScope = null;
      }
      if (fromScope != null) {
        target = fromScope;
      } else {
        final StreamDomainEventBus fallbackBus = StreamDomainEventBus();
        _localEventBus = fallbackBus;
        target = OnboardingController(
          vault: InMemoryLocalVault(),
          eventBus: fallbackBus,
          sensoryBridge: FakeSensoryBridge(),
          initialState: OnboardingState(stage: OnboardingStageId.calibration),
        );
        localOwned = true;
      }
    }
    _boundController = target;
    _disposeBoundController = localOwned;
    _cancelSubscription = target.addListener(
      _handleStateUpdate,
      fireImmediately: false,
    );
  }

  /// 取消控制器状态监听并释放本地兜底资源。
  void _detachController() {
    _cancelSubscription?.call();
    _cancelSubscription = null;
    if (_disposeBoundController) {
      _boundController?.dispose();
      unawaited(_localEventBus?.dispose());
    }
    _boundController = null;
    _localEventBus = null;
    _disposeBoundController = false;
  }

  /// 控制器状态变更时触发组件重绘。
  void _handleStateUpdate(OnboardingState updated) {
    if (mounted) {
      setState(() {});
    }
  }

  /// 96 BPM 视觉节拍器帧回调。
  void _onMetronomeTick(Duration elapsed) {
    if (!mounted) {
      return;
    }
    final double nextMs = elapsed.inMicroseconds / 1000.0;
    final double dtSec = math.max(0.0, (nextMs - _clockMs) / 1000.0);
    setState(() {
      _clockMs = nextMs;
      _tapFlash = math.max(0.0, _tapFlash - dtSec * 3.0);
    });
  }

  /// 处理玩家点击 `Tap on the Pulse` 采集一次拍点毫秒偏差。
  void _handlePulseTap() {
    final OnboardingController? ctrl = _boundController;
    if (ctrl == null) {
      return;
    }
    final double measuredMs;
    if (_liveTickerActive) {
      final double phase = (_clockMs % _metronomePeriodMs) / _metronomePeriodMs;
      final double signedCycle = phase <= 0.5 ? phase : (phase - 1.0);
      measuredMs = (signedCycle * _metronomePeriodMs).clamp(
        AudioLatencyProfile.minOffsetMs.toDouble(),
        AudioLatencyProfile.maxOffsetMs.toDouble(),
      );
    } else {
      measuredMs = widget.simulatedTapOffsetMs;
    }

    setState(() {
      _tapFlash = 1.0;
    });
    ctrl.recordCalibrationTap(measuredMs);
  }

  /// 确认应用当前延迟偏移并完成校准阶段。
  void _handleConfirm() {
    final OnboardingController? ctrl = _boundController;
    if (ctrl != null) {
      if (widget.standaloneMode) {
        ctrl.setManualCalibrationOffset(ctrl.currentState.calibratedOffsetMs);
      } else {
        ctrl.completeCalibration();
      }
    }
    widget.onComplete?.call();
  }

  /// 跳过校准并完成引导流程。
  void _handleSkip() {
    final OnboardingController? ctrl = _boundController;
    if (!widget.standaloneMode) {
      ctrl?.skipOnboarding();
    }
    (widget.onSkip ?? widget.onComplete)?.call();
  }

  /// 将整数毫秒偏移格式化为带正负号的英文读数文本。
  static String _formatSignedOffset(int offsetMs) {
    if (offsetMs > 0) {
      return '+$offsetMs ms';
    }
    return '$offsetMs ms';
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final OnboardingState state =
        _boundController?.currentState ?? OnboardingState.initial();
    final double beatPhase =
        (_clockMs % _metronomePeriodMs) / _metronomePeriodMs;
    final String signedOffsetText =
        _formatSignedOffset(state.calibratedOffsetMs);

    return ColoredBox(
      color: theme.colors.canvas,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(theme.spacing.md),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      if (widget.onBack != null) ...<Widget>[
                        KinIconButton(
                          icon: KinIconGlyph.back,
                          semanticLabel: 'Back',
                          onPressed: widget.onBack,
                        ),
                        SizedBox(width: theme.spacing.xs),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              'Latency Calibration Lab',
                              style: theme.typography.headline,
                            ),
                            const SizedBox(height: 2.0),
                            Text(
                              'Tap 8 times with the center chime or fine-tune manually.',
                              style: theme.typography.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      if (widget.onSkip != null || !widget.standaloneMode) ...<Widget>[
                        SizedBox(width: theme.spacing.xs),
                        KinButton(
                          key: const Key('calibration_skip_btn'),
                          label: 'Skip',
                          variant: KinButtonVariant.ghost,
                          compact: true,
                          onPressed: _handleSkip,
                        ),
                      ],
                    ],
                  ),
                  SizedBox(height: theme.spacing.md),
                  KinCard(
                    elevated: true,
                    decorators: <IKinSurfaceDecorator>[
                      GrainAuraDecorator(
                        beatPhase: beatPhase,
                        time: _clockMs / 1000.0,
                      ),
                      HardBevelDecorator(borderColor: theme.colors.primary),
                    ],
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            const Flexible(
                              child: KinBadge(
                                label: '96 BPM METRONOME',
                                tone: KinBadgeTone.accent,
                                icon: KinIconGlyph.musicNote,
                                compact: true,
                              ),
                            ),
                            const SizedBox(width: 8.0),
                            Flexible(
                              child: KinBadge(
                                key: const Key('calibration_offset_badge'),
                                label: 'OFFSET $signedOffsetText',
                                tone: KinBadgeTone.primary,
                                compact: true,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: theme.spacing.sm),
                        SizedBox(
                          height: 84.0,
                          child: CustomPaint(
                            painter: _CalibrationMetronomePainter(
                              theme: theme,
                              beatPhase: beatPhase,
                              offsetMs: state.calibratedOffsetMs,
                              tapFlash: _tapFlash,
                            ),
                          ),
                        ),
                        SizedBox(height: theme.spacing.sm),
                        KinButton(
                          key: const Key('calibration_tap_btn'),
                          label:
                              'Tap on the Pulse (${state.calibrationSampleCount}/${OnboardingState.targetCalibrationSamples})',
                          leadingIcon: KinIconGlyph.sparkle,
                          expanded: true,
                          onPressed: _handlePulseTap,
                        ),
                        SizedBox(height: theme.spacing.sm),
                        Wrap(
                          spacing: 6.0,
                          runSpacing: 6.0,
                          alignment: WrapAlignment.center,
                          children: <Widget>[
                            for (int i = 0;
                                i < OnboardingState.targetCalibrationSamples;
                                i++)
                              _CalibrationSamplePip(
                                key: Key('calibration_sample_pip_$i'),
                                index: i,
                                sampleMs: i < state.calibrationTapsMs.length
                                    ? state.calibrationTapsMs[i]
                                    : null,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: theme.spacing.md),
                  KinCard(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                'Manual Fine-Tune (-120 ms to +120 ms)',
                                style: theme.typography.label,
                              ),
                            ),
                            Text(
                              signedOffsetText,
                              style: theme.typography.monoMetric,
                            ),
                          ],
                        ),
                        SizedBox(height: theme.spacing.xs),
                        KinSlider(
                          key: const Key('calibration_offset_slider'),
                          value: state.calibratedOffsetMs.toDouble(),
                          min: AudioLatencyProfile.minOffsetMs.toDouble(),
                          max: AudioLatencyProfile.maxOffsetMs.toDouble(),
                          divisions: 48,
                          semanticLabel: 'Audio Latency Offset',
                          onChanged: (double nextValue) {
                            _boundController?.setManualCalibrationOffset(
                              nextValue.round(),
                            );
                          },
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                '-120 ms',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.typography.caption,
                              ),
                            ),
                            Flexible(
                              child: Text(
                                '0 ms',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.typography.caption,
                              ),
                            ),
                            Flexible(
                              child: Text(
                                '+120 ms',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.typography.caption,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: theme.spacing.md),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: KinButton(
                          key: const Key('calibration_reset_btn'),
                          label: 'Reset 0 ms',
                          variant: KinButtonVariant.secondary,
                          leadingIcon: KinIconGlyph.undo,
                          compact: true,
                          expanded: true,
                          onPressed: () => _boundController?.resetCalibration(),
                        ),
                      ),
                      SizedBox(width: theme.spacing.sm),
                      Expanded(
                        child: KinButton(
                          key: const Key('calibration_confirm_btn'),
                          label: widget.standaloneMode
                              ? 'Apply & Return'
                              : 'Continue',
                          leadingIcon: KinIconGlyph.check,
                          compact: true,
                          expanded: true,
                          onPressed: _handleConfirm,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 单个延迟校准点击样本胶囊指示器组件。
class _CalibrationSamplePip extends StatelessWidget {
  /// 构造单个校准样本指示器。
  const _CalibrationSamplePip({
    required this.index,
    required this.sampleMs,
    super.key,
  });

  /// 样本序号（0 到 7）。
  final int index;

  /// 已捕获的毫秒误差，未采集时为空值。
  final int? sampleMs;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final bool captured = sampleMs != null;
    final String text = captured
        ? (sampleMs! > 0 ? '+$sampleMs' : '$sampleMs')
        : '#${index + 1}';

    return DecoratedBox(
      decoration: BoxDecoration(
        color: captured ? theme.colors.surface : theme.colors.surfaceElevated,
        borderRadius: BorderRadius.circular(theme.surface.controlRadius),
        border: Border.all(
          color: captured ? theme.colors.accent : theme.colors.borderSubtle,
          width: theme.surface.strokeWidth,
        ),
      ),
      child: SizedBox(
        width: 58.0,
        height: 30.0,
        child: Center(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.typography.caption.copyWith(
              color: captured ? theme.colors.accent : theme.colors.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}

/// 96 BPM 可视化钟摆与汇聚脉冲节拍器自绘渲染器。
class _CalibrationMetronomePainter extends CustomPainter {
  /// 构造延迟校准视觉节拍器绘制器。
  const _CalibrationMetronomePainter({
    required this.theme,
    required this.beatPhase,
    required this.offsetMs,
    required this.tapFlash,
  });

  /// 当前双极主题令牌包。
  final KinThemeData theme;

  /// 节拍器归一化拍内相位（0.0 到 1.0）。
  final double beatPhase;

  /// 当前校准偏移毫秒数（-120 到 +120）。
  final int offsetMs;

  /// 玩家点击触发的瞬态闪光强度（0.0 到 1.0）。
  final double tapFlash;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final double cx = size.width * 0.5;
    final double cy = size.height * 0.52;
    final double halfTrack = math.max(24.0, cx - 22.0);

    // 基准水平时间轴轨道
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(cx - halfTrack, cy - 3.0, cx + halfTrack, cy + 3.0),
        const Radius.circular(3.0),
      ),
      Paint()..color = theme.colors.borderSubtle,
    );

    // 刻度线（-120ms 到 +120ms 共 9 档）
    for (int i = -4; i <= 4; i++) {
      final double x = cx + (i / 4.0) * halfTrack;
      final double tickH = i == 0 ? 18.0 : 8.0;
      canvas.drawLine(
        Offset(x, cy - tickH),
        Offset(x, cy + tickH),
        Paint()
          ..strokeWidth = i == 0 ? 2.2 : 1.2
          ..color = i == 0 ? theme.colors.primary : theme.colors.borderStrong,
      );
    }

    // 已校准偏移准星游标
    final double offsetRatio = (offsetMs / 120.0).clamp(-1.0, 1.0);
    final double calibratedX = cx + offsetRatio * halfTrack;
    canvas.drawCircle(
      Offset(calibratedX, cy - 22.0),
      4.5,
      Paint()..color = theme.colors.accent,
    );

    // 谐波钟摆光球（单拍内从中心准星出发再回落中心，确保仅在 beatPhase == 0.0 / 1.0 唯一经过正拍点）
    final double swing = math.sin(beatPhase * math.pi);
    final double orbX = cx + swing * halfTrack * 0.86;
    final double downbeatFlash = math.exp(-6.0 * (beatPhase % 1.0));

    // 中心正拍菱形音叉准星
    final double reticleR = 11.0 + 4.0 * math.max(downbeatFlash, tapFlash);
    final Path diamond = Path()
      ..moveTo(cx, cy - reticleR)
      ..lineTo(cx + reticleR, cy)
      ..lineTo(cx, cy + reticleR)
      ..lineTo(cx - reticleR, cy)
      ..close();
    canvas.drawPath(
      diamond,
      Paint()
        ..color = theme.colors.primary.withValues(
          alpha: (0.28 + 0.65 * math.max(downbeatFlash, tapFlash))
              .clamp(0.0, 1.0),
        ),
    );
    canvas.drawPath(
      diamond,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = theme.colors.primary,
    );

    // 运动节拍光球
    canvas.drawCircle(
      Offset(orbX, cy),
      8.5,
      Paint()..color = theme.colors.accent,
    );
    canvas.drawCircle(
      Offset(orbX, cy),
      8.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = theme.colors.onAccent,
    );
  }

  @override
  bool shouldRepaint(_CalibrationMetronomePainter oldDelegate) {
    return oldDelegate.theme != theme ||
        oldDelegate.beatPhase != beatPhase ||
        oldDelegate.offsetMs != offsetMs ||
        oldDelegate.tapFlash != tapFlash;
  }
}

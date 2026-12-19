import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/core.dart';
import '../../../design_system/design_system.dart';
import '../../../sensory_engine/sensory_engine.dart';
import '../../combat/combat.dart';
import '../domain/onboarding_controller.dart';
import '../domain/onboarding_models.dart';

/// 第 2 层四段渐进可玩微试炼引导流屏幕（Layer 2: 4-Stage Playable Micro-Trials）。
///
/// 【职责说明】顺序承载 `00a`（76 BPM 打击）、`00b`（82 BPM 冲刺）、`00c`（88 BPM 完美格挡）与 `00d`（92 BPM 破壳二重奏共鸣爆发）四场实战微试炼，以磨砂鎏金温室玻璃试炼抬头栏与通关庆典横幅衔接第 1 层孵蛋仪式与 120Hz 实时节拍战斗舞台。
/// 【设计模式】中介协调视图（Mediator View）与声明式规格注入（`CombatStageConfig` + `GuidedTrialGoal`）。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）与迪米特法则（LoD），零修改复用 `CombatScreen` 完整 120Hz 舞台能力并保持全部外部钩子 100% 确定性兼容。
class GuidedTrialFlowScreen extends StatefulWidget {
  /// 创建四段渐进可玩微试炼引导流屏幕。
  const GuidedTrialFlowScreen({
    this.controller,
    this.trialOverride,
    this.songOverride,
    this.enableLiveTicker,
    this.autoSimulatePreviewMs,
    this.autoAdvanceOnGoal = false,
    this.onAllTrialsCompleted,
    this.onSkipped,
    super.key,
  });

  /// 可选显式注入的新手引导控制器；缺省从 `ProviderScope` 读取或降级内存实例。
  final OnboardingController? controller;

  /// 可选强制指定渲染的单个试炼枚举（便于分步预览截图与独立组件测试）。
  final OnboardingTrialId? trialOverride;

  /// 可选预解析的测试 MIDI 曲目对象（传入时跳过磁盘 AssetBundle 异步读取）。
  final MidiSongData? songOverride;

  /// 是否启用内部 120Hz 战斗物理 Ticker（组件测试传 `false` 可直接 `pumpAndSettle`）。
  final bool? enableLiveTicker;

  /// 可选首帧自动快进模拟毫秒数钩子（用于直接生成交锋态预览画面）。
  final double? autoSimulatePreviewMs;

  /// 达成单场试炼目标时是否无需点击 `Next Trial` 立即自动跳入下一试炼。
  final bool autoAdvanceOnGoal;

  /// 第四场试炼 `00d` 完成并切入 `calibration` 阶段时的回调。
  final VoidCallback? onAllTrialsCompleted;

  /// 玩家点击顶栏 `Skip` 跳过剩余新手引导时的回调。
  final VoidCallback? onSkipped;

  @override
  State<GuidedTrialFlowScreen> createState() => _GuidedTrialFlowScreenState();
}

/// 四段渐进微试炼引导流内部状态类。
class _GuidedTrialFlowScreenState extends State<GuidedTrialFlowScreen> {
  /// 当前绑定的新手引导领域控制器。
  OnboardingController? _controller;

  /// 控制器状态监听注销句柄。
  RemoveListener? _removeListener;

  /// 内部回退控制器使用的领域事件总线。
  StreamDomainEventBus? _ownedFallbackBus;

  /// 当前是否持有内部回退控制器所有权。
  bool _ownsFallbackController = false;

  /// 当前已达成目标、可点击顶栏 `Next Trial` 推进的试炼标识。
  OnboardingTrialId? _clearedTrial;

  /// 记录已执行过自动或手动推进的试炼集合，防止 `onGuidedGoalReached` 与 `onCombatFinished` 双重触发跳两关。
  final Set<OnboardingTrialId> _advancedTrials = <OnboardingTrialId>{};

  /// 按试炼标识缓存稳定的 `CombatStageConfig`，防止父级重建导致 `CombatScreen` 重复重建。
  final Map<OnboardingTrialId, CombatStageConfig> _stageConfigCache =
      <OnboardingTrialId, CombatStageConfig>{};

  /// 获取并缓存指定试炼的不可变战斗关卡配置。
  CombatStageConfig _stageConfigFor(OnboardingTrialId trial) {
    return _stageConfigCache.putIfAbsent(trial, trial.buildStageConfig);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bindTrialController();
  }

  @override
  void didUpdateWidget(covariant GuidedTrialFlowScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      _bindTrialController(forceRebind: true);
    }
  }

  @override
  void dispose() {
    _releaseTrialController();
    super.dispose();
  }

  /// 解析并绑定引导控制器实例，确保处于试炼起始阶段（若仍在 `awakening` 则对齐至 `trial00a`）。
  void _bindTrialController({bool forceRebind = false}) {
    if (_controller != null && !forceRebind) {
      return;
    }
    _releaseTrialController();

    OnboardingController? candidate = widget.controller;
    bool owns = false;
    if (candidate == null) {
      try {
        candidate = ProviderScope.containerOf(
          context,
          listen: false,
        ).read(onboardingControllerProvider.notifier);
      } catch (_) {
        candidate = null;
      }
    }
    if (candidate == null) {
      final StreamDomainEventBus fallbackBus = StreamDomainEventBus();
      _ownedFallbackBus = fallbackBus;
      candidate = OnboardingController(
        vault: InMemoryLocalVault(),
        eventBus: fallbackBus,
        sensoryBridge: FakeSensoryBridge(),
        initialState: OnboardingState(stage: OnboardingStageId.trial00a),
      );
      owns = true;
    }

    _controller = candidate;
    _ownsFallbackController = owns;
    _removeListener = candidate.addListener(
      _onControllerStateChanged,
      fireImmediately: false,
    );
  }

  /// 解除控制器订阅并清理内部创建的兜底实例。
  void _releaseTrialController() {
    _removeListener?.call();
    _removeListener = null;
    if (_ownsFallbackController) {
      _controller?.dispose();
      unawaited(_ownedFallbackBus?.dispose());
    }
    _controller = null;
    _ownedFallbackBus = null;
    _ownsFallbackController = false;
    _clearedTrial = null;
    _advancedTrials.clear();
  }

  /// 响应引导控制器状态变更并刷新当前激活的试炼舞台。
  void _onControllerStateChanged(OnboardingState nextState) {
    if (!mounted) {
      return;
    }
    setState(() {
      final OnboardingTrialId? nextTrial = nextState.activeTrial;
      if (nextTrial != null && _clearedTrial != nextTrial) {
        _clearedTrial = null;
      }
    });
  }

  /// 解析当前屏幕应当呈现的试炼配置（优先采用 `trialOverride`，否则读取控制器阶段）。
  OnboardingTrialId _resolveActiveTrial() {
    if (widget.trialOverride != null) {
      return widget.trialOverride!;
    }
    return _controller?.currentState.activeTrial ??
        OnboardingTrialId.pulseStrike;
  }

  /// 当 `CombatScreen` 达成当前试炼目标或获胜结算时点亮 `Next Trial` 入口并按配置自动推进。
  void _handleTrialGoalCleared(OnboardingTrialId trial) {
    if (!mounted) {
      return;
    }
    if (_clearedTrial != trial) {
      setState(() {
        _clearedTrial = trial;
      });
    }
    if (widget.autoAdvanceOnGoal && widget.trialOverride == null) {
      _advanceFromTrial(trial);
    }
  }

  /// 将指定已通过的试炼推进到下一试炼阶段（`00d` 完成后切入 `calibration` 并通知外部回调）。
  void _advanceFromTrial(OnboardingTrialId trial) {
    if (_advancedTrials.contains(trial)) {
      return;
    }
    _advancedTrials.add(trial);

    final OnboardingController? ctrl = _controller;
    if (ctrl != null) {
      if (ctrl.currentState.stage == OnboardingStageId.awakening) {
        ctrl.jumpToStage(trial.stage);
      }
      if (ctrl.currentState.stage == trial.stage) {
        ctrl.advanceCurrentTrial(skipped: false);
      }
    }

    if (mounted) {
      setState(() {
        _clearedTrial = null;
      });
    }

    if (trial == OnboardingTrialId.hatchingDuet ||
        ctrl?.currentState.stage == OnboardingStageId.calibration ||
        (ctrl?.currentState.isCompleted ?? false)) {
      widget.onAllTrialsCompleted?.call();
    }
  }

  /// 一键跳过全部剩余引导试炼并通知外部跳过回调。
  void _handleSkipAll() {
    _controller?.skipOnboarding();
    widget.onSkipped?.call();
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final OnboardingTrialId activeTrial = _resolveActiveTrial();
    final bool liveTicker = widget.enableLiveTicker ?? true;
    final bool isTrialCleared = _clearedTrial == activeTrial;

    return ColoredBox(
      color: theme.colors.canvas,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: EdgeInsets.fromLTRB(
                theme.spacing.sm,
                theme.spacing.xs,
                theme.spacing.sm,
                4.0,
              ),
              child: _GuidedTrialHeaderBar(
                trial: activeTrial,
                isCleared: isTrialCleared,
                onNextTrial: () => _advanceFromTrial(activeTrial),
                onSkip: _handleSkipAll,
              ),
            ),
            Expanded(
              child: CombatScreen(
                key: ValueKey<String>('onboarding_combat_${activeTrial.id}'),
                song: widget.songOverride,
                midiAssetPath: activeTrial.midiAssetPath,
                config: _stageConfigFor(activeTrial),
                enableTicker: liveTicker,
                loadShaderAsset: liveTicker,
                skipCountdown: !liveTicker,
                autoSimulatePreviewMs: widget.autoSimulatePreviewMs,
                onGuidedGoalReached: () => _handleTrialGoalCleared(activeTrial),
                onCombatFinished: (CombatResultSummary summary) {
                  if (summary.victory) {
                    _handleTrialGoalCleared(activeTrial);
                  }
                },
                onExitRequested: () {
                  if (isTrialCleared) {
                    _advanceFromTrial(activeTrial);
                  } else {
                    _handleSkipAll();
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 渐进试炼顶部磨砂鎏金温室玻璃抬头栏与通关庆典横幅组件（零截断呈现 `1/4..4/4` 乐章步进、曲名、BPM 徽章、机制指引与 `Next Trial` / `Skip`）。
class _GuidedTrialHeaderBar extends StatelessWidget {
  /// 构造渐进试炼顶部自适应磨砂玻璃抬头栏。
  const _GuidedTrialHeaderBar({
    required this.trial,
    required this.isCleared,
    required this.onNextTrial,
    required this.onSkip,
  });

  /// 当前激活的试炼枚举配置。
  final OnboardingTrialId trial;

  /// 当前试炼动作目标是否已圆满达成。
  final bool isCleared;

  /// 点击 `Next Trial` 推进至下一试炼或校准实验室的回调。
  final VoidCallback onNextTrial;

  /// 点击 `Skip` 跳过引导的回调。
  final VoidCallback onSkip;

  /// 构建磨砂温室玻璃试炼机制指引条（通关时切换为翡翠流金庆典横幅）。
  Widget _buildInstructionOrCelebrationBand(
    KinThemeData theme, {
    required bool compact,
  }) {
    final KinColorTokens c = theme.colors;
    final Color leadAccent = isCleared ? c.success : c.primary;
    final Color bandBorder = isCleared
        ? c.success.withValues(alpha: 0.62)
        : Color.lerp(c.borderSubtle, c.primary, 0.22)!;

    final LinearGradient bandGradient = isCleared
        ? LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: <Color>[
              c.success.withValues(alpha: theme.isLight ? 0.16 : 0.22),
              c.primary.withValues(alpha: theme.isLight ? 0.10 : 0.14),
            ],
          )
        : LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              c.surface.withValues(alpha: theme.isLight ? 0.88 : 0.72),
              c.surfaceElevated.withValues(alpha: theme.isLight ? 0.82 : 0.64),
            ],
          );

    final TextStyle cueStyle = (compact
            ? theme.typography.caption
            : theme.typography.bodySmall)
        .copyWith(
          color: isCleared ? c.inkPrimary : c.inkSecondary,
          fontWeight: isCleared ? FontWeight.w600 : FontWeight.w500,
          letterSpacing: 0.15,
          height: 1.30,
        );

    final String cueCopy = isCleared
        ? 'Harmony Attuned · ${trial.mechanicLabel} mastered with Lyra!'
        : '${trial.mechanicLabel} · ${trial.instruction}';

    return ClipRRect(
      borderRadius: BorderRadius.circular(8.0),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: bandGradient,
          borderRadius: BorderRadius.circular(8.0),
          border: Border.all(color: bandBorder, width: 1.0),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            SizedBox(
              width: 3.5,
              height: compact ? 30.0 : 34.0,
              child: ColoredBox(color: leadAccent),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 8.0 : 10.0,
                  vertical: compact ? 5.0 : 6.0,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 1.5),
                      child: KinGlyphIcon(
                        glyph: isCleared
                            ? KinIconGlyph.sparkle
                            : KinIconGlyph.musicNote,
                        size: 13.5,
                        color: leadAccent,
                      ),
                    ),
                    const SizedBox(width: 6.0),
                    Expanded(
                      child: Text(
                        cueCopy,
                        softWrap: true,
                        style: cueStyle,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final KinColorTokens c = theme.colors;

    final List<IKinSurfaceDecorator> cardDecorators = <IKinSurfaceDecorator>[
      if (isCleared)
        BeatGlowDecorator(
          beatPhase: 0.10,
          glowColor: c.success,
          intensity: 0.72,
        ),
      HardBevelDecorator(
        bevelCut: 8.0,
        borderColor: isCleared
            ? c.success
            : Color.lerp(c.borderStrong, c.primary, 0.30),
        accentCorners: isCleared,
      ),
    ];

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 366.0;
        final bool isWide = availableWidth >= 600.0;

        return KinCard(
          elevated: true,
          translucent: true,
          padding: EdgeInsets.symmetric(
            horizontal: theme.spacing.sm,
            vertical: isWide ? 8.0 : 7.0,
          ),
          decorators: cardDecorators,
          child: isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        KinBadge(
                          label: '${trial.trialNumber}/4',
                          tone: isCleared
                              ? KinBadgeTone.success
                              : KinBadgeTone.primary,
                          icon: isCleared
                              ? KinIconGlyph.check
                              : KinIconGlyph.sparkle,
                        ),
                        const SizedBox(height: 5.0),
                        _TrialMovementStepper(
                          activeTrialNumber: trial.trialNumber,
                          isCleared: isCleared,
                        ),
                      ],
                    ),
                    SizedBox(width: theme.spacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Wrap(
                            spacing: 8.0,
                            runSpacing: 4.0,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              Text(
                                trial.title,
                                softWrap: true,
                                style: theme.typography.title,
                              ),
                              KinBadge(
                                label: '${trial.bpm} BPM',
                                tone: KinBadgeTone.accent,
                                compact: true,
                              ),
                              KinBadge(
                                label: isCleared
                                    ? 'TRIAL CLEARED'
                                    : 'LYRA ATTUNEMENT',
                                tone: isCleared
                                    ? KinBadgeTone.success
                                    : KinBadgeTone.neutral,
                                compact: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 5.0),
                          _buildInstructionOrCelebrationBand(
                            theme,
                            compact: false,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: theme.spacing.sm),
                    if (isCleared) ...<Widget>[
                      KinButton(
                        key: const Key('trial_next_btn'),
                        label: 'Next Trial',
                        leadingIcon: KinIconGlyph.check,
                        compact: true,
                        onPressed: onNextTrial,
                      ),
                      const SizedBox(width: 6.0),
                    ],
                    KinButton(
                      key: const Key('trial_skip_btn'),
                      label: 'Skip',
                      variant: KinButtonVariant.secondary,
                      compact: true,
                      onPressed: onSkip,
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Wrap(
                                spacing: 6.0,
                                runSpacing: 4.0,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: <Widget>[
                                  KinBadge(
                                    label: '${trial.trialNumber}/4',
                                    tone: isCleared
                                        ? KinBadgeTone.success
                                        : KinBadgeTone.primary,
                                    icon: isCleared
                                        ? KinIconGlyph.check
                                        : null,
                                    compact: true,
                                  ),
                                  KinBadge(
                                    label: '${trial.bpm} BPM',
                                    tone: KinBadgeTone.accent,
                                    compact: true,
                                  ),
                                  _TrialMovementStepper(
                                    activeTrialNumber: trial.trialNumber,
                                    isCleared: isCleared,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4.0),
                              Text(
                                trial.title,
                                softWrap: true,
                                style: theme.typography.title,
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: theme.spacing.xs),
                        KinButton(
                          key: const Key('trial_skip_btn'),
                          label: 'Skip',
                          variant: KinButtonVariant.secondary,
                          compact: true,
                          onPressed: onSkip,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6.0),
                    _buildInstructionOrCelebrationBand(theme, compact: true),
                    if (isCleared) ...<Widget>[
                      const SizedBox(height: 6.0),
                      KinButton(
                        key: const Key('trial_next_btn'),
                        label: 'Next Trial',
                        leadingIcon: KinIconGlyph.check,
                        compact: true,
                        expanded: true,
                        onPressed: onNextTrial,
                      ),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

/// 四段微试炼（`00a..00d`）微型五线谱星轨步进指示条，延续第 1 层孵蛋三联节拍印记的黄金宝石视觉语言。
class _TrialMovementStepper extends StatelessWidget {
  /// 构造四段微试炼微型星轨步进条。
  const _TrialMovementStepper({
    required this.activeTrialNumber,
    required this.isCleared,
  });

  /// 当前试炼序号（`1..4`）。
  final int activeTrialNumber;

  /// 当前试炼是否已通关点亮。
  final bool isCleared;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final KinColorTokens c = theme.colors;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int step = 1; step <= 4; step++) ...<Widget>[
          if (step > 1)
            SizedBox(
              width: 8.0,
              height: 2.0,
              child: ColoredBox(
                color: step <= activeTrialNumber
                    ? (isCleared && step == activeTrialNumber
                        ? c.success
                        : c.primary)
                    : c.borderSubtle,
              ),
            ),
          _buildStepGem(theme, step),
        ],
      ],
    );
  }

  /// 构建单颗试炼乐章微型宝石节点。
  Widget _buildStepGem(KinThemeData theme, int step) {
    final KinColorTokens c = theme.colors;
    final bool past = step < activeTrialNumber;
    final bool current = step == activeTrialNumber;

    final Color fill = past
        ? c.primary
        : current
            ? (isCleared ? c.success : c.accent)
            : c.surface;
    final Color border = past
        ? c.primary
        : current
            ? (isCleared ? c.success : c.primary)
            : c.borderStrong;
    final double size = current ? 10.0 : 7.5;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: Border.all(color: border, width: 1.2),
        boxShadow: current
            ? <BoxShadow>[
                BoxShadow(
                  color: (isCleared ? c.success : c.glowPrimary)
                      .withValues(alpha: 0.45),
                  blurRadius: 6.0,
                ),
              ]
            : const <BoxShadow>[],
      ),
      child: SizedBox(width: size, height: size),
    );
  }
}

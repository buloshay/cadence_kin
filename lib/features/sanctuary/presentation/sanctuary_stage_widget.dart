import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../../core/core.dart';
import '../../../design_system/design_system.dart';
import '../domain/sanctuary_controller.dart';
import '../domain/sanctuary_models.dart';

/// 抚摸手势回调签名，传递目标灵宠、单步位移增量及帧间隔毫秒。
///
/// 【职责说明】解耦台座手势采集组件与领域控制器的抚摸物理运算入口。
/// 【设计模式】回调委托类型定义（Callback Typedef）。
/// 【设计原则】接口隔离原则（ISP），仅暴露计算滑动速度矢量所需的最小参数集。
typedef KinPetStrokeCallback = void Function(
  KinSpecies species,
  Offset delta,
  double elapsedMs,
);

/// 领域枚举到设计系统视觉枚举的无耦合映射桥接器。
///
/// 【职责说明】将 `KinSpecies`、`KinEvolutionTier`、`KinMood` 安全转换为 `KinSpriteAvatar` 与 `KinCreaturePainter` 所需的纯渲染参数与声部主题色。
/// 【设计模式】适配器模式（Adapter）静态转换工具。
/// 【设计原则】依赖倒置原则（DIP）与单一职责原则（SRP），避免核心模型反向依赖设计系统。
abstract final class SanctuaryVisualBridge {
  /// 将核心层灵宠种族转换为 120Hz 精灵与绘制器视觉物种枚举。
  static KinVisualSpecies toVisualSpecies(KinSpecies species) {
    return switch (species) {
      KinSpecies.lyra => KinVisualSpecies.lyra,
      KinSpecies.taiko => KinVisualSpecies.taiko,
      KinSpecies.vesper => KinVisualSpecies.vesper,
      KinSpecies.chime => KinVisualSpecies.chime,
    };
  }

  /// 将核心层进化阶段转换为绘制器阶数索引（0 / 1 / 2）。
  static int toTierIndex(KinEvolutionTier tier) {
    return switch (tier) {
      KinEvolutionTier.hatchling => 0,
      KinEvolutionTier.resonant => 1,
      KinEvolutionTier.ascended => 2,
    };
  }

  /// 将核心层情绪状态转换为绘制器表情枚举。
  static KinVisualMood toVisualMood(KinMood mood) {
    return switch (mood) {
      KinMood.harmonious => KinVisualMood.harmonious,
      KinMood.playful => KinVisualMood.playful,
      KinMood.focused => KinVisualMood.focused,
      KinMood.restless => KinVisualMood.restless,
    };
  }

  /// 返回对应灵宠乐器声部的专属光环强调色（兼顾暗夜极光与晨光象牙双极高对比度）。
  static Color stemAuraColor(KinSpecies species, KinThemeData theme) {
    if (theme.isLight) {
      return switch (species) {
        KinSpecies.lyra => const Color(0xFFB46000),
        KinSpecies.taiko => const Color(0xFFC02E16),
        KinSpecies.vesper => const Color(0xFF046E5D),
        KinSpecies.chime => const Color(0xFF4232B4),
      };
    }
    return switch (species) {
      KinSpecies.lyra => const Color(0xFFF5B942),
      KinSpecies.taiko => const Color(0xFFFF7A59),
      KinSpecies.vesper => const Color(0xFF3EE8C8),
      KinSpecies.chime => const Color(0xFF9B92FF),
    };
  }
}

/// 庇护所开放式透景琉璃温室四声部活体乐团舞台组件。
///
/// 【职责说明】以轻盈半透古铜金丝琉璃亭取代封闭网格方盒，叠加 `sanctuary_aura.frag` 极光星尘能量场、细腻地面椭圆共鸣环与五线谱金丝流带，令底层手绘温室全景自由透出并承载四座开放式浮空谐音圆台。
/// 【设计模式】组合视图模式（Composite Widget）结合 `GrainAuraDecorator` 着色器装饰层。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），兼顾 iPhone 首屏紧凑节奏与 iPad 宽屏温室空间呼吸感。
class SanctuaryEnsembleStageWidget extends StatelessWidget {
  /// 创建开放式透景琉璃温室四声部乐团舞台组件。
  const SanctuaryEnsembleStageWidget({
    required this.sanctuaryState,
    required this.runtimeFrame,
    required this.isPlaying,
    required this.onSelectSpecies,
    required this.onHatchSpecies,
    required this.onToggleMute,
    required this.onToggleSolo,
    required this.onPetStroke,
    this.onPetEnd,
    this.auraShader,
    this.expandedStage = false,
    super.key,
  });

  /// 当前庇护所持久化与养成聚合状态。
  final SanctuaryState sanctuaryState;

  /// 当前 120Hz 高频动画与弹簧微粒运行帧。
  final SanctuaryStageRuntimeFrame runtimeFrame;

  /// 合奏混音器当前是否正在推进播放。
  final bool isPlaying;

  /// 点击台座切换聚焦灵宠的回调。
  final ValueChanged<KinSpecies> onSelectSpecies;

  /// 点击未解锁蛋体执行孵化的回调。
  final ValueChanged<KinSpecies> onHatchSpecies;

  /// 切换单只灵宠声部静音状态的回调。
  final ValueChanged<KinSpecies> onToggleMute;

  /// 切换单只灵宠声部独奏状态的回调。
  final ValueChanged<KinSpecies> onToggleSolo;

  /// 在已解锁灵宠台座上滑动抚摸的物理回调。
  final KinPetStrokeCallback onPetStroke;

  /// 抚摸滑动手势松手或取消时的即时落盘回调。
  final VoidCallback? onPetEnd;

  /// 可选预加载的 `shaders/sanctuary_aura.frag` 片元着色器实例。
  final ui.FragmentShader? auraShader;

  /// 是否启用宽屏平板舒展型温室舞台高度。
  final bool expandedStage;

  /// 判断指定灵宠声部在当前静音/独奏矩阵下是否处于发声激活态。
  bool _isAudible(KinCompanionState kin) {
    if (!kin.unlocked) {
      return false;
    }
    final KinSpecies? solo = sanctuaryState.soloSpecies;
    if (solo != null) {
      return kin.species == solo;
    }
    return !kin.mutedInEnsemble;
  }

  /// 统计当前处于发声激活态的灵宠声部数量。
  int _countActiveStems() {
    int active = 0;
    for (final KinSpecies s in KinSpecies.values) {
      if (_isAudible(sanctuaryState.companionOf(s))) {
        active += 1;
      }
    }
    return active;
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    const List<KinSpecies> topPair = <KinSpecies>[
      KinSpecies.lyra,
      KinSpecies.vesper,
    ];
    const List<KinSpecies> bottomPair = <KinSpecies>[
      KinSpecies.taiko,
      KinSpecies.chime,
    ];
    final int activeStems = _countActiveStems();
    final double radius = theme.surface.cardRadius;

    final List<Color> pavilionGradientColors = theme.isLight
        ? const <Color>[
            Color(0x18FFFFFC),
            Color(0x36F3ECDC),
          ]
        : const <Color>[
            Color(0x160C152B),
            Color(0x2E080F20),
          ];

    final Color headerPillFill = theme.isLight
        ? const Color(0x96FFFDF8)
        : const Color(0x6E0A1122);

    final Widget stageContent = CustomPaint(
      painter: _ConservatoryStageBackdropPainter(
        primaryColor: theme.colors.primary,
        accentColor: theme.colors.accent,
        beatPhase: runtimeFrame.beatPhase,
        time: runtimeFrame.elapsedTimeSec,
        isPlaying: isPlaying,
        isLight: theme.isLight,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          expandedStage ? theme.spacing.sm : 6.0,
          expandedStage ? 9.0 : 5.0,
          expandedStage ? theme.spacing.sm : 6.0,
          expandedStage ? 10.0 : 6.0,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                color: headerPillFill,
                borderRadius: BorderRadius.circular(theme.surface.pillRadius),
                border: Border.all(
                  color: theme.colors.primary.withValues(alpha: 0.30),
                  width: 0.9,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9.0,
                  vertical: 3.0,
                ),
                child: Row(
                  children: <Widget>[
                    KinGlyphIcon(
                      glyph: KinIconGlyph.musicNote,
                      size: 14.5,
                      color: theme.colors.primary,
                    ),
                    const SizedBox(width: 5.0),
                    Expanded(
                      child: Text(
                        'HARMONIC CONSERVATORY · $activeStems/4 STEMS',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.typography.caption.copyWith(
                          color: theme.colors.inkPrimary,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.42,
                        ),
                      ),
                    ),
                    KinBadge(
                      label: '${runtimeFrame.currentBpm.round()} BPM',
                      tone: isPlaying
                          ? KinBadgeTone.accent
                          : KinBadgeTone.neutral,
                      compact: true,
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: expandedStage ? 8.0 : 4.0),
            _buildPedestalRow(context, topPair),
            SizedBox(height: expandedStage ? 8.0 : 4.0),
            _buildPedestalRow(context, bottomPair),
          ],
        ),
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: pavilionGradientColors,
        ),
        border: Border.all(
          color: theme.colors.primary.withValues(alpha: 0.35),
          width: 1.1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: theme.colors.glowPrimary.withValues(
              alpha: theme.isLight ? 0.08 : 0.14,
            ),
            blurRadius: 18.0,
            spreadRadius: 0.5,
          ),
        ],
      ),
      child: GrainAuraDecorator(
        shader: auraShader,
        time: runtimeFrame.elapsedTimeSec,
        beatPhase: runtimeFrame.beatPhase,
        borderRadius: radius,
      ).decorate(context, stageContent),
    );
  }

  /// 构建双列等宽的开放式灵宠浮空圆台行。
  Widget _buildPedestalRow(BuildContext context, List<KinSpecies> pair) {
    final KinThemeData theme = KinThemeScope.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (int i = 0; i < pair.length; i++) ...<Widget>[
          if (i > 0)
            SizedBox(
              width: expandedStage ? theme.spacing.sm : 6.0,
            ),
          Expanded(
            child: _buildSinglePedestal(pair[i]),
          ),
        ],
      ],
    );
  }

  /// 构建单座开放式浮空谐音圆台组件。
  Widget _buildSinglePedestal(KinSpecies species) {
    final KinCompanionState companion = sanctuaryState.companionOf(species);
    final int hatchCost = SanctuaryCatalog.hatchCostFor(species);
    return SanctuaryPedestalTile(
      key: ValueKey<String>('sanctuary_pedestal_${species.id}'),
      companion: companion,
      isSelected: sanctuaryState.selectedSpecies == species,
      isAudible: _isAudible(companion),
      isSolo: sanctuaryState.soloSpecies == species,
      canAffordHatch: sanctuaryState.resonanceShards >= hatchCost,
      hatchCost: hatchCost,
      beatPhase: runtimeFrame.beatPhase,
      elapsedTimeSec: runtimeFrame.elapsedTimeSec,
      petOffset: runtimeFrame.petOffsetFor(species),
      stemGlow: runtimeFrame.stemGlowFor(species),
      particles: runtimeFrame.particlesFor(species),
      expandedStage: expandedStage,
      onSelect: () => onSelectSpecies(species),
      onHatch: () => onHatchSpecies(species),
      onToggleMute: () => onToggleMute(species),
      onToggleSolo: () => onToggleSolo(species),
      onPetStroke: (Offset delta, double elapsedMs) =>
          onPetStroke(species, delta, elapsedMs),
      onPetEnd: onPetEnd,
    );
  }
}

/// 轻盈通透的温室地面双层椭圆共鸣环与层间五线谱金丝流带绘制器（绝不遮挡底层手绘温室全景）。
class _ConservatoryStageBackdropPainter extends CustomPainter {
  /// 构造极简通透的温室地面光环与五线谱流带绘制器。
  const _ConservatoryStageBackdropPainter({
    required this.primaryColor,
    required this.accentColor,
    required this.beatPhase,
    required this.time,
    required this.isPlaying,
    required this.isLight,
  });

  /// 鎏金主色调。
  final Color primaryColor;

  /// 共鸣辅色调。
  final Color accentColor;

  /// 当前节拍归一化相位。
  final double beatPhase;

  /// 连续动画时间（秒）。
  final double time;

  /// 合奏当前是否正在推进。
  final bool isPlaying;

  /// 是否处于晨光草甸浅色极性。
  final bool isLight;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final double w = size.width;
    final double h = size.height;
    final double pulse = isPlaying ? math.exp(-3.8 * (beatPhase % 1.0)) : 0.16;

    // 1. 极其通透的地面双椭圆剧场共鸣环
    final Rect outerDais = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.57),
      width: w * 0.90,
      height: h * 0.72,
    );
    canvas.drawOval(
      outerDais,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = primaryColor.withValues(
          alpha: (isLight ? 0.18 : 0.16) + 0.05 * pulse,
        ),
    );

    final Rect innerDais = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.57),
      width: w * 0.64,
      height: h * 0.48,
    );
    canvas.drawOval(
      innerDais,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85
        ..color = accentColor.withValues(
          alpha: (isLight ? 0.15 : 0.14) + 0.05 * pulse,
        ),
    );

    // 2. 上下两排灵宠之间的细腻鎏金五线谱声波丝带
    final double staffCenterY = h * 0.54;
    const int staffLines = 5;
    for (int line = 0; line < staffLines; line++) {
      final double yOffset = (line - 2) * 3.8;
      final Path wavePath = Path();
      const int segments = 24;
      for (int s = 0; s <= segments; s++) {
        final double t = s / segments;
        final double x = w * t;
        final double envelope = math.sin(t * math.pi);
        final double wave = math.sin(
              t * math.pi * 3.0 + time * 1.6 + line * 0.42 + beatPhase * 3.14,
            ) *
            (3.6 + 2.8 * pulse) *
            envelope;
        final double y = staffCenterY + yOffset + wave;
        if (s == 0) {
          wavePath.moveTo(x, y);
        } else {
          wavePath.lineTo(x, y);
        }
      }
      final Color staffColor = line == 2 ? primaryColor : accentColor;
      canvas.drawPath(
        wavePath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = line == 2 ? 1.15 : 0.8
          ..color = staffColor.withValues(
            alpha: (isLight ? 0.22 : 0.20) + 0.08 * pulse,
          ),
      );
    }

    // 中央金色星芒交汇点
    canvas.drawCircle(
      Offset(w * 0.5, staffCenterY),
      2.4 + 1.1 * pulse,
      Paint()..color = primaryColor.withValues(alpha: isLight ? 0.38 : 0.44),
    );
  }

  @override
  bool shouldRepaint(_ConservatoryStageBackdropPainter oldDelegate) {
    return oldDelegate.beatPhase != beatPhase ||
        oldDelegate.time != time ||
        oldDelegate.isPlaying != isPlaying ||
        oldDelegate.isLight != isLight ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.accentColor != accentColor;
  }
}

/// 单只音律灵宠的开放式浮空谐音雕塑圆台组件（无厚重不透明方框）。
///
/// 【职责说明】移除传统封闭边框盒，令手绘灵宠 `KinSpriteAvatar` 自由悬浮于鎏金镶边发光共鸣圆台之上；顶部配磨砂琉璃铭牌胶囊，底部配 >=48dp 热区的 25dp 精致半透声部微胶囊。
/// 【设计模式】状态化交互视图组件（Stateful Interactive Widget）。
/// 【设计原则】单一职责原则（SRP）与无障碍触控原则（所有交互控件物理热区 >= 48x48dp，深浅双极背景对比度 >= 4.5:1）。
class SanctuaryPedestalTile extends StatefulWidget {
  /// 创建单座开放式浮空灵宠谐音圆台。
  const SanctuaryPedestalTile({
    required this.companion,
    required this.isSelected,
    required this.isAudible,
    required this.isSolo,
    required this.canAffordHatch,
    required this.hatchCost,
    required this.beatPhase,
    required this.elapsedTimeSec,
    required this.petOffset,
    required this.stemGlow,
    required this.particles,
    required this.onSelect,
    required this.onHatch,
    required this.onToggleMute,
    required this.onToggleSolo,
    required this.onPetStroke,
    this.onPetEnd,
    this.expandedStage = false,
    super.key,
  });

  /// 当前台座绑定的灵宠养成快照。
  final KinCompanionState companion;

  /// 当前台座是否处于聚焦选中态。
  final bool isSelected;

  /// 当前台座关联的 MIDI 声部是否可听。
  final bool isAudible;

  /// 当前台座是否处于独奏（Solo）激活态。
  final bool isSolo;

  /// 当前碎片余额是否足以孵化该蛋体。
  final bool canAffordHatch;

  /// 孵化该灵宠所需的共鸣碎片数。
  final int hatchCost;

  /// 当前节拍归一化相位。
  final double beatPhase;

  /// 连续运行动画时间（秒）。
  final double elapsedTimeSec;

  /// 抚摸弹簧瞬态偏移矢量。
  final Offset petOffset;

  /// 声部发声瞬态能量光晕强度。
  final double stemGlow;

  /// 台座上方漂浮的心形与音符微粒集合。
  final List<PettingSparkParticle> particles;

  /// 点击选中该台座灵宠的回调。
  final VoidCallback onSelect;

  /// 点击孵化未解锁灵蛋的回调。
  final VoidCallback onHatch;

  /// 点击切换声部静音的回调。
  final VoidCallback onToggleMute;

  /// 点击切换声部独奏的回调。
  final VoidCallback onToggleSolo;

  /// 在灵宠区域滑动抚摸时的增量与帧耗毫秒回调。
  final void Function(Offset delta, double elapsedMs) onPetStroke;

  /// 抚摸指针抬起或取消时的落盘回调。
  final VoidCallback? onPetEnd;

  /// 是否处于宽屏平板舒展型舞台尺寸模式。
  final bool expandedStage;

  @override
  State<SanctuaryPedestalTile> createState() => _SanctuaryPedestalTileState();
}

class _SanctuaryPedestalTileState extends State<SanctuaryPedestalTile> {
  /// 记录上一次拖拽更新的时间戳微秒值，用于精确推导真实手指滑动速度。
  int? _lastDragMicros;

  /// 记录抚摸起点时间戳并切换聚焦灵宠。
  void _handlePointerDown(PointerDownEvent event) {
    _lastDragMicros = DateTime.now().microsecondsSinceEpoch;
    widget.onSelect();
  }

  /// 计算相邻拖拽采样点耗时并上报速度敏感抚摸增量。
  void _handlePointerMove(PointerMoveEvent event) {
    if (event.delta == Offset.zero) {
      return;
    }
    final int nowMicros = DateTime.now().microsecondsSinceEpoch;
    final int? prevMicros = _lastDragMicros;
    _lastDragMicros = nowMicros;
    final double elapsedMs = prevMicros == null
        ? 16.6
        : ((nowMicros - prevMicros) / 1000.0).clamp(4.0, 80.0);
    widget.onPetStroke(event.delta, elapsedMs);
  }

  /// 清理本次拖拽微秒采样缓存并通知控制器提交抚摸落盘。
  void _handlePointerEnd(PointerEvent event) {
    _lastDragMicros = null;
    widget.onPetEnd?.call();
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final KinCompanionState kin = widget.companion;
    final Color stemColor =
        SanctuaryVisualBridge.stemAuraColor(kin.species, theme);
    final double stageStackHeight = widget.expandedStage ? 144.0 : 114.0;
    final double alcoveHeight = widget.expandedStage ? 114.0 : 88.0;

    final Color namePlateBg = theme.isLight
        ? (widget.isSelected
            ? const Color(0xE6FFFDF6)
            : const Color(0xCCFFFDF9))
        : (widget.isSelected
            ? const Color(0xBD121B33)
            : const Color(0x9A0B1122));
    final Color namePlateBorder = widget.isSelected
        ? theme.colors.primary.withValues(alpha: 0.90)
        : Color.lerp(theme.colors.borderStrong, stemColor, 0.36)!
            .withValues(alpha: theme.isLight ? 0.58 : 0.48);

    final Widget openPedestalColumn = Padding(
      padding: EdgeInsets.fromLTRB(
        3.0,
        widget.expandedStage ? 4.0 : 2.0,
        3.0,
        widget.expandedStage ? 4.0 : 1.0,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onSelect,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: namePlateBg,
                borderRadius: BorderRadius.circular(11.0),
                border: Border.all(
                  color: namePlateBorder,
                  width: widget.isSelected ? 1.45 : 0.95,
                ),
                boxShadow: widget.isSelected
                    ? <BoxShadow>[
                        BoxShadow(
                          color: theme.colors.glowPrimary.withValues(
                            alpha: theme.isLight ? 0.16 : 0.26,
                          ),
                          blurRadius: 10.0,
                        ),
                      ]
                    : null,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7.0,
                  vertical: 3.5,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        SizedBox(
                          width: 7.0,
                          height: 7.0,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: widget.isAudible
                                  ? stemColor
                                  : theme.colors.inkMuted
                                      .withValues(alpha: 0.45),
                              shape: BoxShape.circle,
                              boxShadow: widget.isAudible
                                  ? <BoxShadow>[
                                      BoxShadow(
                                        color: stemColor.withValues(
                                          alpha: 0.55,
                                        ),
                                        blurRadius: 5.0,
                                      ),
                                    ]
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5.0),
                        Expanded(
                          child: Text(
                            kin.unlocked
                                ? kin.customName
                                : '${kin.species.displayName} Egg',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.typography.label.copyWith(
                              fontSize: 13.0,
                              color: theme.colors.inkPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4.0),
                        KinBadge(
                          label: kin.unlocked ? 'Lv.${kin.level}' : 'Locked',
                          tone: kin.unlocked
                              ? (widget.isSelected
                                  ? KinBadgeTone.primary
                                  : KinBadgeTone.accent)
                              : KinBadgeTone.neutral,
                          compact: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 1.0),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          kin.unlocked
                              ? 'Ch${kin.species.midiChannel + 1} · ${kin.species.instrumentName} · ${kin.evolutionTier.displayName}'
                              : 'Ch${kin.species.midiChannel + 1} · ${kin.species.instrumentName} · Dormant',
                          maxLines: 1,
                          style: theme.typography.caption.copyWith(
                            fontSize: 10.2,
                            letterSpacing: 0.18,
                            color: theme.colors.inkSecondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 1.0),
          SizedBox(
            height: stageStackHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Positioned(
                  left: 0.0,
                  right: 0.0,
                  top: 0.0,
                  height: alcoveHeight,
                  child: kin.unlocked
                      ? _buildUnlockedPetZone(
                          theme: theme,
                          kin: kin,
                          stemColor: stemColor,
                          zoneHeight: alcoveHeight,
                        )
                      : _buildLockedEggZone(
                          theme: theme,
                          kin: kin,
                          stemColor: stemColor,
                          zoneHeight: alcoveHeight,
                        ),
                ),
                Positioned(
                  left: 0.0,
                  right: 0.0,
                  bottom: 0.0,
                  height: 48.0,
                  child: kin.unlocked
                      ? _buildCompactAudioPillBar(theme, kin, stemColor)
                      : _buildCompactHatchPillBar(theme, kin),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (!widget.isSelected) {
      return openPedestalColumn;
    }

    // 选中态仅叠加柔和径向聚光追光，绝不使用封闭不透明方盒墙
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0.0, 0.08),
          radius: 0.72,
          colors: <Color>[
            theme.colors.primary.withValues(
              alpha: theme.isLight ? 0.18 : 0.20,
            ),
            stemColor.withValues(alpha: theme.isLight ? 0.07 : 0.09),
            const Color(0x00000000),
          ],
          stops: const <double>[0.0, 0.55, 1.0],
        ),
      ),
      child: openPedestalColumn,
    );
  }

  /// 构建圆台下方的磨砂琉璃声部微胶囊控制栏（视觉高度 25dp、真实触控热区 >=48x48dp）。
  Widget _buildCompactAudioPillBar(
    KinThemeData theme,
    KinCompanionState kin,
    Color stemColor,
  ) {
    final bool muted = kin.mutedInEnsemble;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: 48.0,
              minHeight: 48.0,
              maxWidth: 92.0,
            ),
            child: _PedestalTactilePill(
              key: ValueKey<String>('sanctuary_mute_${kin.species.id}'),
              label: muted ? 'Unmute' : 'Mute',
              semanticLabel: muted
                  ? 'Unmute ${kin.species.displayName}'
                  : 'Mute ${kin.species.displayName}',
              tone: muted
                  ? _AudioPillTone.dangerActive
                  : _AudioPillTone.neutral,
              accentColor: stemColor,
              onTap: widget.onToggleMute,
            ),
          ),
        ),
        const SizedBox(width: 6.0),
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: 48.0,
              minHeight: 48.0,
              maxWidth: 88.0,
            ),
            child: _PedestalTactilePill(
              key: ValueKey<String>('sanctuary_solo_${kin.species.id}'),
              label: 'Solo',
              semanticLabel: 'Solo ${kin.species.displayName}',
              tone: widget.isSolo
                  ? _AudioPillTone.primaryActive
                  : _AudioPillTone.neutral,
              accentColor: stemColor,
              leadingGlyph: widget.isSolo ? KinIconGlyph.musicNote : null,
              onTap: widget.onToggleSolo,
            ),
          ),
        ),
      ],
    );
  }

  /// 构建未解锁灵蛋下方的磨砂琉璃孵化微胶囊（真实触控热区 >=48x48dp）。
  Widget _buildCompactHatchPillBar(
    KinThemeData theme,
    KinCompanionState kin,
  ) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: 48.0,
          minHeight: 48.0,
          maxWidth: 144.0,
        ),
        child: _PedestalTactilePill(
          key: ValueKey<String>('sanctuary_hatch_${kin.species.id}'),
          label: 'Hatch (${widget.hatchCost})',
          semanticLabel:
              'Hatch ${kin.species.displayName} for ${widget.hatchCost} Shards',
          tone: widget.canAffordHatch
              ? _AudioPillTone.primaryActive
              : _AudioPillTone.neutral,
          accentColor: theme.colors.primary,
          leadingGlyph: KinIconGlyph.sparkle,
          enabled: widget.canAffordHatch,
          onTap: widget.canAffordHatch ? widget.onHatch : null,
        ),
      ),
    );
  }

  /// 构建开放式鎏金谐音雕塑圆台与悬浮 `KinSpriteAvatar` 抚摸舞台。
  Widget _buildUnlockedPetZone({
    required KinThemeData theme,
    required KinCompanionState kin,
    required Color stemColor,
    required double zoneHeight,
  }) {
    final double spriteSize = widget.expandedStage ? 108.0 : 86.0;
    return Semantics(
      label: 'Pet ${kin.customName}',
      child: Listener(
        key: ValueKey<String>('sanctuary_pet_zone_${kin.species.id}'),
        behavior: HitTestBehavior.opaque,
        onPointerDown: _handlePointerDown,
        onPointerMove: _handlePointerMove,
        onPointerUp: _handlePointerEnd,
        onPointerCancel: _handlePointerEnd,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onSelect,
          child: SizedBox(
            height: zoneHeight,
            child: Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: <Widget>[
                CustomPaint(
                  painter: _InstrumentWaveAuraPainter(
                    auraColor: stemColor,
                    brassColor: theme.colors.primary,
                    beatPhase: widget.beatPhase,
                    stemGlow: widget.stemGlow,
                    isAudible: widget.isAudible,
                    isSelected: widget.isSelected,
                    isLight: theme.isLight,
                  ),
                ),
                Align(
                  alignment: const Alignment(0.0, -0.32),
                  child: KinSpriteAvatar(
                    species: SanctuaryVisualBridge.toVisualSpecies(
                      kin.species,
                    ),
                    size: spriteSize,
                    tierIndex: SanctuaryVisualBridge.toTierIndex(
                      kin.evolutionTier,
                    ),
                    mood: SanctuaryVisualBridge.toVisualMood(kin.mood),
                    beatPhase: widget.isAudible ? widget.beatPhase : 0.0,
                    stemGlow: widget.isAudible ? widget.stemGlow : 0.0,
                    petOffset: widget.petOffset,
                    accentColor: stemColor,
                    dimmed: !widget.isAudible,
                    showEvolutionHalo: true,
                  ),
                ),
                if (widget.particles.isNotEmpty)
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _PettingParticleOverlayPainter(
                        particles: widget.particles,
                        heartColor: theme.colors.danger,
                        noteColor: stemColor,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 构建悬浮于沉睡古铜石质圆台之上的水晶节拍灵蛋画布。
  Widget _buildLockedEggZone({
    required KinThemeData theme,
    required KinCompanionState kin,
    required Color stemColor,
    required double zoneHeight,
  }) {
    return GestureDetector(
      key: ValueKey<String>('sanctuary_egg_zone_${kin.species.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: widget.canAffordHatch ? widget.onHatch : widget.onSelect,
      child: SizedBox(
        height: zoneHeight,
        child: CustomPaint(
          painter: _LuminantKinEggPainter(
            shellAccent: stemColor,
            brassColor: theme.colors.primary,
            outlineColor: theme.colors.borderStrong,
            beatPhase: widget.beatPhase,
            time: widget.elapsedTimeSec,
            readyToHatch: widget.canAffordHatch,
            isLight: theme.isLight,
          ),
        ),
      ),
    );
  }
}

/// 台座底部磨砂微胶囊语义色调。
enum _AudioPillTone {
  /// 常态半透磨砂琉璃胶囊。
  neutral,

  /// 独奏或可孵化鎏金激活胶囊。
  primaryActive,

  /// 已静音绯红激活胶囊。
  dangerActive,
}

/// 圆台下方 >=48dp 物理触控热区、25dp 视觉高度的精致磨砂琉璃声部微胶囊。
class _PedestalTactilePill extends StatefulWidget {
  /// 构造圆台磨砂琉璃声部控制微胶囊。
  const _PedestalTactilePill({
    required this.label,
    required this.semanticLabel,
    required this.tone,
    required this.accentColor,
    required this.onTap,
    this.leadingGlyph,
    this.enabled = true,
    super.key,
  });

  /// 胶囊按钮显示的英文文案。
  final String label;

  /// 无障碍屏幕阅读器语义标签。
  final String semanticLabel;

  /// 胶囊当前激活色调模式。
  final _AudioPillTone tone;

  /// 当前台座所属声部强调色。
  final Color accentColor;

  /// 点击触发回调。
  final VoidCallback? onTap;

  /// 可选前置小图标。
  final KinIconGlyph? leadingGlyph;

  /// 是否允许点击交互。
  final bool enabled;

  @override
  State<_PedestalTactilePill> createState() => _PedestalTactilePillState();
}

class _PedestalTactilePillState extends State<_PedestalTactilePill> {
  /// 当前手指是否正按压在该胶囊热区上。
  bool _pressed = false;

  /// 当前胶囊是否具备有效点击能力。
  bool get _interactive => widget.enabled && widget.onTap != null;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final KinColorTokens c = theme.colors;

    final (Color bg, Color fg, Color border) = switch (widget.tone) {
      _AudioPillTone.primaryActive => (
          c.primary.withValues(alpha: 0.94),
          c.onPrimary,
          c.primary,
        ),
      _AudioPillTone.dangerActive => (
          c.danger.withValues(alpha: 0.92),
          c.onDanger,
          c.danger,
        ),
      _AudioPillTone.neutral => (
          theme.isLight
              ? const Color(0xCCFFFDF8)
              : const Color(0x9C0C1326),
          c.inkPrimary,
          Color.lerp(c.borderStrong, widget.accentColor, 0.42)!
              .withValues(alpha: theme.isLight ? 0.65 : 0.56),
        ),
    };

    return Semantics(
      button: true,
      enabled: _interactive,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown:
            _interactive ? (_) => setState(() => _pressed = true) : null,
        onTapUp:
            _interactive ? (_) => setState(() => _pressed = false) : null,
        onTapCancel:
            _interactive ? () => setState(() => _pressed = false) : null,
        onTap: _interactive ? widget.onTap : null,
        child: AnimatedScale(
          scale: _pressed ? 0.95 : 1.0,
          duration: const Duration(milliseconds: 80),
          curve: Curves.easeOutCubic,
          child: Opacity(
            opacity: _interactive ? 1.0 : 0.45,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 1.0),
                child: SizedBox(
                  height: 25.0,
                  width: double.infinity,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius:
                          BorderRadius.circular(theme.surface.pillRadius),
                      border: Border.all(
                        color: border,
                        width: widget.tone == _AudioPillTone.neutral
                            ? 1.0
                            : 1.35,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6.5),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          if (widget.leadingGlyph != null) ...<Widget>[
                            KinGlyphIcon(
                              glyph: widget.leadingGlyph!,
                              size: 11.0,
                              color: fg,
                            ),
                            const SizedBox(width: 3.5),
                          ] else ...<Widget>[
                            SizedBox(
                              width: 5.0,
                              height: 5.0,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: widget.tone == _AudioPillTone.neutral
                                      ? widget.accentColor
                                      : fg,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4.0),
                          ],
                          Flexible(
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.typography.caption.copyWith(
                                color: fg,
                                fontSize: 10.8,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.22,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 位于灵宠足底区域（`centerY ~ height * 0.78`）的雕塑感鎏金镶边发光谐音圆台与上升声波光环绘制器。
class _InstrumentWaveAuraPainter extends CustomPainter {
  /// 构造雕塑感鎏金发光谐音圆台与声波光环绘制器。
  const _InstrumentWaveAuraPainter({
    required this.auraColor,
    required this.brassColor,
    required this.beatPhase,
    required this.stemGlow,
    required this.isAudible,
    required this.isSelected,
    required this.isLight,
  });

  /// 灵宠声部专属光环色调。
  final Color auraColor;

  /// 古铜鎏金圆台包边色调。
  final Color brassColor;

  /// 当前节拍相位（0.0 到 1.0）。
  final double beatPhase;

  /// 声部触发 MIDI 音符时的瞬态高亮系数（0.0 到 1.0）。
  final double stemGlow;

  /// 当前声部是否可听（静音或被其他声部独奏压制时为假）。
  final bool isAudible;

  /// 当前台座是否为聚焦选中灵宠。
  final bool isSelected;

  /// 是否处于浅色羊皮纸极性主题。
  final bool isLight;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Offset daisCenter = Offset(size.width * 0.5, size.height * 0.78);
    final double discW = math.min(size.width * 0.78, 132.0);
    final double discH = math.min(size.height * 0.28, 28.0);
    final double beatPulse =
        isAudible ? math.exp(-3.8 * (beatPhase % 1.0)) : 0.0;
    final double energy = isAudible
        ? (0.42 + beatPulse * 0.48 + stemGlow * 0.52).clamp(0.0, 1.40)
        : 0.18;

    // 1. 圆台底部柔和地面环境辉光
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(daisCenter.dx, daisCenter.dy + 4.0),
        width: discW * (1.14 + 0.10 * beatPulse),
        height: discH * 1.45,
      ),
      Paint()
        ..color = auraColor.withValues(
          alpha: isAudible ? (isLight ? 0.20 : 0.28) : 0.08,
        )
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 7.0),
    );

    // 2. 雕塑感圆台下沿古铜底座厚度层
    final Rect lowerLip = Rect.fromCenter(
      center: Offset(daisCenter.dx, daisCenter.dy + 3.2),
      width: discW,
      height: discH,
    );
    canvas.drawOval(
      lowerLip,
      Paint()
        ..color = (isLight
                ? Color.lerp(const Color(0xFFD6C59E), brassColor, 0.36)!
                : Color.lerp(const Color(0xFF131D36), brassColor, 0.28)!)
            .withValues(alpha: 0.90),
    );

    // 3. 发光琉璃圆台顶面（径向宝石光泽）
    final Rect topDisc = Rect.fromCenter(
      center: daisCenter,
      width: discW,
      height: discH,
    );
    final Color coreTint = isLight
        ? Color.lerp(const Color(0xFFFFFDF7), auraColor, 0.34)!
        : Color.lerp(const Color(0xFF172544), auraColor, 0.42)!;
    final Color edgeTint = isLight
        ? Color.lerp(const Color(0xFFE7DABC), auraColor, 0.24)!
        : Color.lerp(const Color(0xFF0C1428), auraColor, 0.20)!;
    canvas.drawOval(
      topDisc,
      Paint()
        ..shader = ui.Gradient.radial(
          daisCenter,
          discW * 0.55,
          <Color>[
            coreTint.withValues(alpha: isAudible ? 0.92 : 0.62),
            edgeTint.withValues(alpha: isAudible ? 0.88 : 0.58),
          ],
        ),
    );

    // 4. 古铜金丝外镶边与内层谐音刻环
    canvas.drawOval(
      topDisc,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 2.0 : 1.35
        ..color = (isSelected ? brassColor : Color.lerp(brassColor, auraColor, 0.5)!)
            .withValues(alpha: isAudible ? 0.88 : 0.42),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: daisCenter,
        width: discW * 0.68,
        height: discH * 0.64,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = auraColor.withValues(
          alpha: isAudible ? (isLight ? 0.72 : 0.68) : 0.26,
        ),
    );

    if (!isAudible) {
      return;
    }

    // 5. 自圆台向上升腾的双层椭圆音律能量光环与物种声波纹
    final double phase = beatPhase % 1.0;
    for (int ring = 0; ring < 2; ring++) {
      final double ringPhase = (phase + ring * 0.5) % 1.0;
      final double liftY = daisCenter.dy - ringPhase * (size.height * 0.40);
      final double scaleW = 0.84 + 0.28 * math.sin(ringPhase * math.pi);
      final double alpha =
          ((1.0 - ringPhase) * (isLight ? 0.52 : 0.58) * energy)
              .clamp(0.0, 0.82);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(daisCenter.dx, liftY),
          width: discW * scaleW,
          height: discH * scaleW * 0.82,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = ring == 0 ? 1.6 : 1.15
          ..color = (ring == 0 ? auraColor : brassColor)
              .withValues(alpha: alpha),
      );
    }

    // 6. 圆台外缘 10 簇精致音律谐振短芒
    const int crownTicks = 10;
    final Paint tickPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = isLight ? 1.8 : 1.6
      ..strokeCap = StrokeCap.round
      ..color = auraColor.withValues(alpha: isLight ? 0.82 : 0.76);
    for (int i = 0; i < crownTicks; i++) {
      final double a = math.pi * (i / (crownTicks - 1));
      final double rx = discW * 0.50;
      final double ry = discH * 0.50;
      final Offset basePt = Offset(
        daisCenter.dx + math.cos(a) * rx,
        daisCenter.dy + math.sin(a) * ry * 0.75,
      );
      final double hBar =
          (2.5 + 5.5 * (0.5 + 0.5 * math.sin(a * 3.0 + phase * 6.28)) * energy);
      canvas.drawLine(
        basePt,
        Offset(basePt.dx, basePt.dy - hBar),
        tickPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_InstrumentWaveAuraPainter oldDelegate) {
    return oldDelegate.auraColor != auraColor ||
        oldDelegate.brassColor != brassColor ||
        oldDelegate.beatPhase != beatPhase ||
        oldDelegate.stemGlow != stemGlow ||
        oldDelegate.isAudible != isAudible ||
        oldDelegate.isSelected != isSelected ||
        oldDelegate.isLight != isLight;
  }
}

/// 抚摸迸发爱心与八分音符微粒绘制器。
class _PettingParticleOverlayPainter extends CustomPainter {
  /// 构造抚摸迸发爱心与音符微粒绘制器。
  const _PettingParticleOverlayPainter({
    required this.particles,
    required this.heartColor,
    required this.noteColor,
  });

  /// 当前活跃的瞬态微粒列表。
  final List<PettingSparkParticle> particles;

  /// 心形粒子绘制颜色。
  final Color heartColor;

  /// 音符粒子绘制颜色。
  final Color noteColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || particles.isEmpty) {
      return;
    }
    final Offset origin = Offset(size.width * 0.5, size.height * 0.42);
    for (final PettingSparkParticle p in particles) {
      final double fade = (1.0 - p.progress).clamp(0.0, 1.0);
      final Offset c = origin + p.position;
      final double r = 5.2 + 2.3 * math.sin(p.progress * math.pi);

      if (p.isHeart) {
        final Path heart = Path()
          ..moveTo(c.dx, c.dy + r * 0.75)
          ..cubicTo(
            c.dx - r * 1.1,
            c.dy + r * 0.08,
            c.dx - r * 0.9,
            c.dy - r * 0.85,
            c.dx,
            c.dy - r * 0.22,
          )
          ..cubicTo(
            c.dx + r * 0.9,
            c.dy - r * 0.85,
            c.dx + r * 1.1,
            c.dy + r * 0.08,
            c.dx,
            c.dy + r * 0.75,
          )
          ..close();
        canvas.drawPath(
          heart,
          Paint()..color = heartColor.withValues(alpha: fade * 0.92),
        );
      } else {
        final Color cNote = noteColor.withValues(alpha: fade * 0.95);
        canvas.drawCircle(
          Offset(c.dx - r * 0.25, c.dy + r * 0.4),
          r * 0.34,
          Paint()..color = cNote,
        );
        final Path stem = Path()
          ..moveTo(c.dx + r * 0.05, c.dy + r * 0.35)
          ..lineTo(c.dx + r * 0.05, c.dy - r * 0.75)
          ..lineTo(c.dx + r * 0.72, c.dy - r * 0.45);
        canvas.drawPath(
          stem,
          Paint()
            ..color = cNote
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PettingParticleOverlayPainter oldDelegate) {
    return oldDelegate.particles != particles ||
        oldDelegate.heartColor != heartColor ||
        oldDelegate.noteColor != noteColor;
  }
}

/// 悬浮于沉睡古铜石台之上的发光水晶节拍灵蛋与星尘微粒绘制器。
class _LuminantKinEggPainter extends CustomPainter {
  /// 构造沉睡古铜圆台与发光水晶节拍灵蛋绘制器。
  const _LuminantKinEggPainter({
    required this.shellAccent,
    required this.brassColor,
    required this.outlineColor,
    required this.beatPhase,
    required this.time,
    required this.readyToHatch,
    required this.isLight,
  });

  /// 蛋体裂纹与符文辉光色。
  final Color shellAccent;

  /// 古铜石台镶边金辉色。
  final Color brassColor;

  /// 蛋壳描边线条颜色。
  final Color outlineColor;

  /// 当前节拍相位。
  final double beatPhase;

  /// 连续动画时间（秒）。
  final double time;

  /// 碎片是否充足可立即点击孵化。
  final bool readyToHatch;

  /// 是否处于浅色极性模式。
  final bool isLight;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final double unit = math.min(size.width, size.height) * 0.39;
    final double pulse = math.exp(-4.0 * (beatPhase % 1.0));
    final double wobble = readyToHatch ? math.sin(time * 6.2) * 0.06 : 0.0;
    final Offset daisCenter = Offset(size.width * 0.5, size.height * 0.80);
    final double discW = math.min(size.width * 0.74, 124.0);
    final double discH = math.min(size.height * 0.25, 24.0);
    final Offset eggCenter = Offset(
      size.width * 0.5,
      size.height * 0.45 + math.sin(time * 2.2) * 2.0,
    );

    // 1. 沉睡石质古铜圆台底座
    final Rect daisRect = Rect.fromCenter(
      center: daisCenter,
      width: discW,
      height: discH,
    );
    canvas.drawOval(
      daisRect.shift(const Offset(0.0, 2.5)),
      Paint()
        ..color = (isLight
                ? const Color(0xFFCEC2A8)
                : const Color(0xFF10182C))
            .withValues(alpha: 0.85),
    );
    canvas.drawOval(
      daisRect,
      Paint()
        ..color = (isLight
                ? Color.lerp(const Color(0xFFF3ECE0), shellAccent, 0.14)!
                : Color.lerp(const Color(0xFF1A243E), shellAccent, 0.18)!)
            .withValues(alpha: 0.86),
    );
    canvas.drawOval(
      daisRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..color = (readyToHatch ? brassColor : outlineColor)
            .withValues(alpha: readyToHatch ? 0.82 : 0.48),
    );

    // 2. 水晶蛋体呼吸光晕与环绕星尘微粒
    if (readyToHatch) {
      canvas.drawCircle(
        eggCenter,
        unit * (0.98 + 0.14 * pulse),
        Paint()
          ..color = shellAccent.withValues(alpha: isLight ? 0.26 : 0.34)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 9.5),
      );
    }
    for (int m = 0; m < 4; m++) {
      final double ma = time * 1.1 + m * (math.pi * 0.5);
      final Offset mote = Offset(
        eggCenter.dx + math.cos(ma) * unit * 0.92,
        eggCenter.dy + math.sin(ma * 1.3) * unit * 0.42,
      );
      canvas.drawCircle(
        mote,
        readyToHatch ? 2.0 : 1.3,
        Paint()
          ..color = (m.isEven ? shellAccent : brassColor).withValues(
            alpha: readyToHatch ? (0.55 + 0.35 * pulse) : 0.30,
          ),
      );
    }

    // 3. 悬浮棱面水晶节拍蛋体
    canvas.save();
    canvas.translate(eggCenter.dx, eggCenter.dy);
    canvas.rotate(wobble);
    final double scale = 1.0 + (readyToHatch ? pulse * 0.05 : pulse * 0.02);
    canvas.scale(scale, scale);

    final Path eggPath = Path()
      ..moveTo(0.0, -unit * 0.90)
      ..cubicTo(
        unit * 0.68,
        -unit * 0.72,
        unit * 0.76,
        unit * 0.34,
        unit * 0.48,
        unit * 0.72,
      )
      ..quadraticBezierTo(0.0, unit * 0.94, -unit * 0.48, unit * 0.72)
      ..cubicTo(
        -unit * 0.76,
        unit * 0.34,
        -unit * 0.68,
        -unit * 0.72,
        0.0,
        -unit * 0.90,
      )
      ..close();

    final Color shellLight = isLight
        ? const Color(0xFFFFFEFA)
        : Color.lerp(const Color(0xFF33436E), shellAccent, 0.28)!;
    final Color shellDeep = isLight
        ? Color.lerp(const Color(0xFFE6DEC9), shellAccent, 0.22)!
        : const Color(0xFF141C32);

    canvas.drawPath(
      eggPath,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(-unit * 0.22, -unit * 0.26),
          unit * 1.32,
          <Color>[shellLight, shellDeep],
        ),
    );
    canvas.drawPath(
      eggPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = readyToHatch ? 2.1 : 1.5
        ..color = readyToHatch ? brassColor : outlineColor,
    );

    // 水晶棱面高光与谐音脉络
    final Path crack = Path()
      ..moveTo(-unit * 0.20, -unit * 0.28)
      ..lineTo(-unit * 0.02, -unit * 0.05)
      ..lineTo(unit * 0.16, -unit * 0.16)
      ..lineTo(unit * 0.03, unit * 0.18)
      ..lineTo(unit * 0.22, unit * 0.36);
    canvas.drawPath(
      crack,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = shellAccent.withValues(
          alpha: readyToHatch ? (0.82 + 0.18 * pulse) : 0.54,
        ),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(_LuminantKinEggPainter oldDelegate) {
    return oldDelegate.shellAccent != shellAccent ||
        oldDelegate.brassColor != brassColor ||
        oldDelegate.outlineColor != outlineColor ||
        oldDelegate.beatPhase != beatPhase ||
        oldDelegate.time != time ||
        oldDelegate.readyToHatch != readyToHatch ||
        oldDelegate.isLight != isLight;
  }
}

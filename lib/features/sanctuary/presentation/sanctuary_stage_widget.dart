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
/// 【职责说明】将 `KinSpecies`、`KinEvolutionTier`、`KinMood` 安全转换为 `KinCreaturePainter` 所需的纯渲染参数与声部主题色。
/// 【设计模式】适配器模式（Adapter）静态转换工具。
/// 【设计原则】依赖倒置原则（DIP）与单一职责原则（SRP），避免核心模型反向依赖设计系统。
abstract final class SanctuaryVisualBridge {
  /// 将核心层灵宠种族转换为 120Hz 绘制器视觉物种枚举。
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

  /// 返回对应灵宠乐器声部的专属光环强调色（强化浅色羊皮纸主题下的宝石级高对比度）。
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

/// 庇护所四声部谐音温室活体乐团舞台组件。
///
/// 【职责说明】承载 Impeller `sanctuary_aura.frag` 能量场、温室穹顶拱廊与五线谱声波舞台背景以及四座灵宠共鸣台座，同步节拍呼吸并分发抚摸、孵蛋、静音与独奏操作。
/// 【设计模式】组合视图模式（Composite Widget）结合装饰器链（Decorator Chain）与插画背景绘制器。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），兼顾 iPhone 首屏紧凑节奏与 iPad 宽屏温室纵深感。
class SanctuaryEnsembleStageWidget extends StatelessWidget {
  /// 创建庇护所四声部谐音温室活体乐团舞台组件。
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

  /// 是否启用宽屏平板舒展型温室壁龛高度。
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

    return KinCard(
      padding: EdgeInsets.zero,
      decorators: <IKinSurfaceDecorator>[
        GrainAuraDecorator(
          shader: auraShader,
          time: runtimeFrame.elapsedTimeSec,
          beatPhase: runtimeFrame.beatPhase,
        ),
        BeatGlowDecorator(
          beatPhase: runtimeFrame.beatPhase,
          intensity: isPlaying ? 0.95 : 0.35,
        ),
        const HardBevelDecorator(),
      ],
      child: CustomPaint(
        painter: _ConservatoryStageBackdropPainter(
          primaryColor: theme.colors.primary,
          accentColor: theme.colors.accent,
          borderColor: theme.colors.borderStrong,
          beatPhase: runtimeFrame.beatPhase,
          time: runtimeFrame.elapsedTimeSec,
          isPlaying: isPlaying,
          isLight: theme.isLight,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            expandedStage ? theme.spacing.sm : theme.spacing.xs,
            expandedStage ? 10.0 : 6.0,
            expandedStage ? theme.spacing.sm : theme.spacing.xs,
            expandedStage ? 10.0 : 7.0,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  KinGlyphIcon(
                    glyph: KinIconGlyph.musicNote,
                    size: 15.0,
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
                        letterSpacing: 0.45,
                      ),
                    ),
                  ),
                  KinBadge(
                    label: '${runtimeFrame.currentBpm.round()} BPM',
                    tone: isPlaying ? KinBadgeTone.accent : KinBadgeTone.neutral,
                    compact: true,
                  ),
                ],
              ),
              SizedBox(height: expandedStage ? 8.0 : 5.0),
              _buildPedestalRow(context, topPair),
              SizedBox(height: expandedStage ? 8.0 : 6.0),
              _buildPedestalRow(context, bottomPair),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建双列等宽的灵宠共鸣台座行。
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

  /// 构建单座绑定完整状态与回调的灵宠台座卡片。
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

/// 谐音温室穹顶拱廊、圆形剧场台座地辉与五线谱声波彩带绘制器。
class _ConservatoryStageBackdropPainter extends CustomPainter {
  /// 构造谐音温室舞台插画背景绘制器。
  const _ConservatoryStageBackdropPainter({
    required this.primaryColor,
    required this.accentColor,
    required this.borderColor,
    required this.beatPhase,
    required this.time,
    required this.isPlaying,
    required this.isLight,
  });

  /// 温室天窗主金辉色调。
  final Color primaryColor;

  /// 五线谱声波辅共鸣色调。
  final Color accentColor;

  /// 穹顶拱肋结构线颜色。
  final Color borderColor;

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
    final double pulse = isPlaying ? math.exp(-3.6 * (beatPhase % 1.0)) : 0.2;

    // 1. 顶部穹顶暖光天窗散射光场
    final Offset domeOrigin = Offset(w * 0.5, h * 0.08);
    final double domeRadius = math.max(w, h) * 0.78;
    canvas.drawCircle(
      domeOrigin,
      domeRadius,
      Paint()
        ..shader = ui.Gradient.radial(
          domeOrigin,
          domeRadius,
          <Color>[
            primaryColor.withValues(
              alpha: (isLight ? 0.14 : 0.18) + 0.05 * pulse,
            ),
            accentColor.withValues(alpha: isLight ? 0.06 : 0.08),
            primaryColor.withValues(alpha: 0.0),
          ],
          const <double>[0.0, 0.52, 1.0],
        ),
    );

    // 2. 双层哥特植物温室观测拱廊肋架
    final Paint archPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = primaryColor.withValues(alpha: isLight ? 0.24 : 0.22);
    final Path outerArch = Path()
      ..moveTo(w * 0.04, h * 0.52)
      ..quadraticBezierTo(w * 0.06, h * 0.05, w * 0.5, h * 0.03)
      ..quadraticBezierTo(w * 0.94, h * 0.05, w * 0.96, h * 0.52);
    canvas.drawPath(outerArch, archPaint);

    final Path innerArch = Path()
      ..moveTo(w * 0.14, h * 0.46)
      ..quadraticBezierTo(w * 0.18, h * 0.11, w * 0.5, h * 0.08)
      ..quadraticBezierTo(w * 0.82, h * 0.11, w * 0.86, h * 0.46);
    canvas.drawPath(
      innerArch,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = borderColor.withValues(alpha: isLight ? 0.28 : 0.24),
    );

    // 3. 舞台中央椭圆形共鸣地台光环
    final Rect daisOval = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.56),
      width: w * 0.88,
      height: h * 0.66,
    );
    canvas.drawOval(
      daisOval,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15
        ..color = accentColor.withValues(
          alpha: (isLight ? 0.22 : 0.20) + 0.08 * pulse,
        ),
    );

    // 4. 贯穿上下两排台座之间的五线谱谐音流动声波
    final double staffCenterY = h * 0.54;
    const int staffLines = 5;
    for (int line = 0; line < staffLines; line++) {
      final double yOffset = (line - 2) * 4.5;
      final Path wavePath = Path();
      const int segments = 24;
      for (int s = 0; s <= segments; s++) {
        final double t = s / segments;
        final double x = w * t;
        final double envelope = math.sin(t * math.pi);
        final double wave = math.sin(
              t * math.pi * 3.0 + time * 1.8 + line * 0.45 + beatPhase * 3.14,
            ) *
            (4.5 + 3.5 * pulse) *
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
          ..strokeWidth = line == 2 ? 1.35 : 0.95
          ..color = staffColor.withValues(
            alpha: (isLight ? 0.26 : 0.24) + 0.10 * pulse,
          ),
      );
    }

    // 五线谱中心谐音星芒锚点
    final Offset keystone = Offset(w * 0.5, staffCenterY);
    canvas.drawCircle(
      keystone,
      3.2 + 1.4 * pulse,
      Paint()
        ..color = primaryColor.withValues(alpha: isLight ? 0.45 : 0.52),
    );
  }

  @override
  bool shouldRepaint(_ConservatoryStageBackdropPainter oldDelegate) {
    return oldDelegate.beatPhase != beatPhase ||
        oldDelegate.time != time ||
        oldDelegate.isPlaying != isPlaying ||
        oldDelegate.isLight != isLight ||
        oldDelegate.primaryColor != primaryColor;
  }
}

/// 单只音律灵宠的温室壁龛互动台座与紧凑触感声部胶囊卡片。
///
/// 【职责说明】已解锁时渲染高对比星盘刻度光环、120Hz 灵宠精灵、速度敏感抚摸热区及紧凑 >=48dp 热区的触感 Mute/Solo 胶囊；未解锁时渲染呼吸发光灵蛋与碎片孵化胶囊。
/// 【设计模式】状态化交互视图组件（Stateful Interactive Widget）。
/// 【设计原则】单一职责原则（SRP）与无障碍触控原则（所有按钮最小物理热区 >= 48x48dp，视觉紧凑且宽屏绝不拉伸成宽条）。
class SanctuaryPedestalTile extends StatefulWidget {
  /// 创建单座灵宠温室壁龛互动台座。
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

  /// 是否处于宽屏平板舒展型壁龛尺寸模式。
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
    final Color borderColor = widget.isSelected
        ? theme.colors.primary
        : Color.lerp(theme.colors.borderStrong, stemColor, 0.32)!;
    final double stageStackHeight = widget.expandedStage ? 142.0 : 112.0;
    final double alcoveHeight = widget.expandedStage ? 110.0 : 84.0;

    final Color tileSurface = theme.isLight
        ? Color.lerp(
            theme.colors.surface,
            stemColor,
            widget.isSelected ? 0.08 : 0.04,
          )!
        : Color.lerp(
            theme.colors.surfaceElevated,
            stemColor,
            widget.isSelected ? 0.12 : 0.05,
          )!
            .withValues(alpha: 0.90);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: tileSurface,
        borderRadius: BorderRadius.circular(theme.surface.cardRadius - 2.0),
        border: Border.all(
          color: borderColor,
          width: widget.isSelected
              ? theme.surface.strongStrokeWidth
              : theme.surface.strokeWidth,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          7.0,
          widget.expandedStage ? 7.0 : 5.0,
          7.0,
          widget.expandedStage ? 6.0 : 3.0,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onSelect,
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
                                : theme.colors.inkMuted.withValues(alpha: 0.45),
                            shape: BoxShape.circle,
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
                            fontSize: 13.5,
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
                  const SizedBox(height: 1.5),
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
                          fontSize: 10.5,
                          letterSpacing: 0.2,
                          color: theme.colors.inkSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 2.0),
            SizedBox(
              height: stageStackHeight,
              child: Stack(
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
      ),
    );
  }

  /// 构建底部紧凑型双声部触感胶囊控制栏（视觉高度 26dp、真实触控热区 >=48x48dp，宽屏不横向暴涨）。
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
              maxWidth: 96.0,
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
              maxWidth: 92.0,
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

  /// 构建未解锁灵蛋底部的紧凑型孵化触感胶囊（真实触控热区 >=48x48dp）。
  Widget _buildCompactHatchPillBar(
    KinThemeData theme,
    KinCompanionState kin,
  ) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: 48.0,
          minHeight: 48.0,
          maxWidth: 148.0,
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

  /// 构建支持点击切换与拖拽抚摸的活体灵宠温室壁龛画布。
  Widget _buildUnlockedPetZone({
    required KinThemeData theme,
    required KinCompanionState kin,
    required Color stemColor,
    required double zoneHeight,
  }) {
    final double spriteSize = widget.expandedStage ? 98.0 : 78.0;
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
              children: <Widget>[
                CustomPaint(
                  painter: _InstrumentWaveAuraPainter(
                    auraColor: stemColor,
                    borderColor: theme.colors.borderStrong,
                    beatPhase: widget.beatPhase,
                    stemGlow: widget.stemGlow,
                    isAudible: widget.isAudible,
                    isSelected: widget.isSelected,
                    isLight: theme.isLight,
                  ),
                ),
                Center(
                  child: SizedBox(
                    width: spriteSize,
                    height: spriteSize,
                    child: CustomPaint(
                      painter: KinCreaturePainter(
                        species: SanctuaryVisualBridge.toVisualSpecies(
                          kin.species,
                        ),
                        evolutionTier: SanctuaryVisualBridge.toTierIndex(
                          kin.evolutionTier,
                        ),
                        mood: SanctuaryVisualBridge.toVisualMood(kin.mood),
                        beatPhase: widget.isAudible ? widget.beatPhase : 0.0,
                        petOffset: widget.petOffset,
                        time: widget.elapsedTimeSec,
                        isLight: theme.isLight,
                      ),
                    ),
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

  /// 构建尚未解锁灵宠的发光脉动灵蛋画布。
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

/// 台座底部紧凑触感胶囊语义色调。
enum _AudioPillTone {
  /// 常态次级混音胶囊。
  neutral,

  /// 独奏或可孵化主强调激活胶囊。
  primaryActive,

  /// 已静音警示红激活胶囊。
  dangerActive,
}

/// 台座底部 >=48dp 物理触控热区、26dp 视觉胶囊高度的精致声部控制按钮。
class _PedestalTactilePill extends StatefulWidget {
  /// 构造台座紧凑触感声部控制胶囊。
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
      _AudioPillTone.primaryActive => (c.primary, c.onPrimary, c.primary),
      _AudioPillTone.dangerActive => (c.danger, c.onDanger, c.danger),
      _AudioPillTone.neutral => (
          theme.isLight
              ? c.surface
              : c.canvas.withValues(alpha: 0.78),
          c.inkPrimary,
          Color.lerp(c.borderStrong, widget.accentColor, 0.35)!,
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
                padding: const EdgeInsets.only(bottom: 1.5),
                child: SizedBox(
                  height: 26.0,
                  width: double.infinity,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius:
                          BorderRadius.circular(theme.surface.pillRadius),
                      border: Border.all(
                        color: border,
                        width: widget.tone == _AudioPillTone.neutral
                            ? 1.25
                            : 1.5,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 7.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          if (widget.leadingGlyph != null) ...<Widget>[
                            KinGlyphIcon(
                              glyph: widget.leadingGlyph!,
                              size: 11.5,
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
                                fontSize: 11.2,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.25,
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

/// 温室壁龛拱窗、地台底座与高对比双环径向音律刻度盘绘制器。
class _InstrumentWaveAuraPainter extends CustomPainter {
  /// 构造温室壁龛与高对比径向音律刻度盘绘制器。
  const _InstrumentWaveAuraPainter({
    required this.auraColor,
    required this.borderColor,
    required this.beatPhase,
    required this.stemGlow,
    required this.isAudible,
    required this.isSelected,
    required this.isLight,
  });

  /// 灵宠声部专属光环色调。
  final Color auraColor;

  /// 辅助金属刻度边框颜色。
  final Color borderColor;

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
    final Offset center = Offset(size.width * 0.5, size.height * 0.50);
    final double baseR = math.min(size.width, size.height) * 0.40;

    // 1. 温室壁龛圆形观测底盘（在 Sunlit Meadow 象牙底上提供温润衬底，令 Vesper/Chime 刻度鲜明跳出）
    final Color medallionFill = isLight
        ? Color.lerp(const Color(0xFFE7DFCB), auraColor, 0.16)!
        : Color.lerp(const Color(0xFF0E1424), auraColor, 0.14)!;
    canvas.drawCircle(
      center,
      baseR * 1.04,
      Paint()..color = medallionFill.withValues(alpha: isLight ? 0.88 : 0.72),
    );
    canvas.drawCircle(
      center,
      baseR * 1.05,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = borderColor.withValues(alpha: isLight ? 0.34 : 0.26),
    );

    // 2. 灵宠脚下椭圆形温室共鸣石台底座
    final Rect plinthRect = Rect.fromCenter(
      center: Offset(center.dx, size.height * 0.86),
      width: baseR * 1.85,
      height: baseR * 0.38,
    );
    canvas.drawOval(
      plinthRect,
      Paint()
        ..color = auraColor.withValues(
          alpha: isAudible ? (isLight ? 0.24 : 0.26) : 0.10,
        ),
    );
    canvas.drawOval(
      plinthRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = auraColor.withValues(
          alpha: isAudible ? (isLight ? 0.62 : 0.50) : 0.24,
        ),
    );

    // 3. 高对比双层同心星盘刻度圈（即使静音也保留清晰星盘结构）
    canvas.drawCircle(
      center,
      baseR * 0.72,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isLight ? 1.35 : 1.1
        ..color = auraColor.withValues(
          alpha: isAudible ? (isLight ? 0.44 : 0.34) : (isLight ? 0.26 : 0.18),
        ),
    );
    canvas.drawCircle(
      center,
      baseR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 2.2 : (isLight ? 1.9 : 1.5)
        ..color = auraColor.withValues(
          alpha: isAudible ? (isLight ? 0.76 : 0.56) : (isLight ? 0.35 : 0.24),
        ),
    );

    if (!isAudible) {
      return;
    }

    final double beatPulse = math.exp(-3.8 * (beatPhase % 1.0));
    final double energy = (0.38 + beatPulse * 0.46 + stemGlow * 0.55).clamp(
      0.0,
      1.38,
    );

    // 4. 节拍扩散声波外环
    final double expandingR = baseR * (0.94 + 0.34 * (beatPhase % 1.0));
    canvas.drawCircle(
      center,
      expandingR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isLight ? 2.1 : 1.8
        ..color = auraColor.withValues(
          alpha: ((1.0 - (beatPhase % 1.0)) * (isLight ? 0.68 : 0.58))
              .clamp(0.0, 1.0),
        ),
    );

    // 5. 20 根高对比径向均衡器刻度辐条（在浅色象牙主题下提升至 0.88 不透明度与 2.2 线宽）
    const int barCount = 20;
    final Paint spokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = isLight ? 2.2 : 1.9
      ..strokeCap = StrokeCap.round
      ..color = auraColor.withValues(alpha: isLight ? 0.88 : 0.72);

    for (int i = 0; i < barCount; i++) {
      final double angle = (i / barCount) * math.pi * 2.0;
      final bool isCardinal = i % 5 == 0;
      final double harmonic =
          0.5 + 0.5 * math.sin(angle * 3.0 + beatPhase * 6.28);
      final double inner = baseR * (isCardinal ? 0.82 : 0.89);
      final double outer =
          baseR + (3.2 + (isCardinal ? 8.5 : 6.8) * harmonic * energy);
      canvas.drawLine(
        Offset(
          center.dx + math.cos(angle) * inner,
          center.dy + math.sin(angle) * inner,
        ),
        Offset(
          center.dx + math.cos(angle) * outer,
          center.dy + math.sin(angle) * outer,
        ),
        spokePaint,
      );
    }
  }

  @override
  bool shouldRepaint(_InstrumentWaveAuraPainter oldDelegate) {
    return oldDelegate.auraColor != auraColor ||
        oldDelegate.borderColor != borderColor ||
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
    final Offset origin = Offset(size.width * 0.5, size.height * 0.45);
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

/// 未解锁音律灵宠的发光脉动蛋体绘制器。
class _LuminantKinEggPainter extends CustomPainter {
  /// 构造发光脉动灵宠蛋体绘制器。
  const _LuminantKinEggPainter({
    required this.shellAccent,
    required this.outlineColor,
    required this.beatPhase,
    required this.time,
    required this.readyToHatch,
    required this.isLight,
  });

  /// 蛋体裂纹与符文辉光色。
  final Color shellAccent;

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
    final double unit = math.min(size.width, size.height) * 0.42;
    final double pulse = math.exp(-4.0 * (beatPhase % 1.0));
    final double wobble = readyToHatch ? math.sin(time * 6.5) * 0.07 : 0.0;
    final Offset center = Offset(size.width * 0.5, size.height * 0.52);

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, size.height * 0.86),
        width: unit * 1.25,
        height: unit * 0.28,
      ),
      Paint()
        ..color = outlineColor.withValues(alpha: isLight ? 0.26 : 0.36),
    );

    if (readyToHatch) {
      canvas.drawCircle(
        center,
        unit * (0.92 + 0.14 * pulse),
        Paint()
          ..color = shellAccent.withValues(alpha: isLight ? 0.24 : 0.30)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 9.0),
      );
    }

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(wobble);
    final double scale = 1.0 + (readyToHatch ? pulse * 0.05 : pulse * 0.02);
    canvas.scale(scale, scale);

    final Path eggPath = Path()
      ..moveTo(0.0, -unit * 0.88)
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
        -unit * 0.88,
      )
      ..close();

    final Color shellLight =
        isLight ? const Color(0xFFFFFCF5) : const Color(0xFF283455);
    final Color shellDeep =
        isLight ? const Color(0xFFE2D8BF) : const Color(0xFF151C30);

    canvas.drawPath(
      eggPath,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(-unit * 0.2, -unit * 0.25),
          unit * 1.3,
          <Color>[shellLight, shellDeep],
        ),
    );

    canvas.drawPath(
      eggPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = readyToHatch ? 2.2 : 1.6
        ..color = readyToHatch ? shellAccent : outlineColor,
    );

    final Path crack = Path()
      ..moveTo(-unit * 0.22, -unit * 0.26)
      ..lineTo(-unit * 0.04, -unit * 0.05)
      ..lineTo(unit * 0.14, -unit * 0.16)
      ..lineTo(unit * 0.04, unit * 0.18)
      ..lineTo(unit * 0.24, unit * 0.34);
    canvas.drawPath(
      crack,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = shellAccent.withValues(
          alpha: readyToHatch ? (0.78 + 0.22 * pulse) : 0.52,
        ),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(_LuminantKinEggPainter oldDelegate) {
    return oldDelegate.shellAccent != shellAccent ||
        oldDelegate.outlineColor != outlineColor ||
        oldDelegate.beatPhase != beatPhase ||
        oldDelegate.time != time ||
        oldDelegate.readyToHatch != readyToHatch ||
        oldDelegate.isLight != isLight;
  }
}

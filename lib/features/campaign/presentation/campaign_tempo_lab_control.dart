import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../core/core.dart';
import '../../../design_system/design_system.dart';
import '../../combat/combat.dart';
import '../domain/campaign_models.dart';

/// 战役关卡、每日谐音试炼与无尽安可统一启动回调签名。
///
/// 【职责说明】向宿主壳层传递玩家确认开战时的目标曲目规格、防双算后的战斗舞台配置、练习倍速及试炼/安可上下文。
/// 【设计模式】回调策略契约（Callback Strategy Signature）。
/// 【设计原则】接口隔离原则（ISP）与依赖倒置原则（DIP），使战役星图与战斗路由容器保持松耦合。
typedef CampaignLaunchStageCallback = void Function(
  CampaignStageSpec stage,
  CombatStageConfig config,
  double tempoScale,
  bool isDailyTrial,
  bool isEncore,
  int encoreWave,
);

/// 战前与竞技场共享的曲速练习调校器组件（0.75x..1.15x）。
///
/// 【职责说明】封装高精度练习倍速 `KinSlider`、零截断三档快捷调速胶囊（0.75x Practice / 1.0x Normal / 1.15x Tempo+）与等效 BPM 实时换算展示。
/// 【设计模式】受控复合视图组件（Controlled Composite Widget）。
/// 【设计原则】单一职责原则（SRP）与复用消除重复原则（DRY），供星图战前抽屉与安可大厅共享同一零省略号交互体验。
class CampaignTempoLabControl extends StatelessWidget {
  /// 构造曲速练习调校器组件。
  const CampaignTempoLabControl({
    required this.tempoScale,
    required this.onTempoChanged,
    this.baseBpm,
    this.sliderKey,
    super.key,
  });

  /// 当前练习曲速倍率（0.75..1.15）。
  final double tempoScale;

  /// 倍速变更回调。
  final ValueChanged<double> onTempoChanged;

  /// 可选当前选定曲目的基准 BPM，用于换算实时等效 BPM。
  final int? baseBpm;

  /// 可选滑块测试定位键。
  final Key? sliderKey;

  /// 判断当前倍速是否命中指定预设档位。
  bool _isNearPreset(double target) => (tempoScale - target).abs() < 0.015;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final double safeTempo = tempoScale.clamp(
      AudioLatencyProfile.minTempoScale,
      AudioLatencyProfile.maxTempoScale,
    );
    final String speedText = '${safeTempo.toStringAsFixed(2)}x';
    final String bpmSuffix = baseBpm != null
        ? ' • ${(baseBpm! * safeTempo).round()} BPM'
        : '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            KinGlyphIcon(
              glyph: KinIconGlyph.musicNote,
              size: 16.0,
              color: theme.colors.accent,
            ),
            SizedBox(width: theme.spacing.xs),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Practice Speed Lab',
                    maxLines: 1,
                    style: theme.typography.label.copyWith(
                      color: theme.colors.inkPrimary,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: theme.spacing.xs),
            KinBadge(
              label: '$speedText$bpmSuffix',
              tone: _isNearPreset(1.0)
                  ? KinBadgeTone.primary
                  : (safeTempo < 1.0
                      ? KinBadgeTone.accent
                      : KinBadgeTone.warning),
              compact: true,
            ),
          ],
        ),
        SizedBox(height: theme.spacing.xxs),
        KinSlider(
          key: sliderKey,
          value: safeTempo,
          min: AudioLatencyProfile.minTempoScale,
          max: AudioLatencyProfile.maxTempoScale,
          divisions: 8,
          semanticLabel: 'Practice Speed Multiplier',
          onChanged: onTempoChanged,
        ),
        SizedBox(height: theme.spacing.xxs),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final List<Widget> pills = <Widget>[
              _TempoPresetPill(
                label: '0.75x Practice',
                selected: _isNearPreset(0.75),
                onPressed: () => onTempoChanged(0.75),
              ),
              _TempoPresetPill(
                label: '1.0x Normal',
                selected: _isNearPreset(1.0),
                onPressed: () => onTempoChanged(1.0),
              ),
              _TempoPresetPill(
                label: '1.15x Tempo+',
                selected: _isNearPreset(1.15),
                onPressed: () => onTempoChanged(1.15),
              ),
            ];

            if (constraints.maxWidth >= 260.0) {
              return Row(
                children: <Widget>[
                  Expanded(child: pills[0]),
                  const SizedBox(width: 6.0),
                  Expanded(child: pills[1]),
                  const SizedBox(width: 6.0),
                  Expanded(child: pills[2]),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                pills[0],
                const SizedBox(height: 6.0),
                pills[1],
                const SizedBox(height: 6.0),
                pills[2],
              ],
            );
          },
        ),
      ],
    );
  }
}

/// 零截断曲速预设触控胶囊按钮（强制 >= 48x48dp 热区并自适应缩字防省略号）。
class _TempoPresetPill extends StatefulWidget {
  /// 构造零截断曲速预设触控胶囊按钮。
  const _TempoPresetPill({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  /// 预设档位完整英文文案（如 `0.75x Practice`）。
  final String label;

  /// 当前是否命中该预设速度档位。
  final bool selected;

  /// 点击切换速度回调。
  final VoidCallback onPressed;

  @override
  State<_TempoPresetPill> createState() => _TempoPresetPillState();
}

class _TempoPresetPillState extends State<_TempoPresetPill> {
  /// 当前按钮是否处于手指按压态。
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final KinColorTokens c = theme.colors;
    final double minTarget = theme.spacing.minTouchTarget;

    final Color bg = widget.selected ? c.primary : c.surfaceElevated;
    final Color fg = widget.selected ? c.onPrimary : c.inkPrimary;
    final Color border = widget.selected ? c.primary : c.borderStrong;

    return Semantics(
      button: true,
      selected: widget.selected,
      enabled: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onPressed,
        child: AnimatedScale(
          scale: _pressed ? 0.96 : 1.0,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOutCubic,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: minTarget,
              minWidth: minTarget,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: bg,
                borderRadius:
                    BorderRadius.circular(theme.surface.controlRadius),
                border: Border.all(
                  color: border,
                  width: widget.selected
                      ? theme.surface.strokeWidth
                      : theme.surface.strongStrokeWidth,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6.0,
                  vertical: 8.0,
                ),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      style: theme.typography.label.copyWith(
                        fontSize: 12.5,
                        fontWeight:
                            widget.selected ? FontWeight.w700 : FontWeight.w600,
                        color: fg,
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

/// 关卡三星星芒评价矢量簇组件。
///
/// 【职责说明】以纯 `CustomPainter` 绘制单关 0..3 星完成度徽记，不依赖任何外部字体或 Material 图标。
/// 【设计模式】自绘无状态视图组件（CustomPainter Stateless Widget）。
/// 【设计原则】单一职责原则（SRP），提供清晰可辨的金色实心星与未获得暗框星对比。
class CampaignStarCluster extends StatelessWidget {
  /// 构造关卡三星星芒簇组件。
  const CampaignStarCluster({
    required this.earnedStars,
    this.maxStars = 3,
    this.starSize = 15.0,
    super.key,
  });

  /// 当前已点亮的星级数量（0..3）。
  final int earnedStars;

  /// 总星级槽位上限（默认 3）。
  final int maxStars;

  /// 单颗星芒逻辑尺寸。
  final double starSize;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final int clampedEarned = earnedStars.clamp(0, maxStars);
    const double gap = 3.5;
    final double totalWidth =
        maxStars * starSize + math.max(0, maxStars - 1) * gap;

    return Semantics(
      label: '$clampedEarned of $maxStars stars earned',
      child: SizedBox(
        width: totalWidth,
        height: starSize + 2.0,
        child: CustomPaint(
          painter: _ThreeStarClusterPainter(
            earnedStars: clampedEarned,
            maxStars: maxStars,
            starSize: starSize,
            gap: gap,
            earnedFill: theme.colors.primary,
            earnedStroke: theme.colors.bevelHighlight,
            emptyStroke: theme.colors.borderStrong,
            emptyFill: theme.colors.surface,
          ),
        ),
      ),
    );
  }
}

/// 三星星芒簇底层路径绘制器。
class _ThreeStarClusterPainter extends CustomPainter {
  /// 构造三星星芒路径绘制器。
  const _ThreeStarClusterPainter({
    required this.earnedStars,
    required this.maxStars,
    required this.starSize,
    required this.gap,
    required this.earnedFill,
    required this.earnedStroke,
    required this.emptyStroke,
    required this.emptyFill,
  });

  /// 已点亮星级数。
  final int earnedStars;

  /// 总星级数。
  final int maxStars;

  /// 单颗星逻辑宽高。
  final double starSize;

  /// 相邻星之间的水平间距。
  final double gap;

  /// 已点亮星芒填充主色。
  final Color earnedFill;

  /// 已点亮星芒金属描边高光色。
  final Color earnedStroke;

  /// 未点亮星芒轮廓描边色。
  final Color emptyStroke;

  /// 未点亮星芒底色。
  final Color emptyFill;

  @override
  void paint(Canvas canvas, Size size) {
    final double cy = size.height * 0.5;
    final double outerR = starSize * 0.48;
    final double innerR = outerR * 0.44;

    for (int i = 0; i < maxStars; i++) {
      final double cx = i * (starSize + gap) + starSize * 0.5;
      final Path starPath = _buildStarPath(Offset(cx, cy), outerR, innerR);
      final bool earned = i < earnedStars;
      canvas.drawPath(
        starPath,
        Paint()
          ..style = PaintingStyle.fill
          ..color = earned ? earnedFill : emptyFill,
      );
      canvas.drawPath(
        starPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = earned ? 1.1 : 1.25
          ..strokeJoin = StrokeJoin.round
          ..color = earned ? earnedStroke : emptyStroke,
      );
    }
  }

  /// 构建五角星盘闭合几何路径。
  Path _buildStarPath(Offset center, double outerR, double innerR) {
    final Path path = Path();
    for (int p = 0; p < 10; p++) {
      final double angle = -math.pi / 2.0 + p * (math.pi / 5.0);
      final double radius = p.isEven ? outerR : innerR;
      final double x = center.dx + math.cos(angle) * radius;
      final double y = center.dy + math.sin(angle) * radius;
      if (p == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(_ThreeStarClusterPainter oldDelegate) {
    return oldDelegate.earnedStars != earnedStars ||
        oldDelegate.maxStars != maxStars ||
        oldDelegate.earnedFill != earnedFill ||
        oldDelegate.emptyStroke != emptyStroke;
  }
}

/// 紧凑星盘指标统计砖块组件。
///
/// 【职责说明】以统一高对比等宽数值和完整无截断英文微标签展示总星数、最高波次、最高得分与最高连击等关键指标。
/// 【设计模式】无状态展示原子组件（Stateless Display Atom）。
/// 【设计原则】单一职责原则（SRP），通过紧凑横向内边距与 `FittedBox(scaleDown)` 确保窄屏三列与平板网格均零省略号对齐。
class CampaignStatTile extends StatelessWidget {
  /// 构造星盘指标统计砖块。
  const CampaignStatTile({
    required this.label,
    required this.value,
    this.glyph,
    this.valueColor,
    super.key,
  });

  /// 英文指标微标签（例如 `Best Wave`、`Best Score`、`Max Combo`）。
  final String label;

  /// 等宽指标值字符串（例如 `12`、`18400`）。
  final String value;

  /// 可选前置自绘几何矢量图标。
  final KinIconGlyph? glyph;

  /// 可选自定义数值文本强调色。
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final Color accent = valueColor ?? theme.colors.primary;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colors.surface,
        borderRadius: BorderRadius.circular(theme.surface.controlRadius),
        border: Border.all(
          color: theme.colors.borderSubtle,
          width: theme.surface.strokeWidth,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: theme.spacing.xs,
          vertical: theme.spacing.xs,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                if (glyph != null) ...<Widget>[
                  KinGlyphIcon(glyph: glyph!, size: 12.0, color: accent),
                  const SizedBox(width: 3.5),
                ],
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: theme.typography.caption.copyWith(
                          color: theme.colors.inkSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4.0),
            Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  maxLines: 1,
                  style: theme.typography.monoMetric.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/kin_theme_scope.dart';
import '../theme/kin_theme_tokens.dart';

/// 非标分段选择器组件。
///
/// 【职责说明】提供最小触控高度 >= 48dp 的横向分段切换条，支持操控模式、难度档位或乐谱过滤切换，
/// 内置高对比激活胶囊与平滑过渡动画。
/// 【设计模式】受控视图组件（Controlled Stateless Widget）。
/// 【设计原则】单一职责原则（SRP）、接口隔离原则（ISP）。
class KinSegmentedBar extends StatelessWidget {
  /// 创建非标分段选择器。
  const KinSegmentedBar({
    required this.segments,
    required this.selectedIndex,
    required this.onSelected,
    this.minHeight = 48.0,
    super.key,
  });

  /// 分段英文标签列表（至少 2 项）。
  final List<String> segments;

  /// 当前选中的分段索引。
  final int selectedIndex;

  /// 分段切换回调。
  final ValueChanged<int> onSelected;

  /// 控件最小高度（强制下限 48.0dp）。
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final double enforcedHeight = math.max(minHeight, theme.spacing.minTouchTarget);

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
                  child: _KinSegmentItem(
                    label: segments[i],
                    selected: i == selectedIndex,
                    minHeight: math.max(enforcedHeight - 6.0, 42.0),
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

class _KinSegmentItem extends StatelessWidget {
  const _KinSegmentItem({
    required this.label,
    required this.selected,
    required this.minHeight,
    required this.onTap,
  });

  /// 当前分段项显示的英文标题。
  final String label;

  /// 当前分段项是否处于激活选中态。
  final bool selected;

  /// 分段子项最小触控高度。
  final double minHeight;

  /// 点击该分段项时的切换回调。
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final Color bg = selected ? theme.colors.primary : const Color(0x00000000);
    final Color fg = selected ? theme.colors.onPrimary : theme.colors.inkSecondary;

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
              borderRadius: BorderRadius.circular(theme.surface.controlRadius - 2.0),
            ),
            padding: EdgeInsets.symmetric(horizontal: theme.spacing.sm),
            alignment: Alignment.center,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.typography.label.copyWith(color: fg),
            ),
          ),
        ),
      ),
    );
  }
}

/// 自定义触控拖动滑块组件。
///
/// 【职责说明】以纯 `GestureDetector` + `CustomPainter` 实现零 Material 依赖的精确滑块，
/// 支持声画延迟校准（-120ms..+120ms）、音量调节与点击/拖拽交互，强制最小触控高度 >= 48dp。
/// 【设计模式】状态化交互控件（Stateful Widget）与自绘渲染委托。
/// 【设计原则】单一职责原则（SRP）、迪米特法则（LoD）。
class KinSlider extends StatefulWidget {
  /// 创建自定义拖动滑块。
  const KinSlider({
    required this.value,
    required this.onChanged,
    this.min = 0.0,
    this.max = 1.0,
    this.divisions,
    this.onChangeEnd,
    this.semanticLabel = 'Slider',
    this.minHeight = 48.0,
    super.key,
  });

  /// 当前滑块数值。
  final double value;

  /// 数值变化回调；为 `null` 时禁用交互。
  final ValueChanged<double>? onChanged;

  /// 最小值。
  final double min;

  /// 最大值。
  final double max;

  /// 可选离散刻度段数。
  final int? divisions;

  /// 拖拽结束时的最终回调。
  final ValueChanged<double>? onChangeEnd;

  /// 无障碍英文语义标签。
  final String semanticLabel;

  /// 最小触控高度（强制下限 48.0dp）。
  final double minHeight;

  @override
  State<KinSlider> createState() => _KinSliderState();
}

class _KinSliderState extends State<KinSlider> {
  static const double _thumbRadius = 11.0;
  bool _dragging = false;

  double get _normalizedValue {
    final double span = widget.max - widget.min;
    if (span <= 0.0) {
      return 0.0;
    }
    return ((widget.value - widget.min) / span).clamp(0.0, 1.0);
  }

  double _valueFromLocalDx(double localDx, double width) {
    final double usableWidth = math.max(1.0, width - _thumbRadius * 2.0);
    final double rawFraction = ((localDx - _thumbRadius) / usableWidth).clamp(0.0, 1.0);
    double fraction = rawFraction;
    if (widget.divisions != null && widget.divisions! > 0) {
      fraction = (rawFraction * widget.divisions!).round() / widget.divisions!;
    }
    return widget.min + fraction * (widget.max - widget.min);
  }

  void _emitPosition(Offset localPosition, double width) {
    final ValueChanged<double>? callback = widget.onChanged;
    if (callback == null) {
      return;
    }
    callback(_valueFromLocalDx(localPosition.dx, width));
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final double enforcedHeight = math.max(widget.minHeight, theme.spacing.minTouchTarget);
    final bool enabled = widget.onChanged != null;

    return Semantics(
      slider: true,
      enabled: enabled,
      label: widget.semanticLabel,
      value: widget.value.toStringAsFixed(2),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width = constraints.maxWidth.isFinite
              ? math.max(constraints.maxWidth, theme.spacing.minTouchTarget)
              : 200.0;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: enabled
                ? (TapDownDetails details) {
                    final double next = _valueFromLocalDx(details.localPosition.dx, width);
                    widget.onChanged?.call(next);
                    widget.onChangeEnd?.call(next);
                  }
                : null,
            onHorizontalDragStart: enabled
                ? (DragStartDetails details) {
                    setState(() => _dragging = true);
                    _emitPosition(details.localPosition, width);
                  }
                : null,
            onHorizontalDragUpdate: enabled
                ? (DragUpdateDetails details) {
                    _emitPosition(details.localPosition, width);
                  }
                : null,
            onHorizontalDragEnd: enabled
                ? (_) {
                    setState(() => _dragging = false);
                    widget.onChangeEnd?.call(widget.value);
                  }
                : null,
            onHorizontalDragCancel: enabled
                ? () => setState(() => _dragging = false)
                : null,
            child: SizedBox(
              width: width,
              height: enforcedHeight,
              child: CustomPaint(
                painter: _KinSliderPainter(
                  theme: theme,
                  fraction: _normalizedValue,
                  divisions: widget.divisions,
                  dragging: _dragging,
                  enabled: enabled,
                  thumbRadius: _thumbRadius,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _KinSliderPainter extends CustomPainter {
  const _KinSliderPainter({
    required this.theme,
    required this.fraction,
    required this.divisions,
    required this.dragging,
    required this.enabled,
    required this.thumbRadius,
  });

  /// 当前生效的双极主题数据包。
  final KinThemeData theme;

  /// 归一化后的滑块当前位置比例（0.0 ~ 1.0）。
  final double fraction;

  /// 可选离散刻度分段数量。
  final int? divisions;

  /// 当前滑块手柄是否处于拖拽按压态。
  final bool dragging;

  /// 滑块控件是否启用交互状态。
  final bool enabled;

  /// 菱形星盘滑块手柄基础半径。
  final double thumbRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final double cy = size.height * 0.5;
    final double trackLeft = thumbRadius;
    final double trackRight = math.max(trackLeft + 1.0, size.width - thumbRadius);
    final double trackWidth = trackRight - trackLeft;
    final double thumbX = trackLeft + trackWidth * fraction;

    // 轨道底槽
    final RRect trackRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(trackLeft, cy - 3.0, trackRight, cy + 3.0),
      const Radius.circular(3.0),
    );
    canvas.drawRRect(
      trackRect,
      Paint()..color = theme.colors.borderSubtle,
    );

    // 已激活轨道
    final RRect activeRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(trackLeft, cy - 3.5, thumbX, cy + 3.5),
      const Radius.circular(3.5),
    );
    canvas.drawRRect(
      activeRect,
      Paint()
        ..color = enabled
            ? theme.colors.primary
            : theme.colors.inkMuted.withValues(alpha: 0.45),
    );

    // 离散刻度点
    if (divisions != null && divisions! > 0) {
      final Paint tickPaint = Paint()..color = theme.colors.surfaceElevated;
      for (int i = 0; i <= divisions!; i++) {
        final double x = trackLeft + (trackWidth * i / divisions!);
        canvas.drawCircle(Offset(x, cy), 1.8, tickPaint);
      }
    }

    // 菱形星盘滑块手柄
    final double r = dragging ? thumbRadius + 2.0 : thumbRadius;
    final Path diamond = Path()
      ..moveTo(thumbX, cy - r)
      ..lineTo(thumbX + r, cy)
      ..lineTo(thumbX, cy + r)
      ..lineTo(thumbX - r, cy)
      ..close();
    canvas.drawPath(
      diamond,
      Paint()..color = enabled ? theme.colors.primary : theme.colors.inkMuted,
    );
    canvas.drawPath(
      diamond,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = theme.colors.onPrimary,
    );
  }

  @override
  bool shouldRepaint(_KinSliderPainter oldDelegate) {
    return oldDelegate.theme != theme ||
        oldDelegate.fraction != fraction ||
        oldDelegate.divisions != divisions ||
        oldDelegate.dragging != dragging ||
        oldDelegate.enabled != enabled;
  }
}

/// 计量条展示形态枚举。
///
/// 【职责说明】区分线性进度计量条与星盘弧形计量表两种渲染形态。
/// 【设计模式】策略分发标识（Strategy Discriminator）。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）。
enum KinGaugeStyle {
  /// 横向线性计量条（血条、共鸣槽、经验条）。
  linear,

  /// 240 度星盘弧形计量表（精准率、亲密度、蓄力值）。
  arc,
}

/// 非标线性与弧形计量条组件。
///
/// 【职责说明】以纯矢量绘制支持线性与星盘弧形两种高辨识度计量条，可选配英文标题与等宽数值标签。
/// 【设计模式】策略渲染组件（CustomPainter Strategy）。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）。
class KinProgressGauge extends StatelessWidget {
  /// 创建线性或弧形计量条组件。
  const KinProgressGauge({
    required this.progress,
    this.style = KinGaugeStyle.linear,
    this.label,
    this.valueText,
    this.fillColor,
    this.thickness = 10.0,
    this.arcSize = 76.0,
    super.key,
  });

  /// 当前进度值（自动裁剪至 0.0 ~ 1.0）。
  final double progress;

  /// 计量条绘制形态（线性或弧形）。
  final KinGaugeStyle style;

  /// 可选英文指标标题。
  final String? label;

  /// 可选英文或等宽数字文本（例如 `84%`、`120 BPM`）。
  final String? valueText;

  /// 自定义填充颜色，缺省读取主题主色或共鸣青色。
  final Color? fillColor;

  /// 线条粗细（线性模式高度 / 弧形模式描边宽度）。
  final double thickness;

  /// 弧形计量表的正方形逻辑尺寸。
  final double arcSize;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final double clamped = progress.clamp(0.0, 1.0);
    final Color activeColor = fillColor ?? theme.colors.accent;

    if (style == KinGaugeStyle.arc) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: arcSize,
            height: arcSize,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                CustomPaint(
                  size: Size.square(arcSize),
                  painter: _KinArcGaugePainter(
                    progress: clamped,
                    trackColor: theme.colors.borderSubtle,
                    fillColor: activeColor,
                    thickness: thickness,
                  ),
                ),
                if (valueText != null)
                  Text(
                    valueText!,
                    style: theme.typography.monoMetric.copyWith(fontSize: 13.5),
                  ),
              ],
            ),
          ),
          if (label != null) ...<Widget>[
            SizedBox(height: theme.spacing.xxs),
            Text(label!, style: theme.typography.caption),
          ],
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (label != null || valueText != null) ...<Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              if (label != null)
                Expanded(
                  child: Text(
                    label!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typography.bodySmall,
                  ),
                )
              else
                const SizedBox.shrink(),
              if (label != null && valueText != null)
                const SizedBox(width: 6.0),
              if (valueText != null)
                Flexible(
                  child: Text(
                    valueText!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: theme.typography.monoMetric,
                  ),
                ),
            ],
          ),
          SizedBox(height: theme.spacing.xxs),
        ],
        SizedBox(
          height: thickness,
          child: CustomPaint(
            painter: _KinLinearGaugePainter(
              progress: clamped,
              trackColor: theme.colors.borderSubtle,
              fillColor: activeColor,
              highlightColor: theme.colors.primary,
            ),
          ),
        ),
      ],
    );
  }
}

class _KinLinearGaugePainter extends CustomPainter {
  const _KinLinearGaugePainter({
    required this.progress,
    required this.trackColor,
    required this.fillColor,
    required this.highlightColor,
  });

  /// 归一化线性计量进度值（0.0 ~ 1.0）。
  final double progress;

  /// 计量条未填充底槽轨道颜色。
  final Color trackColor;

  /// 计量条已激活进度填充颜色。
  final Color fillColor;

  /// 四等分节拍刻度分割线颜色。
  final Color highlightColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Radius r = Radius.circular(size.height * 0.5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, r),
      Paint()..color = trackColor,
    );

    if (progress > 0.0) {
      final double fillW = math.max(size.height, size.width * progress);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0.0, 0.0, math.min(fillW, size.width), size.height),
          r,
        ),
        Paint()..color = fillColor,
      );
    }

    // 4 等分节拍刻度线
    final Paint tickPaint = Paint()
      ..color = highlightColor.withValues(alpha: 0.35)
      ..strokeWidth = 1.0;
    for (int i = 1; i <= 3; i++) {
      final double x = size.width * (i / 4.0);
      canvas.drawLine(Offset(x, 1.5), Offset(x, size.height - 1.5), tickPaint);
    }
  }

  @override
  bool shouldRepaint(_KinLinearGaugePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.highlightColor != highlightColor;
  }
}

class _KinArcGaugePainter extends CustomPainter {
  const _KinArcGaugePainter({
    required this.progress,
    required this.trackColor,
    required this.fillColor,
    required this.thickness,
  });

  /// 归一化弧形计量进度值（0.0 ~ 1.0）。
  final double progress;

  /// 星盘弧形底槽轨道颜色。
  final Color trackColor;

  /// 星盘弧形激活进度描边颜色。
  final Color fillColor;

  /// 弧形轨道与进度条描边粗细。
  final double thickness;

  @override
  void paint(Canvas canvas, Size size) {
    const double startAngle = math.pi * 0.8333;
    const double sweepTotal = math.pi * 1.3333;
    final Rect rect = (Offset.zero & size).deflate(thickness * 0.6);

    canvas.drawArc(
      rect,
      startAngle,
      sweepTotal,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness
        ..strokeCap = StrokeCap.round
        ..color = trackColor,
    );

    if (progress > 0.0) {
      canvas.drawArc(
        rect,
        startAngle,
        sweepTotal * progress,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = thickness
          ..strokeCap = StrokeCap.round
          ..color = fillColor,
      );
    }
  }

  @override
  bool shouldRepaint(_KinArcGaugePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.thickness != thickness;
  }
}

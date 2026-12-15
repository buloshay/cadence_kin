import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// 主题极性枚举。
///
/// 【职责说明】定义 Cadence Kin 双极设计语言的两套极性模式：暗夜星穹与晨光草甸。
/// 【设计模式】抽象工厂模式（Abstract Factory）的产品族变体标识。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）。
enum KinThemePolarity {
  /// 暗夜星穹（深色主题：深靛夜空、琥珀金与幽蓝青）。
  twilightConservatory,

  /// 晨光草甸（浅色主题：温润羊皮纸、深森墨与锻金松石）。
  sunlitMeadow,
}

/// 色彩令牌集合。
///
/// 【职责说明】集中承载背景、卡面、正文、主辅强调、语义状态、斜切描边与粒子发光等全套色彩令牌，
/// 并提供符合 WCAG 2.1 标准的相对亮度与对比度计算工具。
/// 【设计模式】抽象工厂模式（Abstract Factory）的具体产品对象与不可变值对象。
/// 【设计原则】单一职责原则（SRP）、依赖倒置原则（DIP）。
@immutable
class KinColorTokens {
  /// 创建不可变的色彩令牌集合。
  const KinColorTokens({
    required this.canvas,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceScrim,
    required this.inkPrimary,
    required this.inkSecondary,
    required this.inkMuted,
    required this.primary,
    required this.onPrimary,
    required this.accent,
    required this.onAccent,
    required this.danger,
    required this.onDanger,
    required this.success,
    required this.onSuccess,
    required this.warning,
    required this.onWarning,
    required this.borderSubtle,
    required this.borderStrong,
    required this.bevelHighlight,
    required this.bevelShadow,
    required this.glowPrimary,
    required this.glowAccent,
    required this.particleGold,
    required this.particleCyan,
    required this.particleEmber,
  });

  /// 页面最底层画布底色。
  final Color canvas;

  /// 一级卡片与容器表面底色。
  final Color surface;

  /// 浮起层、弹窗与交互控件表面底色。
  final Color surfaceElevated;

  /// 弹窗与新手引导聚光遮罩层底色。
  final Color surfaceScrim;

  /// 主正文与标题文字颜色。
  final Color inkPrimary;

  /// 次级说明与辅助正文文字颜色。
  final Color inkSecondary;

  /// 弱提示、副标签与占位文字颜色。
  final Color inkMuted;

  /// 主品牌强调色（按钮主填充、关键节拍光环）。
  final Color primary;

  /// 绘制在主强调色之上的高对比文字/图标色。
  final Color onPrimary;

  /// 次品牌共鸣色（连携技、音律轨迹、激活指示）。
  final Color accent;

  /// 绘制在次强调色之上的高对比文字/图标色。
  final Color onAccent;

  /// 危险警示与受击状态色。
  final Color danger;

  /// 绘制在危险色之上的高对比文字/图标色。
  final Color onDanger;

  /// 完美判定、正向养成与成功状态色。
  final Color success;

  /// 绘制在成功色之上的高对比文字/图标色。
  final Color onSuccess;

  /// 警示与过载预兆状态色。
  final Color warning;

  /// 绘制在警示色之上的高对比文字/图标色。
  final Color onWarning;

  /// 低对比细腻分割与卡片边框色。
  final Color borderSubtle;

  /// 聚焦、选中或斜切金属主边框色。
  final Color borderStrong;

  /// 硬斜角高光边线色。
  final Color bevelHighlight;

  /// 硬斜角暗部投影边线色。
  final Color bevelShadow;

  /// 主色调外发光颜色。
  final Color glowPrimary;

  /// 辅色调外发光颜色。
  final Color glowAccent;

  /// 黄金节拍粒子色调。
  final Color particleGold;

  /// 青色共鸣粒子色调。
  final Color particleCyan;

  /// 熔金余烬粒子色调。
  final Color particleEmber;

  /// 计算单个颜色的 WCAG 2.1 相对亮度（0.0 ~ 1.0）。
  static double relativeLuminance(Color color) {
    final double r = _linearizeChannel(color.r);
    final double g = _linearizeChannel(color.g);
    final double b = _linearizeChannel(color.b);
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  }

  /// 计算前景与背景颜色之间的 WCAG 对比度（1.0 ~ 21.0）。
  static double contrastRatio(Color foreground, Color background) {
    final Color effectiveFg = foreground.a < 1.0
        ? Color.alphaBlend(foreground, background)
        : foreground;
    final double l1 = relativeLuminance(effectiveFg);
    final double l2 = relativeLuminance(background);
    final double lighter = math.max(l1, l2);
    final double darker = math.min(l1, l2);
    return (lighter + 0.05) / (darker + 0.05);
  }

  static double _linearizeChannel(double channel) {
    if (channel <= 0.03928) {
      return channel / 12.92;
    }
    return math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
  }
}

/// 排版令牌集合。
///
/// 【职责说明】定义全应用统一的非标字阶体系，涵盖展示标题、乐谱标题、正文、标签与等宽数值样式。
/// 【设计模式】抽象工厂模式（Abstract Factory）的排版产品对象。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）。
@immutable
class KinTypography {
  /// 创建不可变的排版令牌集合。
  const KinTypography({
    required this.displayLarge,
    required this.displayMedium,
    required this.headline,
    required this.title,
    required this.body,
    required this.bodySmall,
    required this.label,
    required this.caption,
    required this.monoMetric,
  });

  /// 巨幅仪式与章节标题样式。
  final TextStyle displayLarge;

  /// 页面主视觉大标题样式。
  final TextStyle displayMedium;

  /// 区块主标题样式。
  final TextStyle headline;

  /// 卡片与弹窗标题样式。
  final TextStyle title;

  /// 标准正文样式。
  final TextStyle body;

  /// 次级说明与辅助正文样式。
  final TextStyle bodySmall;

  /// 按钮与导航标签样式。
  final TextStyle label;

  /// 徽章与辅助微标样式。
  final TextStyle caption;

  /// 等宽数字样式（BPM、连击数、毫秒校准值）。
  final TextStyle monoMetric;
}

/// 间距与触控尺寸令牌集合。
///
/// 【职责说明】统一维护布局节奏间距与 WCAG/移动端无障碍最小触控热区门槛。
/// 【设计模式】抽象工厂模式（Abstract Factory）的度量产品对象。
/// 【设计原则】单一职责原则（SRP）、迪米特法则（LoD）。
@immutable
class KinSpacing {
  /// 创建不可变的间距令牌集合。
  const KinSpacing({
    this.xxs = 4.0,
    this.xs = 8.0,
    this.sm = 12.0,
    this.md = 16.0,
    this.lg = 24.0,
    this.xl = 32.0,
    this.xxl = 48.0,
    this.minTouchTarget = 48.0,
    this.navDockHeight = 56.0,
  });

  /// 极小间距（4dp）。
  final double xxs;

  /// 紧凑间距（8dp）。
  final double xs;

  /// 小间距（12dp）。
  final double sm;

  /// 标准基准间距（16dp）。
  final double md;

  /// 区块大间距（24dp）。
  final double lg;

  /// 超大留白间距（32dp）。
  final double xl;

  /// 仪式级留白间距（48dp）。
  final double xxl;

  /// 可交互控件最小触控热区尺寸（48dp）。
  final double minTouchTarget;

  /// 底部悬浮非标导航坞最小高度（56dp）。
  final double navDockHeight;
}

/// 表面材质与几何风格令牌集合。
///
/// 【职责说明】描述卡片圆角、斜切角尺寸、金属描边粗细、粒子色调与胶片颗粒强度。
/// 【设计模式】抽象工厂模式（Abstract Factory）的表面材质产品对象。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）。
@immutable
class KinSurfaceStyle {
  /// 创建不可变的表面材质令牌集合。
  const KinSurfaceStyle({
    required this.cardRadius,
    required this.controlRadius,
    required this.pillRadius,
    required this.bevelCut,
    required this.strokeWidth,
    required this.strongStrokeWidth,
    required this.particleTintPrimary,
    required this.particleTintAccent,
    required this.grainOpacity,
    required this.isLight,
  });

  /// 常规卡片圆角半径。
  final double cardRadius;

  /// 按钮与控件圆角半径。
  final double controlRadius;

  /// 胶囊徽章圆角半径。
  final double pillRadius;

  /// 硬斜角切角深度（用于八边形星盘卡片与斜切金属框）。
  final double bevelCut;

  /// 标准细描边宽度。
  final double strokeWidth;

  /// 强调态粗描边宽度。
  final double strongStrokeWidth;

  /// 着色器与能量场主粒子色调。
  final Color particleTintPrimary;

  /// 着色器与能量场辅粒子色调。
  final Color particleTintAccent;

  /// 胶片颗粒纹理不透明度。
  final double grainOpacity;

  /// 是否为浅色极性表面。
  final bool isLight;
}

/// 完整主题数据包。
///
/// 【职责说明】将双极主题抽象工厂产出的色彩、排版、间距与表面材质令牌聚合为单一只读主题快照。
/// 【设计模式】抽象工厂模式（Abstract Factory）的组合产品与不可变值对象。
/// 【设计原则】单一职责原则（SRP）、依赖倒置原则（DIP）、迪米特法则（LoD）。
@immutable
class KinThemeData {
  /// 创建不可变的完整主题数据包。
  const KinThemeData({
    required this.polarity,
    required this.name,
    required this.colors,
    required this.typography,
    required this.spacing,
    required this.surface,
  });

  /// 当前主题极性。
  final KinThemePolarity polarity;

  /// 当前主题英文显示名称。
  final String name;

  /// 色彩令牌集合。
  final KinColorTokens colors;

  /// 排版令牌集合。
  final KinTypography typography;

  /// 间距与触控尺寸令牌集合。
  final KinSpacing spacing;

  /// 表面材质与几何风格令牌集合。
  final KinSurfaceStyle surface;

  /// 当前主题是否为晨光草甸浅色模式。
  bool get isLight => polarity == KinThemePolarity.sunlitMeadow;

  /// 当前主题是否为暗夜星穹深色模式。
  bool get isDark => polarity == KinThemePolarity.twilightConservatory;
}

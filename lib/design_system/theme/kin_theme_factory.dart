import 'package:flutter/widgets.dart';

import 'kin_theme_tokens.dart';

/// 双极主题抽象工厂接口。
///
/// 【职责说明】声明构建整套主题令牌族（色彩、排版、间距、表面材质）的抽象工厂契约，
/// 确保深浅两套视觉语言保持严格一致的结构与无障碍对比度契约。
/// 【设计模式】抽象工厂模式（Abstract Factory）。
/// 【设计原则】依赖倒置原则（DIP）、开闭原则（OCP）、接口隔离原则（ISP）。
abstract interface class IKinThemeFactory {
  /// 返回工厂对应的主题极性标识。
  KinThemePolarity get polarity;

  /// 返回工厂对应的主题英文名称。
  String get themeName;

  /// 生产色彩令牌集合。
  KinColorTokens createColors();

  /// 基于色彩令牌生产排版令牌集合。
  KinTypography createTypography(KinColorTokens colors);

  /// 生产间距与触控热区令牌集合。
  KinSpacing createSpacing();

  /// 基于色彩令牌生产表面材质与几何风格令牌集合。
  KinSurfaceStyle createSurfaceStyle(KinColorTokens colors);

  /// 组装完整的不可变主题数据包。
  KinThemeData buildTheme();
}

/// 暗夜星穹主题工厂（Dark Mode — Twilight Conservatory）。
///
/// 【职责说明】生产深靛夜空、子夜星盘卡面、琥珀金与幽蓝青双辉光配色的暗色主题家族，
/// 所有文本与按钮前景/背景对比度均满足 WCAG AA >= 4.5:1 硬门槛。
/// 【设计模式】抽象工厂模式（Abstract Factory）的具体工厂实现。
/// 【设计原则】单一职责原则（SRP）、里氏替换原则（LSP）。
class TwilightConservatoryFactory implements IKinThemeFactory {
  /// 创建暗夜星穹主题工厂实例。
  const TwilightConservatoryFactory();

  @override
  KinThemePolarity get polarity => KinThemePolarity.twilightConservatory;

  @override
  String get themeName => 'Twilight Conservatory';

  @override
  KinColorTokens createColors() {
    return const KinColorTokens(
      canvas: Color(0xFF0B0F1A),
      surface: Color(0xFF141A2C),
      surfaceElevated: Color(0xFF1D253D),
      surfaceScrim: Color(0xCC060912),
      inkPrimary: Color(0xFFF2F4FA),
      inkSecondary: Color(0xFFB4BFD6),
      inkMuted: Color(0xFF8D9BB8),
      primary: Color(0xFFF5B942),
      onPrimary: Color(0xFF0B0F1A),
      accent: Color(0xFF3EE8C8),
      onAccent: Color(0xFF0B0F1A),
      danger: Color(0xFFFF6B7A),
      onDanger: Color(0xFF0B0F1A),
      success: Color(0xFF4EE29A),
      onSuccess: Color(0xFF0B0F1A),
      warning: Color(0xFFF5B942),
      onWarning: Color(0xFF0B0F1A),
      borderSubtle: Color(0xFF283352),
      borderStrong: Color(0xFF4A5D8F),
      bevelHighlight: Color(0x99F5B942),
      bevelShadow: Color(0xAA05070E),
      glowPrimary: Color(0x88F5B942),
      glowAccent: Color(0x883EE8C8),
      particleGold: Color(0xFFF5B942),
      particleCyan: Color(0xFF3EE8C8),
      particleEmber: Color(0xFFFF7A59),
    );
  }

  @override
  KinTypography createTypography(KinColorTokens colors) {
    return _buildSharedTypography(colors);
  }

  @override
  KinSpacing createSpacing() => const KinSpacing();

  @override
  KinSurfaceStyle createSurfaceStyle(KinColorTokens colors) {
    return KinSurfaceStyle(
      cardRadius: 16.0,
      controlRadius: 12.0,
      pillRadius: 999.0,
      bevelCut: 10.0,
      strokeWidth: 1.25,
      strongStrokeWidth: 2.0,
      particleTintPrimary: colors.particleGold,
      particleTintAccent: colors.particleCyan,
      grainOpacity: 0.06,
      isLight: false,
    );
  }

  @override
  KinThemeData buildTheme() {
    final KinColorTokens colors = createColors();
    return KinThemeData(
      polarity: polarity,
      name: themeName,
      colors: colors,
      typography: createTypography(colors),
      spacing: createSpacing(),
      surface: createSurfaceStyle(colors),
    );
  }
}

/// 晨光草甸主题工厂（Light Mode — Sunlit Meadow）。
///
/// 【职责说明】生产温润羊皮纸、亚麻白卡面、深森墨、锻金与松石青配色的植物谱表浅色主题家族，
/// 所有文本与按钮前景/背景对比度均满足 WCAG AA >= 4.5:1 硬门槛。
/// 【设计模式】抽象工厂模式（Abstract Factory）的具体工厂实现。
/// 【设计原则】单一职责原则（SRP）、里氏替换原则（LSP）。
class SunlitMeadowFactory implements IKinThemeFactory {
  /// 创建晨光草甸主题工厂实例。
  const SunlitMeadowFactory();

  @override
  KinThemePolarity get polarity => KinThemePolarity.sunlitMeadow;

  @override
  String get themeName => 'Sunlit Meadow';

  @override
  KinColorTokens createColors() {
    return const KinColorTokens(
      canvas: Color(0xFFF7F3EA),
      surface: Color(0xFFFFFCF5),
      surfaceElevated: Color(0xFFEFE8DA),
      surfaceScrim: Color(0x99172030),
      inkPrimary: Color(0xFF172030),
      inkSecondary: Color(0xFF3B485E),
      inkMuted: Color(0xFF4F5D73),
      primary: Color(0xFF9C5700),
      onPrimary: Color(0xFFFFFCF5),
      accent: Color(0xFF096B5C),
      onAccent: Color(0xFFFFFCF5),
      danger: Color(0xFFB32638),
      onDanger: Color(0xFFFFFCF5),
      success: Color(0xFF1B6E43),
      onSuccess: Color(0xFFFFFCF5),
      warning: Color(0xFF9C5700),
      onWarning: Color(0xFFFFFCF5),
      borderSubtle: Color(0xFFD5CBB8),
      borderStrong: Color(0xFF9B8C72),
      bevelHighlight: Color(0xCCFFFFFF),
      bevelShadow: Color(0x559B8C72),
      glowPrimary: Color(0x559C5700),
      glowAccent: Color(0x55096B5C),
      particleGold: Color(0xFFD0861A),
      particleCyan: Color(0xFF138F7B),
      particleEmber: Color(0xFFC94A2D),
    );
  }

  @override
  KinTypography createTypography(KinColorTokens colors) {
    return _buildSharedTypography(colors);
  }

  @override
  KinSpacing createSpacing() => const KinSpacing();

  @override
  KinSurfaceStyle createSurfaceStyle(KinColorTokens colors) {
    return KinSurfaceStyle(
      cardRadius: 16.0,
      controlRadius: 12.0,
      pillRadius: 999.0,
      bevelCut: 10.0,
      strokeWidth: 1.25,
      strongStrokeWidth: 2.0,
      particleTintPrimary: colors.particleGold,
      particleTintAccent: colors.particleCyan,
      grainOpacity: 0.04,
      isLight: true,
    );
  }

  @override
  KinThemeData buildTheme() {
    final KinColorTokens colors = createColors();
    return KinThemeData(
      polarity: polarity,
      name: themeName,
      colors: colors,
      typography: createTypography(colors),
      spacing: createSpacing(),
      surface: createSurfaceStyle(colors),
    );
  }
}

/// 主题工厂注册表。
///
/// 【职责说明】根据主题极性枚举返回对应的具体主题工厂并构建主题快照。
/// 【设计模式】简单工厂与抽象工厂桥接（Factory Registry）。
/// 【设计原则】开闭原则（OCP）、依赖倒置原则（DIP）。
abstract final class KinThemeFactoryRegistry {
  /// 暗夜星穹默认工厂实例。
  static const IKinThemeFactory twilightFactory = TwilightConservatoryFactory();

  /// 晨光草甸默认工厂实例。
  static const IKinThemeFactory sunlitFactory = SunlitMeadowFactory();

  /// 根据极性枚举获取对应的主题工厂。
  static IKinThemeFactory factoryFor(KinThemePolarity polarity) {
    return switch (polarity) {
      KinThemePolarity.twilightConservatory => twilightFactory,
      KinThemePolarity.sunlitMeadow => sunlitFactory,
    };
  }

  /// 根据极性枚举直接构建主题数据包。
  static KinThemeData buildFor(KinThemePolarity polarity) {
    return factoryFor(polarity).buildTheme();
  }
}

KinTypography _buildSharedTypography(KinColorTokens colors) {
  return KinTypography(
    displayLarge: TextStyle(
      color: colors.inkPrimary,
      fontSize: 32.0,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.6,
      height: 1.15,
      decoration: TextDecoration.none,
    ),
    displayMedium: TextStyle(
      color: colors.inkPrimary,
      fontSize: 24.0,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.3,
      height: 1.2,
      decoration: TextDecoration.none,
    ),
    headline: TextStyle(
      color: colors.inkPrimary,
      fontSize: 20.0,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.1,
      height: 1.25,
      decoration: TextDecoration.none,
    ),
    title: TextStyle(
      color: colors.inkPrimary,
      fontSize: 16.0,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.1,
      height: 1.3,
      decoration: TextDecoration.none,
    ),
    body: TextStyle(
      color: colors.inkPrimary,
      fontSize: 15.0,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.1,
      height: 1.45,
      decoration: TextDecoration.none,
    ),
    bodySmall: TextStyle(
      color: colors.inkSecondary,
      fontSize: 13.0,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.15,
      height: 1.4,
      decoration: TextDecoration.none,
    ),
    label: TextStyle(
      color: colors.inkPrimary,
      fontSize: 14.0,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.45,
      height: 1.2,
      decoration: TextDecoration.none,
    ),
    caption: TextStyle(
      color: colors.inkMuted,
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.6,
      height: 1.2,
      decoration: TextDecoration.none,
    ),
    monoMetric: TextStyle(
      color: colors.inkPrimary,
      fontSize: 15.0,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.5,
      height: 1.2,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      decoration: TextDecoration.none,
    ),
  );
}

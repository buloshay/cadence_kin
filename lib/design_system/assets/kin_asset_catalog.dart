import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../painters/kin_creature_painter.dart';
import '../theme/kin_theme_scope.dart';
import '../theme/kin_theme_tokens.dart';

/// 全局手绘美术资产路径注册目录。
///
/// 【职责说明】集中维护孵蛋仪式、360 度战斗星盘、双极庇护所背景、四幕生态横幅、首领立绘与四物种灵宠精灵的稳定资产路径映射。
/// 【设计模式】享元常量目录与静态工厂映射（Asset Registry / Static Mapper）。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），消除业务层硬编码图片路径并统一越界防御策略。
abstract final class KinAssetCatalog {
  /// 发条巨钟首领主视觉精灵资产路径。
  static const String bossClockworkBell =
      'assets/images/boss_clockwork_bell.png';

  /// 零表单孵蛋唤醒仪式主场景插画资产路径。
  static const String awakeningEggScene =
      'assets/images/awakening_egg_scene.png';

  /// 360 度实时节拍战斗星盘底图资产路径。
  static const String combatArenaStage =
      'assets/images/combat_arena_stage.png';

  /// 暗夜星穹极性庇护所主舞台背景资产路径。
  static const String sanctuaryBackdropDark =
      'assets/images/sanctuary_backdrop_dark.png';

  /// 晨光草甸极性庇护所主舞台背景资产路径。
  static const String sanctuaryBackdropLight =
      'assets/images/sanctuary_backdrop_light.png';

  /// 日耀竖琴翼灵（Lyra）精灵立绘资产路径。
  static const String kinLyraSprite = 'assets/images/kin_lyra.png';

  /// 熔金太鼓兽（Taiko）精灵立绘资产路径。
  static const String kinTaikoSprite = 'assets/images/kin_taiko.png';

  /// 潮汐长笛海灵（Vesper）精灵立绘资产路径。
  static const String kinVesperSprite = 'assets/images/kin_vesper.png';

  /// 星穹编钟圣灵（Chime）精灵立绘资产路径。
  static const String kinChimeSprite = 'assets/images/kin_chime.png';

  /// 根据灵宠视觉物种枚举返回对应的精灵图片资产路径。
  static String kinSpriteFor(KinVisualSpecies species) {
    return switch (species) {
      KinVisualSpecies.lyra => kinLyraSprite,
      KinVisualSpecies.taiko => kinTaikoSprite,
      KinVisualSpecies.vesper => kinVesperSprite,
      KinVisualSpecies.chime => kinChimeSprite,
    };
  }

  /// 根据当前是否为浅色主题极性返回庇护所背景插画路径。
  static String sanctuaryBackdrop(bool isLight) {
    return isLight ? sanctuaryBackdropLight : sanctuaryBackdropDark;
  }

  /// 根据战役幕次编号（安全钳位至 `1..4`）返回对应的生态主题横幅资产路径。
  static String biomeBannerForAct(int actNumber) {
    final int clampedAct = actNumber.clamp(1, 4);
    return 'assets/images/biome_act$clampedAct.png';
  }
}

/// 面向 120Hz `CustomPainter` 的已解码 `ui.Image` 内存缓存池。
///
/// 【职责说明】按资产路径缓存已完成编解码的 `ui.Image` 实例，并对并发异步解码请求自动去重，确保战斗舞台每帧零图像分配开销且在无资产测试环境静默安全返回空值。
/// 【设计模式】享元缓存池模式（Flyweight Cache）结合并发请求合并（In-Flight Request Coalescing）。
/// 【设计原则】单一职责原则（SRP）与防御式容错原则，任何加载或解码异常均被隔离而不向外抛出。
abstract final class KinUiImageCache {
  /// 已完成解码并常驻复用的内存图像字典。
  static final Map<String, ui.Image> _decodedByPath = <String, ui.Image>{};

  /// 正在异步解码中的并发请求去重映射表。
  static final Map<String, Future<ui.Image?>> _inFlightByPath =
      <String, Future<ui.Image?>>{};

  /// 同步读取指定资产路径已缓存的 `ui.Image`，未命中时返回 `null`。
  static ui.Image? getCached(String assetPath) {
    return _decodedByPath[assetPath];
  }

  /// 异步加载并解码指定资产路径的 `ui.Image`，并发调用共享同一 `Future`，异常或资产缺失时安全返回 `null`。
  static Future<ui.Image?> load(String assetPath) {
    final ui.Image? existing = _decodedByPath[assetPath];
    if (existing != null) {
      return Future<ui.Image?>.value(existing);
    }
    final Future<ui.Image?>? activeLoad = _inFlightByPath[assetPath];
    if (activeLoad != null) {
      return activeLoad;
    }

    final Future<ui.Image?> created = _decodeAssetSafely(assetPath);
    _inFlightByPath[assetPath] = created;
    return created.whenComplete(() {
      if (identical(_inFlightByPath[assetPath], created)) {
        _inFlightByPath.remove(assetPath);
      }
    });
  }

  /// 从应用资源包安全读取并解码目标位图，任何异常均静默回退为空值。
  static Future<ui.Image?> _decodeAssetSafely(String assetPath) async {
    try {
      final ByteData data = await rootBundle.load(assetPath);
      final Uint8List bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      if (bytes.isEmpty) {
        return null;
      }
      final ui.Codec codec = await ui.instantiateImageCodec(bytes);
      try {
        final ui.FrameInfo frame = await codec.getNextFrame();
        _decodedByPath[assetPath] = frame.image;
        return frame.image;
      } finally {
        codec.dispose();
      }
    } catch (_) {
      return null;
    }
  }
}

/// 随拍律动且带进化阶冠辉光的灵宠手绘精灵头像组件。
///
/// 【职责说明】将工作室手绘灵宠立绘与纯由 `beatPhase` / `petOffset` 驱动的弹性悬浮形变、多阶进化金丝光冕（共鸣期花丝环、飞升期双星冠轨）及矢量回退渲染器无缝融合。
/// 【设计模式】组合模式（Composite Widget）结合优雅降级策略（Graceful Fallback via `errorBuilder`）。
/// 【设计原则】单一职责原则（SRP）、开闭原则（OCP）与确定性可测原则（零内部定时器，100% 兼容 `pumpAndSettle`）。
class KinSpriteAvatar extends StatelessWidget {
  /// 创建灵宠手绘精灵律动头像组件。
  const KinSpriteAvatar({
    required this.species,
    this.size = 96.0,
    this.tierIndex = 0,
    this.mood = KinVisualMood.harmonious,
    this.beatPhase = 0.0,
    this.stemGlow = 0.0,
    this.petOffset = Offset.zero,
    this.accentColor,
    this.dimmed = false,
    this.showEvolutionHalo = true,
    super.key,
  });

  /// 灵宠视觉物种标识。
  final KinVisualSpecies species;

  /// 精灵容器基准逻辑宽高尺寸。
  final double size;

  /// 进化阶段索引（`0` 幼体，`1` 共鸣期，`2` 飞升终极形态）。
  final int tierIndex;

  /// 灵宠当前情绪姿态（用于光晕微调及无位图环境矢量回退绘制）。
  final KinVisualMood mood;

  /// 当前音乐节拍归一化相位（`0.0 ~ 1.0`）。
  final double beatPhase;

  /// 当前乐器声部发声辉光强度（`0.0 ~ 1.0`）。
  final double stemGlow;

  /// 抚摸手势弹簧二维偏移量（逻辑像素）。
  final Offset petOffset;

  /// 可选自定义光环强调色，缺省按物种自动匹配标志色。
  final Color? accentColor;

  /// 是否处于静音或未激活压暗状态。
  final bool dimmed;

  /// 是否根据 `tierIndex` 渲染共鸣花丝环与飞升星冠光冕。
  final bool showEvolutionHalo;

  /// 返回各灵宠物种默认的主光晕与次级共鸣双色配对。
  static (Color, Color) _defaultSpeciesColors(KinVisualSpecies target) {
    return switch (target) {
      KinVisualSpecies.lyra => (
        const Color(0xFFF5B942),
        const Color(0xFF3EE8C8),
      ),
      KinVisualSpecies.taiko => (
        const Color(0xFFE8643C),
        const Color(0xFFF5B942),
      ),
      KinVisualSpecies.vesper => (
        const Color(0xFF2CC8B0),
        const Color(0xFF7AD6FF),
      ),
      KinVisualSpecies.chime => (
        const Color(0xFF8A7FF0),
        const Color(0xFF3EE8C8),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final double safeSize = math.max(16.0, size);
    final int safeTier = tierIndex.clamp(0, 2);
    final double phase = beatPhase % 1.0;
    final double beatPulse = math.exp(-4.2 * phase);
    final double activeGlow = stemGlow.clamp(0.0, 1.0);

    final (Color defaultPrimary, Color defaultSecondary) =
        _defaultSpeciesColors(species);
    final Color primaryAura = accentColor ?? defaultPrimary;

    final double maxDrift = safeSize * 0.16;
    final double springX = (petOffset.dx * 0.28).clamp(-maxDrift, maxDrift);
    final double springY = (petOffset.dy * 0.28).clamp(-maxDrift, maxDrift);
    final double hoverBob =
        -math.sin(phase * math.pi * 2.0) * safeSize * (dimmed ? 0.008 : 0.022);

    final double motionAmp = dimmed ? 0.35 : 1.0;
    final double scaleX = 1.0 +
        motionAmp *
            (beatPulse * 0.036 +
                activeGlow * 0.020 +
                (springX.abs() / safeSize) * 0.05);
    final double scaleY = 1.0 +
        motionAmp *
            (beatPulse * 0.044 +
                activeGlow * 0.024 -
                (springY / safeSize) * 0.04);

    return SizedBox(
      width: safeSize,
      height: safeSize,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _SpriteAuraHaloPainter(
                  primaryColor: primaryAura,
                  secondaryColor: defaultSecondary,
                  goldCrestColor: theme.colors.primary,
                  tierIndex: safeTier,
                  beatPhase: phase,
                  stemGlow: activeGlow,
                  dimmed: dimmed,
                  isLight: theme.isLight,
                  showEvolutionHalo: showEvolutionHalo,
                ),
              ),
            ),
          ),
          Transform.translate(
            offset: Offset(springX, springY + hoverBob),
            child: Transform.scale(
              scaleX: scaleX,
              scaleY: scaleY,
              child: Opacity(
                opacity: dimmed ? 0.52 : 1.0,
                child: Image.asset(
                  KinAssetCatalog.kinSpriteFor(species),
                  width: safeSize,
                  height: safeSize,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (
                    BuildContext context,
                    Object error,
                    StackTrace? stackTrace,
                  ) {
                    return CustomPaint(
                      size: Size.square(safeSize),
                      painter: KinCreaturePainter(
                        species: species,
                        evolutionTier: safeTier,
                        mood: mood,
                        beatPhase: phase,
                        petOffset: petOffset,
                        time: phase * 2.0,
                        isLight: theme.isLight,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpriteAuraHaloPainter extends CustomPainter {
  const _SpriteAuraHaloPainter({
    required this.primaryColor,
    required this.secondaryColor,
    required this.goldCrestColor,
    required this.tierIndex,
    required this.beatPhase,
    required this.stemGlow,
    required this.dimmed,
    required this.isLight,
    required this.showEvolutionHalo,
  });

  /// 物种主光晕色调。
  final Color primaryColor;

  /// 物种次级共鸣点缀色调。
  final Color secondaryColor;

  /// 主题金丝花边与皇冠强调色。
  final Color goldCrestColor;

  /// 进化阶段（0..2）。
  final int tierIndex;

  /// 当前节拍归一化相位（0.0 ~ 1.0）。
  final double beatPhase;

  /// 声部发声辉光强度（0.0 ~ 1.0）。
  final double stemGlow;

  /// 是否处于静音压暗态。
  final bool dimmed;

  /// 当前是否为浅色主题模式。
  final bool isLight;

  /// 是否绘制进化光冕装饰环。
  final bool showEvolutionHalo;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Offset center = Offset(size.width * 0.5, size.height * 0.5);
    final double r = math.min(size.width, size.height) * 0.5;
    final double pulse = math.exp(-4.0 * (beatPhase % 1.0));
    final double energy = dimmed ? 0.30 : (0.65 + 0.35 * pulse + 0.35 * stemGlow);

    // 1. 底部台座椭圆声学投影与扩散环
    final Offset shadowOrigin = Offset(center.dx, size.height * 0.88);
    canvas.drawOval(
      Rect.fromCenter(
        center: shadowOrigin,
        width: r * (1.06 + 0.10 * pulse),
        height: r * 0.22,
      ),
      Paint()
        ..color = (isLight ? const Color(0xFF1A2234) : const Color(0xFF04070F))
            .withValues(alpha: (isLight ? 0.12 : 0.36) * (dimmed ? 0.65 : 1.0)),
    );

    if (!dimmed) {
      canvas.drawOval(
        Rect.fromCenter(
          center: shadowOrigin,
          width: r * (1.16 + 0.28 * beatPhase),
          height: r * (0.24 + 0.07 * beatPhase),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = primaryColor.withValues(
            alpha: ((1.0 - beatPhase) * (isLight ? 0.28 : 0.46))
                .clamp(0.0, 0.7),
          ),
      );
    }

    // 2. 物种背光径向体积辉光
    final double glowRadius = r * (0.86 + 0.10 * pulse + 0.08 * stemGlow);
    final double coreAlpha =
        ((isLight ? 0.22 : 0.36) * energy).clamp(0.04, 0.62);
    canvas.drawCircle(
      center,
      glowRadius,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          glowRadius,
          <Color>[
            primaryColor.withValues(alpha: coreAlpha),
            secondaryColor.withValues(alpha: coreAlpha * 0.52),
            secondaryColor.withValues(alpha: 0.0),
          ],
          const <double>[0.0, 0.56, 1.0],
        ),
    );

    if (!showEvolutionHalo || tierIndex <= 0) {
      return;
    }

    // 3. 共鸣期（Tier >= 1）鎏金花丝共鸣光环
    final double ringR = r * (0.80 + 0.03 * pulse);
    final double ringAlpha =
        ((isLight ? 0.46 : 0.62) * (dimmed ? 0.45 : 1.0)).clamp(0.12, 0.85);
    canvas.drawCircle(
      center,
      ringR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = goldCrestColor.withValues(alpha: ringAlpha),
    );

    const int filigreeNodes = 8;
    final double rotBase = beatPhase * (math.pi * 2.0 / filigreeNodes);
    for (int i = 0; i < filigreeNodes; i++) {
      final double a = rotBase + (i * math.pi * 2.0 / filigreeNodes);
      final Offset tickPos = Offset(
        center.dx + math.cos(a) * ringR,
        center.dy + math.sin(a) * ringR,
      );
      _paintStarSpark(
        canvas,
        tickPos,
        r * (i.isEven ? 0.055 : 0.036),
        (i.isEven ? goldCrestColor : secondaryColor)
            .withValues(alpha: ringAlpha),
      );
    }

    if (tierIndex < 2) {
      return;
    }

    // 4. 飞升期（Tier >= 2）双层天穹星冠弧与环轨星芒
    final double outerArcR = r * (0.93 + 0.035 * pulse);
    final Paint arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..color = primaryColor.withValues(alpha: ringAlpha);
    final Rect outerRect = Rect.fromCircle(center: center, radius: outerArcR);
    canvas.drawArc(outerRect, -math.pi * 0.82, math.pi * 0.64, false, arcPaint);
    canvas.drawArc(outerRect, math.pi * 0.18, math.pi * 0.64, false, arcPaint);

    // 顶冠三联星辉冠冕
    final Offset crownOrigin = Offset(center.dx, center.dy - outerArcR * 0.96);
    for (int cIdx = -1; cIdx <= 1; cIdx++) {
      final Offset jewel = Offset(
        crownOrigin.dx + cIdx * r * 0.18,
        crownOrigin.dy + (cIdx == 0 ? -r * 0.04 : r * 0.03),
      );
      _paintStarSpark(
        canvas,
        jewel,
        r * (cIdx == 0 ? 0.088 : 0.058) * (1.0 + 0.18 * pulse),
        (cIdx == 0 ? goldCrestColor : secondaryColor)
            .withValues(alpha: (ringAlpha * 1.15).clamp(0.0, 1.0)),
      );
    }
  }

  void _paintStarSpark(
    Canvas canvas,
    Offset origin,
    double radius,
    Color color,
  ) {
    final double pinch = radius * 0.36;
    final Path diamond = Path()
      ..moveTo(origin.dx, origin.dy - radius)
      ..lineTo(origin.dx + pinch, origin.dy - pinch)
      ..lineTo(origin.dx + radius, origin.dy)
      ..lineTo(origin.dx + pinch, origin.dy + pinch)
      ..lineTo(origin.dx, origin.dy + radius)
      ..lineTo(origin.dx - pinch, origin.dy + pinch)
      ..lineTo(origin.dx - radius, origin.dy)
      ..lineTo(origin.dx - pinch, origin.dy - pinch)
      ..close();
    canvas.drawPath(diamond, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SpriteAuraHaloPainter oldDelegate) {
    return oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryColor != secondaryColor ||
        oldDelegate.goldCrestColor != goldCrestColor ||
        oldDelegate.tierIndex != tierIndex ||
        oldDelegate.beatPhase != beatPhase ||
        oldDelegate.stemGlow != stemGlow ||
        oldDelegate.dimmed != dimmed ||
        oldDelegate.isLight != isLight ||
        oldDelegate.showEvolutionHalo != showEvolutionHalo;
  }
}

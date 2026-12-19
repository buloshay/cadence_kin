import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../design_system/design_system.dart';
import '../../../sensory_engine/sensory_engine.dart';
import '../domain/profile_store_models.dart';

/// 全球圣殿内购商店标签页视图组件。
///
/// 【职责说明】展示符合 Apple StoreKit 2 与 Google Play Billing 7 规范的 4 项全球非诱导性内购橱窗卡片（每卡配备高精自绘矢量典藏徽章）、
/// 醒目的 `Restore Purchases` 权益恢复入口（遵循 App Store 审核条款 3.1.1），以及离线预览降级诊断提示。
/// 【设计模式】无状态展示组件（Stateless Presentation Widget）结合策略绘制委托（Showcase Medallion Painter）与装饰器模式（`KinCard` 表面装饰）。
/// 【设计原则】单一职责原则（SRP）与接口隔离原则（ISP），仅接收不可变状态快照与购买/恢复意图回调。
class StoreCatalogTab extends StatelessWidget {
  /// 构造全球圣殿商店标签页。
  const StoreCatalogTab({
    required this.entitlementState,
    required this.onPurchaseProduct,
    required this.onRestorePurchases,
    required this.onRefreshCatalog,
    super.key,
  });

  /// 当前档案与商店聚合权益快照。
  final VaultEntitlementState entitlementState;

  /// 点击购买指定商品 ID 时的异步触发回调。
  final ValueChanged<String> onPurchaseProduct;

  /// 点击恢复历史非消耗品购买权益时的回调。
  final VoidCallback onRestorePurchases;

  /// 点击重新连接并刷新商店商品目录时的回调。
  final VoidCallback onRefreshCatalog;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final KinSpacing sp = theme.spacing;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double availWidth =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 358.0;
        final bool twoColumns = availWidth >= 640.0;
        final double cardWidth =
            twoColumns ? (availWidth - sp.md) * 0.5 : availWidth;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _buildStoreHeaderCard(theme),
            if (!entitlementState.storeAvailable) ...<Widget>[
              SizedBox(height: sp.sm),
              _buildOfflineDiagnosticCard(theme),
            ],
            SizedBox(height: sp.md),
            Wrap(
              spacing: sp.md,
              runSpacing: sp.md,
              children: <Widget>[
                for (final StoreCatalogSpec spec in StoreCatalogSpec.allSpecs)
                  SizedBox(
                    width: cardWidth,
                    child: _StoreProductCard(
                      spec: spec,
                      liveInfo: entitlementState.productFor(spec.productId),
                      storeAvailable: entitlementState.storeAvailable,
                      isOwned: entitlementState.isProductOwned(spec.productId),
                      billingInFlight: entitlementState.billingInFlight,
                      onBuy: () => onPurchaseProduct(spec.productId),
                    ),
                  ),
              ],
            ),
            SizedBox(height: sp.md),
            _buildFairPlayGuaranteeCard(theme),
            SizedBox(height: sp.md),
          ],
        );
      },
    );
  }

  /// 构建包含醒目 `Restore Purchases` 按钮的商店顶部导览卡。
  Widget _buildStoreHeaderCard(KinThemeData theme) {
    final KinSpacing sp = theme.spacing;
    return KinCard(
      elevated: true,
      decorators: <IKinSurfaceDecorator>[
        const GrainAuraDecorator(
          beatPhase: 0.22,
          time: 1.0,
        ),
        HardBevelDecorator(
          bevelCut: theme.surface.bevelCut,
          borderColor: theme.colors.borderStrong,
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Wrap(
            spacing: sp.xs,
            runSpacing: sp.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              KinBadge(
                label: entitlementState.storeAvailable
                    ? 'STORE ONLINE'
                    : 'STORE OFFLINE',
                tone: entitlementState.storeAvailable
                    ? KinBadgeTone.success
                    : KinBadgeTone.warning,
                icon: entitlementState.storeAvailable
                    ? KinIconGlyph.check
                    : KinIconGlyph.info,
                compact: true,
              ),
              const KinBadge(
                label: 'NO LOOT BOXES',
                tone: KinBadgeTone.accent,
                icon: KinIconGlyph.shield,
                compact: true,
              ),
            ],
          ),
          SizedBox(height: sp.xs),
          Text(
            'Conservatory Patron Vault',
            style: theme.typography.headline,
          ),
          SizedBox(height: sp.xxs),
          Text(
            'Transparent one-time passes and optional Resonance Shard pouches. Every campaign stage and Kin companion remains earnable through play.',
            style: theme.typography.bodySmall,
          ),
          SizedBox(height: sp.sm),
          Wrap(
            spacing: sp.sm,
            runSpacing: sp.xs,
            children: <Widget>[
              KinButton(
                key: const Key('store_restore_purchases_btn'),
                label: 'Restore Purchases',
                variant: KinButtonVariant.secondary,
                leadingIcon: KinIconGlyph.redo,
                enabled: !entitlementState.billingInFlight,
                onPressed: onRestorePurchases,
              ),
              if (!entitlementState.storeAvailable)
                KinButton(
                  key: const Key('store_retry_catalog_btn'),
                  label: 'Retry Store Sync',
                  variant: KinButtonVariant.ghost,
                  leadingIcon: KinIconGlyph.sparkle,
                  compact: true,
                  enabled: !entitlementState.billingInFlight,
                  onPressed: onRefreshCatalog,
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// 构建商店离线或沙盒未连接时的诊断说明卡片。
  Widget _buildOfflineDiagnosticCard(KinThemeData theme) {
    return KinCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          KinGlyphIcon(
            glyph: KinIconGlyph.info,
            size: 20.0,
            color: theme.colors.warning,
          ),
          SizedBox(width: theme.spacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'Store Offline Preview Mode',
                  style: theme.typography.title,
                ),
                SizedBox(height: theme.spacing.xxs),
                Text(
                  'App Store or Google Play billing is unreachable on this host. Catalog tiers are shown for reference; live checkout unlocks automatically once store service connects.',
                  style: theme.typography.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建底部公平商业化承诺说明卡。
  Widget _buildFairPlayGuaranteeCard(KinThemeData theme) {
    return KinCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            'Global Store Disclosure',
            style: theme.typography.title,
          ),
          SizedBox(height: theme.spacing.xxs),
          Text(
            'Non-consumable passes sync permanently to your platform store account and can be restored across devices at any time. No stamina timers, no randomized gacha, and zero third-party ad networks.',
            style: theme.typography.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// 单个内购商品典藏橱窗卡片（配备专属 CustomPaint 徽章插画）。
class _StoreProductCard extends StatelessWidget {
  /// 构造单个商店商品展示卡片。
  const _StoreProductCard({
    required this.spec,
    required this.liveInfo,
    required this.storeAvailable,
    required this.isOwned,
    required this.billingInFlight,
    required this.onBuy,
  });

  /// 静态离线回退展示与发放额度规格。
  final StoreCatalogSpec spec;

  /// 从原生或模拟商店查询到的实时价格信息，离线时为空值。
  final StoreProductInfo? liveInfo;

  /// 当前商店服务整体是否在线。
  final bool storeAvailable;

  /// 当前玩家是否已永久拥有该非消耗型商品。
  final bool isOwned;

  /// 是否有账单请求正在执行中。
  final bool billingInFlight;

  /// 点击购买按钮触发回调。
  final VoidCallback onBuy;

  /// 根据商品标识解析专属主辉光色调。
  Color _accentForProduct() {
    if (spec.productId == BillingProductCatalog.founderPass) {
      return const Color(0xFFE8B548);
    }
    if (spec.productId == BillingProductCatalog.astralMelodyPack) {
      return const Color(0xFF9C7BFF);
    }
    if (spec.productId == BillingProductCatalog.shardsPouch) {
      return const Color(0xFF32C5E8);
    }
    return const Color(0xFFF0983E);
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final KinSpacing sp = theme.spacing;
    final Color artAccent = _accentForProduct();

    final String title = liveInfo?.title ?? spec.fallbackTitle;
    final String description =
        (liveInfo != null && liveInfo!.description.isNotEmpty)
            ? liveInfo!.description
            : spec.fallbackDescription;
    final bool itemAvailable = storeAvailable && (liveInfo?.available ?? false);
    final String priceLabel =
        itemAvailable ? liveInfo!.formattedPrice : spec.fallbackPriceLabel;

    final String actionLabel = isOwned
        ? 'Owned'
        : itemAvailable
            ? 'Buy $priceLabel'
            : 'Offline ($priceLabel)';

    return KinCard(
      key: Key('store_card_${spec.productId}'),
      elevated: true,
      decorators: <IKinSurfaceDecorator>[
        if (isOwned)
          BeatGlowDecorator(
            beatPhase: 0.2,
            intensity: 0.65,
            glowColor: theme.colors.glowAccent,
          ),
        HardBevelDecorator(
          borderColor: isOwned
              ? theme.colors.success
              : artAccent.withValues(alpha: 0.68),
          accentCorners: !spec.isConsumable ||
              spec.productId == BillingProductCatalog.shardsVault,
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(theme.surface.controlRadius),
            child: CustomPaint(
              painter: _JeweledFoilHeaderPainter(
                accentColor: isOwned ? theme.colors.success : artAccent,
                primaryGold: theme.colors.primary,
                isLight: theme.isLight,
                radius: theme.surface.controlRadius,
              ),
              child: Padding(
                padding: EdgeInsets.all(sp.xs + 2.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    _StoreShowcaseMedallion(
                      productId: spec.productId,
                      isOwned: isOwned,
                    ),
                    SizedBox(width: sp.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          KinBadge(
                            label: isOwned
                                ? 'OWNED'
                                : itemAvailable
                                    ? spec.highlightTag
                                    : 'Offline',
                            tone: isOwned
                                ? KinBadgeTone.success
                                : itemAvailable
                                    ? (spec.isConsumable
                                        ? KinBadgeTone.accent
                                        : KinBadgeTone.primary)
                                    : KinBadgeTone.warning,
                            compact: true,
                          ),
                          const SizedBox(height: 6.0),
                          Text(
                            title,
                            softWrap: true,
                            style: theme.typography.title.copyWith(
                              color: theme.colors.inkPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: sp.sm),
          Text(
            description,
            softWrap: true,
            style: theme.typography.bodySmall.copyWith(
              color: theme.colors.inkSecondary,
            ),
          ),
          SizedBox(height: sp.sm),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  spec.isConsumable
                      ? 'Instant Delivery'
                      : 'Permanent Unlock',
                  softWrap: true,
                  style: theme.typography.caption.copyWith(
                    color: theme.colors.inkSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              SizedBox(width: sp.xs),
              KinButton(
                key: Key('store_buy_${spec.productId}'),
                label: actionLabel,
                compact: true,
                variant: isOwned
                    ? KinButtonVariant.secondary
                    : itemAvailable
                        ? KinButtonVariant.primary
                        : KinButtonVariant.secondary,
                leadingIcon:
                    isOwned ? KinIconGlyph.check : KinIconGlyph.sparkle,
                enabled: !isOwned && !billingInFlight,
                onPressed: isOwned ? null : onBuy,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 典藏内购卡片顶部斜向宝石烫金光泽带绘制器（Diagonal Jeweled Foil Header Band）。
class _JeweledFoilHeaderPainter extends CustomPainter {
  /// 构造斜向宝石箔饰头部背景绘制器。
  const _JeweledFoilHeaderPainter({
    required this.accentColor,
    required this.primaryGold,
    required this.isLight,
    required this.radius,
  });

  /// 商品专属主辉光色调。
  final Color accentColor;

  /// 圣殿皇家鎏金点缀色调。
  final Color primaryGold;

  /// 当前是否处于浅色主题模式。
  final bool isLight;

  /// 头部横带圆角半径。
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Rect full = Offset.zero & size;
    final RRect rrect = RRect.fromRectAndRadius(full, Radius.circular(radius));

    canvas.save();
    canvas.clipRRect(rrect);

    // 1. 斜向宝石底晕渐变（由左上徽章区向右下柔和消隐）
    canvas.drawRect(
      full,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            accentColor.withValues(alpha: isLight ? 0.17 : 0.25),
            Color.lerp(accentColor, primaryGold, 0.42)!
                .withValues(alpha: isLight ? 0.08 : 0.12),
            accentColor.withValues(alpha: 0.02),
          ],
          stops: const <double>[0.0, 0.56, 1.0],
        ).createShader(full),
    );

    // 2. 双道斜向典藏宝石箔片反光带（Diagonal Foil Specular Ribbons）
    final Path ribbonA = Path()
      ..moveTo(size.width * 0.14, 0.0)
      ..lineTo(size.width * 0.30, 0.0)
      ..lineTo(size.width * 0.12, size.height)
      ..lineTo(-size.width * 0.02, size.height)
      ..close();
    canvas.drawPath(
      ribbonA,
      Paint()
        ..color = (isLight ? const Color(0xFFFFFFFF) : primaryGold)
            .withValues(alpha: isLight ? 0.34 : 0.09),
    );

    final Path ribbonB = Path()
      ..moveTo(size.width * 0.36, 0.0)
      ..lineTo(size.width * 0.42, 0.0)
      ..lineTo(size.width * 0.24, size.height)
      ..lineTo(size.width * 0.18, size.height)
      ..close();
    canvas.drawPath(
      ribbonB,
      Paint()
        ..color = accentColor.withValues(alpha: isLight ? 0.12 : 0.14),
    );

    // 3. 徽章背光径向聚光晕
    final Offset medallionOrigin = Offset(44.0, size.height * 0.5);
    canvas.drawCircle(
      medallionOrigin,
      58.0,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            accentColor.withValues(alpha: isLight ? 0.20 : 0.30),
            accentColor.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: medallionOrigin, radius: 58.0)),
    );
    canvas.restore();

    // 4. 纤细斜向宝石金丝内框边
    canvas.drawRRect(
      rrect.deflate(0.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.05
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            accentColor.withValues(alpha: isLight ? 0.44 : 0.54),
            primaryGold.withValues(alpha: isLight ? 0.22 : 0.26),
          ],
        ).createShader(full),
    );
  }

  @override
  bool shouldRepaint(_JeweledFoilHeaderPainter oldDelegate) {
    return oldDelegate.accentColor != accentColor ||
        oldDelegate.primaryGold != primaryGold ||
        oldDelegate.isLight != isLight ||
        oldDelegate.radius != radius;
  }
}

/// 商店四大商品专属自绘矢量典藏橱窗徽章组件（74x74dp）。
class _StoreShowcaseMedallion extends StatelessWidget {
  /// 构造商店专属典藏橱窗徽章。
  const _StoreShowcaseMedallion({
    required this.productId,
    required this.isOwned,
  });

  /// 全球商品唯一标识符。
  final String productId;

  /// 当前商品是否已永久拥有。
  final bool isOwned;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    return SizedBox(
      width: 74.0,
      height: 74.0,
      child: CustomPaint(
        painter: _StoreShowcaseMedallionPainter(
          productId: productId,
          isOwned: isOwned,
          theme: theme,
        ),
      ),
    );
  }
}

/// 绘制四款专属内购商品矢量艺术插画徽章的 `CustomPainter`：
/// 1. `founder_pass`：皇家靛蓝镀金音乐厅纹章盾与三尖皇冠；
/// 2. `astral_melody_pack`：星云黑胶唱片、黄金天琴与星轨光弧；
/// 3. `shards_pouch`：三重蓝宝鎏金共鸣晶簇与丝带束扣；
/// 4. `shards_vault`：八芒星辉圣物宝箱与璀璨溢出晶石。
class _StoreShowcaseMedallionPainter extends CustomPainter {
  /// 构造商店典藏徽章绘制器。
  const _StoreShowcaseMedallionPainter({
    required this.productId,
    required this.isOwned,
    required this.theme,
  });

  /// 目标商品 ID。
  final String productId;

  /// 是否已拥有该商品。
  final bool isOwned;

  /// 当前生效的双极主题数据包。
  final KinThemeData theme;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final Rect full = Offset.zero & size;
    final Offset c = Offset(size.width * 0.5, size.height * 0.5);

    if (productId == BillingProductCatalog.founderPass) {
      _paintMedallionFrame(
        canvas,
        full,
        c,
        const Color(0xFF283582),
        const Color(0xFFF2C252),
      );
      _paintFounderCrestAndCrown(canvas, c, size.width);
    } else if (productId == BillingProductCatalog.astralMelodyPack) {
      _paintMedallionFrame(
        canvas,
        full,
        c,
        const Color(0xFF3D2578),
        const Color(0xFF9C7BFF),
      );
      _paintAstralVinylHarp(canvas, c, size.width);
    } else if (productId == BillingProductCatalog.shardsPouch) {
      _paintMedallionFrame(
        canvas,
        full,
        c,
        const Color(0xFF144B6E),
        const Color(0xFF38CFF0),
      );
      _paintTripleShardCluster(canvas, c);
    } else {
      _paintMedallionFrame(
        canvas,
        full,
        c,
        const Color(0xFF4A255E),
        const Color(0xFFF5B642),
      );
      _paintJeweledVaultChest(canvas, c);
    }
  }

  /// 绘制八角切边宝石底座、径向辉光与四角星铆钉边框。
  void _paintMedallionFrame(
    Canvas canvas,
    Rect full,
    Offset c,
    Color deepBase,
    Color rimGold,
  ) {
    const double cut = 10.0;
    final Path octagon = Path()
      ..moveTo(cut, 1.5)
      ..lineTo(full.width - cut, 1.5)
      ..lineTo(full.width - 1.5, cut)
      ..lineTo(full.width - 1.5, full.height - cut)
      ..lineTo(full.width - cut, full.height - 1.5)
      ..lineTo(cut, full.height - 1.5)
      ..lineTo(1.5, full.height - cut)
      ..lineTo(1.5, cut)
      ..close();

    canvas.drawPath(
      octagon,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.0, -0.15),
          radius: 0.78,
          colors: <Color>[
            Color.lerp(deepBase, rimGold, 0.28)!,
            deepBase,
            const Color(0xFF0E1324),
          ],
        ).createShader(full),
    );

    // 内层细星盘环
    canvas.drawCircle(
      c,
      full.width * 0.37,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = rimGold.withValues(alpha: 0.32),
    );

    canvas.drawPath(
      octagon,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = isOwned ? theme.colors.success : rimGold,
    );
  }

  /// 绘制创始人通行证：金靛纹章护盾、中央节拍音针与三尖宝石皇冠。
  void _paintFounderCrestAndCrown(Canvas canvas, Offset c, double w) {
    const Color gold = Color(0xFFF6CB62);
    const Color warmAmber = Color(0xFFD99528);
    const Color royalIndigo = Color(0xFF1F2B6C);
    const Color cyanGem = Color(0xFF4EE2FA);

    // 顶部三尖皇家皇冠
    final Offset crownBase = Offset(c.dx, c.dy - w * 0.20);
    final Path crown = Path()
      ..moveTo(crownBase.dx - 13.0, crownBase.dy + 3.0)
      ..lineTo(crownBase.dx - 15.0, crownBase.dy - 6.5)
      ..lineTo(crownBase.dx - 6.0, crownBase.dy - 1.5)
      ..lineTo(crownBase.dx, crownBase.dy - 10.0)
      ..lineTo(crownBase.dx + 6.0, crownBase.dy - 1.5)
      ..lineTo(crownBase.dx + 15.0, crownBase.dy - 6.5)
      ..lineTo(crownBase.dx + 13.0, crownBase.dy + 3.0)
      ..close();
    canvas.drawPath(crown, Paint()..color = gold);
    canvas.drawPath(
      crown,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = warmAmber,
    );
    canvas.drawCircle(
      Offset(crownBase.dx, crownBase.dy - 3.0),
      2.0,
      Paint()..color = cyanGem,
    );

    // 音乐厅纹章大盾
    final double sw = w * 0.24;
    final double topY = c.dy - w * 0.11;
    final double botY = c.dy + w * 0.31;
    final Path shield = Path()
      ..moveTo(c.dx, topY - 2.0)
      ..lineTo(c.dx + sw, topY + 3.0)
      ..lineTo(c.dx + sw * 0.86, c.dy + w * 0.12)
      ..quadraticBezierTo(c.dx + sw * 0.45, botY - 3.0, c.dx, botY)
      ..quadraticBezierTo(
        c.dx - sw * 0.45,
        botY - 3.0,
        c.dx - sw * 0.86,
        c.dy + w * 0.12,
      )
      ..lineTo(c.dx - sw, topY + 3.0)
      ..close();

    canvas.drawPath(shield, Paint()..color = royalIndigo);
    canvas.drawPath(
      shield,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1
        ..color = gold,
    );

    // 盾面中央镀金节拍尖塔与共鸣星钻
    canvas.drawLine(
      Offset(c.dx, topY + 5.0),
      Offset(c.dx, botY - 6.0),
      Paint()
        ..color = gold
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(c.dx - sw * 0.52, c.dy + 3.0),
      Offset(c.dx + sw * 0.52, c.dy + 3.0),
      Paint()
        ..color = gold.withValues(alpha: 0.85)
        ..strokeWidth = 1.4,
    );
    _paintDiamond(canvas, Offset(c.dx, c.dy + 3.0), 4.5, cyanGem);
  }

  /// 绘制星穹旋律扩展包：发光宇宙黑胶星盘、黄金天琴与环绕星轨。
  void _paintAstralVinylHarp(Canvas canvas, Offset c, double w) {
    const Color violet = Color(0xFFB392FF);
    const Color starCyan = Color(0xFF56E6FF);
    const Color harpGold = Color(0xFFF7CE68);

    // 倾斜星轨光弧
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-0.42);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: w * 0.72, height: w * 0.30),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = starCyan.withValues(alpha: 0.78),
    );
    canvas.restore();

    // 黑胶唱片盘体与同心音轨沟槽
    final double discR = w * 0.24;
    final Offset discC = Offset(c.dx - 2.0, c.dy + 2.0);
    canvas.drawCircle(discC, discR, Paint()..color = const Color(0xFF191336));
    for (final double f in <double>[0.82, 0.62, 0.42]) {
      canvas.drawCircle(
        discC,
        discR * f,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..color = violet.withValues(alpha: 0.55),
      );
    }
    canvas.drawCircle(discC, discR * 0.22, Paint()..color = harpGold);

    // 前景黄金竖琴羽翼与三根发光琴弦
    final Offset harpBase = Offset(c.dx + 4.0, c.dy + 13.0);
    final Path harpFrame = Path()
      ..moveTo(harpBase.dx - 8.0, harpBase.dy)
      ..lineTo(harpBase.dx + 8.0, harpBase.dy)
      ..quadraticBezierTo(
        harpBase.dx + 14.0,
        harpBase.dy - 14.0,
        harpBase.dx + 10.0,
        harpBase.dy - 26.0,
      )
      ..quadraticBezierTo(
        harpBase.dx + 1.0,
        harpBase.dy - 21.0,
        harpBase.dx - 7.0,
        harpBase.dy - 23.0,
      )
      ..lineTo(harpBase.dx - 8.0, harpBase.dy);
    canvas.drawPath(
      harpFrame,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round
        ..color = harpGold,
    );
    for (int s = 0; s < 3; s++) {
      final double sx = harpBase.dx - 3.0 + s * 4.0;
      canvas.drawLine(
        Offset(sx, harpBase.dy - 1.5),
        Offset(sx + 1.0, harpBase.dy - 20.0 - s * 1.2),
        Paint()
          ..color = starCyan
          ..strokeWidth = 1.1,
      );
    }

    _paintStarSparkle(
      canvas,
      Offset(c.dx - 16.0, c.dy - 15.0),
      4.5,
      harpGold,
    );
    _paintStarSparkle(
      canvas,
      Offset(c.dx + 18.0, c.dy - 12.0),
      3.6,
      starCyan,
    );
  }

  /// 绘制星辉碎片小袋：扇形簇拥的三重蓝宝鎏金切面水晶与金丝束扣。
  void _paintTripleShardCluster(Canvas canvas, Offset c) {
    const Color sapphire = Color(0xFF28C8F2);
    const Color deepSapphire = Color(0xFF1578B8);
    const Color goldShard = Color(0xFFF6C85A);
    const Color iceHighlight = Color(0xFFD6F8FF);

    // 左侧倾斜鎏金晶柱
    _paintCrystalPrism(
      canvas,
      baseCenter: Offset(c.dx - 9.0, c.dy + 13.0),
      angle: -0.34,
      length: 23.0,
      halfWidth: 5.5,
      bodyColor: goldShard,
      highlightColor: const Color(0xFFFFF0B8),
    );

    // 右侧倾斜天青晶柱
    _paintCrystalPrism(
      canvas,
      baseCenter: Offset(c.dx + 9.0, c.dy + 13.0),
      angle: 0.34,
      length: 24.0,
      halfWidth: 5.5,
      bodyColor: deepSapphire,
      highlightColor: sapphire,
    );

    // 中央高耸主蓝宝共鸣晶柱
    _paintCrystalPrism(
      canvas,
      baseCenter: Offset(c.dx, c.dy + 15.0),
      angle: 0.0,
      length: 34.0,
      halfWidth: 7.4,
      bodyColor: sapphire,
      highlightColor: iceHighlight,
    );

    // 底部镀金束口弧带与宝石扣
    final Rect claspRect = Rect.fromCenter(
      center: Offset(c.dx, c.dy + 15.5),
      width: 28.0,
      height: 8.0,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(claspRect, const Radius.circular(4.0)),
      Paint()..color = const Color(0xFFD9982E),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(claspRect, const Radius.circular(4.0)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = goldShard,
    );
    _paintStarSparkle(
      canvas,
      Offset(c.dx - 15.0, c.dy - 14.0),
      3.8,
      goldShard,
    );
    _paintStarSparkle(
      canvas,
      Offset(c.dx + 16.0, c.dy - 11.0),
      3.5,
      iceHighlight,
    );
  }

  /// 绘制星辉碎片宝库：八芒璀璨放射星暴与满溢宝石圣物宝箱。
  void _paintJeweledVaultChest(Canvas canvas, Offset c) {
    const Color imperialGold = Color(0xFFF7CB5E);
    const Color bronzeTrim = Color(0xFFC47A1E);
    const Color chestVelvet = Color(0xFF331B54);
    const Color crystalCyan = Color(0xFF4AE8FF);
    const Color crystalMagenta = Color(0xFFE580FF);

    // 背景八芒放射星暴光束
    final Offset burstC = Offset(c.dx, c.dy - 4.0);
    for (int i = 0; i < 8; i++) {
      final double a = i * (math.pi / 4.0);
      final double len = i.isEven ? 24.0 : 17.5;
      canvas.drawLine(
        burstC,
        Offset(
          burstC.dx + math.cos(a) * len,
          burstC.dy + math.sin(a) * len,
        ),
        Paint()
          ..color = imperialGold.withValues(alpha: i.isEven ? 0.72 : 0.42)
          ..strokeWidth = i.isEven ? 2.0 : 1.3
          ..strokeCap = StrokeCap.round,
      );
    }

    // 宝箱上涌出的三枚宝石切面尖晶
    _paintDiamond(canvas, Offset(c.dx - 9.0, c.dy - 5.0), 6.2, crystalMagenta);
    _paintDiamond(canvas, Offset(c.dx + 9.0, c.dy - 5.0), 6.2, imperialGold);
    _paintDiamond(canvas, Offset(c.dx, c.dy - 10.5), 8.5, crystalCyan);

    // 圣物宝箱箱体与拱形鎏金箱盖
    final Rect chestBox = Rect.fromCenter(
      center: Offset(c.dx, c.dy + 10.5),
      width: 36.0,
      height: 19.0,
    );
    final RRect chestRRect =
        RRect.fromRectAndRadius(chestBox, const Radius.circular(4.0));
    canvas.drawRRect(chestRRect, Paint()..color = chestVelvet);
    canvas.drawRRect(
      chestRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = imperialGold,
    );

    // 宝箱横向金箍与纵向肋条
    canvas.drawLine(
      Offset(chestBox.left, chestBox.top + 6.5),
      Offset(chestBox.right, chestBox.top + 6.5),
      Paint()
        ..color = imperialGold
        ..strokeWidth = 2.0,
    );
    for (final double rx in <double>[chestBox.left + 8.0, chestBox.right - 8.0]) {
      canvas.drawLine(
        Offset(rx, chestBox.top),
        Offset(rx, chestBox.bottom),
        Paint()
          ..color = bronzeTrim
          ..strokeWidth = 1.6,
      );
    }

    // 中央发光星钻锁扣
    _paintDiamond(
      canvas,
      Offset(c.dx, chestBox.top + 6.5),
      4.8,
      crystalCyan,
    );
    _paintStarSparkle(
      canvas,
      Offset(c.dx, c.dy - 21.0),
      4.4,
      const Color(0xFFFFFFFF),
    );
  }

  /// 绘制带双切面高光的六边形尖顶晶柱。
  void _paintCrystalPrism(
    Canvas canvas, {
    required Offset baseCenter,
    required double angle,
    required double length,
    required double halfWidth,
    required Color bodyColor,
    required Color highlightColor,
  }) {
    canvas.save();
    canvas.translate(baseCenter.dx, baseCenter.dy);
    canvas.rotate(angle);

    final Path prism = Path()
      ..moveTo(-halfWidth * 0.72, 0.0)
      ..lineTo(-halfWidth, -length * 0.68)
      ..lineTo(0.0, -length)
      ..lineTo(halfWidth, -length * 0.68)
      ..lineTo(halfWidth * 0.72, 0.0)
      ..close();
    canvas.drawPath(prism, Paint()..color = bodyColor);

    final Path leftFacet = Path()
      ..moveTo(-halfWidth * 0.72, 0.0)
      ..lineTo(-halfWidth, -length * 0.68)
      ..lineTo(0.0, -length)
      ..lineTo(0.0, 0.0)
      ..close();
    canvas.drawPath(
      leftFacet,
      Paint()..color = highlightColor.withValues(alpha: 0.45),
    );

    canvas.drawPath(
      prism,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15
        ..color = highlightColor,
    );
    canvas.restore();
  }

  /// 绘制菱形宝石切面。
  void _paintDiamond(Canvas canvas, Offset center, double r, Color color) {
    final Path d = Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + r * 0.72, center.dy)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - r * 0.72, center.dy)
      ..close();
    canvas.drawPath(d, Paint()..color = color);
    canvas.drawPath(
      d,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.75),
    );
  }

  /// 绘制四角星芒高光点。
  void _paintStarSparkle(Canvas canvas, Offset center, double r, Color color) {
    final Path star = Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + r * 0.28, center.dy - r * 0.28)
      ..lineTo(center.dx + r, center.dy)
      ..lineTo(center.dx + r * 0.28, center.dy + r * 0.28)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - r * 0.28, center.dy + r * 0.28)
      ..lineTo(center.dx - r, center.dy)
      ..lineTo(center.dx - r * 0.28, center.dy - r * 0.28)
      ..close();
    canvas.drawPath(star, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_StoreShowcaseMedallionPainter oldDelegate) {
    return oldDelegate.productId != productId ||
        oldDelegate.isOwned != isOwned ||
        oldDelegate.theme != theme;
  }
}

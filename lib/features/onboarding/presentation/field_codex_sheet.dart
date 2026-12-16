import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../design_system/design_system.dart';
import '../domain/onboarding_models.dart';

/// 图鉴透明弹窗路由内部启动器（保持顶层函数体零大括号嵌套以符合静态审计规范）。
class _FieldCodexModalLauncher {
  /// 私有构造器，禁止实例化静态启动器。
  const _FieldCodexModalLauncher._();

  /// 构建并推入零 Material 透明渐变图鉴路由。
  static Future<void> open({
    required BuildContext context,
    required String initialCategory,
    required String initialSearchQuery,
  }) {
    final KinThemeData capturedTheme = KinThemeScope.of(context);
    return Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        opaque: false,
        transitionDuration: const Duration(milliseconds: 180),
        reverseTransitionDuration: const Duration(milliseconds: 140),
        pageBuilder: (
          BuildContext routeContext,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
        ) {
          return FadeTransition(
            opacity: animation,
            child: KinThemeScope(
              theme: capturedTheme,
              child: FieldCodexPanel(
                asModalSheet: true,
                initialCategory: initialCategory,
                initialSearchQuery: initialSearchQuery,
                onClose: () => Navigator.of(routeContext).maybePop(),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 以零 Material 透明渐变路由浮层弹出战术与养成图鉴面板。
Future<void> showFieldCodexModal({required BuildContext context, String initialCategory = 'All', String initialSearchQuery = ''}) =>
    _FieldCodexModalLauncher.open(
      context: context,
      initialCategory: initialCategory,
      initialSearchQuery: initialSearchQuery,
    );

/// 第 4 层交互式战术与养成图鉴面板（Field Codex Panel）。
///
/// 【职责说明】支持按 `All / Combat / Sanctuary` 分段切换与快捷主题词筛选，以 6 张高对比斜切卡片呈现节拍窗口、冲刺、完美格挡、共鸣爆发、庇护所合唱进化与元素遗物套装机制，可作为 `KinModalSheet` 弹窗或独立页面嵌入。
/// 【设计模式】受控分类筛选视图（Filterable Composite View）与双呈现形态适配。
/// 【设计原则】单一职责原则（SRP）与开闭原则（OCP），词条内容完全由 `CodexCatalog` 数据驱动。
class FieldCodexPanel extends StatefulWidget {
  /// 创建战术与养成图鉴面板。
  const FieldCodexPanel({
    this.initialCategory = 'All',
    this.initialSearchQuery = '',
    this.asModalSheet = false,
    this.onClose,
    super.key,
  });

  /// 初始激活的英文分类名称（`All`、`Combat` 或 `Sanctuary`）。
  final String initialCategory;

  /// 初始筛选关键词（为空或 `All Topics` 时展示分类下全部词条）。
  final String initialSearchQuery;

  /// 是否包裹在 `KinModalSheet` 半透明遮罩弹窗容器中渲染。
  final bool asModalSheet;

  /// 可选关闭回调；非空时展示语义标签为 `Close` 的关闭按钮。
  final VoidCallback? onClose;

  @override
  State<FieldCodexPanel> createState() => _FieldCodexPanelState();
}

/// 图鉴面板内部筛选状态类。
class _FieldCodexPanelState extends State<FieldCodexPanel> {
  /// 当前选中的分类分段索引（对应 `CodexCatalog.categories`）。
  late int _selectedCategoryIndex;

  /// 当前激活的快捷检索关键词标签。
  late String _activeQuery;

  @override
  void initState() {
    super.initState();
    _selectedCategoryIndex = _resolveCategoryIndex(widget.initialCategory);
    _activeQuery = widget.initialSearchQuery;
  }

  @override
  void didUpdateWidget(covariant FieldCodexPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialCategory != oldWidget.initialCategory) {
      _selectedCategoryIndex = _resolveCategoryIndex(widget.initialCategory);
    }
    if (widget.initialSearchQuery != oldWidget.initialSearchQuery) {
      _activeQuery = widget.initialSearchQuery;
    }
  }

  /// 将英文分类名映射为分段选择器索引。
  int _resolveCategoryIndex(String rawCategory) {
    final String target = rawCategory.trim().toLowerCase();
    for (int i = 0; i < CodexCatalog.categories.length; i++) {
      if (CodexCatalog.categories[i].toLowerCase() == target) {
        return i;
      }
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final String activeCategory =
        CodexCatalog.categories[_selectedCategoryIndex];
    final List<CodexEntry> filtered = CodexCatalog.filter(
      category: activeCategory,
      query: _activeQuery,
    );

    if (widget.asModalSheet) {
      return LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double maxH =
              constraints.maxHeight.isFinite ? constraints.maxHeight : 844.0;
          final double listBudget =
              math.max(180.0, math.min(560.0, maxH - 270.0));

          return KinModalSheet(
            title: 'Field Codex',
            subtitle: 'Combat cadence & Sanctuary choir tactical reference',
            presentation: KinModalPresentation.centerDialog,
            maxWidth: 640.0,
            onClose: widget.onClose,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _buildFilterControls(theme),
                SizedBox(height: theme.spacing.sm),
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: listBudget),
                  child: SingleChildScrollView(
                    child: _buildEntriesColumn(theme, filtered),
                  ),
                ),
              ],
            ),
          );
        },
      );
    }

    return ColoredBox(
      color: theme.colors.canvas,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool boundedHeight = constraints.maxHeight.isFinite;
            final Widget listBody = SingleChildScrollView(
              padding: EdgeInsets.only(bottom: theme.spacing.md),
              child: _buildEntriesColumn(theme, filtered),
            );

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760.0),
                child: Padding(
                  padding: EdgeInsets.all(theme.spacing.md),
                  child: Column(
                    mainAxisSize:
                        boundedHeight ? MainAxisSize.max : MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  'Field Codex',
                                  style: theme.typography.headline,
                                ),
                                const SizedBox(height: 2.0),
                                Text(
                                  'Master beat windows, parries, synergy bursts, and choir evolution.',
                                  style: theme.typography.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          if (widget.onClose != null) ...<Widget>[
                            SizedBox(width: theme.spacing.xs),
                            KinIconButton(
                              icon: KinIconGlyph.close,
                              semanticLabel: 'Close',
                              onPressed: widget.onClose,
                            ),
                          ],
                        ],
                      ),
                      SizedBox(height: theme.spacing.sm),
                      _buildFilterControls(theme),
                      SizedBox(height: theme.spacing.sm),
                      if (boundedHeight)
                        Expanded(child: listBody)
                      else
                        listBody,
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// 构建顶部分类分段条与横向可滚动快捷关键词筛选按钮行。
  Widget _buildFilterControls(KinThemeData theme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        KinSegmentedBar(
          key: const Key('codex_category_bar'),
          segments: CodexCatalog.categories,
          selectedIndex: _selectedCategoryIndex,
          onSelected: (int index) {
            setState(() {
              _selectedCategoryIndex = index;
            });
          },
        ),
        SizedBox(height: theme.spacing.xs),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              for (int i = 0; i < CodexCatalog.quickTags.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 6.0),
                _buildTopicTagButton(CodexCatalog.quickTags[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// 构建单个 >= 48dp 触控热区的快捷关键词筛选按钮。
  Widget _buildTopicTagButton(String tag) {
    final bool isAllTag = tag == 'All Topics';
    final bool selected = isAllTag
        ? (_activeQuery.isEmpty || _activeQuery == 'All Topics')
        : (_activeQuery.toLowerCase() == tag.toLowerCase());

    return KinButton(
      key: ValueKey<String>('codex_tag_$tag'),
      label: tag,
      compact: true,
      variant: selected ? KinButtonVariant.primary : KinButtonVariant.secondary,
      onPressed: () {
        setState(() {
          _activeQuery = isAllTag ? '' : (selected ? '' : tag);
        });
      },
    );
  }

  /// 构建过滤后的图鉴词条卡片纵向列表。
  Widget _buildEntriesColumn(KinThemeData theme, List<CodexEntry> entries) {
    if (entries.isEmpty) {
      return KinCard(
        child: Text(
          'No matching codex entries found. Select All Topics to view every guide.',
          style: theme.typography.bodySmall,
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < entries.length; i++) ...<Widget>[
          if (i > 0) SizedBox(height: theme.spacing.sm),
          _CodexEntryCard(entry: entries[i]),
        ],
      ],
    );
  }
}

/// 单篇战术与养成图鉴机制详情卡片组件。
class _CodexEntryCard extends StatelessWidget {
  /// 构造单篇图鉴详情卡片。
  const _CodexEntryCard({required this.entry});

  /// 图鉴词条不可变模型。
  final CodexEntry entry;

  @override
  Widget build(BuildContext context) {
    final KinThemeData theme = KinThemeScope.of(context);
    final bool isSanctuary = entry.category.toLowerCase() == 'sanctuary';

    return KinCard(
      key: ValueKey<String>('codex_card_${entry.id}'),
      elevated: true,
      decorators: <IKinSurfaceDecorator>[
        const GrainAuraDecorator(grainDensity: 24),
        HardBevelDecorator(
          borderColor:
              isSanctuary ? theme.colors.accent : theme.colors.borderStrong,
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 6.0,
            runSpacing: 6.0,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              KinBadge(
                label: entry.category.toUpperCase(),
                tone: isSanctuary ? KinBadgeTone.accent : KinBadgeTone.primary,
                icon: entry.icon,
                compact: true,
              ),
              KinBadge(
                label: entry.keyStatLabel,
                tone: KinBadgeTone.neutral,
                compact: true,
              ),
            ],
          ),
          SizedBox(height: theme.spacing.xs),
          Text(entry.title, style: theme.typography.title),
          const SizedBox(height: 4.0),
          Text(entry.summary, style: theme.typography.bodySmall),
          SizedBox(height: theme.spacing.xs),
          DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colors.surface,
              borderRadius: BorderRadius.circular(theme.surface.controlRadius),
              border: Border.all(
                color: theme.colors.borderSubtle,
                width: theme.surface.strokeWidth,
              ),
            ),
            child: Padding(
              padding: EdgeInsets.all(theme.spacing.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  KinGlyphIcon(
                    glyph: KinIconGlyph.sparkle,
                    size: 16.0,
                    color: theme.colors.primary,
                  ),
                  const SizedBox(width: 6.0),
                  Expanded(
                    child: Text(
                      entry.mechanicsTip,
                      style: theme.typography.caption.copyWith(
                        color: theme.colors.inkPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

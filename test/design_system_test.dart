import 'package:cadence_kin/design_system/design_system.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrapWithTheme(KinThemeData theme, Widget child) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: KinThemeScope(
      theme: theme,
      child: Center(child: child),
    ),
  );
}

void _verifyWcagAaTheme(KinThemeData theme) {
  final KinColorTokens c = theme.colors;
  final Map<String, (Color, Color)> pairs = <String, (Color, Color)>{
    'inkPrimary on canvas': (c.inkPrimary, c.canvas),
    'inkPrimary on surface': (c.inkPrimary, c.surface),
    'inkPrimary on surfaceElevated': (c.inkPrimary, c.surfaceElevated),
    'inkSecondary on canvas': (c.inkSecondary, c.canvas),
    'inkSecondary on surface': (c.inkSecondary, c.surface),
    'inkSecondary on surfaceElevated': (c.inkSecondary, c.surfaceElevated),
    'inkMuted on canvas': (c.inkMuted, c.canvas),
    'inkMuted on surface': (c.inkMuted, c.surface),
    'inkMuted on surfaceElevated': (c.inkMuted, c.surfaceElevated),
    'onPrimary on primary': (c.onPrimary, c.primary),
    'onAccent on accent': (c.onAccent, c.accent),
    'onDanger on danger': (c.onDanger, c.danger),
    'onSuccess on success': (c.onSuccess, c.success),
    'onWarning on warning': (c.onWarning, c.warning),
    'primary on canvas': (c.primary, c.canvas),
    'primary on surface': (c.primary, c.surface),
    'accent on canvas': (c.accent, c.canvas),
    'accent on surface': (c.accent, c.surface),
    'danger on canvas': (c.danger, c.canvas),
    'danger on surface': (c.danger, c.surface),
    'success on canvas': (c.success, c.canvas),
    'success on surface': (c.success, c.surface),
  };

  for (final MapEntry<String, (Color, Color)> entry in pairs.entries) {
    final (Color fg, Color bg) = entry.value;
    final double ratio = KinColorTokens.contrastRatio(fg, bg);
    expect(
      ratio,
      greaterThanOrEqualTo(4.5),
      reason: '${theme.name} -> ${entry.key} contrast was ${ratio.toStringAsFixed(2)}:1 (< 4.5:1)',
    );
  }
}

void main() {
  group('Dual-Polarity Theme Abstract Factory & WCAG AA Contrast', () {
    test('TwilightConservatoryFactory meets WCAG AA >= 4.5:1 on all pairs', () {
      const IKinThemeFactory factory = TwilightConservatoryFactory();
      final KinThemeData theme = factory.buildTheme();

      expect(theme.isDark, isTrue);
      expect(theme.isLight, isFalse);
      expect(theme.name, 'Twilight Conservatory');
      _verifyWcagAaTheme(theme);
    });

    test('SunlitMeadowFactory meets WCAG AA >= 4.5:1 on all pairs', () {
      const IKinThemeFactory factory = SunlitMeadowFactory();
      final KinThemeData theme = factory.buildTheme();

      expect(theme.isLight, isTrue);
      expect(theme.isDark, isFalse);
      expect(theme.name, 'Sunlit Meadow');
      _verifyWcagAaTheme(theme);
    });
  });

  group('120Hz KinCreaturePainter & CadenceEmblemPainter', () {
    testWidgets('renders all 4 species x 3 tiers x 4 moods without error', (
      WidgetTester tester,
    ) async {
      final KinThemeData dark = const TwilightConservatoryFactory().buildTheme();

      for (final KinVisualSpecies species in KinVisualSpecies.values) {
        for (int tier = 0; tier <= 2; tier++) {
          for (final KinVisualMood mood in KinVisualMood.values) {
            await tester.pumpWidget(
              _wrapWithTheme(
                dark,
                SizedBox(
                  width: 140.0,
                  height: 140.0,
                  child: CustomPaint(
                    painter: KinCreaturePainter(
                      species: species,
                      evolutionTier: tier,
                      mood: mood,
                      beatPhase: 0.25,
                      petOffset: const Offset(8.0, -6.0),
                      time: 1.5,
                      isLight: tier == 1,
                    ),
                  ),
                ),
              ),
            );
            expect(tester.takeException(), isNull);
          }
        }
      }

      // 校验索引解耦构造器与品牌徽记绘制器
      await tester.pumpWidget(
        _wrapWithTheme(
          dark,
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox(
                width: 96.0,
                height: 96.0,
                child: CustomPaint(
                  painter: KinCreaturePainter.fromIndices(
                    speciesIndex: 2,
                    tierIndex: 2,
                    moodIndex: 1,
                    beatPhase: 0.4,
                  ),
                ),
              ),
              SizedBox(
                width: 72.0,
                height: 72.0,
                child: CustomPaint(
                  painter: CadenceEmblemPainter(
                    primaryColor: dark.colors.primary,
                    accentColor: dark.colors.accent,
                    surfaceColor: dark.colors.surface,
                    beatPhase: 0.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('Touch Targets >= 48dp & Interactive Callbacks', () {
    testWidgets('KinButton and KinIconButton enforce >= 48dp and fire callbacks', (
      WidgetTester tester,
    ) async {
      final KinThemeData theme = const TwilightConservatoryFactory().buildTheme();
      int primaryTaps = 0;
      int iconTaps = 0;

      await tester.pumpWidget(
        _wrapWithTheme(
          theme,
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              KinButton(
                label: 'Play',
                leadingIcon: KinIconGlyph.play,
                onPressed: () => primaryTaps++,
              ),
              const SizedBox(height: 12.0),
              KinIconButton(
                icon: KinIconGlyph.settings,
                semanticLabel: 'Settings',
                onPressed: () => iconTaps++,
              ),
            ],
          ),
        ),
      );

      final Size btnSize = tester.getSize(find.byType(KinButton));
      final Size iconSize = tester.getSize(find.byType(KinIconButton));
      expect(btnSize.width, greaterThanOrEqualTo(48.0));
      expect(btnSize.height, greaterThanOrEqualTo(48.0));
      expect(iconSize.width, greaterThanOrEqualTo(48.0));
      expect(iconSize.height, greaterThanOrEqualTo(48.0));

      await tester.tap(find.byType(KinButton));
      await tester.tap(find.byType(KinIconButton));
      await tester.pumpAndSettle();

      expect(primaryTaps, 1);
      expect(iconTaps, 1);
    });

    testWidgets('KinSegmentedBar enforces >= 48dp and updates selected index', (
      WidgetTester tester,
    ) async {
      final KinThemeData theme = const SunlitMeadowFactory().buildTheme();
      int selected = 0;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return _wrapWithTheme(
              theme,
              SizedBox(
                width: 320.0,
                child: KinSegmentedBar(
                  segments: const <String>['One-Thumb', 'Twin-Thumb'],
                  selectedIndex: selected,
                  onSelected: (int idx) => setState(() => selected = idx),
                ),
              ),
            );
          },
        ),
      );

      final Size barSize = tester.getSize(find.byType(KinSegmentedBar));
      expect(barSize.height, greaterThanOrEqualTo(48.0));

      await tester.tap(find.text('Twin-Thumb'));
      await tester.pumpAndSettle();
      expect(selected, 1);
    });

    testWidgets('KinSlider enforces >= 48dp and responds to drag & tap', (
      WidgetTester tester,
    ) async {
      final KinThemeData theme = const TwilightConservatoryFactory().buildTheme();
      double current = 0.0;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return _wrapWithTheme(
              theme,
              SizedBox(
                width: 260.0,
                child: KinSlider(
                  value: current,
                  min: -120.0,
                  max: 120.0,
                  divisions: 24,
                  semanticLabel: 'Latency Offset',
                  onChanged: (double v) => setState(() => current = v),
                ),
              ),
            );
          },
        ),
      );

      final Size sliderSize = tester.getSize(find.byType(KinSlider));
      expect(sliderSize.height, greaterThanOrEqualTo(48.0));

      await tester.drag(find.byType(KinSlider), const Offset(80.0, 0.0));
      await tester.pumpAndSettle();
      expect(current, greaterThan(0.0));
    });

    testWidgets('KinNavDock enforces >= 56dp height and switches tabs', (
      WidgetTester tester,
    ) async {
      final KinThemeData theme = const TwilightConservatoryFactory().buildTheme();
      int selected = 0;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return _wrapWithTheme(
              theme,
              SizedBox(
                width: 360.0,
                child: KinNavDock(
                  selectedIndex: selected,
                  onSelected: (int idx) => setState(() => selected = idx),
                  items: const <KinNavDockItem>[
                    KinNavDockItem(label: 'Sanctuary', icon: KinIconGlyph.sanctuary),
                    KinNavDockItem(label: 'Campaign', icon: KinIconGlyph.campaign),
                    KinNavDockItem(label: 'Arena', icon: KinIconGlyph.arena, badgeCount: 2),
                    KinNavDockItem(label: 'Profile', icon: KinIconGlyph.profile),
                  ],
                ),
              ),
            );
          },
        ),
      );

      final Size dockSize = tester.getSize(find.byType(KinNavDock));
      expect(dockSize.height, greaterThanOrEqualTo(56.0));

      await tester.tap(find.text('Arena'));
      await tester.pumpAndSettle();
      expect(selected, 2);
    });
  });

  group('Decorators, Overlays & KinThemeScope Hot Switching', () {
    testWidgets('stacks all 4 decorators on KinCard and hot-switches theme polarity', (
      WidgetTester tester,
    ) async {
      final KinThemeController controller = KinThemeController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ListenableBuilder(
            listenable: controller,
            builder: (BuildContext context, Widget? _) {
              return KinThemeScope(
                theme: controller.theme,
                child: Builder(
                  builder: (BuildContext innerContext) {
                    final KinThemeData current = KinThemeScope.of(innerContext);
                    return Center(
                      child: SizedBox(
                        width: 320.0,
                        child: KinCard(
                          decorators: const <IKinSurfaceDecorator>[
                            GrainAuraDecorator(beatPhase: 0.2, time: 1.0),
                            BeatGlowDecorator(beatPhase: 0.2),
                            HardBevelDecorator(),
                            TelegraphPulseDecorator(active: true, pulsePhase: 0.5),
                          ],
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(current.name, style: current.typography.title),
                              const SizedBox(height: 8.0),
                              const KinBadge(label: '128 BPM', tone: KinBadgeTone.accent),
                              const SizedBox(height: 8.0),
                              const KinProgressGauge(
                                progress: 0.72,
                                label: 'Resonance',
                                valueText: '72%',
                              ),
                              const SizedBox(height: 8.0),
                              const KinProgressGauge(
                                progress: 0.85,
                                style: KinGaugeStyle.arc,
                                label: 'Sync',
                                valueText: '85%',
                              ),
                              const SizedBox(height: 8.0),
                              KinButton(
                                label: 'Switch Polarity',
                                onPressed: controller.togglePolarity,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      );

      expect(find.text('Twilight Conservatory'), findsOneWidget);
      await tester.tap(find.text('Switch Polarity'));
      await tester.pumpAndSettle();
      expect(find.text('Sunlit Meadow'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('KinModalSheet, KinToastBanner & CoachmarkSpotlight pass-through work', (
      WidgetTester tester,
    ) async {
      final KinThemeData theme = const SunlitMeadowFactory().buildTheme();
      bool dismissedModal = false;
      bool dismissedSpotlight = false;
      bool tappedUnderlying = false;

      await tester.pumpWidget(
        _wrapWithTheme(
          theme,
          SizedBox(
            width: 360.0,
            height: 520.0,
            child: Stack(
              children: <Widget>[
                Positioned(
                  left: 24.0,
                  top: 40.0,
                  child: KinButton(
                    label: 'Hatch Egg',
                    onPressed: () => tappedUnderlying = true,
                  ),
                ),
                CoachmarkSpotlight(
                  targetRect: const Rect.fromLTWH(24.0, 40.0, 120.0, 48.0),
                  title: 'Tap on Beat',
                  description: 'Strike the egg on each pulse to awaken Lyra.',
                  onDismiss: () => dismissedSpotlight = true,
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('Hatch Egg'));
      await tester.tap(find.text('Got It'));
      await tester.pumpAndSettle();
      expect(tappedUnderlying, isTrue);
      expect(dismissedSpotlight, isTrue);

      await tester.pumpWidget(
        _wrapWithTheme(
          theme,
          SizedBox(
            width: 360.0,
            height: 520.0,
            child: KinModalSheet(
              title: 'Relic Forge',
              subtitle: 'Socket resonance shards',
              presentation: KinModalPresentation.centerDialog,
              onClose: () => dismissedModal = true,
              child: const KinToastBanner(
                message: 'Harmony Bonus Active',
                tone: KinToastTone.success,
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.bySemanticsLabel('Close'));
      await tester.pumpAndSettle();
      expect(dismissedModal, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'KinCard layers GrainAuraDecorator inside background DecoratedBox and above Text content',
      (WidgetTester tester) async {
        final KinThemeData theme =
            const TwilightConservatoryFactory().buildTheme();

        await tester.pumpWidget(
          _wrapWithTheme(
            theme,
            const SizedBox(
              width: 280.0,
              child: KinCard(
                decorators: <IKinSurfaceDecorator>[
                  GrainAuraDecorator(beatPhase: 0.25, time: 1.2),
                ],
                child: Text('Sanctuary Aura Active'),
              ),
            ),
          ),
        );

        final Finder cardFinder = find.byType(KinCard);
        final Finder bgBoxFinder = find.descendant(
          of: cardFinder,
          matching: find.byWidgetPredicate((Widget widget) {
            if (widget is! DecoratedBox) {
              return false;
            }
            final Decoration decoration = widget.decoration;
            return decoration is BoxDecoration &&
                decoration.color == theme.colors.surface;
          }),
        );
        expect(bgBoxFinder, findsOneWidget);

        final Finder auraPaintFinder = find.descendant(
          of: bgBoxFinder,
          matching: find.byWidgetPredicate(
            (Widget widget) => widget is CustomPaint && widget.painter != null,
          ),
        );
        expect(auraPaintFinder, findsOneWidget);

        final Finder textInsideAuraFinder = find.descendant(
          of: auraPaintFinder,
          matching: find.text('Sanctuary Aura Active'),
        );
        expect(textInsideAuraFinder, findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'HardBevelDecorator clips child with KinChamferedClipper octagonal path',
      (WidgetTester tester) async {
        final KinThemeData theme =
            const TwilightConservatoryFactory().buildTheme();

        await tester.pumpWidget(
          _wrapWithTheme(
            theme,
            const SizedBox(
              width: 240.0,
              height: 120.0,
              child: KinCard(
                decorators: <IKinSurfaceDecorator>[
                  HardBevelDecorator(bevelCut: 12.0),
                ],
                child: Text('Chamfered Plate'),
              ),
            ),
          ),
        );

        final Finder clipFinder = find.descendant(
          of: find.byType(KinCard),
          matching: find.byWidgetPredicate(
            (Widget widget) =>
                widget is ClipPath && widget.clipper is KinChamferedClipper,
          ),
        );
        expect(clipFinder, findsOneWidget);

        final ClipPath clipWidget = tester.widget<ClipPath>(clipFinder);
        final CustomClipper<Path>? rawClipper = clipWidget.clipper;
        if (rawClipper is! KinChamferedClipper) {
          fail('Expected HardBevelDecorator ClipPath to use KinChamferedClipper');
        }
        expect(rawClipper.bevelCut, 12.0);

        final Path clipPath = rawClipper.getClip(const Size(240.0, 120.0));
        expect(clipPath.contains(const Offset(1.0, 1.0)), isFalse);
        expect(clipPath.contains(const Offset(239.0, 1.0)), isFalse);
        expect(clipPath.contains(const Offset(1.0, 119.0)), isFalse);
        expect(clipPath.contains(const Offset(239.0, 119.0)), isFalse);
        expect(clipPath.contains(const Offset(120.0, 60.0)), isTrue);
        expect(
          rawClipper.shouldReclip(const KinChamferedClipper(bevelCut: 12.0)),
          isFalse,
        );
        expect(
          rawClipper.shouldReclip(const KinChamferedClipper(bevelCut: 8.0)),
          isTrue,
        );
      },
    );

    testWidgets(
      'CoachmarkSpotlight passes taps inside targetRect and blocks taps outside targetRect',
      (WidgetTester tester) async {
        final KinThemeData theme = const SunlitMeadowFactory().buildTheme();
        int targetTaps = 0;
        int outsideButtonTaps = 0;
        int backgroundScrimTaps = 0;
        int dismissTaps = 0;

        const Rect spotlightRect = Rect.fromLTWH(24.0, 40.0, 128.0, 48.0);

        await tester.pumpWidget(
          _wrapWithTheme(
            theme,
            SizedBox(
              width: 360.0,
              height: 520.0,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => backgroundScrimTaps++,
                      child: const SizedBox.expand(),
                    ),
                  ),
                  Positioned(
                    left: spotlightRect.left,
                    top: spotlightRect.top,
                    width: spotlightRect.width,
                    height: spotlightRect.height,
                    child: KinButton(
                      label: 'Pulse Strike',
                      onPressed: () => targetTaps++,
                    ),
                  ),
                  Positioned(
                    left: 200.0,
                    top: 40.0,
                    width: 136.0,
                    height: 48.0,
                    child: KinButton(
                      label: 'Locked Relic',
                      onPressed: () => outsideButtonTaps++,
                    ),
                  ),
                  CoachmarkSpotlight(
                    targetRect: spotlightRect,
                    title: 'Strike on the Downbeat',
                    description: 'Tap inside the highlighted zone to resonate.',
                    onDismiss: () => dismissTaps++,
                  ),
                ],
              ),
            ),
          ),
        );

        final Offset stackOrigin = tester.getTopLeft(
          find.byType(CoachmarkSpotlight),
        );

        // 点击 targetRect 中心：允许穿透触发目标按钮回调
        await tester.tapAt(stackOrigin + spotlightRect.center);
        await tester.pump();
        expect(targetTaps, 1);
        expect(outsideButtonTaps, 0);
        expect(backgroundScrimTaps, 0);

        // 点击 targetRect 外侧四个方向的遮罩区与下层控件：全部拦截不穿透
        await tester.tapAt(stackOrigin + const Offset(268.0, 64.0));
        await tester.tapAt(stackOrigin + const Offset(88.0, 16.0));
        await tester.tapAt(stackOrigin + const Offset(10.0, 64.0));
        await tester.tapAt(stackOrigin + const Offset(180.0, 460.0));
        await tester.pump();
        expect(targetTaps, 1);
        expect(outsideButtonTaps, 0);
        expect(backgroundScrimTaps, 0);

        // 点击顶层气泡确认按钮：正常触发关闭回调
        await tester.tap(find.text('Got It'));
        await tester.pumpAndSettle();
        expect(dismissTaps, 1);
      },
    );
  });
}

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/announcer.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/base/skeleton.dart';
import 'package:monorithm_ui/src/components/badge/badge.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/card/card.dart';
import 'package:monorithm_ui/src/components/chart/chart.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';
import 'package:monorithm_ui/src/components/list_row/list_row.dart';
import 'package:monorithm_ui/src/components/text/text.dart';
import 'package:monorithm_ui/src/components/text_field/text_field.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

// n/a card/tv-focus: this package has no TV.
// n/a card/tv-press: this package has no TV.
// n/a card/tv-title: this package has no TV.
// n/a card/car: this package has no car display.
// n/a card/xr: this package has no headset.

const _title = 'Sample bag';

void main() {
  testWidgets(
    'card/text a text of the app in a card has the body style, also when the app around it has a different one',
    (tester) async {
      await tester.pumpMono(
        const DefaultTextStyle(
          style: TextStyle(fontFamily: 'Other', fontSize: 11),
          child: MonoCard(
            children: [
              Text('Directly'),
              MonoCardBody(child: Text('In the body')),
            ],
          ),
        ),
      );
      TextStyle styleOf(String text) =>
          tester.renderObject<RenderParagraph>(find.text(text, findRichText: true)).text.style!;
      expect(styleOf('Directly'), styleOf('In the body'));
      expect(styleOf('Directly').fontSize, 16);
    },
  );

  Finder card() => find.byType(MonoCard);

  /// The link or the button of a card.
  Finder target() => find.descendant(of: card(), matching: find.byType(Pressable)).first;
  RenderParagraph paragraph(WidgetTester tester, String words) =>
      tester.renderObject(find.textContaining(words, findRichText: true).first);
  Rect box(WidgetTester tester, String words) => tester.getRect(find.textContaining(words, findRichText: true).first);

  BoxDecoration ring(WidgetTester tester) =>
      tester
              .widgetList<DecoratedBox>(find.descendant(of: card(), matching: find.byType(DecoratedBox)))
              .firstWhere((box) => box.position == DecorationPosition.foreground)
              .decoration
          as BoxDecoration;
  Color ringColor(WidgetTester tester) => (ring(tester).border! as Border).top.color;
  double scale(WidgetTester tester) => tester
      .widget<Transform>(find.descendant(of: card(), matching: find.byType(Transform)).first)
      .transform
      .entry(0, 0);

  List<Widget> parts({VoidCallback? onSave, String title = _title}) => [
    MonoCardHeader(title: title, headingLevel: 3),
    const MonoCardBody(child: Text('Sample shop')),
    if (onSave != null)
      MonoCardFooter(
        children: [MonoButton(onPressed: onSave, child: const Text('Save'))],
      ),
  ];

  testWidgets('card/role card/name card/link-or-button: one link or one button with the title as its name', (
    tester,
  ) async {
    await tester.pumpMono(MonoCard.link(onPressed: () {}, children: parts()));
    expect(tester.getSemantics(target()), isSemantics(label: _title, isLink: true, hasTapAction: true));
    expect(tester.semanticsOf(target()).flagsCollection.isButton, isFalse);
    expect(tester.spoken(), [_title, 'Sample shop']);
    await tester.pumpMono(MonoCard.button(onPressed: () {}, children: parts()));
    expect(tester.getSemantics(target()), isSemantics(label: _title, isButton: true, hasTapAction: true));
    await tester.pumpMono(MonoCard.button(onPressed: () {}, semanticLabel: 'Open the bag', children: parts()));
    expect(tester.spoken(), ['Open the bag', 'Sample shop']);
    await tester.pumpMono(
      MonoCard.link(
        onPressed: () {},
        children: const [MonoCardStat(label: 'Visits', headingLevel: 3, value: '12')],
      ),
    );
    expect(tester.spoken(), ['Visits', '12']);
  });

  testWidgets('card/static: a card with no action has a heading, and no focus, hover, or press', (tester) async {
    final moments = await tester.pumpMono(MonoCard(children: parts()));
    final semantics = tester.semanticsOf(find.text(_title));
    expect((semantics.flagsCollection.isHeader, semantics.headingLevel), (true, 3));
    expect(find.descendant(of: card(), matching: find.byType(Pressable)), findsNothing);
    await tester.tab();
    expect(
      find.ancestor(of: find.byElementPredicate((it) => it == primaryFocus!.context), matching: card()),
      findsNothing,
    );
    final before = ringColor(tester);
    await tester.hover(card());
    await tester.pumpAndSettle();
    expect(ringColor(tester), before);
    await tester.tap(card());
    expect(moments, isEmpty);
  });

  testWidgets('card/keyboard: Enter presses the card, and Space only a button card', (tester) async {
    for (final (isLink, presses) in [(true, 1), (false, 2)]) {
      var count = 0;
      final children = parts();
      await tester.pumpMono(
        isLink
            ? MonoCard.link(key: UniqueKey(), onPressed: () => count++, children: children)
            : MonoCard.button(key: UniqueKey(), onPressed: () => count++, children: children),
      );
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(count, presses);
    }
  });

  testWidgets('card/one-target card/nested-control card/nested-moment card/nested-target: the control in a card', (
    tester,
  ) async {
    final log = <String>[];
    final moments = await tester.pumpMono(
      MonoCard.link(
        onPressed: () => log.add('card'),
        children: parts(onSave: () => log.add('save')),
      ),
    );
    for (final point in [
      tester.getCenter(find.text(_title)),
      tester.getCenter(find.text('Sample shop')),
      tester.getTopLeft(card()) + const Offset(4, 30),
      tester.getBottomRight(card()) - const Offset(6, 20),
    ]) {
      await tester.tapAt(point);
      await tester.pumpAndSettle();
    }
    expect(log, List.filled(4, 'card'));
    expect(moments, List.filled(4, moment(MonoMoment.press, 'card')));

    log.clear();
    moments.clear();
    final press = await tester.startGesture(tester.getCenter(find.byType(MonoButton)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(scale(tester), 1, reason: 'The card does not show a press on its control');
    await press.up();
    await tester.pumpAndSettle();
    expect(log, ['save']);
    expect(moments, [moment(MonoMoment.press, 'button')]);
    expect(tester.getSize(find.byType(MonoButton)).height, greaterThanOrEqualTo(44));
    expect(tester.spoken(), [_title, 'Sample shop', 'Save']);

    log.clear();
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(log, ['card', 'save'], reason: 'The focus goes to the card first');
  });

  testWidgets('card/surface card/no-shadow card/density card/padding card/sections: the box', (tester) async {
    for (final (density, radius) in [(MonoDensity.pointer, 12.0), (MonoDensity.touch, 14.0)]) {
      for (final (size, padding) in [(MonoCardSize.md, 16.0), (MonoCardSize.lg, 20.0)]) {
        await tester.pumpMono(
          SizedBox(
            width: 300,
            child: MonoCard(size: size, children: parts()),
          ),
          around: Around(density: density),
        );
        final color = tester.monoAt(card()).color;
        final boxes = tester
            .widgetList<DecoratedBox>(find.descendant(of: card(), matching: find.byType(DecoratedBox)))
            .map((box) => box.decoration as BoxDecoration);
        expect(boxes.first.color, color.surface);
        expect(boxes.first.borderRadius, BorderRadius.circular(radius));
        expect(boxes.every((box) => box.boxShadow == null), isTrue);
        expect(ring(tester).border, Border.all(color: color.line));
        expect(tester.getSize(card()).width, 300);
        final outer = tester.getRect(card());
        final header = tester.getRect(find.byType(MonoCardHeader));
        final body = tester.getRect(find.byType(MonoCardBody));
        expect(header.topLeft - outer.topLeft, Offset(padding, padding));
        expect(outer.bottomRight - body.bottomRight, Offset(padding, padding));
        expect(body.top - header.bottom, 24);
      }
    }
  });

  testWidgets('card/inner-radius: a photo at the edge has the radius of the card at the top corners', (tester) async {
    await tester.pumpMono(
      const SizedBox(
        width: 200,
        child: MonoCard(
          children: [
            MonoCardMedia(child: AspectRatio(aspectRatio: 1)),
            MonoCardHeader(title: _title, headingLevel: 3),
          ],
        ),
      ),
    );
    final clip = tester.widget<ClipRRect>(
      find.ancestor(of: find.byType(MonoCardMedia), matching: find.byType(ClipRRect)),
    );
    expect(clip.borderRadius, const BorderRadius.vertical(top: Radius.circular(14)));
    expect(tester.getRect(find.byType(MonoCardMedia)).topLeft, tester.getRect(card()).topLeft);
    expect(tester.getSize(find.byType(MonoCardMedia)), const Size.square(200));
  });

  testWidgets('card/header card/title card/direction: the title at the start side, the actions at the end side', (
    tester,
  ) async {
    for (final direction in TextDirection.values) {
      await tester.pumpMono(
        MonoCard(
          children: [
            MonoCardHeader(
              title: 'Storage',
              headingLevel: 3,
              actions: [
                for (final name in ['Edit', 'More'])
                  MonoIconButton(label: name, icon: const MonoIcon(MonoIcons.more), onPressed: () {}),
              ],
            ),
          ],
        ),
        around: Around(direction: direction),
      );
      final isLtr = direction == TextDirection.ltr;
      final outer = tester.getRect(card());
      final title = tester.getRect(find.text('Storage'));
      final edit = tester.getRect(find.byType(MonoIconButton).first);
      final more = tester.getRect(find.byType(MonoIconButton).last);
      expect(isLtr ? title.left - outer.left : outer.right - title.right, moreOrLessEquals(16, epsilon: 0.01));
      expect(isLtr ? outer.right - more.right : more.left - outer.left, moreOrLessEquals(16, epsilon: 0.01));
      expect(isLtr ? more.left - edit.right : edit.left - more.right, moreOrLessEquals(8, epsilon: 0.01));
      expect(title.center.dy, moreOrLessEquals(edit.center.dy, epsilon: 0.51));
    }
    final mono = tester.monoAt(card());
    final style = paragraph(tester, 'Storage').text.style!;
    expect((style.fontSize, style.fontWeight, style.color), (17, mono.fontWeight.strong, mono.color.fgStrong));
    expect(style.letterSpacing, moreOrLessEquals(-0.17));
    expect(style.height! * 17, moreOrLessEquals(22));
  });

  testWidgets('card/hover: a mouse gives the strong line color in 150 ms', (tester) async {
    await tester.pumpMono(MonoCard.link(onPressed: () {}, children: parts()));
    final color = tester.monoAt(card()).color;
    expect(ringColor(tester), color.line);
    await tester.hover(card());
    await tester.pump(const Duration(milliseconds: 75));
    expect(ringColor(tester), isNot(anyOf(color.line, color.lineStrong)));
    await tester.pump(const Duration(milliseconds: 76));
    expect(ringColor(tester), color.lineStrong);
  });

  testWidgets('card/press card/motion: the card scales to 0.97, and not with reduced motion', (tester) async {
    for (final reduced in [false, true]) {
      await tester.pumpMono(
        MonoCard.link(onPressed: () {}, children: parts()),
        around: Around(reducedMotion: reduced),
      );
      final press = await tester.startGesture(tester.getCenter(card()));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 200));
      expect(scale(tester), reduced ? 1 : moreOrLessEquals(0.97));
      expect(ringColor(tester), tester.monoAt(card()).color.lineStrong);
      await press.up();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('card/press: a scroll that starts on a card shows no press', (tester) async {
    var presses = 0;
    await tester.pumpMono(
      ListView(
        children: [
          for (var i = 0; i < 12; i++)
            MonoCard.link(
              onPressed: () => presses++,
              children: parts(title: 'Bag $i'),
            ),
        ],
      ),
      alignment: null,
    );
    final drag = await tester.startGesture(tester.getCenter(card().at(1)));
    for (var i = 0; i < 8; i++) {
      await drag.moveBy(const Offset(0, -10));
      await tester.pump(const Duration(milliseconds: 10));
      expect(scale(tester), 1);
    }
    await drag.up();
    await tester.pumpAndSettle();
    expect(presses, 0);
  });

  testWidgets('card/focus: a key shows the ring around the full card, and a press does not', (tester) async {
    await tester.pumpMono(MonoCard.link(onPressed: () {}, children: parts()));
    FocusRing focus() => tester.widget(find.descendant(of: card(), matching: find.byType(FocusRing)));
    await tester.click(card());
    await tester.pumpAndSettle();
    expect(focus().show, isFalse);
    await tester.pumpMono(MonoCard.link(key: UniqueKey(), onPressed: () {}, children: parts()));
    await tester.tab();
    expect((focus().show, focus().radius, focus().form), (true, 14, FocusRingForm.outside));
    expect(tester.getSize(find.byType(FocusRing)), tester.getSize(card()));
  });

  testWidgets('card/disabled card/focus-stays card/state-sign: the focus stays, and the cause is in words', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    Widget build({required bool enabled}) => MonoCard.link(
      onPressed: enabled ? () {} : null,
      disabledReason: 'The item is not available',
      focusNode: node,
      children: parts(),
    );
    final moments = await tester.pumpMono(build(enabled: true));
    await tester.tab();
    await tester.pumpMono(build(enabled: false), moments: moments);
    expect(node.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.tap(card());
    expect(moments, isEmpty);
    expect(
      tester.getSemantics(target()),
      isSemantics(label: _title, isLink: true, isEnabled: false, hint: 'The item is not available'),
    );
    final opacity = tester.widget<Opacity>(find.descendant(of: card(), matching: find.byType(Opacity)).first);
    expect(opacity.opacity, tester.monoAt(card()).opacity.disabled);
  });

  group('card/loading:', () {
    List<Widget> all() => [
      const MonoCardMedia(counter: 'Photo 1 of 4', child: SizedBox(height: 100)),
      ...parts(onSave: () {}),
      const MonoCardStat(label: 'Visits', headingLevel: 3, value: '12', change: '+1%', period: 'in 30 days'),
      const MonoCardChart(child: SizedBox(height: 60)),
    ];

    testWidgets('card/loading: the shapes cover the parts, and the size does not change', (tester) async {
      await tester.pumpMono(SingleChildScrollView(child: MonoCard(children: all())));
      final before = tester.getSize(card());
      final element = tester.element(find.text(_title));
      await tester.pumpMono(SingleChildScrollView(child: MonoCard(loading: true, children: all())), settle: false);
      expect(tester.getSize(card()), before);
      expect(find.byType(SkeletonShape), findsNWidgets(8));
      expect(tester.spoken(), isEmpty);
      expect(tester.element(find.text(_title, skipOffstage: false)), same(element));
      await tester.pumpMono(SingleChildScrollView(child: MonoCard(children: all())));
      expect(find.byType(SkeletonShape), findsNothing);
    });

    testWidgets('card/loading: the shape of a chart has the round corners of the other shapes', (tester) async {
      /// The corners of the shapes as they are on the screen, one for each part below [part].
      Set<double> cornersOf(Finder part) {
        final corners = <double>{};
        final shapes = find.descendant(of: part, matching: find.byType(SkeletonShape));
        for (var i = 0; i < shapes.evaluate().length; i++) {
          expect(
            find.descendant(of: shapes.at(i), matching: find.byType(CustomPaint)),
            paints..something((method, arguments) {
              if (method != #drawRRect) return false;
              corners.add((arguments.first as RRect).tlRadiusX);
              return true;
            }),
          );
        }
        return corners;
      }

      for (final density in MonoDensity.values) {
        for (final size in MonoCardSize.values) {
          await tester.pumpMono(const SizedBox());
          await tester.pumpMono(
            SingleChildScrollView(
              child: MonoCard(size: size, loading: true, children: all()),
            ),
            around: Around(density: density),
            settle: false,
          );
          final others = cornersOf(find.byType(MonoCardStat));
          expect(others.single, greaterThan(0), reason: '$density, $size');
          expect(cornersOf(find.byType(MonoCardChart)), others, reason: '$density, $size');
          // card/inner-radius: the card cuts a photo at its edge.
          expect(cornersOf(find.byType(MonoCardMedia)), {0}, reason: '$density, $size');
        }
      }
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('card/loading: a control of a card that loads gets no press and no focus', (tester) async {
      var presses = 0;
      Widget build() => MonoCard.link(
        onPressed: () => presses++,
        loading: true,
        children: parts(onSave: () => presses++),
      );
      await tester.pumpMono(build(), settle: false);
      await tester.tap(card());
      await tester.tap(find.text('Save'), warnIfMissed: false);
      await tester.tab(times: 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(presses, 0);
    });

    /// The text of the live region.
    String told(WidgetTester tester) => tester
        .widgetList<Semantics>(find.descendant(of: find.byType(AnnouncerHost), matching: find.byType(Semantics)))
        .where((semantics) => semantics.properties.liveRegion ?? false)
        .map((semantics) => semantics.properties.label ?? '')
        .join();

    testWidgets('card/loading: after 5 s, the shimmer stops and a status shows one time', (tester) async {
      Widget build({required bool loading}) => MonoCard(loading: loading, children: parts());
      await tester.pumpMono(build(loading: true), settle: false);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpMono(build(loading: false), settle: false);
      await tester.pumpMono(build(loading: true), settle: false);
      await tester.pump(const Duration(milliseconds: 4900));
      expect(find.text('Loading'), findsNothing, reason: 'The limit starts again with each load');
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Loading'), findsOneWidget);
      expect(told(tester), 'Loading');
      expect(tester.getCenter(find.text('Loading')).dy, moreOrLessEquals(tester.getCenter(card()).dy, epsilon: 1));
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pump(const Duration(seconds: 6));
      expect(told(tester), '');
      await tester.pumpMono(build(loading: false));
      expect(find.text('Loading'), findsNothing);
    });

    testWidgets('card/loading: the cards of a group show no status, and an empty text gives none', (tester) async {
      await tester.pumpMono(
        SkeletonRegion(
          label: 'Loading the cards',
          child: Column(children: [for (var i = 0; i < 3; i++) MonoCard(loading: true, children: parts())]),
        ),
        settle: false,
      );
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('Loading'), findsNothing);
      await tester.pumpMono(MonoCard(loading: true, loadingLabel: '', children: parts()), settle: false);
      await tester.pump(const Duration(seconds: 6));
      expect(find.byType(Center).evaluate().length, lessThan(3));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('card/loading card/motion: with reduced motion, there is no shimmer', (tester) async {
      for (final reducedMotion in [false, true]) {
        await tester.pumpMono(
          MonoCard(key: ValueKey(reducedMotion), loading: true, children: parts()),
          around: Around(reducedMotion: reducedMotion),
          settle: false,
        );
        var repaints = 0;
        final shapes = find.descendant(of: find.byType(SkeletonShape), matching: find.byType(CustomPaint));
        for (final shape in tester.widgetList<CustomPaint>(shapes)) {
          shape.painter!.addListener(() => repaints++);
        }
        await tester.pump(const Duration(milliseconds: 300));
        expect(repaints, reducedMotion ? 0 : greaterThan(0));
      }
      await tester.pumpWidget(const SizedBox());
    });
  });

  fingerAndMouse('card/moment: a press emits press at the release', (tester, press) async {
    var presses = 0;
    final moments = await tester.pumpMono(MonoCard.button(onPressed: () => presses++, children: parts()));
    await press(card());
    expect(presses, 1);
    expect(moments, [moment(MonoMoment.press, 'card')]);
  });

  testWidgets('card/no-direct-feedback: no haptic and no sound', (tester) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpMono(MonoCard.link(onPressed: () {}, children: parts()));
    calls.clear();
    await tester.tap(card());
    expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
  });

  testWidgets('card/stat card/stat-value card/stat-change: the label, the value, and the change with its period', (
    tester,
  ) async {
    for (final (density, gap, size, height) in [
      (MonoDensity.pointer, 10.0, 20.0, 24.0),
      (MonoDensity.touch, 8.0, 22.0, 28.0),
    ]) {
      await tester.pumpMono(
        const MonoCard(
          children: [
            MonoCardStat(
              label: 'Visits',
              headingLevel: 3,
              value: '18,420',
              change: '+12%',
              period: 'in the last 30 days',
            ),
          ],
        ),
        around: Around(density: density),
      );
      final mono = tester.monoAt(card());
      expect(box(tester, '18,420').top - box(tester, 'Visits').bottom, gap);
      expect(box(tester, '12%').top - box(tester, '18,420').bottom, gap);
      final label = paragraph(tester, 'Visits').text.style!;
      expect((label.fontSize, label.color), (mono.fontSize.small, mono.color.fg2));
      final value = paragraph(tester, '18,420').text.style!;
      expect((value.fontSize, value.fontWeight), (size, mono.fontWeight.strong));
      expect(value.height! * size, moreOrLessEquals(height));
      expect(value.fontFeatures, [const FontFeature.tabularFigures()]);
      final change = paragraph(tester, '12%').text;
      expect(change.style!.fontSize, mono.fontSize.caption);
      expect(change.toPlainText(includeSemanticsLabels: false), '\u2068+12%\u2069 in the last 30 days');
    }
    expect(tester.spoken(), ['Visits', '18,420', '+12% in the last 30 days']);
    expect(() => MonoCardStat(label: 'Visits', headingLevel: 3, value: '1', change: '+1%'), throwsAssertionError);
  });

  testWidgets('card/stat-trend: the trend is next to the value, or below it, and does not make the line higher', (
    tester,
  ) async {
    Widget build(double width, {required bool fills, bool withTrend = true}) {
      const line = MonoChartSparkline(label: 'The visits increased', values: [1, 2, 4, 3]);
      return SizedBox(
        width: width,
        child: MonoCard(
          children: [
            MonoCardStat(
              label: 'Visits',
              headingLevel: 3,
              value: '1,204',
              trend: !withTrend
                  ? null
                  : fills
                  ? const SizedBox(width: double.infinity, child: line)
                  : line,
            ),
          ],
        ),
      );
    }

    final trend = find.byType(MonoChartSparkline);
    await tester.pumpMono(build(320, fills: false, withTrend: false));
    final height = tester.getSize(card()).height;
    await tester.pumpMono(build(320, fills: false));
    expect(tester.getSize(card()).height, height);
    expect(tester.getSize(trend), const Size(104, 32));
    expect(tester.getRect(card()).right - tester.getRect(trend).right, moreOrLessEquals(16, epsilon: 0.01));
    expect(tester.getCenter(trend).dy, moreOrLessEquals(box(tester, '1,204').center.dy, epsilon: 0.51));
    await tester.pumpMono(build(320, fills: true));
    expect(tester.getSize(trend).width, greaterThan(180));
    for (final fills in [false, true]) {
      await tester.pumpMono(build(160, fills: fills));
      expect(tester.takeException(), isNull);
      expect(tester.getRect(trend).top, greaterThan(box(tester, '1,204').bottom));
      expect(tester.getSize(trend).width, greaterThanOrEqualTo(104));
    }
  });

  testWidgets('card/minus: a hyphen of a negative number becomes the true minus sign', (tester) async {
    Future<List<String>> spoken(String value, String change) async {
      await tester.pumpMono(
        MonoCard(
          children: [
            MonoCardStat(label: 'Total', headingLevel: 3, value: value, change: change, period: 'on 2026-12-25'),
          ],
        ),
      );
      return tester.spoken().sublist(1);
    }

    expect(await spoken(r'-$12,345.00', '-5 (-3%)'), ['\u2212\$12,345.00', '\u22125 (\u22123%) on 2026-12-25']);
    expect(await spoken('CHF-5.00', '-3%'), ['CHF\u22125.00', '\u22123% on 2026-12-25']);
    expect(await spoken('TOP-10', '+3%'), ['TOP-10', '+3% on 2026-12-25']);
  });

  testWidgets('card/direction: a value with no letter keeps its sequence', (tester) async {
    await tester.pumpMono(
      const MonoCard(
        children: [MonoCardStat(label: 'Visits', headingLevel: 3, value: '+12%')],
      ),
      around: const Around(direction: TextDirection.rtl),
    );
    final value = paragraph(tester, '12%');
    double left(int index) =>
        value.getBoxesForSelection(TextSelection(baseOffset: index, extentOffset: index + 1)).first.left;
    expect(left(1), lessThan(left(2)));
    expect(left(3), lessThan(left(4)));
    expect(tester.getRect(card()).right - box(tester, '12%').right, moreOrLessEquals(16, epsilon: 0.01));
  });

  testWidgets('card/chart: the title, the info icon, and the legend are on one line, and the chart has a text', (
    tester,
  ) async {
    await tester.pumpMono(
      MonoCard(
        children: [
          MonoCardHeader(
            title: 'Visits',
            headingLevel: 3,
            info: MonoIconButton(label: 'About this chart', icon: const MonoIcon(MonoIcons.info), onPressed: () {}),
            legend: const MonoText('2026', size: MonoTextSize.caption),
          ),
          const MonoCardChart(
            alternative: '40 visits in January and 95 in June',
            child: SizedBox(height: 80, child: Text('A label of an axis')),
          ),
        ],
      ),
    );
    final line = box(tester, 'Visits').center.dy;
    expect(tester.getCenter(find.byType(MonoIconButton)).dy, moreOrLessEquals(line, epsilon: 0.51));
    expect(box(tester, '2026').center.dy, moreOrLessEquals(line, epsilon: 0.51));
    expect(tester.spoken(), ['Visits', 'About this chart', '2026', '40 visits in January and 95 in June']);
    expect(tester.semanticsOf(find.byType(MonoCardChart)).flagsCollection.isImage, isTrue);
  });

  Widget content({double width = 256, String? counter = 'Photo 1 of 4', String? badge, String stock = 'In stock'}) =>
      SizedBox(
        width: width,
        child: MonoCard.link(
          onPressed: () {},
          children: [
            MonoCardMedia(
              counter: counter,
              badge: badge,
              child: Semantics(image: true, label: 'A brown bag', child: const AspectRatio(aspectRatio: 1)),
            ),
            const MonoCardHeader(title: _title, headingLevel: 3),
            MonoCardBody(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const MonoText('Sample shop'),
                  Wrap(spacing: 8, children: [const MonoText('EUR 48.00', strong: true), MonoBadge(stock)]),
                ],
              ),
            ),
          ],
        ),
      );

  testWidgets('card/content card/availability: the photo, the title, the owner, the price, and the stock in words', (
    tester,
  ) async {
    await tester.pumpMono(content(stock: 'Sold out'));
    expect(tester.spoken(), [_title, 'A brown bag', 'Photo 1 of 4', 'Sample shop', 'EUR 48.00', 'Sold out']);
  });

  testWidgets('card/content: a screen reader gets each photo with its own texts when two cards are on one line', (
    tester,
  ) async {
    Widget media(String photo, String counter) => MonoCard(
      children: [
        MonoCardMedia(
          counter: counter,
          badge: 'New',
          child: Semantics(image: true, label: photo, child: const SizedBox(height: 120)),
        ),
      ],
    );
    await tester.pumpMono(MonoCardGrid(children: [media('A brown bag', '1 of 4'), media('A red bag', '1 of 2')]));
    expect(tester.spoken(), ['A brown bag', '1 of 4', 'New', 'A red bag', '1 of 2', 'New']);
  });

  testWidgets('card/content-counter: the counter is at the start corner, and the badge at the end corner', (
    tester,
  ) async {
    for (final direction in TextDirection.values) {
      await tester.pumpMono(
        content(badge: 'New'),
        around: Around(direction: direction),
      );
      final isLtr = direction == TextDirection.ltr;
      final outer = tester.getRect(card());
      Rect label(String words) =>
          tester.getRect(find.ancestor(of: find.text(words), matching: find.byType(DecoratedBox)).first);
      final counter = label('Photo 1 of 4');
      expect(counter.top - outer.top, 8);
      expect(isLtr ? counter.left - outer.left : outer.right - counter.right, moreOrLessEquals(8, epsilon: 0.01));
      final badge = label('New');
      expect(badge.top, counter.top);
      expect(isLtr ? outer.right - badge.right : badge.left - outer.left, moreOrLessEquals(8, epsilon: 0.01));

      await tester.pumpMono(
        content(badge: 'New', width: 140),
        around: Around(direction: direction, textSize: 2),
      );
      expect(label('New').overlaps(label('Photo 1 of 4')), isFalse);
      expect(label('New').top, greaterThanOrEqualTo(label('Photo 1 of 4').bottom));
      final narrow = tester.getRect(card());
      expect(
        isLtr ? narrow.right - label('New').right : label('New').left - narrow.left,
        moreOrLessEquals(8, epsilon: 0.01),
      );
    }
    final mono = tester.monoAt(card());
    expect(paragraph(tester, 'Photo 1 of 4').text.style!.color, mono.color.mediaFg);
    await tester.pumpMono(content(counter: null));
    expect(find.descendant(of: find.byType(MonoCardMedia), matching: find.byType(Text)), findsNothing);
  });

  testWidgets('card/large-text card/gap: one column from a text size of 160 %, in the same sequence', (tester) async {
    Widget grid() => MonoCardGrid(
      children: [
        for (final name in ['One', 'Two', 'Three'])
          MonoCard(
            children: [MonoCardStat(label: name, headingLevel: 3, value: name == 'Two' ? '1' : '2', period: 'today')],
          ),
      ],
    );
    await tester.pumpMono(grid(), around: const Around(textSize: 1.59));
    final (one, two, three) = (
      tester.getRect(card().at(0)),
      tester.getRect(card().at(1)),
      tester.getRect(card().at(2)),
    );
    expect(two.left - one.right, 16);
    expect((two.top, two.height), (one.top, one.height));
    expect(three.top - one.bottom, 16);
    expect(three.width, one.width);
    await tester.pumpMono(grid(), around: const Around(textSize: 1.6));
    expect(tester.getRect(card().at(0)).width, 390);
    expect(tester.getRect(card().at(1)).top, tester.getRect(card().at(0)).bottom + 16);
    expect(tester.spoken().where((text) => text.length > 2), ['One', 'today', 'Two', 'today', 'Three', 'today']);
  });

  final samples = <String, WidgetBuilder>{
    'static': (context) => MonoCard(
      children: [
        MonoCardHeader(
          title: 'Speicherplatzverwaltung der Bestellungen',
          headingLevel: 3,
          actions: [MonoIconButton(label: 'Mehr', icon: const MonoIcon(MonoIcons.more), onPressed: () {})],
        ),
        const MonoCardBody(child: Text('Sie verwenden 12 GB von 50 GB Speicherplatz.')),
        MonoCardFooter(
          children: [MonoButton(onPressed: () {}, child: const Text('Mehr Speicherplatz kaufen'))],
        ),
      ],
    ),
    'stat': (context) => const MonoCard(
      children: [
        MonoCardStat(
          label: 'Neue Benutzerkonten',
          headingLevel: 3,
          value: '1.204.000,00 EUR',
          trend: MonoChartSparkline(label: 'Mehr Konten', values: [1, 3, 2, 4]),
          change: '+12 %',
          period: 'in den letzten 30 Tagen',
        ),
      ],
    ),
    'content': (context) => content(badge: 'Neu', width: 200),
  };
  sizeTests('card', samples);
  targetTests('card', samples);
  contrastTests('card', samples);

  testWidgets('card/minus: a copy of a value has only the number, thus a spreadsheet reads it', (tester) async {
    SelectedContent? content;
    final region = GlobalKey<SelectableRegionState>();
    await tester.pumpMono(
      SelectableRegion(
        key: region,
        selectionControls: emptyTextSelectionControls,
        onSelectionChanged: (now) => content = now,
        child: const MonoCard(
          children: [MonoCardStat(label: 'Sales', headingLevel: 3, value: '-1,240.50')],
        ),
      ),
    );
    region.currentState!.selectAll();
    await tester.pump();
    expect(
      content!.plainText.runes.map((rune) => rune.toRadixString(16)),
      'Sales-1,240.50'.runes.map((rune) => rune.toRadixString(16)),
    );
  });

  testWidgets('card/minus: each sign is on the line of its number', (tester) async {
    final errors = <String>[];
    // An app that writes its own amounts can have a normal space after the currency.
    for (final value in [
      r'-$500 (-$300)',
      '-\u20ac 500 (-\u20ac 300)',
      '-CHF 500 (-CHF 300)',
      r'-US$ 500 (-US$ 300)',
      // Some languages write the percent sign before the number.
      '-%50 (-%30)',
    ]) {
      for (var width = 112.0; width < 260; width += 4) {
        await tester.pumpMono(
          SizedBox(
            width: width,
            child: MonoCard(
              children: [MonoCardStat(label: 'Sales', headingLevel: 3, value: value)],
            ),
          ),
        );
        final text = tester
            .renderObjectList<RenderParagraph>(find.byType(RichText))
            .firstWhere((each) => each.text.toPlainText().contains('\u2212'));
        final words = text.text.toPlainText();
        double top(int index) =>
            text.getBoxesForSelection(TextSelection(baseOffset: index, extentOffset: index + 1)).first.top;
        for (final sign in '\u2212'.allMatches(words)) {
          final number = words.indexOf(RegExp(r'\d'), sign.start);
          if ((top(sign.start) - top(number)).abs() > 3) errors.add('$value in $width px');
        }
      }
    }
    expect(errors, isEmpty);
  });

  testWidgets('card/nested-control: the focus goes through the controls of a card from the top to the bottom', (
    tester,
  ) async {
    final log = <String>[];
    Widget card(String name) => MonoCard.link(
      onPressed: () => log.add(name),
      children: [
        MonoCardHeader(
          title: name,
          headingLevel: 3,
          actions: [MonoButton(onPressed: () => log.add('$name header'), child: const Text('More'))],
        ),
        MonoCardFooter(
          children: [MonoButton(onPressed: () => log.add('$name footer'), child: const Text('Open'))],
        ),
      ],
    );
    await tester.pumpMono(
      MonoCardGrid(children: [card('A'), card('B')]),
      around: const Around(size: Windows.tablet),
    );
    for (var i = 0; i < 6; i++) {
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(log, ['A', 'A header', 'A footer', 'B', 'B header', 'B footer']);
  });

  testWidgets('card/large-text: a card keeps its state when the grid changes its columns', (tester) async {
    const grid = SingleChildScrollView(
      child: MonoCardGrid(
        children: [
          MonoCard(
            key: ValueKey('a'),
            children: [MonoCardBody(child: MonoTextField(label: 'Note'))],
          ),
          MonoCard(
            key: ValueKey('b'),
            children: [MonoCardHeader(title: 'B', headingLevel: 3)],
          ),
        ],
      ),
    );
    await tester.pumpMono(grid);
    await tester.enterText(find.byType(EditableText), 'hello');
    await tester.pumpMono(grid, around: const Around(textSize: 1.6));
    expect(tester.widget<EditableText>(find.byType(EditableText)).controller.text, 'hello');
  });

  testWidgets('card/loading: a card on a page below a different page does not tell its status', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpMono(
      const MonoCard(loading: true, children: [MonoCardHeader(title: 'Sales', headingLevel: 3)]),
      navigatorKey: navigator,
      settle: false,
    );
    navigator.currentState!.push(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => const ColoredBox(color: Color(0xff000000), child: Text('Next page')),
        transitionDuration: Duration.zero,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 5, milliseconds: 100));
    await tester.pump();
    final spoken = tester.spoken();
    await tester.pump(const Duration(seconds: 3));
    expect(spoken, ['Next page']);
  });

  testWidgets('card/header: a card with a header can be in an IntrinsicWidth', (tester) async {
    await tester.pumpMono(
      const IntrinsicWidth(
        child: MonoCard(children: [MonoCardHeader(title: 'Sales', headingLevel: 3)]),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  for (final (width, sizes) in [
    (288.0, [1.0, 1.15, 1.3, 1.5, 1.59, 2.0, 3.2]),
    (328.0, [1.0, 1.15, 1.3, 1.5]),
  ]) {
    testWidgets('card/large-text: a number in a grid of $width px never breaks', (tester) async {
      for (final textSize in sizes) {
        await tester.pumpMono(
          SizedBox(
            width: width,
            child: const SingleChildScrollView(
              child: MonoCardGrid(
                children: [
                  MonoCard(
                    children: [
                      MonoCardStat(
                        label: 'Sales',
                        headingLevel: 3,
                        value: '\u20ac18,420.00',
                        change: '-\u20ac1,240.00',
                        period: 'this week',
                      ),
                    ],
                  ),
                  MonoCard(
                    children: [MonoCardStat(label: 'Orders', headingLevel: 3, value: '148')],
                  ),
                ],
              ),
            ),
          ),
          around: Around(textSize: textSize),
        );
        for (final number in ['18,420.00', '1,240.00']) {
          final text = tester.renderObject<RenderParagraph>(find.textContaining(number, findRichText: true).last);
          final start = text.text.toPlainText(includeSemanticsLabels: false).indexOf(number);
          final boxes = text.getBoxesForSelection(
            TextSelection(baseOffset: start, extentOffset: start + number.length),
          );
          expect(boxes.map((box) => box.top.round()).toSet(), hasLength(1), reason: '$number at $textSize');
          final card = tester.getRect(find.byType(MonoCard).first);
          final shown = MatrixUtils.transformRect(text.getTransformTo(null), boxes.last.toRect());
          expect(shown.right, lessThanOrEqualTo(card.right - 15), reason: '$number at $textSize');
        }
      }
    });
  }

  testWidgets('card/large-text: the grid has its columns when each number fits', (tester) async {
    Future<bool> isOneColumn(String value) async {
      await tester.pumpMono(
        SizedBox(
          width: 328,
          child: MonoCardGrid(
            children: [
              MonoCard(
                children: [MonoCardStat(label: 'Sales', headingLevel: 3, value: value)],
              ),
              const MonoCard(
                children: [MonoCardStat(label: 'Orders', headingLevel: 3, value: '148')],
              ),
            ],
          ),
        ),
      );
      return tester.getTopLeft(find.byType(MonoCard).first).dx == tester.getTopLeft(find.byType(MonoCard).last).dx;
    }

    expect(await isOneColumn('EUR 148'), isFalse);
    expect(await isOneColumn('18,420,120.00'), isTrue);
    expect(await isOneColumn('EUR 148'), isFalse);
  });

  group('none: a grid with minWidth', () {
    Widget stat(String label) => MonoCard(
      children: [MonoCardStat(label: label, headingLevel: 3, value: '148')],
    );

    /// The number of cards in the first row.
    Future<int> columnsIn(WidgetTester tester, double width, {int columns = 4, double textSize = 1}) async {
      await tester.pumpMono(
        SizedBox(
          width: width,
          child: MonoCardGrid(
            columns: columns,
            minWidth: 200,
            children: [
              for (final label in ['A', 'B', 'C', 'D', 'E']) stat(label),
            ],
          ),
        ),
        around: Around(size: Windows.desktop, textSize: textSize),
      );
      expect(tester.takeException(), isNull);
      final tops = [for (var i = 0; i < 5; i++) tester.getTopLeft(find.byType(MonoCard).at(i)).dy];
      return tops.where((top) => top == tops.first).length;
    }

    testWidgets('has as many columns as its own width has space for', (tester) async {
      // Two cards of 200 px and their gap of 16 px.
      expect(await columnsIn(tester, 415), 1);
      expect(await columnsIn(tester, 416), 2);
      expect(await columnsIn(tester, 632), 3);
      expect(await columnsIn(tester, 900), 4);
      expect(await columnsIn(tester, 1200), 4, reason: 'columns is the largest number');
      expect(await columnsIn(tester, 1200, columns: 3), 3);
      expect(await columnsIn(tester, 150), 1, reason: 'one column is always possible');
      expect(await columnsIn(tester, 900, textSize: 1.6), 1);
    });

    testWidgets('with no number of columns, has as many columns as it has space for and cards for', (tester) async {
      for (final (cards, width, expected) in [(5, 1080.0, 5), (5, 1000.0, 4), (3, 1080.0, 3), (1, 1080.0, 1)]) {
        await tester.pumpMono(
          SizedBox(
            width: width,
            child: MonoCardGrid(minWidth: 200, children: [for (var i = 0; i < cards; i++) stat('$i')]),
          ),
          around: const Around(size: Windows.desktop),
        );
        final card = tester.getSize(find.byType(MonoCard).first).width;
        expect(card, moreOrLessEquals((width - 16 * (expected - 1)) / expected), reason: '$cards cards in $width px');
      }
    });

    testWidgets('has the height of its rows in an IntrinsicHeight', (tester) async {
      Widget grid() => MonoCardGrid(columns: 4, minWidth: 200, children: [stat('A'), stat('B'), stat('C')]);
      await tester.pumpMono(
        SizedBox(width: 440, child: grid()),
        around: const Around(size: Windows.desktop),
      );
      final height = tester.getSize(find.byType(MonoCardGrid)).height;
      await tester.pumpMono(
        SizedBox(width: 440, child: IntrinsicHeight(child: grid())),
        around: const Around(size: Windows.desktop),
      );
      expect(tester.getSize(find.byType(MonoCardGrid)).height, height);
    });
  });

  testWidgets('card/padding: the rows of a list in a card start at the line of the header', (tester) async {
    for (final (size, padding) in [(MonoCardSize.md, 16.0), (MonoCardSize.lg, 20.0)]) {
      for (final direction in TextDirection.values) {
        await tester.pumpMono(
          MonoCard(
            size: size,
            children: [
              const MonoCardHeader(title: 'Orders', headingLevel: 3),
              MonoList(
                label: 'Orders',
                flush: true,
                children: [MonoListRow.link(title: 'Sam Rivera', onPressed: () {})],
              ),
            ],
          ),
          around: Around(direction: direction),
        );
        final card = tester.getRect(find.byType(MonoCard));
        final header = tester.getRect(find.text('Orders'));
        final row = tester.getRect(find.text('Sam Rivera'));
        if (direction == TextDirection.ltr) {
          expect((header.left, row.left), (card.left + padding, card.left + padding));
        } else {
          expect((header.right, row.right), (card.right - padding, card.right - padding));
        }
        final target = tester.getRect(find.byType(MonoListRow));
        expect(target.left, greaterThanOrEqualTo(card.left));
        expect(target.right, lessThanOrEqualTo(card.right));
      }
    }
  });

  testWidgets('card/static: a screen reader reads two cards in one row one after the other', (tester) async {
    Widget card(String name) => MonoCard(
      children: [
        MonoCardHeader(title: 'Title $name', headingLevel: 3),
        MonoCardBody(child: Text('Body $name')),
        MonoCardStat(label: 'Label $name', headingLevel: 3, value: name == 'A' ? '1' : '2'),
      ],
    );
    await tester.pumpMono(
      MonoCardGrid(children: [card('A'), card('B')]),
      around: const Around(size: Windows.tablet),
    );
    expect(tester.spoken(), ['Title A', 'Body A', 'Label A', '1', 'Title B', 'Body B', 'Label B', '2']);
  });

  group('none: a card with less content than the other card of its row', () {
    Future<(Rect card, Rect last)> show(WidgetTester tester, List<Widget> children, Finder last) async {
      await tester.pumpMono(
        MonoCardGrid(
          children: [
            const MonoCard(children: [MonoCardBody(child: SizedBox(height: 400))]),
            MonoCard(children: children),
          ],
        ),
        around: const Around(size: Windows.tablet),
      );
      expect(tester.getSize(find.byType(MonoCard).first).height, tester.getSize(find.byType(MonoCard).last).height);
      return (tester.getRect(find.byType(MonoCard).last), tester.getRect(last));
    }

    testWidgets('has its chart up to the bottom', (tester) async {
      const header = MonoCardHeader(title: 'Trips', headingLevel: 3);
      const plot = ColoredBox(key: ValueKey('plot'), color: Color(0xff336699), child: SizedBox(height: 100));
      final (chartCard, chart) = await show(tester, const [
        header,
        MonoCardChart(alternative: 'Trips', child: plot),
      ], find.byKey(const ValueKey('plot')));
      expect(chart.bottom, chartCard.bottom - 16);
      expect(chart.height, greaterThan(300));

      final (card, trips) = await show(tester, const [
        MonoChart(
          title: 'Trips',
          headingLevel: 3,
          categories: MonoChartCategories.names(['Bus', 'Train']),
          categoryLabel: 'Vehicle',
          series: [
            MonoChartSeries(label: 'Trips', values: [12, 18]),
          ],
        ),
      ], find.byType(MonoChart));
      expect(trips.bottom, card.bottom - 16);
    });

    testWidgets('does not make a different part higher', (tester) async {
      final button = MonoButton(onPressed: () {}, child: const Text('Open'));
      for (final last in [
        button,
        MonoCardFooter(children: [button]),
      ]) {
        final (card, rect) = await show(tester, [
          const MonoCardHeader(title: 'Trips', headingLevel: 3),
          last,
        ], find.byType(MonoButton));
        expect(rect.height, 44);
        expect(rect.top, lessThan(card.top + 100));
      }
    });
  });

  testWidgets('card/focus: autofocus gives the focus to a card with an action', (tester) async {
    var presses = 0;
    for (final card in [
      MonoCard.link(
        autofocus: true,
        onPressed: () => presses++,
        children: const [MonoCardHeader(title: 'A', headingLevel: 3)],
      ),
      MonoCard.button(
        autofocus: true,
        onPressed: () => presses++,
        children: const [MonoCardHeader(title: 'A', headingLevel: 3)],
      ),
    ]) {
      await tester.pumpMono(KeyedSubtree(key: UniqueKey(), child: card));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(presses, 2);
  });
}

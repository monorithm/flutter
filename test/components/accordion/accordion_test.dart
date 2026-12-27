import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind, Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/anchored_surface.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/modal_surface.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/accordion/accordion.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

// n/a accordion/no-necessary-content: Only the app knows its content. The comment of `content` has the rule.
// n/a accordion/find: Flutter has no search in the page and no link to a part of the content.
// n/a accordion/forced-colors: Flutter has no forced colors. The chevron has a color of the theme.
// n/a accordion/tv: The package is for phones, tablets, and computers.
// n/a accordion/car: The package is for phones, tablets, and computers.
// n/a accordion/watch: The package is for phones, tablets, and computers.
// n/a accordion/xr: The package is for phones, tablets, and computers.

/// On a phone, the text directly before a group has the name of the group.
const _computer = TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.windows});

void main() {
  Widget control(String name, {FocusNode? node, VoidCallback? onPressed}) => Pressable(
    source: 'button',
    focusNode: node,
    moment: null,
    onPressed: onPressed ?? () {},
    builder: (context, state) => Text(state.focused ? '[$name]' : name),
  );

  List<MonoAccordionSection<int>> sections({
    Map<int, Widget> content = const {},
    Set<int> without = const {},
    int count = 4,
  }) => [
    for (var value = 1; value <= count; value++)
      if (!without.contains(value))
        MonoAccordionSection(
          value: value,
          title: 'Title $value',
          summary: value.isOdd ? 'Summary $value' : null,
          content: content[value] ?? Text('Content $value'),
        ),
  ];

  Finder header(int value) =>
      find.ancestor(of: find.text('Title $value'), matching: find.byType(Pressable, skipOffstage: false)).first;
  Finder ring(int value) => find.descendant(of: header(value), matching: find.byType(FocusRing)).first;
  Finder chevron(int value) => find.descendant(of: header(value), matching: find.byType(MonoIcon));
  bool isOpen(WidgetTester tester, int value) =>
      tester.semanticsOf(header(value)).flagsCollection.isExpanded == Tristate.isTrue;
  List<int> open(WidgetTester tester, {int count = 4}) => [
    for (var value = 1; value <= count; value++)
      if (find.text('Title $value').evaluate().isNotEmpty && isOpen(tester, value)) value,
  ];
  bool hasFocus(WidgetTester tester, int value) => tester.widget<Pressable>(header(value)).focusNode!.hasPrimaryFocus;
  double turn(WidgetTester tester, int value) {
    final transform = tester.widget<Transform>(
      find.ancestor(of: chevron(value), matching: find.byType(Transform)).first,
    );
    final matrix = transform.transform;
    return math.atan2(matrix.entry(1, 0), matrix.entry(0, 0)).abs();
  }

  double heightOf(WidgetTester tester) => tester.getSize(find.byType(MonoAccordion<int>)).height;
  TextStyle style(WidgetTester tester, String text) =>
      tester.renderObject<RenderParagraph>(find.text(text)).text.style!;
  Future<void> key(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  // A page that scrolls, with space above and below the accordion. In a view with slivers, the place of a widget is the one
  // of the last paint, also when the view scrolls after it.
  Widget page(Widget child, {ScrollController? controller, double above = 200, double below = 1500}) =>
      CustomScrollView(
        controller: controller,
        slivers: [
          SliverToBoxAdapter(child: SizedBox(height: above)),
          SliverToBoxAdapter(child: child),
          SliverToBoxAdapter(child: SizedBox(height: below)),
        ],
      );

  void expectInWindow(WidgetTester tester, int value, String when) {
    final box = tester.getRect(find.byWidgetPredicate((widget) => widget == tester.widget(header(value))));
    expect(box.top, greaterThanOrEqualTo(-0.01), reason: 'header $value $when');
    expect(box.bottom, lessThanOrEqualTo(844.01), reason: 'header $value $when');
  }

  testWidgets('accordion/role: on a phone, a screen reader does not read the name of the header again at the content', (
    tester,
  ) async {
    await tester.pumpMono(MonoAccordion(sections: sections(), initialValue: const {1}));
    expect(tester.semanticsOf(header(1)).label, 'Title 1, Summary 1');
    expect(find.bySemanticsLabel('Title 1, Summary 1'), findsOneWidget);
    expect(
      find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.role == SemanticsRole.region),
      findsNothing,
    );
  });

  testWidgets(
    'accordion/role accordion/heading-level: a header is a button in a heading, and it tells its state',
    variant: _computer,
    (tester) async {
      await tester.pumpMono(MonoAccordion(sections: sections(), initialValue: const {1}));
      final first = tester.semanticsOf(header(1));
      expect(first.label, 'Title 1, Summary 1');
      expect(first.value, 'Open');
      expect(first.flagsCollection.isButton, isTrue);
      expect(first.flagsCollection.isHeader, isTrue);
      expect(first.headingLevel, 3);
      expect(first.flagsCollection.isExpanded, Tristate.isTrue);
      final second = tester.semanticsOf(header(2));
      expect((second.label, second.value), ('Title 2', 'Closed'));
      expect(second.flagsCollection.isExpanded, Tristate.isFalse);
      final region = find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.role == SemanticsRole.region,
      );
      expect(region, findsOneWidget);
      expect(tester.semanticsOf(region).label, 'Title 1, Summary 1');
      await tester.pumpMono(MonoAccordion(sections: sections(), headingLevel: 5));
      expect(tester.semanticsOf(header(1)).headingLevel, 5);
    },
  );

  testWidgets('accordion/one-or-more accordion/target: one section at a time, and the user can close it', (
    tester,
  ) async {
    final values = <Set<int>>[];
    await tester.pumpMono(MonoAccordion(sections: sections(), onChanged: values.add));
    expect(open(tester), isEmpty);
    await tester.tap(header(1));
    await tester.pumpAndSettle();
    expect(open(tester), [1]);
    await tester.tap(chevron(3));
    await tester.pumpAndSettle();
    expect(open(tester), [3]);
    // The space at the edge of the row is also a part of the target.
    await tester.tapAt(tester.getRect(header(3)).bottomRight - const Offset(3, 3));
    await tester.pumpAndSettle();
    expect(open(tester), isEmpty);
    expect(values, [
      {1},
      {3},
      <int>{},
    ]);
    await tester.pumpMono(MonoAccordion(sections: sections(), value: const {2, 3}));
    expect(open(tester), [2], reason: 'Never two open sections');
  });

  testWidgets('accordion/one-or-more: more than one section, and a value of the app', (tester) async {
    final values = <Set<int>>[];
    await tester.pumpMono(
      MonoAccordion(sections: sections(), multiple: true, initialValue: const {2}, onChanged: values.add),
    );
    await tester.tap(header(1));
    await tester.pumpAndSettle();
    expect(open(tester), [1, 2]);
    await tester.tap(header(2));
    await tester.pumpAndSettle();
    expect(open(tester), [1]);
    expect(values, [
      {1, 2},
      {1},
    ]);
    values.clear();
    await tester.pumpMono(
      MonoAccordion(sections: sections(), multiple: true, value: const {3, 4}, onChanged: values.add),
    );
    expect(open(tester), [3, 4]);
    await tester.tap(header(4));
    await tester.pumpAndSettle();
    expect(open(tester), [3, 4], reason: 'The app did not accept the change');
    expect(values, [
      {3},
    ]);
  });

  testWidgets('accordion/keyboard: each header is a Tab stop, and Enter and Space open and close', (tester) async {
    await tester.pumpMono(MonoAccordion(sections: sections(content: {2: control('inside')})));
    for (var value = 1; value <= 4; value++) {
      await tester.tab();
      expect(hasFocus(tester, value), isTrue, reason: 'header $value');
    }
    await tester.tab(times: 2, back: true);
    await key(tester, LogicalKeyboardKey.enter);
    expect(open(tester), [2]);
    expect(hasFocus(tester, 2), isTrue);
    await tester.tab();
    expect(find.text('[inside]'), findsOneWidget);
    await tester.tab();
    expect(hasFocus(tester, 3), isTrue);
    await tester.tab(times: 2, back: true);
    await key(tester, LogicalKeyboardKey.space);
    expect(open(tester), isEmpty);
    expect(hasFocus(tester, 2), isTrue);
    await tester.tab();
    expect(hasFocus(tester, 3), isTrue, reason: 'The content of a closed section has no Tab stop');
  });

  testWidgets('accordion/closed: the content does not show, and its state stays', (tester) async {
    await tester.pumpMono(MonoAccordion(sections: sections(content: {1: const _Counter()}, count: 2)));
    expect(find.byType(_Counter, skipOffstage: false), findsNothing, reason: 'Not in the tree before the first open');
    await tester.tap(header(1));
    await tester.pumpAndSettle();
    final state = tester.state<_CounterState>(find.byType(_Counter));
    await tester.tap(find.text('0 presses'));
    await tester.pump();
    expect(find.text('1 presses'), findsOneWidget);
    await tester.tap(header(1));
    await tester.pump();
    expect(tester.spoken().where((text) => text.contains('presses')), isEmpty, reason: 'From the start of the close');
    await tester.pumpAndSettle();
    expect(find.text('1 presses'), findsNothing);
    expect(state.mounted, isTrue);
    await tester.tap(header(1));
    await tester.pumpAndSettle();
    expect(find.text('1 presses'), findsOneWidget);
  });

  group('accordion/in-view:', () {
    // The sections have a different height, and one of them is higher than the window.
    List<MonoAccordionSection<int>> high({VoidCallback? onNext}) => sections(
      content: {
        1: SizedBox(
          height: 2000,
          child: Align(
            alignment: Alignment.bottomLeft,
            child: control('Next', onPressed: onNext),
          ),
        ),
        3: const SizedBox(height: 600),
      },
    );

    for (final reduced in [false, true]) {
      final name = reduced ? ' (reduced motion)' : '';
      testWidgets('the header of the press stays in the window in each frame$name', (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        await tester.pumpMono(
          page(
            MonoAccordion(sections: high(), initialValue: const {1}),
            controller: controller,
          ),
          around: Around(reducedMotion: reduced),
          alignment: null,
        );
        controller.jumpTo(1800);
        await tester.pump();
        expectInWindow(tester, 3, 'at the start');
        await tester.tap(header(3));
        for (var frame = 0; frame < 20; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
          expectInWindow(tester, 3, 'in frame $frame');
        }
        expect(open(tester), [3]);
        expect(tester.getRect(header(3)).top, closeTo(0, 0.5), reason: 'The page scrolls only as much as necessary');
      });

      testWidgets('the header stays when the app changes the section 300 ms after the press$name', (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        final value = ValueNotifier(const {1});
        addTearDown(value.dispose);
        await tester.pumpMono(
          page(
            ValueListenableBuilder(
              valueListenable: value,
              builder: (context, open, _) => MonoAccordion(
                sections: high(),
                value: open,
                onChanged: (next) => Future.delayed(const Duration(milliseconds: 300), () => value.value = next),
              ),
            ),
            controller: controller,
          ),
          around: Around(reducedMotion: reduced),
          alignment: null,
        );
        controller.jumpTo(1800);
        await tester.pump();
        await tester.tap(header(3));
        for (var frame = 0; frame < 40; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
          expectInWindow(tester, 3, 'in frame $frame');
        }
        expect(open(tester), [3]);
      });

      testWidgets('the header of the section that the app closes comes into the window$name', (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        var value = {1};
        await tester.pumpMono(
          page(
            StatefulBuilder(
              builder: (context, setState) => MonoAccordion(
                sections: high(onNext: () => setState(() => value = {2})),
                value: value,
              ),
            ),
            controller: controller,
          ),
          around: Around(reducedMotion: reduced),
          alignment: null,
        );
        controller.jumpTo(1700);
        await tester.pump();
        await tester.tap(find.text('Next'));
        // The first frame gets the change, and the motion starts in the next one.
        await tester.pump();
        for (var frame = 0; frame < 20; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
          expectInWindow(tester, 1, 'in frame $frame');
        }
        expect(open(tester), [2]);
      });
    }

    testWidgets('the window does not move for a section that the user does not see', (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      Widget build(Set<int> value) => page(
        MonoAccordion(sections: high(), value: value),
        controller: controller,
      );
      await tester.pumpMono(build(const {3}), alignment: null, around: const Around(size: Size(390, 300)));
      controller.jumpTo(1300);
      await tester.pump();
      await tester.pumpMono(build(const {}), alignment: null, around: const Around(size: Size(390, 300)));
      expect(controller.offset, 1300);
    });

    testWidgets('a lazy list, a bar that stays at its top, and an inner list that does not scroll', (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpMono(
        CustomScrollView(
          controller: controller,
          slivers: [
            const PinnedHeaderSliver(child: SizedBox(height: 56, width: double.infinity)),
            const SliverToBoxAdapter(child: SizedBox(height: 200)),
            SliverList.list(
              children: [
                ListView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  children: [
                    MonoAccordion(sections: high(), initialValue: const {1}),
                  ],
                ),
                const SizedBox(height: 1500),
              ],
            ),
          ],
        ),
        alignment: null,
      );
      controller.jumpTo(1900);
      await tester.pump();
      await tester.tap(header(3));
      for (var frame = 0; frame < 20; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.getRect(header(3)).top, greaterThanOrEqualTo(55.9), reason: 'in frame $frame');
      }
      expect(tester.getRect(header(3)).top, closeTo(56, 0.5));
    });
  });

  group('accordion/focus-stays:', () {
    testWidgets('the header gets the focus from the content of a section that closes', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      Widget build(Set<int> value) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          control('before'),
          MonoAccordion(
            sections: sections(content: {2: control('inside', node: node)}),
            value: value,
          ),
        ],
      );
      await tester.pumpMono(build(const {2}));
      node.requestFocus();
      await tester.pump();
      await tester.pumpMono(build(const {3}));
      expect(hasFocus(tester, 2), isTrue);
      // The focus at a different place stays there.
      await tester.pumpMono(build(const {2}));
      node.requestFocus();
      await tester.pump();
      await tester.tab(times: 3, back: true);
      expect(find.text('[before]'), findsOneWidget);
      await tester.pumpMono(build(const {}));
      expect(find.text('[before]'), findsOneWidget);
    });

    testWidgets('a press with a finger on a different header does not move the focus', (tester) async {
      await tester.pumpMono(
        MonoAccordion(
          sections: sections(content: {1: const _Counter()}),
          initialValue: const {1},
        ),
      );
      await tester.tap(find.text('0 presses'));
      await tester.tap(header(3));
      await tester.pumpAndSettle();
      expect(open(tester), [3]);
      expect([for (var value = 1; value <= 4; value++) hasFocus(tester, value)], everyElement(isFalse));
    });

    testWidgets('the header in its place gets the focus of a section that goes away', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      Widget build(Set<int> without) => MonoAccordion(
        sections: sections(
          content: {2: control('inside', node: node)},
          without: without,
        ),
        initialValue: const {2},
      );
      await tester.pumpMono(build(const {}));
      node.requestFocus();
      await tester.pump();
      await tester.pumpMono(build(const {2}));
      expect(hasFocus(tester, 3), isTrue);
      await tester.tab();
      expect(hasFocus(tester, 4), isTrue);
      await tester.pumpMono(build(const {2, 4}));
      expect(hasFocus(tester, 3), isTrue, reason: 'The last header');
      await tester.pumpMono(MonoAccordion(sections: sections(count: 0)));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a choice in a popup closes the section', (tester) async {
      final controller = MonoOverlayController();
      addTearDown(controller.dispose);
      var value = {1};
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) => MonoAccordion(
            value: value,
            sections: sections(
              content: {
                1: AnchoredSurface(
                  controller: controller,
                  source: 'menu',
                  surface: (context) => control(
                    'choice',
                    onPressed: () {
                      controller.close();
                      setState(() => value = {});
                    },
                  ),
                  child: control('menu', onPressed: controller.open),
                ),
              },
            ),
          ),
        ),
      );
      await tester.tab(times: 2);
      expect(find.text('[menu]'), findsOneWidget);
      await key(tester, LogicalKeyboardKey.enter);
      expect(find.text('[choice]'), findsOneWidget);
      await key(tester, LogicalKeyboardKey.enter);
      expect(open(tester), isEmpty);
      expect(hasFocus(tester, 1), isTrue);
    });

    for (final byKey in [true, false]) {
      testWidgets('a choice in a sheet closes the section (${byKey ? 'keys' : 'finger'})', (tester) async {
        var value = {1};
        await tester.pumpMono(
          StatefulBuilder(
            builder: (context, setState) => MonoAccordion(
              value: value,
              sections: sections(
                content: {
                  1: Builder(
                    builder: (context) => control(
                      'sheet',
                      onPressed: () => showModalSurface<void>(
                        context: context,
                        source: 'sheet',
                        motion: const ModalMotion(
                          enter: Duration(milliseconds: 200),
                          exit: Duration(milliseconds: 200),
                          enterCurve: Curves.linear,
                          exitCurve: Curves.linear,
                        ),
                        builder: (context, animation) => Center(
                          child: control(
                            'choice',
                            onPressed: () {
                              setState(() => value = {});
                              Navigator.pop(context);
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                },
              ),
            ),
          ),
        );
        Future<void> press(String name) async {
          if (!byKey) await tester.tap(find.text(name));
          if (byKey) await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
        }

        if (byKey) await tester.tab(times: 2);
        await press('sheet');
        if (byKey) await tester.tab();
        await press(byKey ? '[choice]' : 'choice');
        expect(open(tester), isEmpty);
        expect(hasFocus(tester, 1), isTrue);
      });
    }
  });

  testWidgets('accordion/look: the container, the lines, and the content', (tester) async {
    await tester.pumpMono(
      MonoAccordion(sections: sections(), initialValue: const {1}),
      alignment: Alignment.topCenter,
    );
    final mono = tester.monoAt(header(1));
    final box = tester.widget<DecoratedBox>(
      find.descendant(of: find.byType(MonoAccordion<int>), matching: find.byType(DecoratedBox)).first,
    );
    expect(
      box.decoration,
      BoxDecoration(
        color: mono.color.surface,
        border: Border.all(color: mono.color.line),
        borderRadius: BorderRadius.circular(mono.radius.lg),
      ),
    );
    final lines = find.byWidgetPredicate((widget) => widget is ColoredBox && widget.color == mono.color.lineSubtle);
    expect(lines, findsNWidgets(3));
    expect(tester.getSize(lines.first).height, 1);
    expect(style(tester, 'Content 1').color, mono.color.fg2);
    expect(style(tester, 'Content 1').fontSize, mono.metrics(MonoTextSize.prose).fontSize);
    final all = tester.getRect(find.byType(MonoAccordion<int>));
    final content = tester.getRect(find.text('Content 1'));
    expect(content.left - all.left, 16);
    expect(content.top, tester.getRect(header(1)).bottom);
    expect(tester.getRect(lines.first).top - content.bottom, 16);
  });

  testWidgets('accordion/header accordion/density: the sizes of a header', (tester) async {
    for (final (density, height, title) in [(MonoDensity.pointer, 52.0, 15.0), (MonoDensity.touch, 56.0, 16.0)]) {
      await tester.pumpMono(
        MonoAccordion(sections: sections(), initialValue: const {1}),
        around: Around(density: density),
      );
      final mono = tester.monoAt(header(1));
      expect(tester.getSize(header(2)).height, height);
      expect(tester.getSize(header(1)).height, greaterThanOrEqualTo(height));
      expect(style(tester, 'Title 1').fontSize, title);
      expect(style(tester, 'Title 1').color, mono.color.fgStrong);
      expect(style(tester, 'Summary 1').fontSize, mono.metrics(MonoTextSize.small).fontSize);
      expect(style(tester, 'Summary 1').color, mono.color.fgMuted);
      expect(tester.getRect(find.text('Summary 1')).top - tester.getRect(find.text('Title 1')).bottom, 2);
      expect(tester.getSize(chevron(1)), const Size.square(18));
      expect(tester.getRect(header(1)).right - tester.getRect(chevron(1)).right, 16);
      expect(tester.getRect(find.text('Title 1')).left - tester.getRect(header(1)).left, 16);
      expect(tester.getRect(chevron(1)).left - tester.getRect(find.text('Title 1')).right, greaterThanOrEqualTo(12));
      expect(turn(tester, 1), closeTo(math.pi, 0.001), reason: 'Up when it is open');
      expect(turn(tester, 2), 0);
    }
  });

  testWidgets('accordion/wrap: a long text makes the header higher', (tester) async {
    final long = 'A long title that does not fit on one line ' * 3;
    await tester.pumpMono(
      page(
        MonoAccordion(
          sections: [MonoAccordionSection(value: 1, title: long, summary: long, content: const Text('Content'))],
        ),
      ),
      around: const Around(size: Windows.narrow, textSize: 2),
      alignment: null,
    );
    expect(tester.takeException(), isNull);
    for (final text in tester.renderObjectList<RenderParagraph>(find.text(long))) {
      expect(text.didExceedMaxLines, isFalse);
      expect(text.size.height, greaterThan(100));
    }
    final box = tester.getRect(find.byType(Pressable).first);
    expect(tester.getRect(find.byType(MonoIcon)).center.dy, closeTo(box.center.dy, 0.5));
  });

  testWidgets('accordion/hover accordion/motion-reduced: the fills of a header', (tester) async {
    BoxDecoration fill(int value) =>
        tester
                .widgetList<DecoratedBox>(find.descendant(of: header(value), matching: find.byType(DecoratedBox)))
                .first
                .decoration
            as BoxDecoration;
    for (final reduced in [false, true]) {
      await tester.pumpMono(
        MonoAccordion(sections: sections(), key: UniqueKey()),
        around: Around(reducedMotion: reduced),
      );
      final mono = tester.monoAt(header(1));
      final mouse = await tester.hover(header(1));
      await tester.pump(const Duration(milliseconds: 75));
      expect(fill(1).color, isNot(mono.color.hover), reason: 'The change of the fill has its time');
      expect(fill(1).color!.a, greaterThan(0));
      await tester.pumpAndSettle();
      expect(fill(1).color, mono.color.hover);
      expect(fill(1).borderRadius, BorderRadius.vertical(top: Radius.circular(mono.radius.lg - 1)));
      await mouse.removePointer();
      await tester.pumpAndSettle();
      final finger = await tester.startGesture(tester.getCenter(header(1)));
      await tester.pumpAndSettle();
      expect(fill(1).color, mono.color.pressed);
      expect(style(tester, 'Summary 1').color, mono.color.fg2);
      await finger.cancel();
      await tester.pumpAndSettle();
      expect(fill(1).color!.a, 0);
    }
  });

  testWidgets('accordion/focus: keys show the ring on the inner side, and a press shows none', (tester) async {
    bool shows(int value) => tester.widget<FocusRing>(ring(value)).show;
    await tester.pumpMono(MonoAccordion(sections: sections(content: {4: control('inside')})));
    await tester.tab();
    expect(shows(1), isTrue);
    final look = tester.widget<FocusRing>(ring(1));
    final radius = Radius.circular(tester.monoAt(header(1)).radius.lg);
    expect(look.form, FocusRingForm.inside);
    expect(look.corners, BorderRadius.vertical(top: radius));
    expect(tester.widget<FocusRing>(ring(4)).corners, BorderRadius.vertical(bottom: radius));
    await tester.click(header(4));
    await tester.pumpAndSettle();
    expect(hasFocus(tester, 4), isTrue);
    expect(shows(4), isFalse);
    expect(tester.widget<FocusRing>(ring(4)).corners, BorderRadius.zero, reason: 'The content is below it');
    // The content of an open section has no clip.
    final clips = tester.widgetList<ClipRect>(find.ancestor(of: find.text('inside'), matching: find.byType(ClipRect)));
    expect(clips.where((clip) => clip.clipBehavior != Clip.none), isEmpty);
  });

  testWidgets('accordion/direction: the text at the right and the chevron at the left', (tester) async {
    await tester.pumpMono(
      const MonoAccordion(
        sections: [MonoAccordionSection(value: 1, title: 'Title 1', summary: '30 days', content: Text('Content'))],
      ),
      around: const Around(direction: TextDirection.rtl),
    );
    final box = tester.getRect(header(1));
    expect(tester.getRect(chevron(1)).left - box.left, 16);
    expect(box.right - tester.getRect(find.text('Title 1')).right, 16);
    final summary = tester.renderObject<RenderParagraph>(find.text('30 days'));
    expect(summary.textDirection, TextDirection.ltr);
    final digits = summary.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 2)).first;
    final word = summary.getBoxesForSelection(const TextSelection(baseOffset: 3, extentOffset: 7)).first;
    expect(digits.left, lessThan(word.left));
    expect(box.right - summary.localToGlobal(Offset(word.right, 0)).dx, closeTo(16, 1), reason: 'At the start side');
  });

  testWidgets('accordion/motion: the height and the chevron change in 200 ms with ease-in-out', (tester) async {
    await tester.pumpMono(
      MonoAccordion(sections: sections(content: {1: const SizedBox(height: 184)})),
      alignment: Alignment.topCenter,
    );
    final closed = heightOf(tester);
    final curve = tester.monoAt(header(1)).easing.easeInOut;
    await tester.tap(header(1));
    await tester.pump();
    for (final passed in [50, 100, 150]) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(heightOf(tester) - closed, closeTo(200 * curve.transform(passed / 200), 0.5), reason: '$passed ms');
      expect(turn(tester, 1), closeTo(math.pi * curve.transform(passed / 200), 0.01), reason: '$passed ms');
    }
    await tester.pump(const Duration(milliseconds: 50));
    expect(heightOf(tester), closed + 200);
    await tester.tap(header(1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 199));
    expect(heightOf(tester), greaterThan(closed));
    await tester.pump(const Duration(milliseconds: 1));
    expect(heightOf(tester), closed);
  });

  testWidgets('accordion/motion-reduced: the section and the chevron change at once, with no fade', (tester) async {
    await tester.pumpMono(
      MonoAccordion(sections: sections(content: {1: const SizedBox(height: 184)})),
      around: const Around(reducedMotion: true),
      alignment: Alignment.topCenter,
    );
    final closed = heightOf(tester);
    await tester.tap(header(1));
    await tester.pump();
    expect(heightOf(tester), closed + 200);
    expect(turn(tester, 1), closeTo(math.pi, 0.001));
    await tester.tap(header(1));
    await tester.pump();
    expect(heightOf(tester), closed);
    expect(turn(tester, 1), 0);
    await tester.pumpAndSettle();
  });

  testWidgets('accordion/moment accordion/no-direct-feedback: one action emits one moment', (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method.startsWith('Haptic') || call.method.startsWith('SystemSound')) calls.add(call);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final moments = await tester.pumpMono(MonoAccordion(sections: sections()));
    await tester.tap(header(1));
    await tester.pumpAndSettle();
    expect(moments, [moment(MonoMoment.open, 'accordion')]);
    await tester.tap(header(2));
    await tester.pumpAndSettle();
    expect(moments, hasLength(2), reason: 'The section that closes emits nothing');
    expect(moments.last, moment(MonoMoment.open, 'accordion'));
    await tester.tap(header(2));
    await tester.pumpAndSettle();
    expect(moments, hasLength(3));
    expect(moments.last, moment(MonoMoment.close, 'accordion'));
    final byApp = await tester.pumpMono(MonoAccordion(sections: sections(), value: const {3}));
    await tester.pumpMono(
      MonoAccordion(sections: sections(), value: const <int>{}),
      moments: byApp,
    );
    expect(byApp, isEmpty, reason: 'A change of the app emits nothing');
    expect(calls, isEmpty);
  });

  testWidgets('a press in the middle of the motion goes back, and the end in the middle gives no error', (
    tester,
  ) async {
    await tester.pumpMono(MonoAccordion(sections: sections()));
    final closed = heightOf(tester);
    await tester.tap(header(1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final middle = heightOf(tester);
    await tester.tap(header(1));
    await tester.pump();
    expect(heightOf(tester), closeTo(middle, 0.5), reason: 'No jump');
    await tester.pumpAndSettle();
    expect(heightOf(tester), closed);
    await tester.tap(header(1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpMono(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('an accordion in the content of a section has its own state', (tester) async {
    await tester.pumpMono(
      page(
        MonoAccordion(
          sections: [
            MonoAccordionSection(
              value: 1,
              title: 'Outer',
              content: MonoAccordion(sections: sections()),
            ),
          ],
          initialValue: const {1},
        ),
      ),
      alignment: null,
    );
    await tester.tap(header(2));
    await tester.pumpAndSettle();
    expect(open(tester), [2]);
    expect(tester.semanticsOf(find.text('Outer')).value, 'Open');
    await tester.tap(find.text('Outer'));
    await tester.pumpAndSettle();
    expect(find.text('Title 2'), findsNothing);
    await tester.tap(find.text('Outer'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(open(tester), [2]);
  });

  Widget long(BuildContext context) => const MonoAccordion(
    multiple: true,
    initialValue: {1},
    sections: [
      MonoAccordionSection(
        value: 1,
        title: 'Materials and care, with a long title that goes to a second line',
        summary: 'Cotton, washable, and a long summary that goes to a second line too',
        content: Text('Wash the shirt at 30 degrees with similar colors. Do not put it in a dryer.'),
      ),
      MonoAccordionSection(value: 2, title: 'Donaudampfschifffahrtsgesellschaft', content: Text('Text')),
    ],
  );
  sizeTests('accordion', {'long': long});
  targetTests('accordion', {'long': long});
  contrastTests('accordion', {
    'long': (context) => SizedBox(height: 400, child: Column(children: [long(context)])),
  });

  testWidgets('accordion/role: a section with an empty title has no region and gives no error', (tester) async {
    await tester.pumpMono(
      const MonoAccordion<int>(
        initialValue: {1},
        sections: [
          MonoAccordionSection(value: 1, title: '', summary: '', content: Text('one')),
          MonoAccordionSection(value: 2, title: 'Two', content: Text('two')),
        ],
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('one'), findsOneWidget);
  });

  testWidgets('accordion: two sections with the same value give a clear error', (tester) async {
    await tester.pumpMono(MonoAccordion<int>(sections: [...sections(count: 1), ...sections(count: 1)]));
    expect(
      tester.takeException(),
      isA<AssertionError>().having((error) => '${error.message}', 'message', contains('1')),
    );
  });

  testWidgets('accordion/keyboard: next to a second accordion, Tab goes into the content of the open section', (
    tester,
  ) async {
    await tester.pumpMono(
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: MonoAccordion<int>(
              initialValue: const {1},
              sections: sections(content: {1: control('inside')}),
            ),
          ),
          Expanded(child: MonoAccordion<int>(sections: sections())),
        ],
      ),
      around: const Around(size: Size(1200, 800), density: MonoDensity.pointer),
    );
    await tester.tab(times: 2);
    expect(find.text('[inside]'), findsOneWidget);
  });

  testWidgets('accordion/in-view: a press leaves its header in its place when a low section closes with the focus', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpMono(
      page(
        controller: scroll,
        MonoAccordion<int>(
          initialValue: const {30},
          sections: sections(count: 30, content: {30: control('low', node: node)}),
        ),
      ),
      alignment: null,
    );
    node.requestFocus();
    await tester.pumpAndSettle();
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    final place = tester.getRect(header(2)).top;
    await tester.tap(header(2));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      expect(tester.getRect(header(2)).top, place, reason: 'frame $i');
    }
    expect(open(tester, count: 30), [2]);
    expect(tester.widget<Pressable>(header(30)).focusNode!.hasFocus, isTrue);
  });
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _presses = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => _presses++),
    child: SizedBox(height: 40, child: Text('$_presses presses')),
  );
}

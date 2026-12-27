import 'dart:ui' show Tristate;

import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/motion.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/tabs/tab_strip.dart';
import 'package:monorithm_ui/src/components/tabs/tabs.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

// n/a tabs/tv: The package is for phones, tablets, and computers.
// n/a tabs/car: The package is for phones, tablets, and computers.
// n/a tabs/watch: The package is for phones, tablets, and computers.
// n/a tabs/xr: The package is for phones, tablets, and computers.

void main() {
  Widget control(String name, {FocusNode? node}) => Pressable(
    source: 'button',
    focusNode: node,
    onPressed: () {},
    builder: (context, state) => Text(state.focused ? '[$name]' : name),
  );

  List<MonoTab<String>> views({Set<String> without = const {}, FocusNode? node}) => [
    MonoTab(
      value: 'products',
      label: 'Products',
      count: 24,
      panel: SizedBox(height: 100, child: control('buy', node: node)),
    ),
    const MonoTab(
      value: 'about',
      label: 'About',
      panel: SizedBox(height: 60, child: Text('A short text')),
    ),
    const MonoTab(
      value: 'admin',
      label: 'Admin',
      enabled: false,
      disabledReason: 'Only an owner sees it',
      panel: Text('secret'),
    ),
    const MonoTab(value: 'go', label: 'Go', count: 1208, panel: _Counter()),
  ].where((tab) => !without.contains(tab.value)).toList();

  Widget tabs({
    List<MonoTab<String>>? list,
    String? value,
    String? initialValue,
    ValueChanged<String>? onChanged,
    bool swipeable = false,
  }) => MonoTabs<String>(
    label: 'Storefront',
    tabs: list ?? views(),
    value: value,
    initialValue: initialValue,
    onChanged: onChanged,
    swipeable: swipeable,
  );

  Finder tab(String label) => find.ancestor(of: find.text(label).hitTestable(), matching: find.byType(Pressable)).first;
  Finder look(String label) => find.descendant(of: tab(label), matching: find.byType(FocusRing)).first;
  RenderTabRow row(WidgetTester tester) => tester.renderObject(find.byType(TabRow));
  Rect line(WidgetTester tester) => row(tester).indicator!.shift(row(tester).localToGlobal(Offset.zero));
  TextStyle style(WidgetTester tester, String text) =>
      tester.renderObject<RenderParagraph>(find.text(text).hitTestable().first).text.style!;
  bool isSelected(WidgetTester tester, String label) =>
      tester.semanticsOf(tab(label)).flagsCollection.isSelected == Tristate.isTrue;
  Future<void> key(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  testWidgets('tabs/role tabs/name tabs/count-name: a screen reader gets the list, the tabs, and the panel', (
    tester,
  ) async {
    await tester.pumpMono(tabs(), alignment: Alignment.topCenter);
    final names = tester.spoken();
    expect(names.where((name) => name.startsWith('Products 24')).toList(), ['Products 24 | 1 of 4']);
    expect(names, containsAllInOrder(['Products 24 | 1 of 4', 'About | 2 of 4', 'Go 1,208 | 4 of 4']));
    expect(tester.semanticsOf(tab('Products')).role, SemanticsRole.tab);
    expect(isSelected(tester, 'Products'), isTrue);
    expect(isSelected(tester, 'About'), isFalse);
    expect(find.bySemanticsLabel('Storefront'), findsOneWidget);
    expect(tester.semanticsOf(find.bySemanticsLabel('Storefront')).role, SemanticsRole.tabBar);
    expect(tester.semanticsOf(find.bySemanticsLabel('Products')).role, SemanticsRole.tabPanel);
  });

  testWidgets('tabs/panel: only the panel of the selected tab shows, and a different one keeps its state', (
    tester,
  ) async {
    await tester.pumpMono(tabs(initialValue: 'go'), alignment: Alignment.topCenter, settle: false);
    await tester.pump(const Duration(milliseconds: 100));
    final state = tester.state<_CounterState>(find.byType(_Counter));
    expect(state.controller.isAnimating, isTrue);
    expect(find.text('buy', skipOffstage: false), findsNothing, reason: 'No panel before the first selection');
    await tester.tap(tab('About'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(find.text('A short text'), findsOneWidget);
    expect(find.byType(_Counter), findsNothing);
    expect(tester.spoken().where((text) => text.contains('turns')), isEmpty);
    expect(TickerMode.valuesOf(state.context).enabled, isFalse);
    expect(Visibility.of(state.context), isFalse);
    await tester.tap(tab('Go'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.state<_CounterState>(find.byType(_Counter)), state);
  });

  testWidgets('tabs/panel: the first tab that is not disabled takes the place of a selected tab that goes away', (
    tester,
  ) async {
    final values = <String>[];
    await tester.pumpMono(tabs(initialValue: 'go', onChanged: values.add), settle: false);
    expect(isSelected(tester, 'Go'), isTrue);
    final moments = await tester.pumpMono(tabs(list: views(without: {'go', 'products'})));
    expect(isSelected(tester, 'About'), isTrue);
    expect(find.text('A short text'), findsOneWidget);
    expect(values, isEmpty);
    expect(moments, isEmpty);
    await tester.pumpMono(tabs(value: 'nothing'));
    expect(tester.takeException(), isAssertionError);
    await tester.pumpMono(tabs(list: const []));
    expect(tester.takeException(), isNull);
  });

  testWidgets('tabs/keyboard tabs/panel-focus: Tab goes to the selected tab, then into the panel', (tester) async {
    await tester.pumpMono(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          control('before'),
          tabs(initialValue: 'products'),
          control('after'),
        ],
      ),
    );
    await tester.tab(times: 2);
    expect(tester.widget<FocusRing>(look('Products')).show, isTrue);
    await tester.tab();
    expect(find.text('[buy]'), findsOneWidget);
    await tester.tab();
    expect(find.text('[after]'), findsOneWidget);
    await tester.tab(times: 2, back: true);
    await key(tester, LogicalKeyboardKey.arrowRight);
    expect(find.text('A short text'), findsOneWidget);
    await tester.tab();
    final ring = find.ancestor(of: find.text('A short text'), matching: find.byType(FocusRing)).first;
    expect(tester.widget<FocusRing>(ring).show, isTrue, reason: 'A panel with no control gets the focus');
    expect(
      find.semantics
          .byPredicate((node) => node.flagsCollection.isFocused == Tristate.isTrue)
          .evaluate()
          .single
          .getSemanticsData()
          .role,
      SemanticsRole.tabPanel,
      reason: 'A screen reader knows it',
    );
    await tester.tab();
    expect(find.text('[after]'), findsOneWidget);
    await tester.tab(times: 2, back: true);
    expect(tester.widget<FocusRing>(look('About')).show, isTrue, reason: 'One Tab stop: the selected tab');
  });

  testWidgets('tabs/arrow-keys tabs/home-end tabs/disabled-focus: the selection follows the focus', (tester) async {
    final values = <String>[];
    final moments = await tester.pumpMono(tabs(onChanged: values.add));
    await tester.tab();
    await key(tester, LogicalKeyboardKey.arrowRight);
    expect(values, ['about']);
    await key(tester, LogicalKeyboardKey.arrowRight);
    expect(tester.widget<FocusRing>(look('Admin')).show, isTrue);
    expect(values, ['about'], reason: 'A disabled tab gets the focus but not the selection');
    expect(find.text('A short text'), findsOneWidget);
    expect(line(tester).left, tester.getRect(look('About')).left);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pump(const Duration(milliseconds: 500));
    expect(values.last, 'go');
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pump(const Duration(milliseconds: 500));
    expect(values.last, 'products');
    expect(moments, List.filled(3, moment(MonoMoment.select, 'tabs')));
  });

  testWidgets('tabs/direction tabs/direction-keys: a layout from right to left mirrors', (tester) async {
    const rtl = Around(direction: TextDirection.rtl);
    await tester.pumpMono(tabs(), around: rtl);
    expect(tester.getRect(look('Products')).left, greaterThan(tester.getRect(look('About')).right));
    expect(tester.getRect(find.text('24')).right, lessThan(tester.getRect(find.text('Products').last).left));
    expect(tester.getRect(look('Products')).right, 390, reason: 'The list starts at the right edge');
    expect(line(tester).right, tester.getRect(look('Products')).right);
    await tester.tab();
    await key(tester, LogicalKeyboardKey.arrowLeft);
    expect(isSelected(tester, 'About'), isTrue);
    await key(tester, LogicalKeyboardKey.arrowRight);
    expect(isSelected(tester, 'Products'), isTrue);
    await key(tester, LogicalKeyboardKey.arrowLeft);
    await key(tester, LogicalKeyboardKey.home);
    expect(isSelected(tester, 'Products'), isTrue);
  });

  testWidgets('tabs/target tabs/density tabs/list: the size of a tab', (tester) async {
    const short = [
      MonoTab(value: 1, label: 'A', panel: SizedBox()),
      MonoTab(value: 2, label: 'B', panel: SizedBox()),
      MonoTab(value: 3, label: 'C', panel: SizedBox()),
    ];
    for (final (density, height, target, body, caption) in [
      (MonoDensity.pointer, 40.0, 24.0, 14.0, 12.0),
      (MonoDensity.touch, 52.0, 44.0, 16.0, 13.0),
    ]) {
      await tester.pumpMono(
        const MonoTabs(label: 'Short', tabs: short),
        around: Around(density: density),
      );
      for (final label in ['A', 'B', 'C']) {
        final size = tester.getSize(tab(label));
        expect(size.height, height);
        expect(size.width, greaterThanOrEqualTo(target));
      }
      expect(tester.getRect(look('B')).left - tester.getRect(look('A')).right, 24);
      expect(tester.getSize(find.byType(TabStrip)), Size(390, height + 1));
      await tester.pumpMono(tabs(), around: Around(density: density));
      expect(style(tester, 'About').fontSize, body);
      expect(style(tester, '24').fontSize, caption);
      expect(tester.getRect(find.text('Products').last).left - tester.getRect(look('Products')).left, 2);
    }
  });

  testWidgets('tabs/focus: only a key shows the ring', (tester) async {
    await tester.pumpMono(tabs());
    await tester.click(tab('About'));
    await tester.pumpAndSettle();
    expect(tester.widget<FocusRing>(look('About')).show, isFalse);
    await key(tester, LogicalKeyboardKey.arrowLeft);
    expect(tester.widget<FocusRing>(look('Products')).show, isTrue);
  });

  testWidgets('tabs/focus-stays: the selected tab gets the focus of a tab or a panel that goes away', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpMono(
      tabs(
        list: views(node: node),
        value: 'products',
      ),
    );
    node.requestFocus();
    await tester.pump();
    await tester.pumpMono(
      tabs(
        list: views(node: node),
        value: 'about',
      ),
    );
    expect(tester.widget<Pressable>(tab('About')).focusNode!.hasFocus, isTrue);
    await tester.pumpMono(tabs(list: views(without: {'about'})));
    expect(isSelected(tester, 'Products'), isTrue);
    expect(tester.widget<Pressable>(tab('Products')).focusNode!.hasFocus, isTrue);
  });

  testWidgets('tabs/selected-sign tabs/indicator tabs/label: the look of a selected tab', (tester) async {
    await tester.pumpMono(tabs(), alignment: Alignment.topCenter);
    final mono = tester.monoAt(find.byType(TabStrip));
    expect(style(tester, 'Products').color, mono.color.fgStrong);
    expect(style(tester, 'Products').fontWeight, mono.fontWeight.strong);
    expect(style(tester, 'About').color, mono.color.fgMuted);
    expect(style(tester, 'About').fontWeight, mono.fontWeight.regular);
    final selected = tester.getRect(look('Products')), strip = tester.getRect(find.byType(TabStrip));
    expect(line(tester), Rect.fromLTRB(selected.left, strip.bottom - 2, selected.right, strip.bottom));
    final place = tester.getRect(look('About'));
    await tester.tap(tab('About'));
    await tester.pumpAndSettle();
    expect(tester.getRect(look('About')), place, reason: 'The strong weight does not move the tabs');
  });

  testWidgets('tabs/count tabs/count-shape: a count is a pill in the format of the locale', (tester) async {
    await tester.pumpMono(tabs());
    expect(find.text('1,208'), findsOneWidget);
    final pill = find.ancestor(of: find.text('24'), matching: find.byType(DecoratedBox)).first;
    final mono = tester.monoAt(pill);
    expect(tester.getSize(pill).height, greaterThanOrEqualTo(18));
    expect(tester.getSize(pill).width, tester.getSize(find.text('24')).width + 12);
    expect(tester.getRect(pill).left - tester.getRect(find.text('Products').last).right, 6);
    expect((tester.widget<DecoratedBox>(pill).decoration as BoxDecoration).color, mono.color.selected);
    expect(style(tester, '24').color, mono.color.fg2);
    expect(style(tester, '24').fontWeight, mono.fontWeight.strong);
    expect(tester.widget<Text>(find.text('24')).textDirection, TextDirection.ltr);
    await tester.pumpMono(tabs(), around: const Around(textSize: 2));
    expect(tester.getSize(pill).height, greaterThanOrEqualTo(tester.getSize(find.text('24')).height));
    expect(tester.getSize(tab('Products')).height, greaterThanOrEqualTo(tester.getSize(pill).height));
  });

  for (final direction in TextDirection.values) {
    testWidgets('tabs/overflow tabs/overflow-focus: a long list scrolls until the tab shows (${direction.name})', (
      tester,
    ) async {
      final many = [for (var i = 0; i < 6; i++) MonoTab(value: i, label: 'A long label $i', panel: Text('panel $i'))];
      final around = Around(size: Windows.narrow, direction: direction);
      final next = direction == TextDirection.ltr ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft;
      Widget page(Widget child) => Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: child);
      await tester.pumpMono(
        page(MonoTabs(label: 'Many', tabs: many)),
        around: around,
      );
      final top = tester.getTopLeft(look('A long label 0')).dy;
      final list = tester.getRect(find.byType(TabStrip));
      expect((list.left, list.right), (16, 320 - 16));
      await tester.tab();
      for (var i = 1; i < 6; i++) {
        await key(tester, next);
        final place = tester.getRect(look('A long label $i'));
        // The first and the last tab are at the edge of the list. The ring of each other tab is in the list.
        final space = i == 5 ? 0 : 4;
        expect(place.top, top);
        expect(place.left, greaterThanOrEqualTo(list.left + space), reason: '$i');
        expect(place.right, lessThanOrEqualTo(list.right - space), reason: '$i');
      }
      await tester.pumpMono(
        page(MonoTabs(key: UniqueKey(), label: 'Many', tabs: many, initialValue: 4)),
        around: around,
      );
      final place = tester.getRect(look('A long label 4'));
      expect(place.left, greaterThanOrEqualTo(list.left + 4));
      expect(place.right, lessThanOrEqualTo(list.right - 4));
    });

    testWidgets(
      'tabs/list tabs/focus: the first and the last tab are at the edges, with a full ring (${direction.name})',
      (tester) async {
        final isLtr = direction == TextDirection.ltr;
        for (final density in MonoDensity.values) {
          for (final (width, labels) in [
            (358.0, ['Files', 'About']),
            (200.0, ['Files', 'A long label', 'A second long label']),
          ]) {
            await tester.pumpMono(
              RepaintBoundary(
                key: const ValueKey('page'),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: SizedBox(
                    width: width,
                    child: MonoTabs(
                      key: UniqueKey(),
                      label: 'Storefront',
                      tabs: [for (final label in labels) MonoTab(value: label, label: label, panel: const Text('x'))],
                    ),
                  ),
                ),
              ),
              around: Around(density: density, direction: direction),
            );
            final reason = '${density.name}, $width';
            final list = tester.getRect(find.byType(TabStrip));
            final ring = tester.monoAt(find.byType(TabStrip)).color.ring;
            double fromStart(Rect rect) => isLtr ? rect.left - list.left : list.right - rect.right;
            double fromEnd(Rect rect) => isLtr ? list.right - rect.right : rect.left - list.left;
            Rect letters(String text) {
              final box = tester.renderObject<RenderParagraph>(find.text(text).hitTestable());
              final boxes = box.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.length));
              return boxes.first.toRect().shift(box.localToGlobal(Offset.zero));
            }

            // The pixels in the two sides of the ring. The ring is 2 px to 4 px from the tab.
            Future<void> expectRing(String label) async {
              final tab = tester.getRect(look(label));
              final page = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('page')));
              final at = page.localToGlobal(Offset.zero);
              await tester.runAsync(() async {
                final image = await page.toImage(pixelRatio: 3);
                final pixels = (await image.toByteData())!;
                for (final x in [tab.left - 3.4, tab.left - 2.6, tab.right + 2.6, tab.right + 3.4]) {
                  final place = (Offset(x, tab.center.dy) - at) * 3;
                  final rgba = pixels.getUint32((place.dy.floor() * image.width + place.dx.floor()) * 4);
                  final color = Color(rgba >> 8 | (rgba & 255) << 24);
                  expect(
                    (color.r - ring.r).abs() + (color.g - ring.g).abs() + (color.b - ring.b).abs(),
                    lessThan(0.5),
                    reason: '$reason, $label, ${x - tab.left}: $color and $ring',
                  );
                }
                image.dispose();
              });
            }

            expect(fromStart(letters(labels.first)), closeTo(2, 0.3), reason: reason);
            expect(fromStart(line(tester)), 0, reason: reason);
            Rect clip() {
              final strip = find.descendant(of: find.byType(TabStrip), matching: find.byType(ClipRect)).first;
              final box = tester.renderObject<RenderClipRect>(strip);
              return box.clipper!.getClip(box.size).shift(box.localToGlobal(Offset.zero));
            }

            // The letters of a tab that continues after the edge do not go past the line of the list.
            expect(fromEnd(clip()), width == 200 ? 0 : -4, reason: reason);
            await tester.tab();
            await expectRing(labels.first);
            await key(tester, LogicalKeyboardKey.end);
            await tester.pumpAndSettle();
            await expectRing(labels.last);
            if (width == 200) {
              expect(fromStart(clip()), 0, reason: reason);
              expect(fromEnd(line(tester)), closeTo(0, 0.01), reason: reason);
              expect(fromEnd(letters(labels.last)), inInclusiveRange(1.7, 4), reason: reason);
            }
          }
        }
      },
    );
  }

  testWidgets('tabs/overflow: with a larger text, the letters do not go past the edge of the list', (tester) async {
    const list = MonoTabs<int>(
      label: 'Storefront',
      tabs: [
        MonoTab(value: 0, label: 'Products', panel: Text('x')),
        MonoTab(value: 1, label: 'Settings', panel: Text('y')),
        MonoTab(value: 2, label: 'About', panel: Text('z')),
      ],
    );
    late StateSetter set;
    var textSize = 1.0;
    await tester.pumpMono(
      StatefulBuilder(
        builder: (context, setState) {
          set = setState;
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textSize)),
            // The same widget: only the parts with a text build again.
            child: const SizedBox(width: 240, child: list),
          );
        },
      ),
    );
    final clip = find.descendant(of: find.byType(TabStrip), matching: find.byType(ClipRect)).first;
    final height = tester.getSize(clip).height;
    expect(tester.getSize(find.byType(TabRow)).width, lessThan(240));
    expect(clip, paints..clipRect(rect: Rect.fromLTRB(-4, -4, 244, height + 4)));
    set(() => textSize = 1.25);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(TabRow)).width, greaterThan(244));
    expect(tester.getSize(clip).height, height);
    expect(clip, paints..clipRect(rect: Rect.fromLTRB(-4, -4, 240, height + 4)));
  });

  testWidgets('tabs/hover: the label of a tab takes the body text color', (tester) async {
    await tester.pumpMono(tabs());
    final mono = tester.monoAt(find.byType(TabStrip));
    final mouse = await tester.hover(look('About'));
    await tester.pumpAndSettle();
    expect(style(tester, 'About').color, mono.color.fg);
    await mouse.moveTo(tester.getCenter(look('Products')));
    await tester.pumpAndSettle();
    expect(style(tester, 'About').color, mono.color.fgMuted);
    expect(style(tester, 'Products').color, mono.color.fgStrong);
  });

  testWidgets('tabs/motion tabs/motion-keyboard: a spring moves the line, and a key uses the quick one', (
    tester,
  ) async {
    Future<double> after(Future<void> Function() change) async {
      await tester.pumpMono(tabs(), alignment: Alignment.topCenter);
      await tester.tap(tab('Products'));
      await tester.pumpAndSettle();
      final from = line(tester), to = tester.getRect(look('About'));
      await change();
      await tester.pump();
      expect(line(tester).left, closeTo(from.left, 1));
      await tester.pump(const Duration(milliseconds: 100));
      final part = (line(tester).left - from.left) / (to.left - from.left);
      expect(line(tester).width, lessThan(from.width));
      expect(part, inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(line(tester).left, to.left);
      expect(line(tester).width, to.width);
      return part;
    }

    final press = await after(() => tester.tap(tab('About')));
    final byKey = await after(() async {
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    });
    expect(byKey, greaterThan(press));
  });

  testWidgets('tabs/motion: a new width of the window moves the line at once', (tester) async {
    await tester.pumpMono(tabs(initialValue: 'about'));
    await tester.pumpMono(tabs(), around: const Around(textSize: 1.6), settle: false);
    expect(line(tester).left, tester.getRect(look('About')).left);
  });

  testWidgets('tabs/reduced-motion: the line does not move, and the panel fades', (tester) async {
    await tester.pumpMono(tabs(swipeable: true), around: const Around(reducedMotion: true));
    await tester.tap(tab('About'));
    await tester.pump();
    expect(line(tester).left, tester.getRect(look('About')).left);
    final place = tester.getRect(find.text('A short text'));
    await tester.pump(const Duration(milliseconds: 75));
    expect(_opacityOf(tester, 'A short text'), inExclusiveRange(0, 1));
    expect(tester.getRect(find.text('A short text')), place);
  });

  testWidgets('tabs/panel-motion: with no swipe, the panel only fades', (tester) async {
    await tester.pumpMono(tabs(), alignment: Alignment.topCenter);
    await tester.tap(tab('About'));
    await tester.pump();
    final place = tester.getRect(find.text('A short text'));
    await tester.pump(const Duration(milliseconds: 75));
    expect(_opacityOf(tester, 'A short text'), inExclusiveRange(0, 1));
    expect(_opacityOf(tester, 'buy'), inExclusiveRange(0, 1));
    expect(tester.getRect(find.text('A short text')), place);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pump();
    expect(find.text('buy'), findsNothing);
  });

  for (final direction in TextDirection.values) {
    final side = direction == TextDirection.ltr ? 1.0 : -1.0;
    testWidgets('tabs/swipe tabs/swipe-direction: a swipe shows the next tab (${direction.name})', (tester) async {
      final moments = await tester.pumpMono(
        tabs(swipeable: true),
        around: Around(direction: direction),
        alignment: Alignment.topCenter,
      );
      final panel = tester.getRect(find.text('buy')), middle = Offset(195, panel.center.dy);
      await tester.dragFrom(middle, Offset(-100 * side, 0));
      await tester.pump();
      expect(moments, [moment(MonoMoment.select, 'tabs')]);
      await tester.pump(const Duration(milliseconds: 60));
      final out = (tester.getRect(find.text('buy')).left - panel.left) * -side;
      expect(out, inExclusiveRange(0, 30));
      expect(_opacityOf(tester, 'A short text'), 0);
      await tester.pump(const Duration(milliseconds: 60));
      final at = tester.getRect(find.text('A short text')).left;
      await tester.pumpAndSettle();
      final end = tester.getRect(find.text('A short text')).left;
      expect((at - end) * side, inExclusiveRange(0, 30));
      await tester.dragFrom(middle, Offset(-100 * side, 0));
      await tester.pump(const Duration(milliseconds: 400));
      expect(isSelected(tester, 'Go'), isTrue, reason: 'The swipe jumps over a disabled tab');
      await tester.dragFrom(middle, Offset(100 * side, 0));
      await tester.pump(const Duration(milliseconds: 400));
      expect(isSelected(tester, 'About'), isTrue);
      await tester.dragFrom(middle, Offset(30 * side, 0));
      await tester.dragFrom(Offset(195 - 185 * side, middle.dy), Offset(150 * side, 0));
      await tester.dragFrom(middle, const Offset(60, 100));
      await tester.pumpAndSettle();
      expect(isSelected(tester, 'About'), isTrue, reason: 'A short drag, a drag from the edge, and a scroll');
    });
  }

  testWidgets('tabs/swipe: a part of the panel that scrolls to the side takes the drag', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpMono(
      MonoTabs(
        label: 'Photos',
        swipeable: true,
        tabs: [
          MonoTab(
            value: 1,
            label: 'One',
            panel: SingleChildScrollView(
              controller: scroll,
              scrollDirection: Axis.horizontal,
              child: const SizedBox(width: 2000, height: 100),
            ),
          ),
          const MonoTab(value: 2, label: 'Two', panel: SizedBox(height: 100)),
        ],
      ),
    );
    final place = tester.getCenter(find.byType(SingleChildScrollView).last);
    await tester.dragFrom(place, const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(50));
    expect(isSelected(tester, 'One'), isTrue);
  });

  fingerAndMouse('tabs/moment tabs/no-direct-feedback tabs/disabled: only a change emits select', (
    tester,
    press,
  ) async {
    final values = <String>[];
    final moments = await tester.pumpMono(tabs(onChanged: values.add));
    await press(tab('Products'));
    await press(tab('Admin'));
    expect(moments, isEmpty);
    await press(tab('About'));
    expect(moments, [moment(MonoMoment.select, 'tabs')]);
    expect(values, ['about']);
    await press(tab('About'));
    expect(moments, hasLength(1));
    await tester.pumpAndSettle();
  });

  testWidgets('tabs/disabled: a disabled tab is faint, and it tells its cause', (tester) async {
    await tester.pumpMono(tabs());
    final data = tester.semanticsOf(tab('Admin'));
    expect(data.hint, 'Only an owner sees it');
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    expect(_opacityOf(tester, 'Admin'), tester.monoAt(find.byType(TabStrip)).opacity.disabled);
    expect(
      find.descendant(of: look('Admin'), matching: find.byType(SmoothOpacity)),
      findsOneWidget,
      reason: 'The ring is around the faint part',
    );
  });

  testWidgets('tabs/foldable: a new window keeps the selected tab and the scroll position', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    Widget full() => MonoTabs(
      label: 'Folder',
      expands: true,
      tabs: [
        MonoTab(
          value: 1,
          label: 'One',
          panel: ListView.builder(controller: scroll, itemExtent: 50, itemBuilder: (context, index) => Text('$index')),
        ),
        const MonoTab(value: 2, label: 'Two', panel: Text('two')),
      ],
    );
    await tester.pumpMono(full(), alignment: null);
    expect(tester.getSize(find.byType(ListView)).height, 844 - 53);
    scroll.jumpTo(500);
    await tester.pumpMono(full(), alignment: null, around: const Around(size: Windows.tablet));
    expect(scroll.offset, 500);
    await tester.tap(tab('Two'));
    await tester.pumpAndSettle();
    await tester.tap(tab('One'));
    await tester.pumpAndSettle();
    expect(scroll.offset, 500);
  });

  testWidgets('a value of the app stays until the app changes it', (tester) async {
    final values = <String>[];
    await tester.pumpMono(tabs(value: 'products', onChanged: values.add));
    await tester.tap(tab('About'));
    await tester.pumpAndSettle();
    expect(values, ['about']);
    expect(isSelected(tester, 'Products'), isTrue);
  });

  testWidgets('the end in the middle of a motion gives no error', (tester) async {
    await tester.pumpMono(tabs(swipeable: true));
    await tester.tap(tab('About'));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(tab('Products'));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  Widget long(BuildContext context) => const MonoTabs(
    label: 'Everything in the storefront',
    tabs: [
      MonoTab(value: 1, label: 'All products and services', count: 120482, panel: Text('A long text in the panel')),
      MonoTab(value: 2, label: 'Orders of the last month', count: 3, panel: SizedBox()),
      MonoTab(value: 3, label: 'OK', panel: SizedBox()),
      MonoTab(value: 4, label: 'Members', enabled: false, panel: SizedBox()),
    ],
  );
  sizeTests('tabs', {'long': long});
  targetTests('tabs', {'long': long});
  // At half a pixel, the edges of the letters have a mixed color. Thus the sample has an even height.
  contrastTests('tabs', {
    'long': (context) => SizedBox(height: 200, child: Column(children: [long(context)])),
  });

  testWidgets('tabs: two tabs with the same value give a clear error', (tester) async {
    await tester.pumpMono(
      const MonoTabs(
        label: 'Folder',
        tabs: [
          MonoTab(value: 1, label: 'One', panel: Text('one')),
          MonoTab(value: 1, label: 'Two', panel: Text('two')),
        ],
      ),
    );
    expect(
      tester.takeException(),
      isA<AssertionError>().having((error) => '${error.message}', 'message', contains('1')),
    );
  });

  testWidgets('tabs/panel tabs/foldable: a panel keeps its state when the app changes the swipe or the height', (
    tester,
  ) async {
    Widget page({bool swipeable = false, bool expands = false}) => SizedBox(
      height: 400,
      child: MonoTabs(
        label: 'Folder',
        swipeable: swipeable,
        expands: expands,
        tabs: const [MonoTab(value: 1, label: 'One', panel: _Counter())],
      ),
    );
    await tester.pumpMono(page(), settle: false);
    final state = tester.state(find.byType(_Counter));
    await tester.pumpMono(page(swipeable: true), settle: false);
    expect(tester.state(find.byType(_Counter)), same(state));
    await tester.pumpMono(page(swipeable: true, expands: true), settle: false);
    expect(tester.state(find.byType(_Counter)), same(state));
    expect(tester.takeException(), isNull);
  });

  testWidgets('tabs/panel-motion: a quick press back continues from what the user sees', (tester) async {
    Finder panel() => find.text('A short text');
    double opacity() {
      var value = 1.0;
      tester.element(panel()).visitAncestorElements((element) {
        if (element.widget case Opacity(opacity: final own)) value *= own;
        return element.widget is! MonoTabs;
      });
      return value;
    }

    await tester.pumpMono(tabs(value: 'about'));
    await tester.pumpMono(tabs(value: 'products'), settle: false);
    await tester.pump(const Duration(milliseconds: 60));
    final seen = opacity();
    expect(seen, inExclusiveRange(0.1, 0.95));
    await tester.pumpMono(tabs(value: 'about'), settle: false);
    expect(opacity(), moreOrLessEquals(seen, epsilon: 0.02));
    await tester.pumpAndSettle();
    expect(opacity(), 1);
  });

  testWidgets('tabs/overflow-focus tabs/focus-stays: after a key, the page scrolls to the tab with the focus', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final value = ValueNotifier('one');
    addTearDown(value.dispose);
    await tester.pumpMono(
      SingleChildScrollView(
        controller: scroll,
        child: ValueListenableBuilder(
          valueListenable: value,
          builder: (context, now, _) => MonoTabs(
            label: 'Steps',
            value: now,
            onChanged: (next) => value.value = next,
            tabs: [
              MonoTab(
                value: 'one',
                label: 'One',
                panel: Column(
                  children: [
                    const SizedBox(height: 1500),
                    Pressable(
                      source: 'button',
                      onPressed: () => value.value = 'two',
                      builder: (context, state) => const Text('next'),
                    ),
                  ],
                ),
              ),
              const MonoTab(value: 'two', label: 'Two', panel: SizedBox(height: 3000)),
            ],
          ),
        ),
      ),
      alignment: null,
    );
    await tester.tab(times: 2);
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(500));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(value.value, 'two');
    expect(tester.getRect(find.byType(TabStrip)).top, greaterThanOrEqualTo(0));
    scroll.jumpTo(900);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(value.value, 'one');
    expect(tester.getRect(find.byType(TabStrip)).top, greaterThanOrEqualTo(0));
  });

  testWidgets('tabs/focus-stays: a dialog that changes the tab gives the focus to the selected tab', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    final value = ValueNotifier('products');
    final other = FocusNode(), buy = FocusNode();
    addTearDown(buy.dispose);
    addTearDown(value.dispose);
    addTearDown(other.dispose);
    await tester.pumpMono(
      navigatorKey: navigator,
      Column(
        children: [
          ValueListenableBuilder(
            valueListenable: value,
            builder: (context, now, _) => tabs(
              value: now,
              list: views(node: buy),
            ),
          ),
          control('other', node: other),
        ],
      ),
    );
    for (final takesFocus in [false, true]) {
      value.value = 'products';
      await tester.pumpAndSettle();
      buy.requestFocus();
      await tester.pump();
      expect(buy.hasFocus, isTrue);
      unawaited(
        navigator.currentState!.push(
          PageRouteBuilder<void>(
            opaque: false,
            pageBuilder: (_, _, _) => const Center(child: Focus(autofocus: true, child: Text('dialog'))),
          ),
        ),
      );
      await tester.pumpAndSettle();
      value.value = 'about';
      await tester.pumpAndSettle();
      navigator.currentState!.pop();
      if (takesFocus) other.requestFocus();
      await tester.pumpAndSettle();
      final tab = find.ancestor(of: find.text('About').first, matching: find.byType(Pressable)).first;
      expect(tester.widget<Pressable>(tab).focusNode!.hasFocus, !takesFocus);
      expect(other.hasFocus, takesFocus);
    }
  });

  testWidgets('tabs/swipe: two fingers do not change the tab', (tester) async {
    await tester.pumpMono(tabs(initialValue: 'about', swipeable: true), settle: false);
    final middle = tester.getCenter(find.text('A short text'));
    final a = await tester.startGesture(middle, pointer: 11);
    final b = await tester.startGesture(middle + const Offset(20, 0), pointer: 12);
    for (var i = 0; i < 10; i++) {
      await a.moveBy(const Offset(-10, 0));
      await b.moveBy(const Offset(10, 0));
    }
    await a.up();
    await b.up();
    await tester.pump(const Duration(seconds: 1));
    expect(isSelected(tester, 'About'), isTrue);
    await tester.drag(find.text('A short text'), const Offset(-100, 0));
    await tester.pump(const Duration(seconds: 1));
    expect(isSelected(tester, 'About'), isFalse);
  });
}

double _opacityOf(WidgetTester tester, String text) {
  var opacity = 1.0;
  tester.element(find.text(text).last).visitAncestorElements((element) {
    if (element.widget case Opacity(opacity: final value)) opacity *= value;
    if (element.widget case FadeTransition(opacity: final value)) opacity *= value.value;
    return element.widget is! MonoTabs;
  });
  return opacity;
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(vsync: this, duration: const Duration(seconds: 1))
    ..repeat();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 100,
    child: RotationTransition(turns: controller, child: const Text('turns')),
  );
}

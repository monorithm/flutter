import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/destination.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/badge/badge.dart';
import 'package:monorithm_ui/src/components/navigation_rail/navigation_rail.dart';
import 'package:monorithm_ui/src/components/navigation_rail/navigation_rail_item.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

// n/a navigation-rail/tv: The package is for phones, tablets, and computers.
// n/a navigation-rail/car: The package is for phones, tablets, and computers.
// n/a navigation-rail/watch: The package is for phones, tablets, and computers.
// n/a navigation-rail/xr: The package is for phones, tablets, and computers.
// n/a navigation-rail/forced-colors: Flutter has no forced colors.

const _computer = Around(size: Size(900, 800), density: MonoDensity.pointer);

void main() {
  const all = [
    MonoDestination(label: 'Home', icon: MonoIcon(MonoIcons.home)),
    MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.box), count: 12),
    MonoDestination(label: 'Create', icon: MonoIcon(MonoIcons.plus), isPrimary: true),
    MonoDestination(
      label: 'Offers',
      icon: MonoIcon(MonoIcons.explore),
      enabled: false,
      disabledReason: 'Sign in first',
    ),
    MonoDestination(label: 'News', icon: MonoIcon(MonoIcons.bell), hasDot: true),
  ];

  Widget rail({
    List<MonoDestination> destinations = all,
    int current = 0,
    double height = 700,
    ValueChanged<int>? onSelected,
    ValueChanged<int>? onReselected,
  }) => SizedBox(
    height: height,
    child: MonoNavigationRail(
      label: 'Main',
      destinations: destinations,
      currentIndex: current,
      onSelected: onSelected ?? (_) {},
      onReselected: onReselected,
    ),
  );

  Finder item(String label) => find.byWidgetPredicate((w) => w is NavigationRailItem && w.destination.label == label);
  Finder inItem(String label, Type type) => find.descendant(of: item(label), matching: find.byType(type));
  Finder label(String label) => find.descendant(of: item(label), matching: find.text(label)).hitTestable().last;
  TextStyle style(WidgetTester tester, Finder text) => tester.renderObject<RenderParagraph>(text).text.style!;
  Color? iconColor(WidgetTester tester, String label) =>
      DefaultTextStyle.of(tester.element(inItem(label, MonoIcon))).style.color;
  SemanticsData spoken(WidgetTester tester, String label) => tester.semanticsOf(inItem(label, Pressable));
  bool ring(WidgetTester tester, String label) => tester.widget<FocusRing>(inItem(label, FocusRing)).show;
  Finder mark(String label) => inItem(label, DecoratedBox).first;
  Color? fill(WidgetTester tester, String label) =>
      (tester.widget<DecoratedBox>(mark(label)).decoration as BoxDecoration).color;
  double opacity(WidgetTester tester, Finder part) {
    var value = 1.0;
    tester.element(part).visitAncestorElements((element) {
      if (element.widget case Opacity(:final opacity)) value *= opacity;
      return element.widget is! NavigationRailItem;
    });
    return value;
  }

  testWidgets('navigation-rail/role navigation-rail/current navigation-rail/icon: the navigation and its links', (
    tester,
  ) async {
    await tester.pumpMono(rail());
    expect(tester.semanticsOf(find.bySemanticsLabel('Main')).role, SemanticsRole.navigation);
    expect(
      tester.getSemantics(inItem('Home', Pressable)),
      isSemantics(label: 'Home', isLink: true, isSelected: true, hasTapAction: true),
    );
    expect(spoken(tester, 'News').flagsCollection.isSelected, Tristate.isFalse);
    expect(tester.spoken().where((text) => text.contains('Home')), hasLength(1), reason: 'No name of the icon');
  });

  testWidgets('navigation-rail/bar navigation-rail/label navigation-rail/icon navigation-rail/target: the sizes', (
    tester,
  ) async {
    for (final density in MonoDensity.values) {
      await tester.pumpMono(
        rail(),
        around: Around(size: _computer.size, density: density),
      );
      final box = tester.getRect(find.byType(MonoNavigationRail));
      final mono = tester.monoAt(find.byType(MonoNavigationRail));
      expect(box.width, 72);
      final frame = find.descendant(of: find.byType(MonoNavigationRail), matching: find.byType(DecoratedBox)).first;
      expect(
        tester.widget<DecoratedBox>(frame).decoration,
        BoxDecoration(
          color: mono.color.bg,
          border: BorderDirectional(end: BorderSide(color: mono.color.lineSubtle)),
        ),
      );
      for (final (index, destination) in all.indexed) {
        final target = tester.getRect(inItem(destination.label, Pressable));
        expect(target.width, 60);
        expect(target.height, greaterThanOrEqualTo(44));
        expect(target.center.dx, closeTo(box.left + 71 / 2, 0.01));
        final icon = tester.getRect(inItem(destination.label, MonoIcon));
        final text = tester.getRect(label(destination.label));
        final round = tester.getRect(mark(destination.label));
        expect(icon.size, const Size(24, 24));
        expect(round.size, const Size(44, 28));
        expect(round.center, icon.center);
        expect(text.top - round.bottom, 4);
        expect(round.top - target.top, 8);
        if (index == 0) {
          expect(target.top - box.top, 12);
        } else {
          expect(target.top - tester.getRect(inItem(all[index - 1].label, Pressable)).bottom, 4);
        }
      }
    }
  });

  testWidgets('navigation-rail/label navigation-rail/text-size: a long label wraps, and the text stops at 130 %', (
    tester,
  ) async {
    const destinations = [
      MonoDestination(label: 'Bestellungen und Lieferungen', icon: MonoIcon(MonoIcons.home)),
      MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.box), count: 12),
    ];
    for (final (size, factor) in [(1.0, 1.0), (1.3, 1.3), (2.0, 1.3), (3.1, 1.3)]) {
      await tester.pumpMono(
        rail(destinations: destinations),
        around: Around(size: _computer.size, textSize: size),
      );
      final text = tester.renderObject<RenderParagraph>(label('Bestellungen und Lieferungen'));
      expect(text.didExceedMaxLines, isFalse);
      expect(text.size.height, greaterThan(tester.getSize(label('Orders')).height * 1.9));
      expect(tester.getSize(find.byType(MonoNavigationRail)).width, 72);
      for (final part in [label('Orders'), find.textContaining('12')]) {
        expect(tester.renderObject<RenderParagraph>(part).textScaler.scale(10), closeTo(10 * factor, 0.001));
      }
      expect(spoken(tester, 'Bestellungen und Lieferungen').label, 'Bestellungen und Lieferungen');
    }
  });

  testWidgets('navigation-rail/current navigation-rail/hover: the fill, the color, and the weight', (tester) async {
    await tester.pumpMono(rail(), around: _computer);
    final mono = tester.monoAt(find.byType(MonoNavigationRail));
    expect(fill(tester, 'Home'), mono.color.selected);
    expect(
      (tester.widget<DecoratedBox>(mark('Home')).decoration as BoxDecoration).borderRadius,
      BorderRadius.circular(14),
    );
    expect(style(tester, label('Home')).color, mono.color.fgStrong);
    expect(style(tester, label('Home')).fontWeight, mono.fontWeight.strong);
    expect(iconColor(tester, 'Home'), mono.color.fgStrong);
    expect(fill(tester, 'News')!.a, 0);
    expect(style(tester, label('News')).color, mono.color.fg2);
    expect(style(tester, label('News')).fontWeight, mono.fontWeight.regular);
    final place = tester.getRect(label('News'));
    final mouse = await tester.hover(item('News'));
    await tester.pump(const Duration(milliseconds: 75));
    expect(fill(tester, 'News'), isNot(mono.color.hover));
    await tester.pump(const Duration(milliseconds: 80));
    expect(fill(tester, 'News'), mono.color.hover);
    expect(style(tester, label('News')).color, mono.color.fgStrong);
    expect(iconColor(tester, 'News'), mono.color.fgStrong);
    await mouse.moveTo(tester.getCenter(item('Home')));
    await tester.pumpAndSettle();
    expect(fill(tester, 'Home'), mono.color.selected);
    await tester.pumpMono(rail(current: 4), around: _computer);
    expect(tester.getRect(label('News')).center, offsetMoreOrLessEquals(place.center, epsilon: 0.5));
  });

  testWidgets('navigation-rail/primary: the icon is on the primary fill, also at hover and as the current one', (
    tester,
  ) async {
    TestGesture? mouse;
    for (final current in [0, 2]) {
      await tester.pumpMono(rail(current: current), around: _computer);
      final mono = tester.monoAt(find.byType(MonoNavigationRail));
      expect(fill(tester, 'Create'), mono.color.primary);
      expect(tester.getSize(mark('Create')), const Size(44, 28));
      expect(iconColor(tester, 'Create'), mono.color.primaryFg);
      mouse ??= await tester.hover(item('Create'));
      await tester.pumpAndSettle();
      expect(fill(tester, 'Create'), mono.color.primary);
      expect(iconColor(tester, 'Create'), mono.color.primaryFg);
      expect(label('Create'), findsOneWidget);
    }
  });

  for (final direction in TextDirection.values) {
    testWidgets('navigation-rail/count navigation-rail/direction: the place of a count (${direction.name})', (
      tester,
    ) async {
      Future<void> show(double textSize) => tester.pumpMono(
        rail(
          destinations: [
            ...all,
            const MonoDestination(label: 'Mail', icon: MonoIcon(MonoIcons.message), count: 1200),
          ],
        ),
        around: Around(size: _computer.size, direction: direction, textSize: textSize),
      );
      await show(1);
      final isLtr = direction == TextDirection.ltr;
      final mono = tester.monoAt(find.byType(MonoNavigationRail));
      final box = tester.getRect(find.byType(MonoNavigationRail));
      final line = isLtr ? box.right - 1 : box.left + 1;
      final parts = {
        'Orders': inItem('Orders', MonoBadgeCount),
        'News': inItem('News', DecoratedBox).last,
        'Mail': inItem('Mail', MonoBadgeCount),
      };
      for (final MapEntry(key: name, value: part) in parts.entries) {
        final place = tester.getRect(part), round = tester.getRect(mark(name));
        expect(place.top - round.top, 2);
        final fromCenter = isLtr ? place.left - round.center.dx : round.center.dx - place.right;
        expect(fromCenter, name == 'Mail' ? lessThan(6) : closeTo(6, 0.01), reason: name);
        final free = isLtr ? line - place.right : place.left - line;
        expect(free, greaterThanOrEqualTo(2 - 0.01), reason: 'The line does not cut the ring of $name');
        final around = tester.widget<DecoratedBox>(
          name == 'News'
              ? inItem(name, DecoratedBox).at(1)
              : find.ancestor(of: part, matching: find.byType(DecoratedBox)).first,
        );
        expect((around.decoration as BoxDecoration).boxShadow, [BoxShadow(color: mono.color.bg, spreadRadius: 2)]);
      }
      expect(tester.getSize(parts['News']!), const Size(8, 8));
      // Also with a larger text, the line does not cut the ring.
      await show(1.3);
      for (final name in ['Orders', 'Mail']) {
        final place = tester.getRect(parts[name]!);
        expect(isLtr ? line - place.right : place.left - line, greaterThanOrEqualTo(2 - 0.01), reason: name);
      }
      expect(find.textContaining('99+'), findsOneWidget);
      expect(spoken(tester, 'Orders').label, 'Orders, 12 new');
      expect(spoken(tester, 'Mail').label, 'Mail, 1,200 new');
      expect(spoken(tester, 'News').label, 'News, New items');
    });
  }

  testWidgets('navigation-rail/keyboard: Tab goes to each destination, and the rail does not cut the ring', (
    tester,
  ) async {
    final selected = <int>[];
    // The rail is too low for its destinations.
    await tester.pumpMono(rail(height: 170, onSelected: selected.add), around: _computer);
    final box = tester.getRect(find.byType(MonoNavigationRail));
    for (final back in [false, true]) {
      for (final destination in back ? all.reversed.skip(1) : all) {
        await tester.tab(back: back);
        await tester.pumpAndSettle();
        expect(ring(tester, destination.label), isTrue, reason: destination.label);
        final target = tester.getRect(item(destination.label)).inflate(4);
        expect(box.expandToInclude(target), box, reason: 'The ring of ${destination.label} shows in full, back: $back');
      }
    }
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(selected, [1]);
    await tester.tap(item('Home'));
    await tester.pumpAndSettle();
    expect(ring(tester, 'Home'), isFalse, reason: 'A press shows no ring');
  });

  testWidgets('navigation-rail/focus-stays: a destination that changes keeps the focus, and the current one gets it', (
    tester,
  ) async {
    await tester.pumpMono(rail());
    await tester.tab(times: 2);
    expect(ring(tester, 'Orders'), isTrue);
    await tester.pumpMono(
      rail(
        destinations: [
          all[0],
          const MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.box), enabled: false),
          ...all.skip(2),
        ],
      ),
    );
    expect(ring(tester, 'Orders'), isTrue);
    await tester.pumpMono(rail(current: 3, destinations: [all[0], ...all.skip(2)]));
    expect(ring(tester, 'News'), isTrue);
  });

  testWidgets('navigation-rail/focus-stays: a destination with an id keeps the focus when its label changes', (
    tester,
  ) async {
    Widget show(String label) => rail(
      destinations: [
        all[0],
        MonoDestination(id: 'inbox', label: label, icon: const MonoIcon(MonoIcons.message)),
        all[1],
      ],
    );
    await tester.pumpMono(show('Messages'));
    await tester.tab(times: 2);
    expect(ring(tester, 'Messages'), isTrue);
    await tester.pumpMono(show('Inbox'));
    expect(ring(tester, 'Inbox'), isTrue);
  });

  testWidgets('navigation-rail/scroll: a low rail scrolls with no scroll bar, and the page does not', (tester) async {
    final page = ScrollController();
    addTearDown(page.dispose);
    await tester.pumpMono(
      Row(
        children: [
          rail(height: 200),
          Expanded(
            child: SingleChildScrollView(controller: page, child: const SizedBox(height: 3000, width: 100)),
          ),
        ],
      ),
      around: _computer,
      alignment: null,
    );
    final before = tester.getRect(item('Home')).top;
    final width = tester.getSize(item('Home')).width;
    for (var turn = 0; turn < 6; turn++) {
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(find.byType(MonoNavigationRail)),
          scrollDelta: const Offset(0, 100),
        ),
      );
      await tester.pumpAndSettle();
    }
    expect(tester.getRect(find.byType(NavigationRailItem).first).top, lessThan(before));
    expect(tester.getSize(find.byType(NavigationRailItem).first).width, width);
    expect(page.offset, 0);
    expect(find.descendant(of: find.byType(MonoNavigationRail), matching: find.byType(RawScrollbar)), findsNothing);
  });

  testWidgets('navigation-rail/press: the scale at pointer down', (tester) async {
    double scale() => tester.getRect(label('News')).width / tester.getSize(label('News')).width;
    for (final reduced in [false, true]) {
      await tester.pumpMono(
        rail(),
        around: Around(size: _computer.size, reducedMotion: reduced),
      );
      final finger = await tester.startGesture(tester.getCenter(item('News')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 110));
      expect(scale(), closeTo(reduced ? 1 : 0.97, 0.001));
      await finger.up();
      await tester.pumpAndSettle();
      expect(scale(), 1);
    }
  });

  testWidgets('navigation-rail/press: the color changes at pointer down, also with reduced motion', (tester) async {
    for (final reduced in [false, true]) {
      await tester.pumpMono(
        rail(),
        around: Around(size: _computer.size, reducedMotion: reduced),
      );
      final mono = tester.monoAt(find.byType(MonoNavigationRail));
      for (final (name, pressed, released) in [
        ('News', mono.color.hover, mono.color.hover.withValues(alpha: 0)),
        // These two keep their fill.
        ('Home', mono.color.selected, mono.color.selected),
        ('Create', mono.color.primary, mono.color.primary),
      ]) {
        final finger = await tester.startGesture(tester.getCenter(item(name)));
        await tester.pump(const Duration(milliseconds: 110));
        await tester.pump(const Duration(milliseconds: 160));
        expect(fill(tester, name), pressed, reason: '$name, reduced motion: $reduced');
        expect(style(tester, label(name)).color, mono.color.fgStrong);
        await finger.up();
        await tester.pumpAndSettle();
        expect(fill(tester, name), released);
      }
      expect(style(tester, label('News')).color, mono.color.fg2);
      expect(iconColor(tester, 'News'), mono.color.fg2);
    }
  });

  testWidgets('navigation-rail/disabled: a disabled destination is faint, tells its cause, and keeps a clear ring', (
    tester,
  ) async {
    await tester.pumpMono(rail(current: 3), around: _computer);
    final mono = tester.monoAt(find.byType(MonoNavigationRail));
    final data = spoken(tester, 'Offers');
    expect(data.hint, 'Sign in first');
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    await tester.tab(times: 4);
    expect(ring(tester, 'Offers'), isTrue);
    expect(opacity(tester, label('Offers')), mono.opacity.disabled);
    expect(opacity(tester, inItem('Offers', FocusRing)), 1);
    expect(fill(tester, 'Offers'), mono.color.selected);
    expect(style(tester, label('Offers')).fontWeight, mono.fontWeight.strong);
  });

  fingerAndMouse(
    'navigation-rail/moment navigation-rail/no-direct-feedback navigation-rail/reselect: only a change emits select',
    (tester, press) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method.startsWith('Haptic') || call.method.startsWith('SystemSound')) calls.add(call.method);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final selected = <int>[], again = <int>[];
      final moments = await tester.pumpMono(rail(onSelected: selected.add, onReselected: again.add));
      await press(item('Home'));
      await press(item('Offers'));
      expect(moments, isEmpty);
      expect(selected, isEmpty);
      expect(again, [0]);
      await press(item('News'));
      expect(moments, [moment(MonoMoment.select, 'navigation-rail')]);
      expect(selected, [4]);
      await tester.pumpMono(rail(onSelected: selected.add), moments: moments);
      await press(item('Home'));
      expect(selected, [4, 0], reason: 'With no onReselected, the app can show the first level again');
      expect(moments, hasLength(1));
      expect(calls, isEmpty);
      await tester.pumpAndSettle();
    },
  );

  Widget long(BuildContext context) => rail(
    destinations: const [
      MonoDestination(label: 'Startseite', icon: MonoIcon(MonoIcons.home)),
      MonoDestination(label: 'Bestellungen und Lieferungen', icon: MonoIcon(MonoIcons.box), count: 12000),
      MonoDestination(label: 'Neu', icon: MonoIcon(MonoIcons.plus), isPrimary: true),
      MonoDestination(label: 'Nachrichten', icon: MonoIcon(MonoIcons.bell), hasDot: true),
      MonoDestination(label: 'Ich', icon: MonoIcon(MonoIcons.user), enabled: false),
    ],
  );
  sizeTests('navigation-rail', {'long': long});
  targetTests('navigation-rail', {'long': long});
  contrastTests('navigation-rail', {'five': (context) => rail()});
}

import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/destination.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/tab_bar/tab_bar.dart';
import 'package:monorithm_ui/src/components/tab_bar/tab_bar_item.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

// n/a tab-bar/tv: The package is for phones, tablets, and computers.
// n/a tab-bar/car: The package is for phones, tablets, and computers.
// n/a tab-bar/watch: The package is for phones, tablets, and computers.
// n/a tab-bar/xr: The package is for phones, tablets, and computers.
// n/a tab-bar/forced-colors: Flutter has no forced colors.

void main() {
  const all = [
    MonoDestination(label: 'Home', icon: MonoIcon(MonoIcons.home)),
    MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.bell), count: 12),
    MonoDestination(label: 'Create', icon: MonoIcon(MonoIcons.create), isPrimary: true),
    MonoDestination(
      label: 'Offers',
      icon: MonoIcon(MonoIcons.explore),
      enabled: false,
      disabledReason: 'Sign in first',
    ),
    MonoDestination(label: 'Me', icon: MonoIcon(MonoIcons.user), hasDot: true),
  ];

  Widget bar({
    List<MonoDestination> destinations = all,
    int current = 0,
    ValueChanged<int>? onSelected,
    ValueChanged<int>? onReselected,
  }) => MonoTabBar(
    label: 'Main',
    destinations: destinations,
    currentIndex: current,
    onSelected: onSelected ?? (_) {},
    onReselected: onReselected,
  );

  Finder item(String label) => find.byWidgetPredicate((w) => w is TabBarItem && w.destination.label == label);
  Finder inItem(String label, Type type) => find.descendant(of: item(label), matching: find.byType(type));
  Finder label(String label) => find.descendant(of: item(label), matching: find.text(label)).hitTestable().last;
  TextStyle style(WidgetTester tester, Finder text) => tester.renderObject<RenderParagraph>(text).text.style!;
  Color? iconColor(WidgetTester tester, String label) =>
      DefaultTextStyle.of(tester.element(inItem(label, MonoIcon))).style.color;
  SemanticsData spoken(WidgetTester tester, String label) => tester.semanticsOf(inItem(label, Pressable));
  bool ring(WidgetTester tester, String label) => tester.widget<FocusRing>(inItem(label, FocusRing)).show;
  double opacity(WidgetTester tester, Finder part) {
    var value = 1.0;
    tester.element(part).visitAncestorElements((element) {
      if (element.widget case Opacity(:final opacity)) value *= opacity;
      return element.widget is! TabBarItem;
    });
    return value;
  }

  testWidgets('tab-bar/role tab-bar/name tab-bar/current: a screen reader gets the navigation and its links', (
    tester,
  ) async {
    await tester.pumpMono(bar());
    final landmark = tester.semanticsOf(find.bySemanticsLabel('Main'));
    expect(landmark.role, SemanticsRole.navigation);
    expect(
      tester.getSemantics(inItem('Home', Pressable)),
      isSemantics(label: 'Home', value: '1 of 5', isLink: true, isSelected: true, hasTapAction: true),
    );
    expect(spoken(tester, 'Me').flagsCollection.isSelected, Tristate.isFalse);
  });

  testWidgets('tab-bar/count: a bar has three to five destinations', (tester) async {
    await tester.pumpMono(bar(destinations: all.take(3).toList()));
    expect(tester.takeException(), isNull);
    await tester.pumpMono(bar(destinations: all.take(2).toList()));
    expect(tester.takeException(), isAssertionError);
  });

  testWidgets('tab-bar/layouts: the bar shows its part of the list that the rail also has', (tester) async {
    final selected = <int>[];
    await tester.pumpMono(
      bar(
        current: 2,
        onSelected: selected.add,
        destinations: [
          all[0],
          const MonoDestination(label: 'Reports', icon: MonoIcon(MonoIcons.explore), inTabBar: false),
          all[1],
          all[4],
        ],
      ),
    );
    expect(find.text('Reports'), findsNothing);
    expect(spoken(tester, 'Orders').value, '2 of 3');
    expect(spoken(tester, 'Orders').flagsCollection.isSelected, Tristate.isTrue);
    await tester.tap(item('Me'));
    expect(selected, [3], reason: 'The index is the place in the full list');
    await tester.pumpAndSettle();
  });

  testWidgets('tab-bar/label tab-bar/layout tab-bar/icon tab-bar/height tab-bar/target tab-bar/density: the sizes', (
    tester,
  ) async {
    for (final density in MonoDensity.values) {
      await tester.pumpMono(bar(), around: Around(density: density));
      expect(tester.getSize(find.byType(MonoTabBar)), const Size(390, 56));
      for (final destination in all) {
        expect(tester.getSize(inItem(destination.label, Pressable)), const Size(78, 56));
        expect(style(tester, label(destination.label)).fontSize, 11);
      }
      final icon = tester.getRect(inItem('Home', MonoIcon)), text = tester.getRect(label('Home'));
      expect(icon.size, const Size(24, 24));
      expect(text.top - icon.bottom, 3);
      expect(icon.center.dx, tester.getCenter(item('Home')).dx);
      expect(text.center.dx, closeTo(icon.center.dx, 0.5));
    }
    expect(tester.spoken().where((text) => text.contains('Home')), hasLength(1), reason: 'No name of the icon');
  });

  testWidgets('tab-bar/safe-area tab-bar/height: the safe area adds to the height, below the destinations', (
    tester,
  ) async {
    await tester.pumpMono(
      bar(),
      alignment: Alignment.bottomCenter,
      around: const Around(padding: EdgeInsets.only(bottom: 34, left: 20)),
    );
    final box = tester.getRect(find.byType(MonoTabBar));
    expect(box, const Rect.fromLTRB(0, 844 - 90, 390, 844));
    expect(tester.getRect(item('Home')), const Rect.fromLTRB(20, 844 - 90, 20 + 370 / 5, 844 - 34));
    final fill = find.descendant(of: find.byType(MonoTabBar), matching: find.byType(DecoratedBox)).first;
    expect(tester.getRect(fill), box);
  });

  testWidgets('tab-bar/bar: the fill and the line of the bar', (tester) async {
    await tester.pumpMono(bar());
    final fill = find.descendant(of: find.byType(MonoTabBar), matching: find.byType(DecoratedBox)).first;
    final mono = tester.monoAt(fill);
    expect(
      tester.widget<DecoratedBox>(fill).decoration,
      BoxDecoration(
        color: mono.color.bg,
        border: Border(top: BorderSide(color: mono.color.lineSubtle)),
      ),
    );
  });

  testWidgets('tab-bar/label-wrap: a long label goes to a second line, and the bar becomes higher', (tester) async {
    await tester.pumpMono(
      bar(
        destinations: [
          const MonoDestination(label: 'Bestellungen und Lieferungen', icon: MonoIcon(MonoIcons.home)),
          ...all.skip(1),
        ],
      ),
      around: const Around(size: Windows.narrow, textSize: 2),
    );
    final text = tester.renderObject<RenderParagraph>(label('Bestellungen und Lieferungen'));
    expect(text.didExceedMaxLines, isFalse);
    final height = tester.getSize(find.byType(MonoTabBar)).height;
    expect(height, greaterThan(56));
    expect(tester.getSize(inItem('Me', Pressable)).height, height, reason: 'Each target has the full height');
    final box = tester.getRect(item('Bestellungen und Lieferungen'));
    expect(box.top, lessThanOrEqualTo(tester.getRect(label('Bestellungen und Lieferungen')).top));
    expect(box.bottom, greaterThanOrEqualTo(tester.getRect(label('Bestellungen und Lieferungen')).bottom));
  });

  testWidgets('tab-bar/color tab-bar/selected-sign tab-bar/hover: the colors and the weight', (tester) async {
    await tester.pumpMono(bar());
    final mono = tester.monoAt(find.byType(MonoTabBar));
    expect(style(tester, label('Home')).color, mono.color.fgStrong);
    expect(style(tester, label('Home')).fontWeight, mono.fontWeight.strong);
    expect(iconColor(tester, 'Home'), mono.color.fgStrong);
    expect(style(tester, label('Me')).color, mono.color.fg2);
    expect(style(tester, label('Me')).fontWeight, mono.fontWeight.regular);
    expect(iconColor(tester, 'Me'), mono.color.fg2);
    await tester.hover(item('Me'));
    await tester.pumpAndSettle();
    expect(iconColor(tester, 'Me'), mono.color.fgStrong);
    expect(style(tester, label('Me')).color, mono.color.fgStrong);
  });

  testWidgets('tab-bar/primary-destination: the icon is on the primary fill', (tester) async {
    await tester.pumpMono(bar());
    final mark = inItem('Create', DecoratedBox).first;
    final mono = tester.monoAt(mark);
    expect(tester.getSize(mark), const Size(38, 28));
    expect((tester.widget<DecoratedBox>(mark).decoration as BoxDecoration).color, mono.color.primary);
    expect(iconColor(tester, 'Create'), mono.color.primaryFg);
    expect(tester.getSize(inItem('Create', MonoIcon)), Size.square(mono.size.icon));
    expect(tester.getRect(label('Create')).top, tester.getRect(label('Home')).top);
  });

  for (final direction in TextDirection.values) {
    testWidgets('tab-bar/count-badge tab-bar/count-position tab-bar/dot tab-bar/direction: the place of a count '
        '(${direction.name})', (tester) async {
      await tester.pumpMono(bar(), around: Around(direction: direction));
      final isLtr = direction == TextDirection.ltr;
      expect(tester.getRect(item('Home')).left, isLtr ? 0 : 390 - 78);
      final count = inItem('Orders', DecoratedBox).last, dot = inItem('Me', DecoratedBox).last;
      final mono = tester.monoAt(count);
      for (final (name, part) in [('Orders', count), ('Me', dot)]) {
        final place = tester.getRect(part), box = tester.getRect(item(name));
        expect(place.top - box.top, 5);
        expect(isLtr ? place.left - box.center.dx : box.center.dx - place.right, closeTo(6, 0.01));
        final decoration = tester.widget<DecoratedBox>(part).decoration as BoxDecoration;
        expect(decoration.color, mono.color.accent);
        expect(decoration.boxShadow, [BoxShadow(color: mono.color.bg, spreadRadius: 2)]);
      }
      expect(tester.getSize(count).height, greaterThanOrEqualTo(17));
      expect(tester.getSize(dot), const Size(8, 8));
      expect(style(tester, find.text('12')).color, mono.color.accentFg);
    });
  }

  testWidgets('tab-bar/count-maximum tab-bar/count-name tab-bar/dot: the name has the full number', (tester) async {
    await tester.pumpMono(
      bar(
        destinations: const [
          MonoDestination(label: 'Home', icon: MonoIcon(MonoIcons.home), count: 0),
          MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.bell), count: 1200),
          MonoDestination(label: 'Mail', icon: MonoIcon(MonoIcons.bell), count: 3, badgeLabel: '3 new messages'),
          MonoDestination(label: 'News', icon: MonoIcon(MonoIcons.bell), hasDot: true),
          MonoDestination(label: 'Me', icon: MonoIcon(MonoIcons.user), count: 120),
        ],
      ),
      around: const Around(size: Windows.narrow, textSize: 2),
    );
    expect(find.textContaining('99+'), findsNWidgets(2));
    expect(spoken(tester, 'Home').label, 'Home');
    expect(spoken(tester, 'Orders').label, 'Orders, 1,200 new');
    expect(spoken(tester, 'Mail').label, 'Mail, 3 new messages');
    expect(spoken(tester, 'News').label, 'News, New items');
    expect(spoken(tester, 'Me').label, 'Me, 120 new');
    final count = tester.getRect(inItem('Me', DecoratedBox).last), box = tester.getRect(item('Me'));
    expect(count.right, lessThanOrEqualTo(box.right - 2 + 0.01));
    expect(count.left, greaterThanOrEqualTo(box.left));
  });

  for (final direction in TextDirection.values) {
    testWidgets('tab-bar/keyboard tab-bar/focus tab-bar/direction-focus: Tab goes to each one (${direction.name})', (
      tester,
    ) async {
      final selected = <int>[];
      await tester.pumpMono(
        bar(onSelected: selected.add),
        around: Around(direction: direction),
      );
      for (final destination in all) {
        await tester.tab();
        expect(ring(tester, destination.label), isTrue, reason: destination.label);
        expect(tester.widget<FocusRing>(inItem(destination.label, FocusRing)).form, FocusRingForm.inside);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(selected, [4]);
      await tester.tap(item('Orders'));
      await tester.pumpAndSettle();
      expect(ring(tester, 'Orders'), isFalse, reason: 'A finger shows no ring');
    });
  }

  testWidgets('tab-bar/focus-stays: a destination that changes keeps the focus, and the current one gets it', (
    tester,
  ) async {
    await tester.pumpMono(bar());
    await tester.tab(times: 2);
    expect(ring(tester, 'Orders'), isTrue);
    await tester.pumpMono(
      bar(
        destinations: [
          all[0],
          const MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.bell), enabled: false),
          ...all.skip(2),
        ],
      ),
    );
    expect(ring(tester, 'Orders'), isTrue);
    await tester.pumpMono(bar(current: 3, destinations: [all[0], ...all.skip(2)]));
    expect(ring(tester, 'Me'), isTrue);
  });

  testWidgets('tab-bar/press tab-bar/reduced-motion: the scale at pointer down', (tester) async {
    double scale() => tester.getRect(label('Me')).width / tester.getSize(label('Me')).width;
    for (final reduced in [false, true]) {
      await tester.pumpMono(bar(), around: Around(reducedMotion: reduced));
      final finger = await tester.startGesture(tester.getCenter(item('Me')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 110));
      expect(scale(), closeTo(reduced ? 1 : 0.97, 0.001));
      await finger.up();
      await tester.pumpAndSettle();
      expect(scale(), 1);
    }
  });

  testWidgets('tab-bar/direction-icons: an icon that points to a side mirrors, and a house does not', (tester) async {
    expect(MonoIcons.back.mirror || MonoIcons.back.rtlOps != null, isTrue);
    expect(MonoIcons.home.mirror || MonoIcons.home.rtlOps != null, isFalse);
  });

  testWidgets('tab-bar/text-size: the label grows to 130 %, and then it stops', (tester) async {
    await tester.pumpMono(bar());
    final start = tester.getSize(label('Home')).height;
    for (final (size, factor) in [(1.2, 1.2), (1.3, 1.3), (2.0, 1.3), (3.1, 1.3)]) {
      await tester.pumpMono(bar(), around: Around(textSize: size));
      final text = tester.renderObject<RenderParagraph>(label('Home'));
      expect(text.textScaler.scale(10), closeTo(10 * factor, 0.001));
      expect(tester.getSize(label('Home')).height, closeTo(start * factor, 1));
      expect(tester.getSize(find.byType(MonoTabBar)).height, 56);
    }
  });

  testWidgets('tab-bar/motion tab-bar/reduced-motion: the color changes in 150 ms, and nothing moves', (tester) async {
    for (final reduced in [false, true]) {
      await tester.pumpMono(bar(), around: Around(reducedMotion: reduced));
      final mono = tester.monoAt(find.byType(MonoTabBar)), place = tester.getRect(label('Me'));
      await tester.pumpMono(bar(current: 4), around: Around(reducedMotion: reduced), settle: false);
      await tester.pump(const Duration(milliseconds: 75));
      final middle = iconColor(tester, 'Me');
      expect(middle, isNot(mono.color.fg2));
      expect(middle, isNot(mono.color.fgStrong));
      expect(tester.getRect(label('Me')).center, offsetMoreOrLessEquals(place.center, epsilon: 0.5));
      await tester.pump(const Duration(milliseconds: 80));
      expect(iconColor(tester, 'Me'), mono.color.fgStrong);
    }
  });

  fingerAndMouse('tab-bar/moment tab-bar/no-direct-feedback tab-bar/reselect: only a change emits select', (
    tester,
    press,
  ) async {
    final selected = <int>[], again = <int>[];
    final moments = await tester.pumpMono(bar(onSelected: selected.add, onReselected: again.add));
    await press(item('Home'));
    await press(item('Offers'));
    expect(moments, isEmpty);
    expect(selected, isEmpty);
    expect(again, [0]);
    await press(item('Me'));
    expect(moments, [moment(MonoMoment.select, 'tab-bar')]);
    expect(selected, [4]);
    await tester.pumpMono(bar(onSelected: selected.add), moments: moments);
    await press(item('Home'));
    expect(selected, [4, 0], reason: 'With no onReselected, the app can show the first level again');
    expect(moments, hasLength(1));
    await tester.pumpAndSettle();
  });

  testWidgets('tab-bar/disabled: a disabled destination is faint, tells its cause, and keeps a clear ring', (
    tester,
  ) async {
    await tester.pumpMono(bar());
    final data = spoken(tester, 'Offers');
    expect(data.hint, 'Sign in first');
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    await tester.tab(times: 4);
    expect(ring(tester, 'Offers'), isTrue);
    final mono = tester.monoAt(find.byType(MonoTabBar));
    expect(opacity(tester, label('Offers')), mono.opacity.disabled);
    expect(opacity(tester, inItem('Offers', FocusRing)), 1);
  });

  Widget long(BuildContext context) => bar(
    destinations: const [
      MonoDestination(label: 'Startseite', icon: MonoIcon(MonoIcons.home)),
      MonoDestination(label: 'Bestellungen und Lieferungen', icon: MonoIcon(MonoIcons.bell), count: 12000),
      MonoDestination(label: 'Neu', icon: MonoIcon(MonoIcons.create), isPrimary: true),
      MonoDestination(label: 'Benachrichtigungen', icon: MonoIcon(MonoIcons.bell), hasDot: true),
      MonoDestination(label: 'Ich', icon: MonoIcon(MonoIcons.user), enabled: false),
    ],
  );
  sizeTests('tab-bar', {'long': long});
  targetTests('tab-bar', {'long': long});
  contrastTests('tab-bar', {'five': (context) => bar()});

  testWidgets('tab-bar/focus-stays: a destination with an id keeps the focus when its label changes', (tester) async {
    List<MonoDestination> of(List<String> labels) => [
      for (final (index, label) in labels.indexed)
        MonoDestination(id: '$index', label: label, icon: const MonoIcon(MonoIcons.home)),
    ];
    await tester.pumpMono(bar(destinations: of(['Home', 'Orders', 'Me'])));
    await tester.tab(times: 2);
    expect(ring(tester, 'Orders'), isTrue);
    await tester.pumpMono(bar(destinations: of(['Start', 'Purchases', 'Profile'])));
    expect(ring(tester, 'Purchases'), isTrue);
  });

  testWidgets('tab-bar/count: an index that is not there, and two equal destinations, give a clear error', (
    tester,
  ) async {
    await tester.pumpMono(bar(current: 5));
    expect(tester.takeException(), isAssertionError);
    await tester.pumpMono(const SizedBox());
    await tester.pumpMono(bar(destinations: [all[0], all[1], all[1]]));
    expect('${tester.takeException()}', contains('MonoTabBar'));
  });

  testWidgets('tab-bar/focus-stays: two equal ids give an error with a clear text', (tester) async {
    MonoDestination orders(String id) => MonoDestination(id: id, label: 'Orders', icon: const MonoIcon(MonoIcons.home));
    await tester.pumpMono(bar(destinations: [orders('a'), orders('b'), ...all.skip(2)]));
    expect(tester.takeException(), isNull);
    await tester.pumpMono(bar(destinations: [orders('a'), orders('a'), ...all.skip(2)]));
    expect(tester.takeException(), isAssertionError.having((e) => '${e.message}', 'message', contains('MonoTabBar')));
  });

  testWidgets('tab-bar/press tab-bar/reduced-motion: a press with a finger changes the color', (tester) async {
    for (final reduced in [false, true]) {
      await tester.pumpMono(bar(), around: Around(reducedMotion: reduced));
      final mono = tester.monoAt(find.byType(MonoTabBar));
      expect(iconColor(tester, 'Me'), mono.color.fg2);
      final finger = await tester.startGesture(tester.getCenter(item('Me')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 200));
      expect(iconColor(tester, 'Me'), mono.color.fgStrong);
      await finger.cancel();
      await tester.pumpAndSettle();
      expect(iconColor(tester, 'Me'), mono.color.fg2);
    }
  });

  testWidgets('tab-bar/motion: the weight of the label changes with the color', (tester) async {
    FontWeight? weight() => style(tester, label('Me')).fontWeight;
    await tester.pumpMono(bar());
    final start = weight();
    await tester.pumpMono(bar(current: 4), settle: false);
    expect(weight(), start);
    await tester.pumpAndSettle();
    expect(weight(), isNot(start));
  });

  testWidgets('tab-bar/press tab-bar/reduced-motion: a finger sees a change of the color', (tester) async {
    await tester.pumpMono(bar(), around: const Around(reducedMotion: true));
    final start = style(tester, label('Me')).color;
    final finger = await tester.startGesture(tester.getCenter(item('Me')));
    await tester.pumpAndSettle();
    expect(style(tester, label('Me')).color, isNot(start));
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('tab-bar/count-badge tab-bar/icon: when one label wraps, all the icons and counts stay on one line', (
    tester,
  ) async {
    await tester.pumpMono(bar(), around: const Around(size: Windows.narrow));
    double top(String label) =>
        tester.getRect(inItem(label, MonoIcon)).center.dy - tester.getRect(find.byType(MonoTabBar)).top;
    final place = top('Orders');
    await tester.pumpMono(
      bar(
        destinations: [
          const MonoDestination(label: 'All the orders of a shop', icon: MonoIcon(MonoIcons.home)),
          ...all.skip(1),
        ],
      ),
      around: const Around(size: Windows.narrow),
    );
    expect(tester.getSize(find.byType(MonoTabBar)).height, greaterThan(56));
    for (final label in ['All the orders of a shop', 'Orders', 'Create', 'Me']) {
      expect(top(label), place, reason: label);
    }
    final count = tester.getRect(find.descendant(of: item('Orders'), matching: find.text('12')).last);
    expect(count.bottom, greaterThan(tester.getRect(inItem('Orders', MonoIcon)).top));
  });

  testWidgets('tab-bar/label-wrap tab-bar/text-size: a large text does not break a word', (tester) async {
    Widget withLabel(String text) => bar(
      destinations: [
        MonoDestination(label: text, icon: const MonoIcon(MonoIcons.home)),
        ...all.skip(1),
      ],
    );
    for (final direction in TextDirection.values) {
      for (final size in [1.3, 2.0]) {
        final around = Around(size: Windows.narrow, textSize: size, direction: direction);
        await tester.pumpMono(withLabel('Overview'), around: around);
        final text = tester.renderObject<RenderParagraph>(label('Overview'));
        expect(text.getMinIntrinsicWidth(double.infinity), lessThanOrEqualTo(text.size.width + 0.01));
        expect(text.textScaler.scale(10), inInclusiveRange(10, 13));
        expect(tester.renderObject<RenderParagraph>(label('Me')).textScaler, text.textScaler);

        // This word is wider than its place also at 100 %. The labels do not become smaller than that.
        await tester.pumpMono(withLabel('Benachrichtigungen'), around: around);
        final long = tester.renderObject<RenderParagraph>(label('Benachrichtigungen'));
        expect(long.textScaler.scale(10), 10);
        expect(tester.renderObject<RenderParagraph>(label('Me')).textScaler.scale(10), 10);
        expect(tester.takeException(), isNull);
      }
    }

    // The options of the user make the word wider, and the space between the letters does not follow the size.
    tester.useTextOptions();
    await tester.pumpMono(withLabel('Overview'), around: const Around(textSize: 2));
    final text = tester.renderObject<RenderParagraph>(label('Overview'));
    expect(text.getMinIntrinsicWidth(double.infinity), lessThanOrEqualTo(text.size.width + 0.01));
    expect(text.textScaler.scale(10), inExclusiveRange(10, 13));
  });

  testWidgets('tab-bar/height: with a larger line height of the user, one line of text does not make the bar higher', (
    tester,
  ) async {
    tester.useTextOptions();
    await tester.pumpMono(bar());
    expect(tester.getSize(label('Home')).height, 22);
    expect(tester.getSize(find.byType(MonoTabBar)).height, 56);
  });
}

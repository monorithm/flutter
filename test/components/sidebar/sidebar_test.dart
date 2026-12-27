import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/destination.dart';
import 'package:monorithm_ui/src/base/destination_control.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/badge/badge.dart';
import 'package:monorithm_ui/src/components/sidebar/sidebar.dart';
import 'package:monorithm_ui/src/components/sidebar/sidebar_item.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

// n/a sidebar/tv: The package is for phones, tablets, and computers.
// n/a sidebar/car: The package is for phones, tablets, and computers.
// n/a sidebar/watch: The package is for phones, tablets, and computers.
// n/a sidebar/xr: The package is for phones, tablets, and computers.
// n/a sidebar/forced-colors: Flutter has no forced colors.

const _computer = Around(size: Size(1200, 800), density: MonoDensity.pointer);

void main() {
  const sell = [
    MonoDestination(label: 'Overview', icon: MonoIcon(MonoIcons.chart)),
    MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.box), count: 12),
    MonoDestination(
      label: 'Payouts',
      icon: MonoIcon(MonoIcons.wallet),
      enabled: false,
      disabledReason: 'Sign in first',
    ),
  ];
  const own = [
    MonoDestination(label: 'Messages', icon: MonoIcon(MonoIcons.message), hasDot: true),
    MonoDestination(label: 'The public page of the account', icon: MonoIcon(MonoIcons.home)),
  ];
  const all = [...sell, ...own];
  const groups = [
    MonoDestinationGroup(label: 'Sell', destinations: sell),
    MonoDestinationGroup(label: 'Page', destinations: own),
  ];

  Widget bar({
    List<MonoDestinationGroup> groups = groups,
    int current = 0,
    int maxCount = 99,
    double height = 700,
    Widget? footer,
    ValueChanged<int>? onSelected,
    ValueChanged<int>? onReselected,
  }) => SizedBox(
    height: height,
    child: MonoSidebar(
      label: 'Main',
      groups: groups,
      currentIndex: current,
      maxCount: maxCount,
      footer: footer,
      onSelected: onSelected ?? (_) {},
      onReselected: onReselected,
    ),
  );

  MonoDestinationGroup some(String? label, List<String> names) => MonoDestinationGroup(
    label: label,
    destinations: [for (final name in names) MonoDestination(label: name, icon: const MonoIcon(MonoIcons.box))],
  );

  Finder item(String label) => find.byWidgetPredicate((w) => w is SidebarItem && w.destination.label == label);
  Finder inItem(String label, Type type) => find.descendant(of: item(label), matching: find.byType(type));
  Finder label(String label) => find.descendant(of: item(label), matching: find.text(label));
  TextStyle style(WidgetTester tester, Finder text) => tester.renderObject<RenderParagraph>(text).text.style!;
  Color? iconColor(WidgetTester tester, String label) =>
      DefaultTextStyle.of(tester.element(inItem(label, MonoIcon))).style.color;
  SemanticsData spoken(WidgetTester tester, String label) => tester.semanticsOf(inItem(label, Pressable));
  bool ring(WidgetTester tester, String label) => tester.widget<FocusRing>(inItem(label, FocusRing)).show;
  Color? fill(WidgetTester tester, String label) =>
      (tester.widget<DecoratedBox>(inItem(label, DecoratedBox).first).decoration as BoxDecoration).color;
  double opacity(WidgetTester tester, Finder part) {
    var value = 1.0;
    tester.element(part).visitAncestorElements((element) {
      if (element.widget case Opacity(:final opacity)) value *= opacity;
      return element.widget is! SidebarItem;
    });
    return value;
  }

  testWidgets('sidebar/role sidebar/current sidebar/icon: the navigation, its lists, and its links', (tester) async {
    await tester.pumpMono(bar());
    final landmark = tester.getSemantics(find.bySemanticsLabel('Main'));
    expect(landmark.role, SemanticsRole.navigation);
    final lists = <String, int>{};
    void visit(SemanticsNode node) {
      final data = node.getSemanticsData();
      if (data.role == SemanticsRole.list) lists[data.label] = node.childrenCount;
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(landmark);
    expect(lists, {'Sell': 3, 'Page': 2});
    expect(
      tester.getSemantics(inItem('Overview', Pressable)),
      isSemantics(label: 'Overview', isLink: true, isSelected: true, hasTapAction: true),
    );
    expect(spoken(tester, 'Orders').flagsCollection.isSelected, Tristate.isFalse);
    expect(tester.spoken().where((text) => text.contains('Overview')), hasLength(1), reason: 'No name of the icon');
    expect(tester.spoken().where((text) => text.contains('Sell')), hasLength(1), reason: 'Only the name of the list');
  });

  testWidgets('sidebar/bar sidebar/group-label sidebar/destination sidebar/icon: the sizes and the colors', (
    tester,
  ) async {
    for (final (density, height) in [(MonoDensity.pointer, 36.0), (MonoDensity.touch, 48.0)]) {
      await tester.pumpMono(
        bar(),
        around: Around(size: _computer.size, density: density),
      );
      final box = tester.getRect(find.byType(MonoSidebar));
      final mono = tester.monoAt(find.byType(MonoSidebar));
      expect(box.width, 240);
      final frame = find.descendant(of: find.byType(MonoSidebar), matching: find.byType(DecoratedBox)).first;
      expect(tester.getRect(frame), box);
      expect(
        tester.widget<DecoratedBox>(frame).decoration,
        BoxDecoration(
          color: mono.color.bg,
          border: BorderDirectional(end: BorderSide(color: mono.color.lineSubtle)),
        ),
      );
      final row = tester.getRect(inItem('Overview', Pressable));
      expect(row.size, Size(240 - 1 - 2 * 16, height));
      final name = tester.getRect(find.text('Sell'));
      expect(row.top - box.top, 12 + 30 + 4);
      expect(name.center.dy - box.top, closeTo(12 + 15, 0.5));
      expect(name.left - row.left, 10);
      final style = tester.renderObject<RenderParagraph>(find.text('Sell')).text.style!;
      expect((style.color, style.fontSize), (mono.color.fgMuted, mono.fontSize.caption));
      expect(find.ancestor(of: find.text('Sell'), matching: find.byType(Pressable)), findsNothing);
      expect(tester.getRect(inItem('Orders', Pressable)).top - row.bottom, 4);
      final group = tester.getRect(find.text('Page')).center.dy;
      expect(group - tester.getRect(inItem('Payouts', Pressable)).bottom, closeTo(12 + 15, 0.5));
      final icon = tester.getRect(inItem('Overview', MonoIcon));
      expect(icon.size, Size.square(mono.size.icon));
      expect((icon.left - row.left, tester.getRect(label('Overview')).left - icon.right), (10, 8));
    }
  });

  testWidgets('sidebar/current sidebar/hover: the fill, the color, and the weight', (tester) async {
    await tester.pumpMono(bar(), around: _computer);
    final mono = tester.monoAt(find.byType(MonoSidebar));
    expect(fill(tester, 'Overview'), mono.color.selected);
    expect(style(tester, label('Overview')).color, mono.color.fg);
    expect(style(tester, label('Overview')).fontWeight, mono.fontWeight.strong);
    expect(iconColor(tester, 'Overview'), mono.color.fg);
    expect(fill(tester, 'Orders')!.a, 0);
    expect(style(tester, label('Orders')).color, mono.color.fg2);
    expect(style(tester, label('Orders')).fontWeight, mono.fontWeight.regular);
    final mouse = await tester.hover(item('Orders'));
    await tester.pump(const Duration(milliseconds: 75));
    expect(fill(tester, 'Orders'), isNot(mono.color.hover));
    await tester.pump(const Duration(milliseconds: 80));
    expect(fill(tester, 'Orders'), mono.color.hover);
    expect(iconColor(tester, 'Orders'), mono.color.fg);
    expect(style(tester, label('Orders')).color, mono.color.fg);
    await mouse.moveTo(tester.getCenter(item('Overview')));
    await tester.pumpAndSettle();
    expect(fill(tester, 'Overview'), mono.color.selected);
  });

  testWidgets('sidebar/label-long: a label goes to a second line, with the same space above and below', (tester) async {
    for (final density in MonoDensity.values) {
      await tester.pumpMono(
        bar(),
        around: Around(size: _computer.size, density: density),
      );
      (double, double) space(String name) {
        final row = tester.getRect(inItem(name, Pressable)), text = tester.getRect(label(name));
        return (text.top - row.top, row.bottom - text.bottom);
      }

      expect(
        tester.getSize(label('Overview')).height * 2,
        tester.getSize(label('The public page of the account')).height,
      );
      expect(space('The public page of the account'), space('Overview'));
    }
    await tester.pumpMono(
      bar(
        groups: const [
          MonoDestinationGroup(label: 'A long name of a group that goes to a second line', destinations: sell),
        ],
      ),
    );
    final name = tester.renderObject<RenderParagraph>(find.textContaining('A long name'));
    expect(name.size.height, greaterThan(20));
    expect(name.didExceedMaxLines, isFalse);
  });

  testWidgets('sidebar/text-size: the text grows to 130 %, and a word stays on one line', (tester) async {
    for (final (size, factor) in [(1.0, 1.0), (1.3, 1.3), (2.0, 1.3), (3.0, 1.3)]) {
      await tester.pumpMono(
        bar(
          footer: const Text('Help'),
          groups: const [
            MonoDestinationGroup(
              label: 'Sell',
              destinations: [
                MonoDestination(label: 'Overview', icon: MonoIcon(MonoIcons.chart)),
                MonoDestination(label: 'Notifications', icon: MonoIcon(MonoIcons.bell), count: 120),
              ],
            ),
          ],
        ),
        around: Around(size: _computer.size, textSize: size),
      );
      final mono = tester.monoAt(find.byType(MonoSidebar));
      final word = tester.renderObject<RenderParagraph>(label('Notifications'));
      for (final text in [label('Notifications'), find.text('Sell'), find.textContaining('99+'), find.text('Help')]) {
        expect(tester.renderObject<RenderParagraph>(text).textScaler.scale(10), closeTo(10 * factor, 0.001));
      }
      expect(word.size.height, closeTo(tester.getSize(label('Overview')).height, 0.5), reason: 'One line at $size');
      final width = 12 * mono.fontSize.body * factor;
      expect(tester.getSize(find.byType(MonoSidebar)).width, closeTo(width > 240 ? width : 240, 0.01));
    }
  });

  testWidgets('sidebar/count: the place and the name of a count and a dot', (tester) async {
    await tester.pumpMono(
      bar(
        groups: const [
          MonoDestinationGroup(
            destinations: [
              MonoDestination(label: 'Home', icon: MonoIcon(MonoIcons.home), count: 0),
              MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.box), count: 1200),
              MonoDestination(label: 'Mail', icon: MonoIcon(MonoIcons.bell), count: 3, badgeLabel: '3 new messages'),
              MonoDestination(label: 'News', icon: MonoIcon(MonoIcons.bell), hasDot: true),
            ],
          ),
        ],
      ),
    );
    final mono = tester.monoAt(find.byType(MonoSidebar));
    expect(inItem('Home', MonoBadgeCount), findsNothing);
    expect(find.textContaining('99+'), findsOneWidget);
    expect(spoken(tester, 'Home').label, 'Home');
    expect(spoken(tester, 'Orders').label, 'Orders, 1,200 new');
    expect(spoken(tester, 'Mail').label, 'Mail, 3 new messages');
    expect(spoken(tester, 'News').label, 'News, New items');
    final count = tester.getRect(inItem('Orders', MonoBadgeCount)), row = tester.getRect(item('Orders'));
    expect((row.right - count.right, count.center.dy), (10, row.center.dy));
    final dot = inItem('News', DecoratedBox).last;
    expect(tester.getSize(dot), const Size(8, 8));
    expect((tester.widget<DecoratedBox>(dot).decoration as BoxDecoration).color, mono.color.accent);
    expect(tester.getRect(item('News')).right - tester.getRect(dot).right, 10);
  });

  testWidgets('sidebar/keyboard: Tab goes to each destination, and the bar does not cut the ring', (tester) async {
    final selected = <int>[];
    // The bar is too low for its destinations.
    await tester.pumpMono(bar(height: 170, onSelected: selected.add), around: _computer);
    final box = tester.getRect(find.byType(MonoSidebar));
    for (final back in [false, true]) {
      for (final destination in back ? all.reversed.skip(1) : all) {
        await tester.tab(back: back);
        await tester.pumpAndSettle();
        expect(ring(tester, destination.label), isTrue, reason: destination.label);
        final row = tester.getRect(item(destination.label)).inflate(4);
        expect(box.expandToInclude(row), box, reason: 'The ring of ${destination.label} shows in full, back: $back');
      }
    }
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(selected, [1]);
    await tester.tap(item('Overview'));
    await tester.pumpAndSettle();
    expect(ring(tester, 'Overview'), isFalse, reason: 'A press shows no ring');
  });

  testWidgets('sidebar/focus-stays: a destination that changes keeps the focus, and the current one gets it', (
    tester,
  ) async {
    await tester.pumpMono(bar());
    await tester.tab(times: 2);
    expect(ring(tester, 'Orders'), isTrue);
    await tester.pumpMono(
      bar(
        groups: [
          MonoDestinationGroup(
            label: 'Sell',
            destinations: [
              sell[0],
              const MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.box), enabled: false),
            ],
          ),
          groups[1],
        ],
      ),
    );
    expect(ring(tester, 'Orders'), isTrue);
    await tester.pumpMono(
      bar(
        current: 2,
        groups: [
          MonoDestinationGroup(label: 'Sell', destinations: [sell[0], sell[2]]),
          groups[1],
        ],
      ),
    );
    expect(ring(tester, 'Messages'), isTrue);
  });

  testWidgets('sidebar/groups: groups with the same label, with no label, and with no destination', (tester) async {
    for (final groups in [
      [
        some('Shop', ['A', 'B']),
        some('Shop', ['C']),
      ],
      [
        some(null, ['Orders', 'B']),
        some('Orders', ['C']),
      ],
      [
        some('Shop', ['A']),
        some(null, []),
        some(null, []),
      ],
    ]) {
      await tester.pumpMono(bar(groups: groups), around: _computer);
      expect(tester.takeException(), isNull);
    }
  });

  for (final (change, before, after) in [
    (
      'the first destination of its group goes away',
      [
        some(null, ['A', 'B', 'C']),
        some('Page', ['D']),
      ],
      [
        some(null, ['B', 'C']),
        some('Page', ['D']),
      ],
    ),
    (
      'its group gets a different label',
      [
        some('Sell', ['A', 'B']),
        some('Page', ['D']),
      ],
      [
        some('Shop', ['A', 'B']),
        some('Page', ['D']),
      ],
    ),
    (
      'a group comes before its group',
      [
        some('Sell', ['A', 'B']),
        some('Page', ['D']),
      ],
      [
        some('New', ['E']),
        some('Sell', ['A', 'B']),
        some('Page', ['D']),
      ],
    ),
    (
      'it goes to the next group',
      [
        some('Sell', ['A', 'B']),
        some('Page', ['D']),
      ],
      [
        some('Sell', ['A']),
        some('Page', ['B', 'D']),
      ],
    ),
    (
      'it goes to the group before',
      [
        some('Sell', ['A']),
        some('Page', ['B', 'D']),
      ],
      [
        some('Sell', ['A', 'B']),
        some('Page', ['D']),
      ],
    ),
  ]) {
    for (final inShell in [false, true]) {
      testWidgets('sidebar/focus-stays: $change${inShell ? ', in an app shell' : ''}', (tester) async {
        final nodes = <String, FocusNode>{};
        addTearDown(() {
          for (final node in nodes.values) {
            node.dispose();
          }
        });
        Widget show(List<MonoDestinationGroup> groups) {
          final all = [for (final group in groups) ...group.destinations];
          final side = bar(groups: groups, current: all.indexWhere((destination) => destination.label == 'D'));
          return inShell
              ? DestinationNodes(
                  nodeOf: (id) => nodes[id] ??= FocusNode(debugLabel: id),
                  child: side,
                )
              : side;
        }

        await tester.pumpMono(show(before), around: _computer);
        await tester.tab(times: 2);
        expect(ring(tester, 'B'), isTrue);
        await tester.pumpMono(show(after), around: _computer);
        expect(ring(tester, 'B'), isTrue);
        // The focus goes on from there.
        await tester.tab();
        expect(ring(tester, 'B'), isFalse);
      });
    }
  }

  testWidgets('sidebar/focus-stays: a destination with an id keeps the focus when its label changes', (tester) async {
    Widget show(String label) => bar(
      groups: [
        MonoDestinationGroup(
          label: 'Sell',
          destinations: [
            sell[0],
            MonoDestination(id: 'inbox', label: label, icon: const MonoIcon(MonoIcons.message)),
          ],
        ),
      ],
    );
    await tester.pumpMono(show('Messages'));
    await tester.tab(times: 2);
    expect(ring(tester, 'Messages'), isTrue);
    await tester.pumpMono(show('Inbox'));
    expect(ring(tester, 'Inbox'), isTrue);
  });

  testWidgets('sidebar/scroll: a low bar scrolls, and the page next to it does not', (tester) async {
    final page = ScrollController();
    addTearDown(page.dispose);
    await tester.pumpMono(
      Row(
        children: [
          bar(height: 200),
          Expanded(
            child: SingleChildScrollView(controller: page, child: const SizedBox(height: 3000, width: 100)),
          ),
        ],
      ),
      around: _computer,
      alignment: null,
    );
    final before = tester.getRect(item('Overview')).top;
    for (var turn = 0; turn < 5; turn++) {
      await tester.sendEventToBinding(
        PointerScrollEvent(position: tester.getCenter(find.byType(MonoSidebar)), scrollDelta: const Offset(0, 100)),
      );
      await tester.pumpAndSettle();
    }
    expect(tester.getRect(find.byType(SidebarItem).first).top, lessThan(before));
    expect(page.offset, 0);
  });

  testWidgets('sidebar/direction: the sides in a right-to-left layout', (tester) async {
    await tester.pumpMono(
      bar(),
      around: Around(size: _computer.size, direction: TextDirection.rtl),
    );
    final box = tester.getRect(find.byType(MonoSidebar));
    final row = tester.getRect(item('Orders'));
    expect((box.right - row.right, row.left - box.left), (16, 17), reason: 'The line is at the left');
    expect(tester.getRect(inItem('Orders', MonoIcon)).left, greaterThan(tester.getRect(label('Orders')).right));
    expect(tester.getRect(inItem('Orders', MonoBadgeCount)).left - row.left, 10);
  });

  testWidgets('sidebar/disabled: a disabled destination is faint, tells its cause, and keeps a clear ring and fill', (
    tester,
  ) async {
    await tester.pumpMono(bar(current: 2), around: _computer);
    final mono = tester.monoAt(find.byType(MonoSidebar));
    final data = spoken(tester, 'Payouts');
    expect(data.hint, 'Sign in first');
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    expect(data.flagsCollection.isSelected, Tristate.isTrue);
    await tester.tab(times: 3);
    expect(ring(tester, 'Payouts'), isTrue);
    expect(opacity(tester, label('Payouts')), mono.opacity.disabled);
    expect(opacity(tester, inItem('Payouts', FocusRing)), 1);
    expect(fill(tester, 'Payouts'), mono.color.selected);
    expect(style(tester, label('Payouts')).fontWeight, mono.fontWeight.strong);
  });

  fingerAndMouse('sidebar/moment sidebar/no-direct-feedback sidebar/reselect: only a change emits select', (
    tester,
    press,
  ) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method.startsWith('Haptic') || call.method.startsWith('SystemSound')) calls.add(call.method);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final selected = <int>[], again = <int>[];
    final moments = await tester.pumpMono(bar(onSelected: selected.add, onReselected: again.add));
    await press(item('Overview'));
    await press(item('Payouts'));
    expect(moments, isEmpty);
    expect(selected, isEmpty);
    expect(again, [0]);
    await press(item('Messages'));
    expect(moments, [moment(MonoMoment.select, 'sidebar')]);
    expect(selected, [3], reason: 'The index goes through the groups');
    await tester.pumpMono(bar(onSelected: selected.add), moments: moments);
    await press(item('Overview'));
    expect(selected, [3, 0], reason: 'With no onReselected, the app can show the first level again');
    expect(moments, hasLength(1));
    expect(calls, isEmpty);
    await tester.pumpAndSettle();
  });

  testWidgets('the footer is at the bottom edge, and below the groups in a low bar', (tester) async {
    const footer = SizedBox(key: Key('footer'), height: 40, width: 20);
    await tester.pumpMono(bar(footer: footer, height: 600), around: _computer);
    final box = tester.getRect(find.byType(MonoSidebar));
    expect(box.bottom - tester.getRect(find.byKey(const Key('footer'))).bottom, 12);
    await tester.pumpMono(bar(footer: footer, height: 200), around: _computer);
    await tester.drag(find.byType(MonoSidebar), const Offset(0, -900));
    await tester.pumpAndSettle();
    final last = tester.getRect(item('The public page of the account'));
    expect(tester.getRect(find.byKey(const Key('footer'))).top - last.bottom, 12);
  });

  testWidgets('the footer can measure its space, and it can come later', (tester) async {
    double? width;
    final footer = LayoutBuilder(
      builder: (context, constraints) {
        width = constraints.maxWidth;
        return const SizedBox(key: Key('footer'), height: 40);
      },
    );
    await tester.pumpMono(bar(), around: _computer);
    await tester.tab(times: 2);
    for (final (height, from) in [(600.0, 'the bottom edge'), (200.0, 'the destinations')]) {
      await tester.pumpMono(
        bar(footer: footer, height: height),
        around: _computer,
      );
      expect(tester.takeException(), isNull);
      expect(width, 240 - 1 - 2 * 16);
      await tester.drag(find.byType(MonoSidebar), const Offset(0, -900));
      await tester.pumpAndSettle();
      final place = tester.getRect(find.byKey(const Key('footer')));
      if (height == 600) expect(tester.getRect(find.byType(MonoSidebar)).bottom - place.bottom, 12, reason: from);
      if (height == 200) expect(place.top - tester.getRect(item(own[1].label)).bottom, 12, reason: from);
      expect(ring(tester, 'Orders'), isTrue, reason: 'The focus stays');
    }
  });

  testWidgets('the bar stays out of the safe areas', (tester) async {
    await tester.pumpMono(
      bar(height: 800),
      alignment: Alignment.topLeft,
      around: Around(size: _computer.size, padding: const EdgeInsets.fromLTRB(47, 24, 0, 20)),
    );
    expect(tester.getSize(find.byType(MonoSidebar)).width, 240 + 47);
    final row = tester.getRect(item('Overview'));
    expect((row.left, row.top), (47 + 16, 24 + 12 + 30 + 4));
  });

  Widget long(BuildContext context) => bar(
    footer: const Text('Hilfe und Kontakt'),
    groups: const [
      MonoDestinationGroup(
        label: 'Verkaufen und Versenden',
        destinations: [
          MonoDestination(label: 'Startseite', icon: MonoIcon(MonoIcons.home)),
          MonoDestination(label: 'Bestellungen und Lieferungen', icon: MonoIcon(MonoIcons.box), count: 12000),
          MonoDestination(label: 'Benachrichtigungen', icon: MonoIcon(MonoIcons.bell), hasDot: true),
          MonoDestination(label: 'Auszahlungen', icon: MonoIcon(MonoIcons.wallet), enabled: false),
        ],
      ),
    ],
  );
  sizeTests('sidebar', {'long': long});
  targetTests('sidebar', {'long': long});
  contrastTests('sidebar', {'groups': (context) => bar()});
}

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/breadcrumb/breadcrumb.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

// n/a breadcrumb/tv: The package is for phones, tablets, and computers.
// n/a breadcrumb/car: The package is for phones, tablets, and computers.
// n/a breadcrumb/watch: The package is for phones, tablets, and computers.
// n/a breadcrumb/xr: The package is for phones, tablets, and computers.

const _computer = Around(size: Size(1200, 800), density: MonoDensity.pointer);

void main() {
  const store = MonoIcon(MonoIcons.store);
  Widget path(List<String> names, {double? width, bool icons = false, List<String>? opened, bool isAction = false}) =>
      SizedBox(
        width: width,
        child: MonoBreadcrumb(
          items: [
            for (final name in names)
              MonoBreadcrumbItem(
                name,
                icon: icons ? store : null,
                isAction: isAction,
                onPressed: () => opened?.add(name),
              ),
          ],
        ),
      );
  const three = ['Sales', 'Orders', 'Order 1047'];

  Finder level(String name) => find.ancestor(of: find.text(name), matching: find.byType(Pressable));
  Finder ringOf(String name) => find.ancestor(of: find.text(name), matching: find.byType(FocusRing));
  Finder box(String name) => find.ancestor(of: find.text(name), matching: find.byType(Padding)).first;
  RenderParagraph text(WidgetTester tester, String name) => tester.renderObject(find.text(name));
  Color? fill(WidgetTester tester, String name) =>
      (tester
                  .widget<DecoratedBox>(find.descendant(of: level(name), matching: find.byType(DecoratedBox)).first)
                  .decoration
              as BoxDecoration)
          .color;

  testWidgets('breadcrumb/role breadcrumb/current breadcrumb/separator breadcrumb/icon: the semantics', (tester) async {
    await tester.pumpMono(path(three, icons: true));
    final landmark = tester.getSemantics(find.bySemanticsLabel('Breadcrumb'));
    expect(landmark.role, SemanticsRole.navigation);
    final roles = <SemanticsRole>[];
    void visit(SemanticsNode node) {
      roles.add(node.role);
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(landmark);
    expect(roles.where((role) => role == SemanticsRole.list), hasLength(1));
    expect(roles.where((role) => role == SemanticsRole.listItem), hasLength(3));
    expect(tester.semanticsOf(level('Sales')).flagsCollection.isLink, isTrue);
    expect(level('Order 1047'), findsNothing, reason: 'The page is not a link');
    expect(tester.spoken(), ['Breadcrumb', 'Sales', 'Orders', 'Order 1047, Current page']);
    await tester.pumpMono(path(three, isAction: true));
    expect(tester.semanticsOf(level('Sales')).flagsCollection.isButton, isTrue);
    expect(tester.semanticsOf(level('Sales')).flagsCollection.isLink, isFalse);
  });

  testWidgets('breadcrumb/separator breadcrumb/style breadcrumb/icon: the space, the colors, and the sizes', (
    tester,
  ) async {
    for (final density in MonoDensity.values) {
      await tester.pumpMono(
        path(three, icons: true),
        around: Around(size: _computer.size, density: density),
      );
      final mono = tester.monoAt(find.byType(MonoBreadcrumb));
      expect(find.text('/'), findsNWidgets(2));
      final slash = tester.renderObject<RenderParagraph>(find.text('/').first);
      expect(slash.text.style!.color, mono.color.fgFaint);
      expect(tester.getSize(find.text('/').first).width, 20);
      expect(tester.getRect(box('Orders')).left - tester.getRect(box('Sales')).right, 20);
      for (final (name, color) in [('Sales', mono.color.fgMuted), ('Order 1047', mono.color.fg)]) {
        expect(text(tester, name).text.style!.color, color);
        expect(text(tester, name).text.style!.fontSize, mono.fontSize.body);
        final icon = find.descendant(of: box(name), matching: find.byType(MonoIcon));
        expect(tester.getSize(icon), Size.square(mono.size.icon));
        expect(DefaultTextStyle.of(tester.element(icon)).style.color, color);
        expect(tester.getRect(find.text(name)).left - tester.getRect(icon).right, 6);
        expect(tester.getRect(icon).left - tester.getRect(box(name)).left, 8);
      }
    }
  });

  testWidgets('breadcrumb/hover: a level has a fill, and the page has none', (tester) async {
    await tester.pumpMono(path(three), around: _computer);
    final mono = tester.monoAt(find.byType(MonoBreadcrumb));
    final mouse = await tester.hover(find.text('Sales'));
    await tester.pump(const Duration(milliseconds: 75));
    expect(fill(tester, 'Sales'), isNot(mono.color.hover));
    await tester.pump(const Duration(milliseconds: 80));
    expect(fill(tester, 'Sales'), mono.color.hover);
    expect(text(tester, 'Sales').text.style!.color, mono.color.fg);
    await mouse.moveTo(tester.getCenter(find.text('Order 1047')));
    await tester.pumpAndSettle();
    expect(find.ancestor(of: find.text('Order 1047'), matching: find.byType(DecoratedBox)), findsNothing);
    expect(fill(tester, 'Sales')!.a, 0);
  });

  testWidgets('breadcrumb/target: each link has the minimum target', (tester) async {
    for (final (density, least) in [(MonoDensity.pointer, 24.0), (MonoDensity.touch, 44.0)]) {
      await tester.pumpMono(
        path(['HR', 'Teams', 'Team 4']),
        around: Around(size: _computer.size, density: density),
      );
      for (final name in ['HR', 'Teams']) {
        expect(tester.getSize(level(name)).shortestSide, greaterThanOrEqualTo(least));
      }
    }
  });

  group('breadcrumb/long:', () {
    double shown(WidgetTester tester, String name) => tester.getSize(find.text(name)).width;
    bool isCut(WidgetTester tester, String name) => text(tester, name).didExceedMaxLines;
    void fits(WidgetTester tester, double width) {
      expect(tester.takeException(), isNull);
      final area = tester.getRect(find.byType(MonoBreadcrumb));
      expect(area.width, lessThanOrEqualTo(width + 0.01));
      for (final part in find.byType(Padding).evaluate()) {
        final rect = tester.getRect(find.byWidget(part.widget));
        if (area.contains(rect.center)) expect(rect.right, lessThanOrEqualTo(area.right + 0.01));
      }
    }

    testWidgets('a short name has no empty space after it', (tester) async {
      await tester.pumpMono(path(['HR', 'Orders']), around: _computer);
      final name = text(tester, 'HR').getMaxIntrinsicWidth(double.infinity);
      expect(tester.getSize(box('HR')).width, closeTo(name + 16, 0.01));
      expect(tester.getRect(find.text('/')).left, closeTo(tester.getRect(box('HR')).right, 0.01));
    });

    testWidgets('the levels become shorter before the page, and each start shows', (tester) async {
      const names = ['An area with a long name', 'A list with a long name', 'The current page'];
      await tester.pumpMono(path(names, width: 400), around: _computer);
      expect([for (final name in names) isCut(tester, name)], [true, true, false]);
      expect(shown(tester, names[0]), closeTo(shown(tester, names[1]), 0.01));
      expect(tester.getSize(find.byType(MonoBreadcrumb)).height, lessThan(40), reason: 'One line');
      fits(tester, 400);
      // The page becomes shorter only after each level has its start.
      await tester.pumpMono(path(names, width: 230), around: _computer);
      expect(isCut(tester, names[2]), isTrue);
      expect([shown(tester, names[0]), shown(tester, names[1])], everyElement(closeTo(32, 0.01)));
      expect(shown(tester, names[2]), greaterThan(32));
      fits(tester, 230);
      // The names in full for a screen reader.
      expect(tester.spoken(), containsAll(<String>[names[0], names[1], '${names[2]}, Current page']));
    });

    testWidgets('a short level gives its space to a long one', (tester) async {
      const names = ['HR', 'A list with a very long name', 'Page'];
      await tester.pumpMono(path(names, width: 260), around: _computer);
      expect([for (final name in names) isCut(tester, name)], [false, true, false]);
      expect(tester.getSize(find.byType(MonoBreadcrumb)).width, closeTo(260, 0.01));
    });

    testWidgets('three levels with icons in 320 px show the start of each name', (tester) async {
      const names = ['An area with a name', 'A list with a name', 'The current page'];
      await tester.pumpMono(path(names, width: 320, icons: true));
      for (final name in names) {
        expect(shown(tester, name), greaterThanOrEqualTo(32 - 0.01), reason: name);
      }
      fits(tester, 320);
    });

    testWidgets('with no space for each start, all become shorter and nothing goes out', (tester) async {
      const names = ['An area with a name', 'A list with a name', 'A page in the list', 'The current page'];
      for (final width in [150.0, 200.0, 250.0]) {
        for (final icons in [false, true]) {
          for (final direction in TextDirection.values) {
            await tester.pumpMono(
              path(names, width: width, icons: icons),
              around: Around(textSize: 2, direction: direction),
            );
            expect(tester.takeException(), isNull);
            final area = tester.getRect(find.byType(MonoBreadcrumb));
            expect(area.width, lessThanOrEqualTo(width));
            for (final name in names) {
              final start = direction == TextDirection.ltr
                  ? tester.getRect(box(name)).left - area.left
                  : area.right - tester.getRect(box(name)).right;
              expect(start, lessThan(width), reason: '$name in $width');
            }
          }
        }
      }
      // The current page has a width also with a large text.
      await tester.pumpMono(path(names.skip(1).toList(), width: 320), around: const Around(textSize: 2));
      expect(shown(tester, names.last), greaterThan(0));
    });
  });

  group('breadcrumb/focus:', () {
    testWidgets('Tab goes to each level, and Enter opens it', (tester) async {
      final opened = <String>[];
      await tester.pumpMono(path(three, opened: opened));
      await tester.tab();
      expect(tester.widget<FocusRing>(ringOf('Sales').first).show, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.tab();
      expect(tester.widget<FocusRing>(ringOf('Orders').first).show, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(opened, ['Sales', 'Orders']);
      await tester.tab();
      expect(tester.widget<FocusRing>(ringOf('Order 1047').first).show, isFalse, reason: 'The page is no Tab stop');
    });

    testWidgets('the level with the focus becomes the page, and the page gets the focus', (tester) async {
      await tester.pumpMono(path(three));
      await tester.tab(times: 2);
      await tester.pumpMono(path(three.take(2).toList()));
      expect(tester.widget<FocusRing>(ringOf('Orders').first).show, isTrue);
      expect(
        tester.semanticsOf(find.bySemanticsLabel('Orders, Current page')).flagsCollection.isFocused.toBoolOrNull(),
        true,
      );
      // A level that stays keeps the focus.
      await tester.pumpMono(path(three));
      await tester.tab(times: 2, back: true);
      await tester.pumpMono(path(['Sales', 'Payouts']));
      expect(tester.widget<FocusRing>(ringOf('Sales').first).show, isTrue);
    });

    testWidgets('after a press, the page shows no ring', (tester) async {
      await tester.pumpMono(path(three));
      await tester.tap(find.text('Orders'));
      await tester.pumpAndSettle();
      await tester.pumpMono(path(three.take(2).toList()));
      expect(tester.widget<FocusRing>(ringOf('Orders').first).show, isFalse);
    });
  });

  testWidgets('breadcrumb/direction: the area is at the right, and a name keeps the direction of its script', (
    tester,
  ) async {
    const long = 'An area with a very long name';
    const arabic =
        '\u0627\u0644\u0637\u0644\u0628\u0627\u062a \u0648\u0627\u0644\u062a\u0633\u0644\u064a\u0645 \u0641\u064a \u0627\u0644\u0645\u062a\u062c\u0631 \u0627\u0644\u0643\u0628\u064a\u0631';
    await tester.pumpMono(
      path([long, arabic, 'Page'], width: 300),
      around: Around(size: _computer.size, direction: TextDirection.rtl),
    );
    expect(tester.getRect(box(long)).right, closeTo(tester.getRect(find.byType(MonoBreadcrumb)).right, 0.01));
    expect(tester.getRect(box('Page')).right, lessThan(tester.getRect(box(long)).left));
    expect(text(tester, long).didExceedMaxLines, isTrue);
    expect(text(tester, long).textDirection, TextDirection.ltr);
    await tester.pumpMono(path([arabic, 'Page'], width: 150), around: _computer);
    expect(tester.renderObject<RenderParagraph>(find.textContaining(arabic)).textDirection, TextDirection.rtl);
  });

  fingerAndMouse('breadcrumb/moment breadcrumb/no-direct-feedback: a level emits press, and the page nothing', (
    tester,
    press,
  ) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method.startsWith('Haptic') || call.method.startsWith('SystemSound')) calls.add(call.method);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final opened = <String>[];
    final moments = await tester.pumpMono(path(three, opened: opened));
    await press(find.text('Order 1047'));
    expect(moments, isEmpty);
    expect(opened, isEmpty);
    await press(find.text('Orders'));
    expect(moments, [moment(MonoMoment.press, 'breadcrumb')]);
    expect(opened, ['Orders']);
    expect(calls, isEmpty);
    await tester.pumpAndSettle();
  });

  testWidgets('one item is only the page, and no item gives no error', (tester) async {
    await tester.pumpMono(path(['Overview']));
    expect(find.text('/'), findsNothing);
    await tester.pumpMono(path([]));
    expect(tester.takeException(), isNull);
  });

  Widget long(BuildContext context) =>
      path(['Bestellungen und Lieferungen', 'Auszahlungen', 'Bestellung 1047 von heute'], icons: true);
  sizeTests('breadcrumb', {'long': long});
  targetTests('breadcrumb', {
    'long': long,
    'short': (context) => path(['HR', 'IT', 'Page']),
  });
  contrastTests('breadcrumb', {'three': (context) => path(three)});
}

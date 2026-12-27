import 'dart:ui' as ui;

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

const _computer = Around(size: Size(1200, 800), density: MonoDensity.pointer);

/// The text size of 200 % on Android: a large text grows less than a small one.
class _AndroidScaler extends TextScaler {
  const _AndroidScaler();

  @override
  double scale(double fontSize) => fontSize < 20 ? 2 * fontSize : fontSize + 20;

  @override
  // The method is abstract in TextScaler.
  // ignore: deprecated_member_use
  double get textScaleFactor => 2;
}

void main() {
  const store = MonoIcon(MonoIcons.store);
  Widget path(List<String> names, {double? width, bool icons = false, List<String>? opened, bool isAction = false}) =>
      SizedBox(
        width: width,
        child: MonoBreadcrumb(
          items: [
            for (final name in names)
              MonoBreadcrumbItem(
                label: name,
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

  // The space for a name: its place without the padding and the icon.
  double shown(WidgetTester tester, String name) {
    final icon = find.descendant(of: box(name), matching: find.byType(MonoIcon));
    final iconSpace = icon.evaluate().isEmpty ? 0 : tester.getSize(icon).width + 6;
    return tester.getSize(box(name)).width - 2 * 8 - iconSpace;
  }

  // The number of the pixels of a name in its place. 0: the user sees nothing of it.
  Future<int> ink(WidgetTester tester, String name) async {
    final page = tester.renderObject<RenderRepaintBoundary>(find.byKey(pictureKey));
    final place = tester
        .getRect(find.text(name))
        .intersect(tester.getRect(box(name)))
        .shift(-page.localToGlobal(Offset.zero));
    return (await tester.runAsync(() async {
      final image = await page.toImage();
      final pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      final ground = pixels.getUint32(0);
      var count = 0;
      for (var y = place.top.ceil(); y < place.bottom.floor(); y++) {
        for (var x = place.left.ceil(); x < place.right.floor(); x++) {
          if (pixels.getUint32((y * image.width + x) * 4) != ground) count++;
        }
      }
      image.dispose();
      return count;
    }))!;
  }

  group('breadcrumb/long:', () {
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

  group('breadcrumb/long:', () {
    const long = ['An area with a very long name', 'The current page'];

    testWidgets('the start of each name shows at each text size', (tester) async {
      for (final size in [1.0, 1.3, 2.0, 3.0]) {
        for (final direction in TextDirection.values) {
          await tester.pumpMono(
            path(long, width: 320),
            around: Around(textSize: size, direction: direction),
          );
          for (final name in long) {
            expect(await ink(tester, name), greaterThan(0), reason: '$name, text size $size, ${direction.name}');
          }
          expect(text(tester, long[0]).didExceedMaxLines, isTrue);
          expect(tester.getSize(find.byType(MonoBreadcrumb)).width, lessThanOrEqualTo(320 + 0.01));
        }
      }
      await tester.pumpMono(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const _AndroidScaler()),
            child: path(['Wide areas with a long name', ...long], width: 320),
          ),
        ),
      );
      expect(await ink(tester, 'Wide areas with a long name'), greaterThan(0), reason: 'The scale of Android');
    });

    testWidgets('the slashes get less space before a name loses its ellipsis', (tester) async {
      const names = ['Products', 'Clothes', 'Shirts', 'Linen', 'Summer', 'Blue, size M'];
      for (final around in [_computer, const Around(density: MonoDensity.touch)]) {
        await tester.pumpMono(path(names, width: 320), around: around);
        expect(tester.getSize(find.byType(MonoBreadcrumb)).width, closeTo(320, 0.01));
        for (final name in names) {
          expect(tester.getSize(find.text(name)).width, lessThanOrEqualTo(shown(tester, name) + 0.01), reason: name);
          expect(await ink(tester, name), greaterThan(0), reason: name);
        }
      }
    });

    testWidgets('with no space for a letter and an ellipsis, a name shows only full letters', (tester) async {
      const arabic = '\u0627\u0644\u0637\u0644\u0628\u0627\u062a \u0648\u0627\u0644\u062a\u0633\u0644\u064a\u0645';
      final names = [
        'Wide areas with a name',
        arabic,
        for (var level = 1; level < 6; level++) 'List $level',
        'The page',
      ];
      for (final direction in TextDirection.values) {
        await tester.pumpMono(
          path(names, width: 320),
          around: Around(size: const Size(1200, 800), density: MonoDensity.pointer, direction: direction),
        );
        expect(tester.getSize(find.byType(MonoBreadcrumb)).width, lessThanOrEqualTo(320 + 0.01));
        var cuts = 0;
        for (final name in names) {
          expect(await ink(tester, name), greaterThan(0), reason: '$name, ${direction.name}');
          final letters = text(tester, name), space = shown(tester, name);
          if (letters.size.width <= space + 0.01) continue;
          cuts++;
          RenderObject cut = letters;
          while (cut.describeApproximatePaintClip(letters) == null) {
            cut = cut.parent!;
          }
          final clip = cut.describeApproximatePaintClip(letters)!;
          final edges = [
            for (var end = 1; end <= name.length; end++)
              letters
                  .getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: end))
                  .fold(0.0, (width, box) => width + box.right - box.left),
          ];
          expect(clip.width, lessThanOrEqualTo(space + 0.01));
          expect(
            edges.any((edge) => (edge - clip.width).abs() < 0.5) || clip.width > space - 0.5,
            isTrue,
            reason: name,
          );
          expect(name == arabic ? clip.right : clip.left, closeTo(name == arabic ? space : 0, 0.01));
        }
        expect(cuts, greaterThan(0));
      }
    });

    testWidgets('breadcrumb/target: six levels in 320 px keep the target, and the slashes get less space', (
      tester,
    ) async {
      final names = [for (var level = 1; level <= 6; level++) 'Folder number $level'];
      for (final (density, least) in [(MonoDensity.touch, 44.0), (MonoDensity.pointer, 24.0)]) {
        await tester.pumpMono(path(names, width: 320), around: Around(density: density));
        for (final name in names.take(5)) {
          expect(tester.getSize(level(name)).width, greaterThanOrEqualTo(least - 0.01), reason: name);
          expect(await ink(tester, name), greaterThan(0), reason: name);
        }
        expect(shown(tester, names.last), greaterThanOrEqualTo(32 - 0.01));
        expect(tester.getSize(find.byType(MonoBreadcrumb)).width, closeTo(320, 0.01));
      }
      await tester.pumpMono(path(names, width: 320));
      for (final name in names) {
        expect(tester.getSize(find.text(name)).width, lessThanOrEqualTo(shown(tester, name)), reason: 'The ellipsis');
      }
      expect(tester.getSize(find.text('/').first).width, inExclusiveRange(4, 20));
    });

    testWidgets('a path of each length stays in the breadcrumb, and it shows the page', (tester) async {
      for (final direction in TextDirection.values) {
        for (final count in [7, 8, 12, 20, 40, 90]) {
          final names = [for (var level = 1; level < count; level++) 'Folder $level', 'Order 1047'];
          await tester.pumpMono(path(names, width: 320), around: Around(direction: direction));
          expect(tester.takeException(), isNull);
          final area = tester.getRect(find.byType(MonoBreadcrumb)).inflate(0.01);
          expect(area.width, lessThanOrEqualTo(320 + 0.02));
          final slashes = [
            for (final slash in find.text('/').evaluate()) tester.getRect(find.byElementPredicate((e) => e == slash)),
          ];
          for (final slash in slashes) {
            expect(area.expandToInclude(slash), area, reason: '$count levels');
            expect(slash.width, closeTo(slashes.first.width, 0.01));
          }
          expect(await ink(tester, 'Order 1047'), greaterThan(0), reason: '$count levels');
          expect(shown(tester, 'Order 1047'), greaterThanOrEqualTo(32 - 0.01));
          final page = tester.getRect(box('Order 1047'));
          expect(area.expandToInclude(page), area, reason: 'The page with $count levels');
        }
      }
      // The names in full for a screen reader.
      expect(tester.spoken(), containsAll(<String>['Folder 1', 'Folder 89', 'Order 1047, Current page']));
    });
  });

  testWidgets('breadcrumb/focus breadcrumb/hover breadcrumb/style: a level that opens nothing is a text', (
    tester,
  ) async {
    Widget show({required bool opens}) => MonoBreadcrumb(
      items: [
        MonoBreadcrumbItem(label: 'Sales', icon: store, onPressed: opens ? () {} : null),
        MonoBreadcrumbItem(label: 'Orders', onPressed: () {}),
        const MonoBreadcrumbItem(label: 'Order 1047'),
      ],
    );
    await tester.pumpMono(show(opens: false), around: _computer);
    final mono = tester.monoAt(find.byType(MonoBreadcrumb));
    expect(level('Sales'), findsNothing);
    expect(text(tester, 'Sales').text.style!.color, mono.color.fgMuted);
    expect(tester.spoken(), ['Breadcrumb', 'Sales', 'Orders', 'Order 1047, Current page']);
    final data = tester.semanticsOf(find.text('Sales'));
    expect((data.flagsCollection.isLink, data.flagsCollection.isButton), (false, false));
    expect(data.flagsCollection.isEnabled, ui.Tristate.none);
    await tester.hover(find.text('Sales'));
    await tester.pumpAndSettle();
    expect(find.ancestor(of: find.text('Sales'), matching: find.byType(DecoratedBox)), findsNothing);
    expect(text(tester, 'Sales').text.style!.color, mono.color.fgMuted);
    await tester.tab();
    expect(tester.widget<FocusRing>(ringOf('Orders').first).show, isTrue, reason: 'The text is no Tab stop');
    // The level gets its action later, and it goes away while the level has the focus.
    await tester.pumpMono(show(opens: true), around: _computer);
    await tester.tab(back: true);
    expect(tester.widget<FocusRing>(ringOf('Sales').first).show, isTrue);
    await tester.pumpMono(show(opens: false), around: _computer);
    expect(tester.widget<FocusRing>(ringOf('Order 1047').first).show, isTrue);
  });

  group('breadcrumb/focus:', () {
    testWidgets('a level with the focus gets its name later', (tester) async {
      await tester.pumpMono(path(['Sales', 'Loading', 'Page']));
      await tester.tab(times: 2);
      await tester.pumpMono(path(['Sales', 'Orders', 'Page']));
      expect(tester.widget<FocusRing>(ringOf('Orders').first).show, isTrue);
    });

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

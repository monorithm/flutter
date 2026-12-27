import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/pressable.dart';

import '../../common/common_tests.dart';
import 'sheet_tester.dart';

/// A tablet in portrait: the sheet is a bottom sheet, and a popover in it is next to its trigger.
const Around tablet = Around(size: Size(834, 1112));

/// A popover with the button "Share". [onShare] gets the context of the trigger.
Widget popover({String name = 'More', void Function(BuildContext page)? onShare}) => Builder(
  builder: (page) => MonoPopover(
    title: 'Share the list',
    contentBuilder: (context, close) => button('Share', (_) => onShare?.call(page)),
    builder: (context, controller) => button(name, (_) => controller.open()),
  ),
);

/// Opens a sheet with [child], and then the popover in it.
Future<List<String?>> openPopover(WidgetTester tester, Widget child, {required Around around}) async {
  final results = <String?>[];
  await tester.openSheet(
    SheetOpener(
      onResult: results.add,
      child: Column(children: [child, const Rows()]),
    ),
    around: around,
  );
  await tester.tap(find.text('More'));
  await tester.pumpAndSettle();
  expect(find.text('Share'), findsOneWidget);
  return results;
}

/// Opens a menu with three items on a phone. The result is the list of the selected items.
Future<List<String>> openMenu(WidgetTester tester) async {
  final selected = <String>[];
  await tester.pumpMono(
    MonoMenu(
      label: 'Sort',
      items: [
        for (final name in const ['Date', 'Total', 'Name'])
          MonoMenuItem(label: name, onSelected: () => selected.add(name)),
      ],
      builder: (context, controller) => button('Open', (_) => controller.toggle()),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  return selected;
}

/// The place of the row of a menu.
Rect rowOf(WidgetTester tester, String name) =>
    tester.getRect(find.ancestor(of: find.text(name), matching: find.byType(Pressable)));

/// The top edge of the sheet of a phone.
double topOf(WidgetTester tester) => Windows.phone.height - tester.sheetX;

void main() {
  group('bottom-sheet/targets: the handle of a sheet with no header', () {
    testWidgets('covers no part of the first item of a menu', (tester) async {
      final selected = await openMenu(tester);
      final row = rowOf(tester, 'Date');
      await tester.tapAt(Offset(row.center.dx, row.top + 1));
      await tester.pumpAndSettle();
      expect(selected, ['Date']);
    });

    testWidgets('has a target of 44 px that ends above the first item, and its bar stays at its place', (tester) async {
      await openMenu(tester);
      final top = topOf(tester);
      Rect box(double width, double height) => tester.getRect(
        find.byWidgetPredicate((part) => part is SizedBox && part.width == width && part.height == height),
      );
      expect(box(36, 4), Rect.fromLTWH(195 - 18, top + 8, 36, 4));
      // The focus ring of the first item needs 4 px.
      expect(rowOf(tester, 'Date').top, top + 8 + 4 + 8);
      expect(box(80, 44).bottom, lessThanOrEqualTo(top + 16));
    });

    testWidgets('moves the sheet, and a press above the sheet closes it', (tester) async {
      final selected = await openMenu(tester);
      final top = topOf(tester);
      final finger = await tester.dragBy(Offset(195, top - 20), [10, 20], ends: false);
      expect(topOf(tester), greaterThan(top));
      await finger.up();
      await tester.pumpAndSettle();
      expect(topOf(tester), top);
      await tester.tapAt(Offset(195, top - 20));
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(selected, isEmpty);
    });
  });

  testWidgets('bottom-sheet/targets: a press directly above the bar closes a sheet with one snap point', (
    tester,
  ) async {
    await tester.openSheet(const SheetOpener(child: Rows(count: 2)));
    await tester.tapAt(Offset(195, topOf(tester) - 6));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
  });

  testWidgets('bottom-sheet/targets: a press directly above the bar expands a sheet with two snap points', (
    tester,
  ) async {
    await tester.openSheet(const SheetOpener(child: Rows()));
    await tester.tapAt(Offset(195, topOf(tester) - 6));
    await tester.pumpAndSettle();
    expect(tester.sheetX, full);
  });

  for (final (name, Future<Object?> Function(WidgetTester tester) act) in [
    ('a press on the scrim', (WidgetTester tester) => tester.tapAt(const Offset(20, 20))),
    ('a drag on the header', (WidgetTester tester) => tester.dragBy(tester.getCenter(handle), [20, 100, 300, 100])),
    ('a drag on the content', (WidgetTester tester) => tester.dragBy(const Offset(700, 900), [40, 100, 300])),
    ('Back', (WidgetTester tester) => tester.systemBack()),
    ('Escape', (WidgetTester tester) => tester.sendKeyEvent(LogicalKeyboardKey.escape)),
  ]) {
    testWidgets('bottom-sheet/close-ways: $name closes the popover in the sheet first, and then the sheet', (
      tester,
    ) async {
      await openPopover(tester, popover(), around: tablet);
      final rest = tester.sheetX;
      await act(tester);
      await tester.pumpAndSettle();
      expect(find.text('Share'), findsNothing);
      expect(sheet, findsOneWidget);
      expect(tester.sheetX, rest);
      await act(tester);
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
    });
  }

  for (final place in ['the page', 'the sheet']) {
    testWidgets('bottom-sheet/close-ways: a screen reader closes a side sheet while a popover of $place is open', (
      tester,
    ) async {
      final isInSheet = place == 'the sheet';
      await tester.openSheet(
        Column(
          children: [
            SheetOpener(child: isInSheet ? popover() : const Rows()),
            if (!isInSheet) popover(),
          ],
        ),
        around: pointer,
      );
      await tester.click(find.text('More'));
      await tester.pumpAndSettle();
      expect(find.text('Share'), findsOneWidget);
      tester.semantics.tap(find.semantics.byLabel('Close'));
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(find.text('Share'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('bottom-sheet/scroll-at-full: a drag up closes the popover in the sheet, and the sheet goes to Full', (
    tester,
  ) async {
    await openPopover(tester, popover(), around: tablet);
    await tester.dragBy(const Offset(700, 900), [-40, -200, -200]);
    await tester.pumpAndSettle();
    expect(find.text('Share'), findsNothing);
    expect(tester.engine.isFull, isTrue);
  });

  for (final (name, around) in [('a bottom sheet', tablet), ('a side sheet', pointer)]) {
    testWidgets('bottom-sheet/close-ways: an action in a popover closes $name with a result', (tester) async {
      final results = await openPopover(
        tester,
        popover(onShare: (page) => Navigator.pop(page, 'shared')),
        around: around,
      );
      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();
      expect(results, ['shared']);
      expect(sheet, findsNothing);
      expect(find.text('Share'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('bottom-sheet/desktop: Escape closes the popover in a side sheet, and then the sheet', (tester) async {
    await openPopover(tester, popover(), around: pointer);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Share'), findsNothing);
    expect(sheet, findsOneWidget);
    expect(focus(), 'More');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
  });

  testWidgets('bottom-sheet/desktop: with a popover of the page open, one press closes the side sheet', (tester) async {
    await tester.openSheet(Column(children: [const SheetOpener(), popover()]), around: pointer);
    await tester.click(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.text('Share'), findsOneWidget);
    await tester.click(close.first);
    await tester.pumpAndSettle();
    expect(find.text('Share'), findsNothing);
    expect(sheet, findsNothing);
  });

  testWidgets('bottom-sheet/desktop: a side sheet opens above a popover of the page, and Tab goes to the page', (
    tester,
  ) async {
    late BuildContext page;
    final controller = MonoOverlayController();
    addTearDown(controller.dispose);
    await tester.pumpMono(
      Builder(
        builder: (context) {
          page = context;
          return MonoPopover(
            title: 'Share the list',
            controller: controller,
            contentBuilder: (context, close) => button('Share'),
            builder: (context, controller) => button('More', (_) => controller.open()),
          );
        },
      ),
      around: pointer,
    );
    controller.open();
    await tester.pumpAndSettle();
    unawaited(showMonoSheet<void>(context: page, title: 'File', builder: (_) => button('Yes')));
    await tester.pumpAndSettle();
    focusIn(tester, find.widgetWithText(MonoButton, 'Yes'));
    await tester.pump();
    await tester.tab();
    expect(focus(), 'More');
  });
}

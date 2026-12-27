import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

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

void main() {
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

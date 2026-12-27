import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/common_tests.dart';
import '../../common/mac_text_input.dart';
import 'sheet_tester.dart';

const mac = TargetPlatformVariant({TargetPlatform.macOS});

Widget field(String label) => SizedBox(width: 300, child: MonoTextField(label: label));

/// A page with a text field at its two edges, and a side sheet that ends with a text field.
Widget page() => Column(
  children: [
    field('Search'),
    SheetOpener(child: Column(children: [field('Name'), field('City')])),
    field('Note'),
  ],
);

const way = ['Close', 'Name', 'City', 'Search', 'Open', 'Note'];

void main() {
  Future<void> focusOn(WidgetTester tester, String label) async {
    await tester.click(find.descendant(of: find.bySemanticsLabel(label), matching: find.byType(EditableText)).first);
    await tester.pumpAndSettle();
    expect(focusedName, label);
  }

  Future<void> escape(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'bottom-sheet/side-sheet, bottom-sheet/keyboard: Tab goes through the text fields of the sheet, then of the page',
    (tester) async {
      await tester.openSheet(page(), around: pointer);
      expect(await tester.wayOfTab(), way);
      expect(await tester.wayOfTab(back: true), ['Note', 'Open', 'Search', 'City', 'Name', 'Close']);
    },
    variant: TargetPlatformVariant.all(),
  );

  testWidgets('bottom-sheet/side-sheet: an input method of macOS that sends the step with no key goes the same way', (
    tester,
  ) async {
    await tester.openSheet(page(), around: pointer);
    expect(await tester.wayOfTab(byCommand: true), way);
    expect(await tester.wayOfTab(back: true, byCommand: true), ['Note', 'Open', 'Search', 'City', 'Name', 'Close']);
    await tester.systemBack();
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
    expect(await tester.wayOfTab(byCommand: true), hasLength(3), reason: 'The page has its own loop again');
  }, variant: mac);

  testWidgets(
    'bottom-sheet/keyboard: in a bottom sheet, each step of Tab goes to the next text field or to the one before',
    (tester) async {
      await tester.openSheet(page());
      const way = ['Close', 'Name', 'City'];
      for (final byCommand in [false, true]) {
        expect(await tester.wayOfTab(byCommand: byCommand), containsAllInOrder(way));
        expect(await tester.wayOfTab(back: true, byCommand: byCommand), containsAllInOrder(way.reversed));
      }
    },
    variant: mac,
  );

  testWidgets('bottom-sheet/side-sheet: an input method that composes a word gets Tab, also in the last text field', (
    tester,
  ) async {
    await tester.openSheet(page(), around: pointer);
    for (final label in ['City', 'Note']) {
      await focusOn(tester, label);
      tester.compose();
      await tester.pump();
      expect(await KeyEventSimulator.simulateKeyDownEvent(LogicalKeyboardKey.tab), isFalse, reason: label);
      await KeyEventSimulator.simulateKeyUpEvent(LogicalKeyboardKey.tab);
      expect(focusedName, label);
    }
  }, variant: mac);

  testWidgets('bottom-sheet/desktop: Escape in a text field of the page closes the side sheet', (tester) async {
    await tester.openSheet(page(), around: pointer);
    await focusOn(tester, 'Search');
    await escape(tester);
    expect(sheet, findsNothing);
    expect(focusedName, 'Search', reason: 'The user stays in the page');
  }, variant: TargetPlatformVariant.all());

  testWidgets(
    'bottom-sheet/desktop: an input method that composes a word of the page gets Escape, and the sheet stays open',
    (tester) async {
      await tester.openSheet(page(), around: pointer);
      await focusOn(tester, 'Search');
      tester.compose();
      await tester.pump();
      await escape(tester);
      expect(sheet, findsOneWidget);
    },
    variant: TargetPlatformVariant.desktop(),
  );

  testWidgets('bottom-sheet/desktop: an open list in the page gets Escape first, and then the sheet', (tester) async {
    await tester.openSheet(
      const Column(
        children: [
          SizedBox(
            width: 300,
            child: MonoCombobox<int>(
              label: 'City',
              options: [
                MonoComboboxOption(value: 1, label: 'Accra'),
                MonoComboboxOption(value: 2, label: 'Tema'),
              ],
            ),
          ),
          SheetOpener(),
        ],
      ),
      around: pointer,
    );
    await tester.click(find.byType(EditableText));
    await tester.pumpAndSettle();
    expect(find.text('Tema'), findsOneWidget);
    await escape(tester);
    expect(find.text('Tema'), findsNothing);
    expect(sheet, findsOneWidget);
    await escape(tester);
    expect(sheet, findsNothing);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('bottom-sheet/side-sheet: Tab from an open list at the end of the page goes to the sheet', (
    tester,
  ) async {
    await tester.openSheet(
      const Column(
        children: [
          SheetOpener(),
          SizedBox(
            width: 300,
            child: MonoCombobox<int>(
              label: 'City',
              options: [MonoComboboxOption(value: 1, label: 'Accra')],
            ),
          ),
        ],
      ),
      around: pointer,
    );
    await tester.click(find.byType(EditableText));
    await tester.pumpAndSettle();
    expect(find.text('Accra'), findsOneWidget);
    await tester.step();
    expect((find.text('Accra').evaluate().length, focusedName), (0, 'Close'));
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('bottom-sheet/desktop: the menu of a text in the page gets Escape first, and then the sheet', (
    tester,
  ) async {
    await tester.openSheet(page(), around: pointer);
    await focusOn(tester, 'Search');
    await tester.enterText(find.byType(EditableText).first, 'Shoes');
    await tester.pumpAndSettle();
    await tester.tapAt(
      tester.getRect(find.text('Shoes')).centerLeft + const Offset(8, 0),
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    // On macOS, the press selects the word.
    final item = find.text(defaultTargetPlatform == TargetPlatform.macOS ? 'Copy' : 'Select all');
    expect(item, findsOneWidget);
    await escape(tester);
    expect(item, findsNothing);
    expect(sheet, findsOneWidget);
    await escape(tester);
    expect(sheet, findsNothing);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('bottom-sheet/desktop: an Escape that the user holds closes only the popover of the page', (
    tester,
  ) async {
    await tester.openSheet(
      Column(
        children: [
          const SheetOpener(),
          MonoPopover(
            title: 'Filter',
            contentBuilder: (context, close) => field('Name'),
            builder: (context, controller) => MonoButton(onPressed: controller.toggle, child: const Text('Filter')),
          ),
        ],
      ),
      around: pointer,
    );
    await tester.click(find.text('Filter'));
    await tester.pumpAndSettle();
    expect(focusedName, 'Name');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
    expect(find.byType(EditableText), findsNothing);
    expect(sheet, findsOneWidget);
    await escape(tester);
    expect(sheet, findsNothing);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('bottom-sheet/desktop: a text field in a page of an app shell has the same keys', (tester) async {
    await tester.pumpMono(
      MonoAppShell(
        label: 'Shop',
        currentIndex: 0,
        onSelected: (_) {},
        groups: const [
          MonoDestinationGroup(
            label: 'Sell',
            destinations: [MonoDestination(label: 'Overview', icon: MonoIcon(MonoIcons.chart))],
          ),
        ],
        builder: (context, index) => Navigator(onGenerateRoute: (_) => MonoPageRoute<void>(builder: (_) => page())),
      ),
      around: pointer,
      alignment: null,
    );
    await tester.click(find.text('Open'));
    await tester.pumpAndSettle();
    expect(await tester.wayOfTab(), containsAllInOrder(way));
    await focusOn(tester, 'Search');
    await escape(tester);
    expect(sheet, findsNothing);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('bottom-sheet/desktop: Tab goes the same way when the page has a route of a different package', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpMono(const SizedBox(), around: pointer, navigatorKey: navigator);
    navigator.currentState!.push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => page()));
    await tester.pumpAndSettle();
    await tester.click(find.text('Open'));
    await tester.pumpAndSettle();
    expect(await tester.wayOfTab(), way);
    expect(await tester.wayOfTab(back: true), ['Note', 'Open', 'Search', 'City', 'Name', 'Close']);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets(
    'bottom-sheet/side-sheet: the pages of a navigator in the sheet have its width, and Tab goes out of them',
    (tester) async {
      final steps = Column(children: [field('Name'), field('City')]);
      await tester.openSheet(
        SheetOpener(
          child: SizedBox(
            height: 300,
            child: Navigator(onGenerateRoute: (_) => MonoPageRoute<void>(builder: (_) => steps)),
          ),
        ),
        around: pointer,
      );
      expect(tester.getSize(find.byType(MonoTextField).first).width, 300);
      await focusOn(tester, 'Name');
      expect(await tester.wayOfTab(), ['City', 'Open', 'Close', 'Name']);
      await escape(tester);
      expect(sheet, findsNothing);
    },
    variant: TargetPlatformVariant.desktop(),
  );

  testWidgets('bottom-sheet/close-ways: with no side sheet, Escape in a text field closes the surface around it', (
    tester,
  ) async {
    await tester.openSheet(SheetOpener(child: MonoSideSheetSpace(child: field('Name'))));
    await focusOn(tester, 'Name');
    await escape(tester);
    expect(sheet, findsNothing);
  }, variant: TargetPlatformVariant.desktop());
}

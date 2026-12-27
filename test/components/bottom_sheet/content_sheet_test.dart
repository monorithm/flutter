import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/anchored_surface.dart';
import 'package:monorithm_ui/src/base/text_entry.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/bottom_sheet.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_header.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_route.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';

import '../../common/common_tests.dart';
import 'sheet_tester.dart';

/// A sheet of 200 px with the handle and the space around the content, for a menu.
Widget _menu({double height = 164, VoidCallback? onItem, bool canPop = true, List<String>? log}) => Builder(
  builder: (context) => MonoButton(
    onPressed: () => showContentSheet<String>(
      context: context,
      source: 'menu',
      label: 'Actions',
      builder: (context) => SheetParts(
        content: PopScope(
          canPop: canPop,
          onPopInvokedWithResult: (didPop, _) => log?.add('pop $didPop'),
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: GestureDetector(onTap: onItem, child: const Text('Item')),
          ),
        ),
      ),
    ),
    child: const Text('Open'),
  ),
);

class _Field extends StatefulWidget {
  const _Field(this.node);

  final FocusNode node;

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  final TextEditingController _text = TextEditingController(text: 'Sample shop');

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextEntry(controller: _text, focusNode: widget.node);
}

void main() {
  testWidgets('content sheet: comes up to the height of its content, and Back closes it', (tester) async {
    final moments = await tester.pumpMono(_menu());
    await tester.tap(find.text('Open'));
    await tester.pump();
    expect(moments.last, moment(MonoMoment.open, 'menu'));
    expect(tester.sheetX, 0);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.sheetX, inExclusiveRange(1, 199));
    await tester.pumpAndSettle();
    expect(tester.sheetX, 200);
    expect(tester.scrim, 1);
    await tester.systemBack();
    expect(moments.last, moment(MonoMoment.close, 'menu'));
    await tester.pump(const Duration(milliseconds: 199));
    expect(find.text('Item'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pump();
    expect(find.text('Item'), findsNothing);
  });

  testWidgets('content sheet: a drag down on the content follows the finger and closes it', (tester) async {
    final moments = await tester.pumpMono(_menu());
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    moments.clear();
    final finger = await tester.startGesture(tester.getCenter(find.text('Item')));
    await finger.moveBy(const Offset(0, 8));
    expect(tester.sheetX, 200);
    await finger.moveBy(const Offset(0, 30));
    expect(tester.sheetX, 170);
    await finger.moveBy(const Offset(0, 30));
    expect(tester.sheetX, 140);
    expect(tester.scrim, closeTo(0.7, 0.001));
    await tester.pump(const Duration(milliseconds: 50));
    await finger.up();
    expect(moments.map((event) => event.toString()), ['menu dragStart', 'menu threshold on', 'menu close']);
    await tester.pumpAndSettle();
    expect(find.text('Item'), findsNothing);
    expect(moments, hasLength(3));
  });

  testWidgets('content sheet: a short drag goes back, and a drag on an item does not press it', (tester) async {
    var presses = 0;
    final moments = await tester.pumpMono(_menu(onItem: () => presses++));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    moments.clear();
    final finger = await tester.startGesture(tester.getCenter(find.text('Item')));
    await finger.moveBy(const Offset(0, 28));
    await tester.pump(const Duration(milliseconds: 50));
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.sheetX, 200);
    expect(presses, 0);
    expect(moments.map((event) => event.moment), [MonoMoment.dragStart, MonoMoment.snap]);
    await tester.tap(find.text('Item'));
    expect(presses, 1);
  });

  testWidgets('content sheet: the app can refuse a close, and the next close operates', (tester) async {
    final log = <String>[];
    final moments = await tester.pumpMono(_menu(canPop: false, log: log));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    for (var i = 1; i < 3; i++) {
      moments.clear();
      await tester.fling(find.text('Item'), const Offset(0, 120), 1500);
      await tester.pumpAndSettle();
      expect(tester.sheetX, 200);
      expect(log, List.filled(i, 'pop false'));
      expect(moments.map((event) => event.moment), isNot(contains(MonoMoment.close)));
    }
  });

  testWidgets('content sheet: with dismissible false, only the app closes it', (tester) async {
    final log = <String>[];
    late BuildContext inside;
    await tester.pumpMono(
      Builder(
        builder: (context) => MonoButton(
          onPressed: () => showContentSheet<void>(
            context: context,
            source: 'dialog',
            label: 'Question',
            dismissible: false,
            builder: (context) => SheetParts(
              content: PopScope(
                onPopInvokedWithResult: (didPop, _) => log.add('pop $didPop'),
                child: Builder(
                  builder: (context) {
                    inside = context;
                    return const SizedBox(height: 200, child: Text('Question'));
                  },
                ),
              ),
            ),
          ),
          child: const Text('Open'),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.systemBack();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.tapAt(const Offset(195, 60));
    await tester.fling(find.text('Question'), const Offset(0, 120), 1500);
    await tester.pumpAndSettle();
    expect(find.text('Question'), findsOneWidget);
    expect(tester.sheetX, 212 + spaceAbove + spaceBelow);
    expect(log, ['pop false'], reason: 'Back tells the app that the user wants to close');
    // An own step of the content still goes back.
    var steps = 1;
    ModalRoute.of(inside)!.addLocalHistoryEntry(LocalHistoryEntry(onRemove: () => steps--));
    await tester.systemBack();
    await tester.pumpAndSettle();
    expect(steps, 0);
    expect(find.text('Question'), findsOneWidget);
    Navigator.pop(inside);
    await tester.pumpAndSettle();
    expect(find.text('Question'), findsNothing);
  });

  testWidgets('content sheet: a content that is higher than the screen scrolls to its top first', (tester) async {
    await tester.pumpMono(_menu(height: 2000));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(tester.sheetX, 844 - 16);
    final top = tester.getTopLeft(find.text('Item')).dy;
    await tester.dragBy(const Offset(200, 600), [-8, -100]);
    expect(tester.sheetX, 844 - 16);
    expect(tester.getTopLeft(find.text('Item')).dy, top - 100);
    await tester.dragBy(const Offset(200, 300), [8, 60, 60], ends: false);
    expect(tester.getTopLeft(find.text('Item')).dy, top + 20);
    expect(tester.sheetX, 844 - 16 - 20);
  });

  testWidgets('content sheet: a drag on the actions closes it, but not on a field, and a press on an action operates', (
    tester,
  ) async {
    var presses = 0;
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpMono(
      Builder(
        builder: (context) => MonoButton(
          onPressed: () => showContentSheet<void>(
            context: context,
            source: 'dialog',
            label: 'Question',
            builder: (context) => SheetParts(
              content: const Text('Question'),
              footer: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Field(node),
                  MonoButton(block: true, onPressed: () => presses++, child: const Text('Send')),
                ],
              ),
            ),
          ),
          child: const Text('Open'),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final height = tester.sheetX;
    await tester.fling(find.byType(EditableText), const Offset(0, 100), 1500);
    await tester.pumpAndSettle();
    expect(tester.sheetX, height);
    await tester.tap(find.text('Send'));
    expect(presses, 1);
    final finger = await tester.dragBy(tester.getCenter(find.text('Send')), [8, 20], ends: false);
    expect(tester.sheetX, height - 20);
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.sheetX, height);
    await tester.fling(find.text('Send'), const Offset(0, 100), 1500);
    await tester.pumpAndSettle();
    expect(find.text('Question'), findsNothing);
    expect(presses, 1);
  });

  testWidgets('content sheet: a held Escape key closes only the sheet on top', (tester) async {
    await tester.pumpMono(
      SheetOpener(
        child: SheetOpener(label: 'Second', title: 'Second', child: _menu()),
      ),
    );
    for (final name in ['Open', 'Second', 'Open']) {
      await tester.tap(find.text(name).last);
      await tester.pumpAndSettle();
    }
    expect(sheet, findsNWidgets(3));
    for (var left = 2; left >= 0; left--) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(sheet, findsNWidgets(left));
    }
  });

  testWidgets('content sheet: a screen reader reads its role, and its gesture to close operates', (tester) async {
    for (final (role, dismissible) in [(SemanticsRole.dialog, true), (SemanticsRole.alertDialog, false)]) {
      await tester.pumpMono(
        Builder(
          builder: (context) => MonoButton(
            onPressed: () => showContentSheet<void>(
              context: context,
              source: 'dialog',
              label: 'Question',
              role: role,
              dismissible: dismissible,
              builder: (context) => const SheetParts(content: Text('Text')),
            ),
            child: const Text('Open'),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final node = tester.semantics.find(find.bySemanticsLabel('Question'));
      expect(node.role, role);
      expect(node.getSemanticsData().hasAction(SemanticsAction.dismiss), dismissible);
      if (dismissible) node.owner!.performAction(node.id, SemanticsAction.dismiss);
      await tester.pumpAndSettle();
      expect(find.text('Text'), dismissible ? findsNothing : findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  group('on a foldable', () {
    // Two parts of 350 px, with 20 px between them.
    const fold = Rect.fromLTRB(350, 0, 370, 800);

    Future<void> pump(
      WidgetTester tester,
      Widget child, {
      Alignment? at,
      TextDirection direction = TextDirection.ltr,
    }) async {
      final around = Around(size: const Size(720, 800), direction: direction);
      await tester.pumpWidget(const SizedBox());
      tester.view.displayFeatures = [
        const DisplayFeature(
          bounds: fold,
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.postureHalfOpened,
        ),
      ];
      addTearDown(tester.view.resetDisplayFeatures);
      await tester.pumpMono(child, around: around, alignment: at);
    }

    double leftOf(WidgetTester tester) => tester.getTopLeft(find.byType(SheetHeader)).dx;
    double widthOf(WidgetTester tester) => tester.getSize(find.byType(SheetHeader)).width;

    testWidgets('the sheet stays on the side of the button that opened it', (tester) async {
      for (final (alignment, left) in [(Alignment.topLeft, 0.0), (Alignment.topRight, 370.0)]) {
        await pump(tester, const SheetOpener(footer: SizedBox(height: 44)), at: alignment);
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(leftOf(tester), left);
        expect(widthOf(tester), 350);
        // A drag operates there, and a press on the other side closes the sheet.
        await tester.dragBy(Offset(left + 100, 600), [-8, -300]);
        await tester.pumpAndSettle();
        expect(tester.sheetX, 784);
        await tester.tapAt(Offset(left == 0 ? 600 : 100, 600));
        await tester.pumpAndSettle();
        expect(sheet, findsNothing);
      }
    });

    testWidgets('a control that has the context of the page also keeps the sheet on its side', (tester) async {
      await pump(
        tester,
        Builder(
          builder: (context) => Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final name in ['Start', 'End'])
                MonoButton(
                  onPressed: () => showMonoSheet<void>(context: context, title: 'Sheet', builder: (_) => const Rows()),
                  child: Text(name),
                ),
            ],
          ),
        ),
      );
      for (final (name, left) in [('Start', 0.0), ('End', 370.0)]) {
        focusIn(tester, find.widgetWithText(MonoButton, name));
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(leftOf(tester), left);
        await tester.systemBack();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('a persistent sheet is on the end side, also next to a rail', (tester) async {
      const results = MonoPersistentSheet(title: 'Results', content: Rows(), child: SizedBox.expand());
      await pump(tester, results);
      expect((leftOf(tester), widthOf(tester)), (370, 350));
      await pump(tester, results, direction: TextDirection.rtl);
      expect((leftOf(tester), widthOf(tester)), (0, 350));
      await pump(
        tester,
        const Row(
          children: [
            SizedBox(width: 100),
            Expanded(child: results),
          ],
        ),
      );
      await tester.pump();
      expect((leftOf(tester), widthOf(tester)), (370, 350));
    });
  });

  testWidgets('content sheet: a touch stops the exit of a drag, and the sheet can stay', (tester) async {
    final moments = await tester.pumpMono(_menu());
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.dragBy(tester.getCenter(find.text('Item')), [8, 60], pause: true);
    expect(moments.last.moment, MonoMoment.close);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    final x = tester.sheetX;
    expect(x, inExclusiveRange(1, 140));
    final finger = await tester.startGesture(Offset(200, 844 - x + 20));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.sheetX, x);
    await finger.moveBy(const Offset(0, -8));
    await finger.moveBy(const Offset(0, -80));
    await tester.pump(const Duration(milliseconds: 50));
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.sheetX, 200);
    moments.clear();
    await tester.systemBack();
    expect(moments.single.moment, MonoMoment.close);
  });

  testWidgets('content sheet: reduced motion fades', (tester) async {
    await tester.pumpMono(_menu(), around: const Around(reducedMotion: true));
    await tester.tap(find.text('Open'));
    await tester.pump();
    expect(tester.sheetX, 200);
    expect(tester.sheetOpacity, 0);
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.sheetOpacity, inExclusiveRange(0, 1));
    expect(tester.sheetX, 200);
    await tester.pumpAndSettle();
    expect(tester.sheetOpacity, 1);
    await tester.systemBack();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.sheetX, 200);
    expect(tester.sheetOpacity, inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(find.text('Item'), findsNothing);
  });

  testWidgets('content sheet: goes up by the height of the keyboard one time', (tester) async {
    await tester.pumpMono(_menu());
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(tester.sheetX, 200);
    await tester.pumpMono(_menu(), around: const Around(keyboard: 300));
    expect(tester.sheetX, 500);
    await tester.pumpMono(_menu());
    expect(tester.sheetX, 200);
  });

  testWidgets('content sheet: the title and the actions stay, and a field goes to the middle', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    Widget page() => Builder(
      builder: (context) => MonoButton(
        onPressed: () => showContentSheet<void>(
          context: context,
          source: 'dialog',
          label: 'Edit the product',
          builder: (context) => SheetParts(
            header: SheetHeader(title: 'Edit the product', onClose: () => Navigator.maybePop(context)),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 1; i < 12; i++) SizedBox(height: 56, child: i == 9 ? _Field(node) : Text('Field $i')),
              ],
            ),
            footer: MonoButton(block: true, onPressed: () {}, child: const Text('Save')),
          ),
        ),
        child: const Text('Open'),
      ),
    );
    await tester.pumpMono(
      page(),
      around: const Around(padding: EdgeInsets.only(top: 47, bottom: 34)),
      builder: screen,
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.picture('sheet-dialog', of: find.byKey(screenKey));
    expect(tester.sheetX, 844 - 47 - 16);
    expect(tester.getBottomLeft(find.byType(MonoButton).last).dy, 844 - 34 - 8);
    node.requestFocus();
    await tester.pumpMono(
      page(),
      around: const Around(padding: EdgeInsets.only(top: 47, bottom: 34), keyboard: 336),
      builder: screen,
    );
    await tester.pumpAndSettle();
    await tester.picture('sheet-dialog-keyboard', of: find.byKey(screenKey));
    final title = tester.getRect(find.text('Edit the product'));
    final save = tester.getRect(find.byType(MonoButton).last);
    expect(title.top, greaterThan(47 + 16));
    expect(save.bottom, 844 - 336 - 8);
    final field = tester.getRect(find.byType(EditableText));
    final view = Rect.fromLTRB(0, tester.getRect(find.byType(SheetHeader)).bottom, 390, save.top - 8);
    expect(field.center.dy, closeTo(view.center.dy, 1));
  });

  group('controlled sheet', () {
    late MonoOverlayController controller;
    setUp(() => controller = MonoOverlayController());
    tearDown(() => controller.dispose());

    Widget page({bool dismissible = true, bool hasHeader = false, Widget? content}) => ControlledSheet(
      controller: controller,
      source: 'popover',
      label: 'Question',
      dismissible: dismissible,
      builder: (context) => SheetParts(
        header: hasHeader ? const SheetHeader(title: 'Title') : null,
        content: content ?? const SizedBox(height: 200, child: Text('Question')),
      ),
      child: const Text('Trigger'),
    );

    testWidgets('follows its controller and its parts', (tester) async {
      final log = <bool>[];
      Widget build(String text) => ControlledSheet(
        controller: controller,
        source: 'select',
        label: 'Country',
        onOpenChanged: log.add,
        builder: (context) => SheetParts(
          header: const SheetHeader(title: 'Country'),
          content: Text(text),
        ),
        child: const Text('Trigger'),
      );
      final moments = await tester.pumpMono(build('One'));
      controller.open();
      await tester.pumpAndSettle();
      expect(find.text('One'), findsOneWidget);
      await tester.pumpMono(build('Two'));
      expect(find.text('Two'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(controller.isOpen, isFalse);
      expect(find.text('Two'), findsNothing);
      controller.open();
      await tester.pumpAndSettle();
      controller.close();
      await tester.pumpAndSettle();
      expect(find.text('Two'), findsNothing);
      expect(log, [true, false, true, false]);
      expect(moments.map((event) => '$event'), isNot(isEmpty));
      controller.open();
      await tester.pumpAndSettle();
      await tester.pumpMono(const Text('Nothing'));
      expect(find.text('Two'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a change of dismissible comes to the open sheet', (tester) async {
      await tester.pumpMono(page());
      controller.open();
      await tester.pumpAndSettle();
      // For example, a dialog sends its data now.
      await tester.pumpMono(page(dismissible: false));
      await tester.tapAt(const Offset(195, 60));
      await tester.systemBack();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.fling(find.text('Question'), const Offset(0, 120), 1500);
      await tester.pumpAndSettle();
      expect(find.text('Question'), findsOneWidget);
      await tester.pumpMono(page());
      await tester.tapAt(const Offset(195, 60));
      await tester.pumpAndSettle();
      expect(find.text('Question'), findsNothing);
      expect(controller.isOpen, isFalse);
    });

    testWidgets('the controller closes a sheet with own steps of the content', (tester) async {
      var steps = 2;
      late BuildContext inside;
      await tester.pumpMono(
        page(
          content: Builder(
            builder: (context) {
              inside = context;
              return const SizedBox(height: 200, child: Text('Question'));
            },
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      for (var i = 0; i < 2; i++) {
        ModalRoute.of(inside)!.addLocalHistoryEntry(LocalHistoryEntry(onRemove: () => steps--));
      }
      controller.close();
      await tester.pumpAndSettle();
      expect(find.text('Question'), findsNothing);
      expect(steps, 0);
    });

    testWidgets('a header that goes away during a drag does not stop the sheet', (tester) async {
      await tester.pumpMono(page(hasHeader: true));
      controller.open();
      await tester.pumpAndSettle();
      final finger = await tester.dragBy(tester.getCenter(find.text('Title')), [8, 20], ends: false);
      await tester.pumpMono(page());
      await finger.up();
      await tester.pumpAndSettle();
      expect(tester.engine.isDragged, isFalse);
      expect(tester.sheetX, tester.engine.rest);
      await tester.fling(find.text('Question'), const Offset(0, 120), 1500);
      await tester.pumpAndSettle();
      expect(find.text('Question'), findsNothing);
    });
  });

  backTests(
    'content sheet',
    page: (context) => _menu(),
    open: (tester) => tester.tap(find.text('Open')),
    surface: () => find.text('Item'),
  );

  changeTests(
    'content sheet',
    page: (context) => _menu(),
    open: (tester) => tester.tap(find.text('Open')),
    content: () => find.text('Item'),
  );
}

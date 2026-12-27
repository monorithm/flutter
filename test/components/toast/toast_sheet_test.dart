import 'dart:async';
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_header.dart';
import 'package:monorithm_ui/src/components/toast/toast_stack.dart';

import '../../common/common_tests.dart';
import '../bottom_sheet/sheet_tester.dart' show Rows, SampleField, SheetTester, handle, save;
import 'toast_tester.dart';

/// The distance between a toast and a sheet, a footer, or an edge of the window.
const double _margin = 16;

/// The space of a footer above its button.
const double _inFooter = 8;

/// A phone with safe areas.
final Around _safePhone = phone.copyWith(padding: const EdgeInsets.only(top: 47, bottom: 34));

/// The surface of the toast with [title].
Rect _at(WidgetTester tester, [String title = 'Product hidden']) =>
    tester.getRect(find.descendant(of: toast(title), matching: surface));

/// The top edge of the last sheet at its snap point.
double _sheetTop(WidgetTester tester) => tester.view.physicalSize.height - tester.engine.rest;

/// Opens a dialog, and waits for its entrance when [settle] is true.
Future<void> _ask(
  WidgetTester tester, {
  ValueChanged<bool>? onAnswer,
  String description = 'You cannot undo this.',
  bool settle = true,
}) async {
  unawaited(
    showMonoDialog(
      context: pageKey.currentContext!,
      variant: MonoDialogVariant.destructive,
      title: 'Delete this product?',
      description: description,
      confirmLabel: 'Delete product',
      cancelLabel: 'Keep it',
    ).then((value) => onAnswer?.call(value)),
  );
  if (settle) await tester.pumpAndSettle();
}

/// Opens a sheet, and waits for its entrance.
Future<void> _open(
  WidgetTester tester, {
  Widget content = const Rows(),
  Widget? footer,
  bool scrolls = true,
  MonoSheetSnap snap = MonoSheetSnap.half,
}) async {
  unawaited(
    showMonoSheet<void>(
      context: pageKey.currentContext!,
      title: 'Options',
      scrolls: scrolls,
      initialSnap: snap,
      builder: (_) => content,
      footerBuilder: footer == null ? null : (_) => footer,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('the place of the toasts above a sheet, above its footer, and at the top', () {
    const room = ToastRoom(height: 800, sheet: 300, footer: 60);
    expect(room.floorFor(100), 300);
    expect(room.floorFor(500), 300);
    expect(room.floorFor(501), 299, reason: 'At the top of the window');
    expect(room.floorFor(790), 60, reason: 'Never on the footer');
    expect(room.low.floorFor(100), 60);
    expect(const ToastRoom(height: 800, footer: 60).floorFor(100), 60, reason: 'The content of the sheet scrolls');
    expect(const ToastRoom(height: 800).floorFor(100), 0);
    expect(room.isLike(const ToastRoom(height: 800.2, sheet: 299.8, footer: 60)), isTrue);
    expect(room.isLike(room.low), isFalse);
  });

  group('on a phone', () {
    testWidgets('dialog/layer: a toast covers no action of a dialog that opens, for each tone', (tester) async {
      for (final around in [phone, _safePhone]) {
        for (final tone in [MonoToastTone.info, MonoToastTone.success, MonoToastTone.warning, MonoToastTone.danger]) {
          await tester.pumpWidget(const SizedBox());
          await page(tester, around: around);
          await show(tester, tone: tone);
          expect(_at(tester).bottom, 844 - around.padding.bottom - _margin, reason: 'toast/position-phone');
          bool? answer;
          await _ask(tester, onAnswer: (value) => answer = value);
          expect(_at(tester).bottom, moreOrLessEquals(_sheetTop(tester) - _margin), reason: '$tone');
          await tester.tapAt(tester.getCenter(button('Delete product')));
          await tester.pumpAndSettle();
          expect(answer, isTrue, reason: '$tone');
        }
      }
    });

    testWidgets('dialog/layer: the close button of a danger toast and the actions of the dialog operate', (
      tester,
    ) async {
      await page(tester, around: phone);
      var retries = 0, closes = 0;
      await show(
        tester,
        tone: MonoToastTone.danger,
        title: 'Changes not saved',
        action: MonoToastAction(label: 'Retry', onPressed: () => retries++),
        onDismiss: () => closes++,
      );
      await show(tester, tone: MonoToastTone.danger, title: 'No connection', onDismiss: () => closes++);
      final answers = <bool>[];
      await _ask(tester, onAnswer: answers.add);
      await tester.tapAt(tester.getCenter(button('Delete product')));
      await tester.pumpAndSettle();
      expect(answers, [true]);
      await _ask(tester, onAnswer: answers.add);
      await tester.tapAt(tester.getCenter(button('Retry')));
      await tester.pumpAndSettle();
      expect((retries, closes), (1, 0));
      await tester.tapAt(tester.getCenter(find.descendant(of: toast('No connection'), matching: close)));
      await tester.pumpAndSettle();
      expect((retries, closes), (1, 1));
      expect(find.text('Delete this product?'), findsOneWidget, reason: 'A press on a toast does not close the dialog');
      await tester.tapAt(tester.getCenter(button('Keep it')));
      await tester.pumpAndSettle();
      expect(answers, [true, false]);
    });

    testWidgets('toast/queue-max: two toasts are above the dialog, also when the second comes after it', (
      tester,
    ) async {
      await page(tester, around: phone);
      await show(tester, title: 'Old', action: undo);
      await _ask(tester);
      expect(_at(tester, 'Old').bottom, moreOrLessEquals(_sheetTop(tester) - _margin));
      toasts().show(title: 'New', action: undo);
      await tester.pump();
      expect(
        _at(tester, 'New').bottom,
        lessThanOrEqualTo(_sheetTop(tester)),
        reason: 'A new toast comes in at its place, and not on the actions',
      );
      await tester.pumpAndSettle();
      expect(_at(tester, 'New').bottom, moreOrLessEquals(_sheetTop(tester) - _margin));
      expect(_at(tester, 'Old').bottom, moreOrLessEquals(_at(tester, 'New').top - 10));
    });

    testWidgets('a toast covers no action in the footer of a sheet', (tester) async {
      for (final around in [phone, _safePhone]) {
        await tester.pumpWidget(const SizedBox());
        await page(tester, around: around);
        await show(tester, action: undo);
        var presses = 0;
        await _open(
          tester,
          footer: MonoButton(block: true, onPressed: () => presses++, child: const Text('Add to cart')),
        );
        // The sheet shows a part of its rows, and its header and its rows stay free from the toast as much as is possible.
        final footer = tester.getRect(button('Add to cart')).top - _inFooter;
        expect(_at(tester).bottom, moreOrLessEquals(footer - _margin));
        await tester.tapAt(tester.getCenter(button('Add to cart')));
        await tester.pumpAndSettle();
        expect(presses, 1);
        // At Full, the footer stays at the same place.
        await tester.tap(handle);
        await tester.pumpAndSettle();
        expect(tester.engine.snap, MonoSheetSnap.full);
        expect(_at(tester).bottom, moreOrLessEquals(footer - _margin));
      }
    });

    testWidgets('a toast is above a sheet that shows all its content, and above the footer of one that scrolls', (
      tester,
    ) async {
      await page(tester, around: phone);
      await show(tester, action: undo);
      await _open(tester, content: const Rows(count: 3));
      expect(_at(tester).bottom, moreOrLessEquals(_sheetTop(tester) - _margin), reason: 'A short sheet');
      Navigator.of(tester.element(find.text('Row 1'))).pop();
      await tester.pumpAndSettle();
      // 10 rows are higher than Half.
      await _open(tester, content: const Rows(count: 10), footer: save);
      final footer = tester.getRect(button('Save')).top - _inFooter;
      expect(_at(tester).bottom, moreOrLessEquals(footer - _margin));
      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(tester.engine.snap, MonoSheetSnap.full);
      expect(_at(tester).bottom, moreOrLessEquals(_sheetTop(tester) - _margin), reason: 'Full shows all the rows');
      Navigator.of(tester.element(find.text('Row 1'))).pop();
      await tester.pumpAndSettle();
      // A long list with no footer: the user scrolls the rows out of the toast.
      await _open(tester);
      expect(_at(tester).bottom, 844 - _margin);
    });

    testWidgets('a toast covers no item of a menu', (tester) async {
      var presses = 0;
      await page(
        tester,
        around: phone,
        child: Align(
          key: pageKey,
          alignment: Alignment.topLeft,
          child: MonoMenu(
            label: 'Item actions',
            items: [
              MonoMenuItem(label: 'Edit', onSelected: () {}),
              MonoMenuItem(label: 'Share link', onSelected: () => presses++),
            ],
            builder: (context, menu) => MonoButton(onPressed: menu.toggle, child: const Text('Actions')),
          ),
        ),
      );
      await show(tester, action: undo);
      await tester.tap(button('Actions'));
      await tester.pumpAndSettle();
      expect(_at(tester).bottom, moreOrLessEquals(_sheetTop(tester) - _margin));
      await tester.tapAt(tester.getCenter(find.text('Share link')));
      await tester.pumpAndSettle();
      expect(presses, 1);
      expect(_at(tester).bottom, 844 - _margin);
    });

    testWidgets('with no space above a dialog, a toast is at the top of the window, and the actions are free', (
      tester,
    ) async {
      final small = Around(
        size: Windows.narrow,
        textSize: 2,
        padding: const EdgeInsets.only(top: 24, bottom: 20),
        // A description that scrolls in the dialog.
        locale: phone.locale,
      );
      await page(tester, around: small);
      await show(tester, action: undo);
      bool? answer;
      await _ask(
        tester,
        description: 'The product goes out of the shop, and its photos go away. ' * 4,
        onAnswer: (value) => answer = value,
      );
      expect(_at(tester).top, moreOrLessEquals(24 + _margin), reason: 'Below the safe area');
      expect(_sheetTop(tester), lessThan(_at(tester).bottom + _margin), reason: 'There is no space above the dialog');
      for (final label in ['Delete product', 'Keep it']) {
        expect(tester.getRect(button(label)).top, greaterThan(_at(tester).bottom));
      }
      await tester.tapAt(tester.getCenter(button('Delete product')));
      await tester.pumpAndSettle();
      expect(answer, isTrue);
      expect(_at(tester).bottom, 640 - 20 - _margin);
    });

    testWidgets(
      'a toast at the top does not cover the control with the focus, but the title of a sheet can be below it',
      (tester) async {
        await page(tester, around: phone);
        await show(tester, title: 'Photos not saved', text: 'Your phone has no free space.', action: undo);
        // All the content shows, and the sheet is almost as high as the window permits.
        await _open(
          tester,
          content: const SizedBox(height: 670, child: Text('A map')),
          snap: MonoSheetSnap.full,
          footer: save,
        );
        final top = _at(tester, 'Photos not saved');
        expect(top.top, _margin);
        expect(top.contains(tester.getCenter(find.text('Options'))), isTrue);
        expect(
          FocusManager.instance.primaryFocus,
          tester.widget<SheetHeader>(find.byType(SheetHeader)).titleNode,
          reason: 'The title has the focus, and it is not a control',
        );
        // The first control of the sheet is its close button, below the toast.
        await tester.tab();
        await tester.pumpAndSettle();
        final low = _at(tester, 'Photos not saved');
        final closeSheet = find.descendant(of: find.byType(SheetHeader), matching: close);
        expect(hasFocus(tester, closeSheet), isTrue);
        expect(low.overlaps(tester.getRect(closeSheet)), isFalse, reason: 'toast/not-obscured');
        expect(low.bottom, moreOrLessEquals(tester.getRect(button('Save')).top - _inFooter - _margin));
        // At a control that is not below the toast, the toast goes back to the top.
        await tester.tab();
        await tester.pumpAndSettle();
        expect(hasFocus(tester, button('Save')), isTrue);
        expect(_at(tester, 'Photos not saved'), top);
      },
    );

    testWidgets('toast/motion-stack: a toast moves out of a dialog that opens, and back when it closes', (
      tester,
    ) async {
      await page(tester, around: phone);
      await show(tester, action: undo);
      final low = _at(tester).top;
      Future<List<double>> move(double from) async {
        final places = <double>[from];
        for (var time = 0; time < 400; time += 10) {
          await tester.pump(const Duration(milliseconds: 10));
          places.add(_at(tester).top);
        }
        return places;
      }

      void examine(List<double> places) {
        final way = places.last - places.first;
        final steps = [for (var i = 1; i < places.length; i++) (places[i] - places[i - 1]) / way];
        expect(steps, everyElement(inInclusiveRange(0, 0.15)), reason: 'No jump, and no way back: $places');
        final time = steps.where((step) => step > 0).length * 10;
        expect(time, inInclusiveRange(180, 210), reason: 'duration.base');
      }

      await _ask(tester, settle: false);
      final up = await move(low);
      final high = _sheetTop(tester) - _margin - _at(tester).height;
      expect(up.last, moreOrLessEquals(high));
      examine(up);
      await tester.pumpAndSettle();
      await tester.tap(button('Keep it'));
      final down = await move(high);
      expect(down.last, low);
      examine(down);
      expect(down[8], greaterThan(high + 1), reason: 'It goes back together with the dialog, and not after it');
    });

    testWidgets('toast/reduced-motion: a toast goes to its place above a dialog and back immediately', (tester) async {
      await page(tester, around: phone.copyWith(reducedMotion: true));
      await show(tester, action: undo);
      final low = _at(tester).top;
      Future<Set<double>> places() async => {
        for (var time = 0; time < 400; time += 10)
          await tester.pump(const Duration(milliseconds: 10)).then((_) => _at(tester).top),
      };
      await _ask(tester, settle: false);
      final up = await places();
      await tester.tap(button('Keep it'));
      final down = await places();
      expect(up.length, lessThanOrEqualTo(2));
      expect(down.length, lessThanOrEqualTo(2));
      expect(up.last, lessThan(low));
      expect(down.last, low);
    });

    testWidgets('a toast waits for the release of a drag, and goes back when the release closes the sheet', (
      tester,
    ) async {
      await page(tester, around: phone);
      await show(tester, action: undo);
      await _open(tester, content: const Rows(count: 3));
      final high = _at(tester);
      final finger = await tester.dragBy(tester.getCenter(find.text('Options')), [8, 60, 60], ends: false);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_at(tester), high);
      await finger.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.text('Options'), findsNothing);
      expect(_at(tester).bottom, 844 - _margin);
    });

    testWidgets('toast/position-keyboard: with an open keyboard, a toast is above the footer of the sheet', (
      tester,
    ) async {
      for (final reducedMotion in [false, true]) {
        await tester.pumpWidget(const SizedBox());
        await page(tester, around: phone.copyWith(reducedMotion: reducedMotion));
        await show(tester, action: undo);
        await _open(
          tester,
          content: const Column(children: [SampleField(), Rows()]),
          footer: save,
        );
        await tester.tap(find.byType(EditableText));
        await tester.pumpAndSettle();
        double gap() => tester.getRect(button('Save')).top - _inFooter - _at(tester).bottom;
        expect(gap(), moreOrLessEquals(_margin));
        // The toast goes up and down together with the footer, and not after it.
        for (final height in [60.0, 180.0, 336.0, null, 180.0, 60.0, 0.0, null]) {
          if (height == null) {
            await tester.pumpAndSettle();
          } else {
            tester.view.viewInsets = FakeViewPadding(bottom: height);
            await tester.pump();
            expect(tester.getRect(button('Save')).bottom, 844 - height - 8);
          }
          expect(gap(), moreOrLessEquals(_margin), reason: '$height px, $reducedMotion');
        }
      }
    });

    testWidgets('dialog/on-sheet: a toast is above a dialog on a sheet, and then above the footer of the sheet', (
      tester,
    ) async {
      await page(tester, around: phone);
      await show(tester, action: undo);
      await _open(tester, footer: save);
      final aboveFooter = _at(tester);
      expect(aboveFooter.bottom, moreOrLessEquals(tester.getRect(button('Save')).top - _inFooter - _margin));
      await _ask(tester);
      expect(_at(tester).bottom, moreOrLessEquals(_sheetTop(tester) - _margin));
      await tester.tapAt(tester.getCenter(button('Keep it')));
      await tester.pumpAndSettle();
      expect(find.text('Options'), findsOneWidget);
      expect(_at(tester), aboveFooter);
    });

    testWidgets('a toast is above a persistent sheet at Peek, and at the usual place when its list scrolls', (
      tester,
    ) async {
      await page(
        tester,
        around: phone,
        child: const MonoPersistentSheet(
          title: 'Results',
          initialSnap: MonoSheetSnap.peek,
          content: Rows(),
          child: ToastPage(),
        ),
      );
      toasts().show(title: 'Product hidden', action: undo);
      await tester.pump();
      expect(_at(tester).bottom, lessThanOrEqualTo(_sheetTop(tester)), reason: 'The first toast of the app');
      await tester.pumpAndSettle();
      expect(tester.engine.rest, 140);
      expect(_at(tester).bottom, moreOrLessEquals(_sheetTop(tester) - _margin));
      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(tester.engine.snap, isNot(MonoSheetSnap.peek));
      expect(_at(tester).bottom, 844 - _margin);
    });

    testWidgets('on a foldable, a sheet on the other side of the fold does not move a toast', (tester) async {
      tester.view.displayFeatures = const [
        DisplayFeature(
          bounds: Rect.fromLTRB(350, 0, 370, 800),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.postureHalfOpened,
        ),
      ];
      addTearDown(tester.view.resetDisplayFeatures);
      await page(
        tester,
        around: const Around(size: Size(720, 800)),
        child: Row(
          key: pageKey,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final side in ['Left', 'Right'])
              Builder(
                builder: (context) => MonoButton(
                  onPressed: () => unawaited(
                    showMonoSheet<void>(context: context, title: 'Options', builder: (_) => const Rows(count: 3)),
                  ),
                  child: Text(side),
                ),
              ),
          ],
        ),
      );
      await show(tester, action: undo);
      final low = _at(tester);
      expect(low.left, greaterThanOrEqualTo(370));
      await tester.tap(button('Left'));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(SheetHeader)).right, 350);
      expect(_at(tester), low);
      Navigator.of(tester.element(find.text('Row 1'))).pop();
      await tester.pumpAndSettle();
      await tester.tap(button('Right'));
      await tester.pumpAndSettle();
      expect(_at(tester).bottom, moreOrLessEquals(_sheetTop(tester) - _margin));
    });

    testWidgets('with a screen reader, a toast above a dialog stays in the reading order, and its button operates', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await page(tester, around: phone);
      var presses = 0;
      await show(
        tester,
        title: 'Photo removed',
        action: MonoToastAction(label: 'Undo', onPressed: () => presses++),
      );
      await _ask(tester);
      expect(tester.spoken(), containsAll(['Photo removed', 'Undo', 'Delete product', 'Keep it']));
      Rect target(String label) {
        SemanticsNode? node = tester.nodeOf(button(label));
        var rect = node.rect;
        for (; node != null; node = node.parent) {
          if (node.transform case final transform?) rect = MatrixUtils.transformRect(transform, rect);
        }
        return rect;
      }

      // The cursor of the screen reader is around the button at its new place.
      expect(target('Undo').center, within(distance: 1, from: tester.getCenter(button('Undo'))));
      expect(target('Undo').bottom, lessThan(_sheetTop(tester)));
      expect(target('Undo').overlaps(target('Delete product')), isFalse);
      tester.semantics.tap(find.semantics.byLabel('Undo'));
      await tester.pumpAndSettle();
      expect(presses, 1);
      expect(find.text('Delete this product?'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('toast/keyboard: F6 goes to a toast above a dialog, and the toast stays there', (tester) async {
      await page(tester, around: phone);
      await show(tester, action: undo);
      await _ask(tester);
      final place = _at(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.f6);
      await tester.pumpAndSettle();
      expect(hasFocus(tester, button('Undo')), isTrue);
      expect(_at(tester), place);
    });
  });

  testWidgets('on a tablet, a toast is above the footer of a sheet, and a dialog in the center does not move it', (
    tester,
  ) async {
    await page(tester, around: const Around(size: Windows.tablet));
    await show(tester, action: undo);
    final low = _at(tester);
    await _ask(tester);
    expect(_at(tester), low);
    await tester.tapAt(tester.getCenter(button('Keep it')));
    await tester.pumpAndSettle();
    await _open(tester, footer: save);
    expect(_at(tester).left, low.left);
    expect(_at(tester).bottom, moreOrLessEquals(tester.getRect(button('Save')).top - _inFooter - _margin));
  });

  testWidgets('toast/position: on a computer, a dialog and a side sheet do not move a toast up', (tester) async {
    await page(tester);
    await show(tester, action: undo);
    final low = _at(tester);
    expect(low.bottomRight, const Offset(1280 - _margin, 800 - _margin));
    await _ask(tester);
    expect(_at(tester), low);
    await tester.tapAt(tester.getCenter(button('Keep it')));
    await tester.pumpAndSettle();
    await _open(tester, footer: save);
    expect(_at(tester), low.shift(const Offset(-400, 0)), reason: '16 px from the side sheet');
  });
}

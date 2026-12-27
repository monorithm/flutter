import 'dart:async';
import 'dart:ui' show SemanticsAction;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/components/toast/toast_item.dart';

import '../../common/common_tests.dart';
import '../../common/mac_text_input.dart';
import 'toast_tester.dart';

/// The name of the control with the focus.
String _focused() {
  final node = FocusManager.instance.primaryFocus;
  final place = node?.context;
  if (place == null) return '$node';
  final icon = place.findAncestorWidgetOfExactType<MonoIconButton>()?.label;
  final texts = find.descendant(
    of: find.byElementPredicate((element) => element == place),
    matching: find.byType(Text),
  );
  return icon ?? (texts.evaluate().firstOrNull?.widget as Text?)?.data ?? '$node';
}

/// Presses Tab [times] times. The result is the name of each control that gets the focus.
Future<List<String>> _walk(WidgetTester tester, int times, {bool back = false}) async {
  final names = <String>[];
  for (var i = 0; i < times; i++) {
    await tester.tab(back: back);
    names.add(_focused());
  }
  return names;
}

Widget _shell({WidgetBuilder content = _content, List<String> labels = const ['Overview', 'Orders', 'Products']}) =>
    MonoAppShell(
      label: 'Main',
      currentIndex: 0,
      onSelected: (_) {},
      groups: [
        MonoDestinationGroup(
          label: 'Sell',
          destinations: [
            for (final label in labels) MonoDestination(label: label, icon: const MonoIcon(MonoIcons.box)),
          ],
        ),
      ],
      builder: (context, _) => content(context),
    );

Widget _content(BuildContext context) => const ToastPage();

void main() {
  group('toast/keyboard', () {
    testWidgets('toast/keyboard: a destination with no control is not a stop on the way to the toast', (tester) async {
      await page(
        tester,
        child: _shell(content: (_) => Text('Nothing here', key: pageKey)),
      );
      const all = ['Skip to content', 'Overview', 'Orders', 'Products'];
      expect(await _walk(tester, 4), all);
      await show(tester, tone: MonoToastTone.danger, title: 'Not saved');
      expect(await _walk(tester, 6), ['Close', ...all, 'Close']);
      expect(await _walk(tester, 6, back: true), [...all.reversed, 'Close', 'Products']);
    });

    testWidgets('toast/keyboard: a page with no control, and the focus on its content', (tester) async {
      await page(tester, child: Text('Nothing here', key: pageKey));
      await show(tester, tone: MonoToastTone.danger, title: 'Not saved', action: undo);
      expect(await _walk(tester, 4), ['Undo', 'Close', 'Undo', 'Close']);
      expect(await _walk(tester, 3, back: true), ['Undo', 'Close', 'Undo']);
    });

    testWidgets('toast/keyboard: Tab and F6 are for the input method while it composes a word in a text field', (
      tester,
    ) async {
      await page(
        tester,
        child: MonoTextField(key: pageKey, label: 'Name'),
      );
      await show(tester, tone: MonoToastTone.danger, title: 'Not saved', action: undo);
      await tester.tap(find.byType(EditableText));
      await tester.pumpAndSettle();
      tester.compose();
      await tester.pump();
      for (final key in [LogicalKeyboardKey.tab, LogicalKeyboardKey.f6]) {
        expect(await KeyEventSimulator.simulateKeyDownEvent(key), isFalse, reason: '$key');
        await KeyEventSimulator.simulateKeyUpEvent(key);
        await tester.pumpAndSettle();
        expect(focusedName, 'Name');
      }
      tester.testTextInput.enterText('word');
      await tester.pump();
      expect(await _walk(tester, 1), ['Undo']);
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.linux, TargetPlatform.iOS}));

    testWidgets('toast/keyboard: with an open side sheet, Tab goes to the page, the sheet, and the toast', (
      tester,
    ) async {
      await page(tester);
      unawaited(
        showMonoSheet<void>(
          context: pageKey.currentContext!,
          title: 'Files',
          builder: (_) => MonoButton(onPressed: () {}, child: const Text('Add')),
        ),
      );
      await tester.pumpAndSettle();
      Focus.of(tester.element(find.text('Top'))).requestFocus();
      await tester.pump();
      final sheet = await _walk(tester, 6);
      expect(sheet.first, 'Bottom');
      final all = ['Top', ...sheet.take(sheet.indexOf('Top'))];
      expect(all, containsAll(['Top', 'Bottom', 'Add', 'Close']));
      Focus.of(tester.element(find.text('Top'))).requestFocus();
      await show(tester, title: 'Hidden', action: undo);
      final ring = [...all, 'Undo', 'Close'];
      expect(await _walk(tester, ring.length), [...ring.skip(1), 'Top']);
      expect(await _walk(tester, ring.length, back: true), ring.reversed);
    });
  });

  group('toast/not-obscured', () {
    final scroll = ScrollController();
    tearDownAll(scroll.dispose);
    Widget list({double before = 1000}) => ListView(
      key: pageKey,
      controller: scroll,
      children: [
        SizedBox(height: before),
        Center(
          child: MonoButton(size: MonoButtonSize.sm, onPressed: () {}, child: const Text('S')),
        ),
        const SizedBox(height: 1000),
      ],
    );
    // Also a control that a scroll view hides.
    final button = find.widgetWithText(MonoButton, 'S', skipOffstage: false);
    bool isCovered(WidgetTester tester) {
      final box = tester.getRect(toast('Not saved')), control = tester.getRect(button);
      return box.contains(control.topLeft) && box.contains(control.bottomRight);
    }

    testWidgets('toast/not-obscured: the page scrolls or changes its layout below a toast', (tester) async {
      await page(tester, around: phone, child: list());
      scroll.jumpTo(600);
      await tester.pump();
      Focus.of(tester.element(find.text('S'))).requestFocus();
      final shown = await show(tester, tone: MonoToastTone.danger, title: 'Not saved', text: 'A detail');
      final start = tester.getRect(toast('Not saved'));
      scroll.jumpTo(600 + tester.getCenter(button).dy - start.center.dy);
      await tester.pumpAndSettle();
      expect(start.contains(tester.getCenter(button)), isTrue);
      expect(isCovered(tester), isFalse);
      scroll.jumpTo(600);
      await tester.pumpAndSettle();
      expect(tester.getRect(toast('Not saved')), start, reason: 'The toast goes back to its place');

      final before = 1000 + start.center.dy - tester.getCenter(button).dy;
      await page(
        tester,
        around: phone,
        child: list(before: before),
      );
      expect(tester.getCenter(button).dy, moreOrLessEquals(start.center.dy));
      expect(isCovered(tester), isFalse);
      shown.close();
      await tester.pumpAndSettle();
      await show(tester, title: 'Next');
      expect(find.text('Next'), findsOneWidget);
    });

    testWidgets('a toast does not move away from a user who is at its button', (tester) async {
      await page(tester, around: phone, child: list());
      scroll.jumpTo(600);
      await tester.pump();
      Focus.of(tester.element(find.text('S'))).requestFocus();
      await show(tester, tone: MonoToastTone.danger, title: 'Not saved', text: 'A detail');
      final start = tester.getRect(toast('Not saved'));
      await tester.sendKeyEvent(LogicalKeyboardKey.f6);
      await tester.pumpAndSettle();
      scroll.jumpTo(600 + tester.getCenter(button).dy - start.center.dy);
      await tester.pumpAndSettle();
      expect(tester.getRect(toast('Not saved')), start);
      await tester.sendKeyEvent(LogicalKeyboardKey.f6);
      await tester.pumpAndSettle();
      expect(isCovered(tester), isFalse, reason: 'The focus is at the control again');
    });

    testWidgets('toast/not-obscured: a toast stays when a scroll view hides the control', (tester) async {
      await page(
        tester,
        around: phone,
        child: Column(
          children: [
            Expanded(child: list()),
            const SizedBox(height: 120),
          ],
        ),
      );
      scroll.jumpTo(600);
      await tester.pump();
      Focus.of(tester.element(find.text('S'))).requestFocus();
      await show(tester, tone: MonoToastTone.danger, title: 'Not saved', text: 'A detail');
      final start = tester.getRect(toast('Not saved'));
      expect(start.top, greaterThan(844 - 120));
      scroll.jumpTo(600 + tester.getCenter(button).dy - start.center.dy);
      await tester.pumpAndSettle();
      expect(
        isCovered(tester),
        isTrue,
        reason: 'The list ends above the toast, thus the user does not see the control',
      );
      expect(tester.getRect(toast('Not saved')), start);
    });
  });

  group('toast/focus-return', () {
    /// The parts that get the cursor of the screen reader.
    late List<Object?> cursor;
    setUp(() => cursor = []);
    tearDown(() => ServicesBinding.instance.accessibilityFocus.value = null);

    Future<void> start(WidgetTester tester, Widget child) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockDecodedMessageHandler<Object?>(SystemChannels.accessibility, (message) async {
        if (message case {'type': 'focus', 'nodeId': final Object? id}) cursor.add(id);
        return null;
      });
      addTearDown(() => messenger.setMockDecodedMessageHandler<Object?>(SystemChannels.accessibility, null));
      await page(tester, around: phone, child: child);
    }

    /// A screen reader goes to a control.
    Future<int> goTo(WidgetTester tester, Finder finder) async {
      final id = tester.nodeOf(finder).id;
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.accessibility.name,
        SystemChannels.accessibility.codec.encodeMessage({'type': 'didGainFocus', 'nodeId': id}),
        (_) {},
      );
      expect(ServicesBinding.instance.accessibilityFocus.value, id);
      return id;
    }

    /// A screen reader presses a control.
    Future<void> press(WidgetTester tester, Finder finder) async {
      final id = await goTo(tester, finder);
      tester.semantics.performAction(find.semantics.byPredicate((node) => node.id == id), SemanticsAction.tap);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets(
        'toast/focus-return: the cursor of a screen reader goes back to the control that it pressed (${platform.name})',
        variant: TargetPlatformVariant.only(platform),
        (tester) async {
          var actions = 0;
          await start(
            tester,
            ToastPage(
              onBottom: () => toasts().show(
                tone: MonoToastTone.success,
                title: 'Hidden',
                action: MonoToastAction(label: 'Undo', onPressed: () => actions++),
              ),
            ),
          );
          for (final control in [button('Undo'), close]) {
            await press(tester, button('Bottom'));
            final id = tester.nodeOf(button('Bottom')).id;
            await goTo(tester, find.text('Hidden'));
            cursor.clear();
            await press(tester, control);
            expect(find.text('Hidden'), findsNothing);
            expect(cursor, [id]);
          }
          expect(actions, 1);
          expect(FocusManager.instance.primaryFocus!.context!.widget, isNot(isA<MonoButton>()));
        },
      );
    }

    testWidgets('toast/focus-return: a press by voice also moves the cursor to the cause', (tester) async {
      await start(tester, const ToastPage());
      Focus.of(tester.element(find.text('Bottom'))).requestFocus();
      await tester.pump();
      await show(tester, tone: MonoToastTone.danger);
      expect(ServicesBinding.instance.accessibilityFocus.value, isNull);
      cursor.clear();
      tester.semantics.tap(find.semantics.byLabel('Close'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(ToastItem), findsNothing);
      expect(cursor, [tester.nodeOf(button('Bottom')).id]);
    });

    testWidgets('toast/focus-return: with no cause, the cursor goes to the first text of the content', (tester) async {
      Widget child({required bool hasBottom}) => _shell(
        content: (_) => Column(
          key: pageKey,
          children: [
            const MonoIcon(MonoIcons.box),
            const Text('Orders of today'),
            if (hasBottom) MonoButton(onPressed: () {}, child: const Text('Bottom')),
          ],
        ),
      );
      await start(tester, child(hasBottom: true));
      await goTo(tester, button('Bottom'));
      await show(tester, tone: MonoToastTone.danger);
      await page(tester, around: phone, child: child(hasBottom: false));
      await press(tester, close);
      expect(cursor, [tester.nodeOf(find.text('Orders of today')).id]);
    });

    testWidgets('toast/focus-return: the end of the timer and a close by the app move only a cursor in the toast', (
      tester,
    ) async {
      await start(tester, const ToastPage());
      final id = await goTo(tester, button('Top'));
      await show(tester);
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(ToastItem), findsNothing);
      expect(cursor, isEmpty);
      await show(tester);
      await goTo(tester, find.text('Product hidden'));
      await tester.pump(const Duration(seconds: 30));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(ToastItem), findsNothing);
      expect(cursor, [id]);

      final second = await show(tester, tone: MonoToastTone.loading);
      await goTo(tester, close);
      cursor.clear();
      // A toast that the toast brings has the same cause.
      final third = await show(tester, title: 'Third', action: undo);
      second.close();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(cursor, isNotEmpty);
      cursor.clear();
      await goTo(tester, button('Undo'));
      third.close();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(cursor, hasLength(1));
    });

    testWidgets('toast/focus-return: an action that opens a dialog keeps the cursor in the dialog', (tester) async {
      await start(tester, const ToastPage());
      await goTo(tester, button('Top'));
      void ask() => unawaited(
        showMonoDialog(
          context: pageKey.currentContext!,
          title: 'Delete the file?',
          description: 'It goes away.',
          confirmLabel: 'Delete',
          cancelLabel: 'Keep',
        ),
      );
      await show(
        tester,
        tone: MonoToastTone.danger,
        action: MonoToastAction(label: 'Delete', onPressed: ask),
      );
      final ids = {
        for (final label in ['Top', 'Bottom']) tester.nodeOf(button(label)).id,
      };
      await press(tester, button('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete the file?'), findsOneWidget);
      expect(cursor.toSet().intersection(ids), isEmpty);
    });

    testWidgets('toast/focus-return: with an app shell, the keyboard focus goes to the content', (tester) async {
      await page(tester, child: _shell());
      await show(tester, tone: MonoToastTone.danger);
      await tester.sendKeyEvent(LogicalKeyboardKey.f6);
      await tester.pump();
      expect(_focused(), 'Close');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(await _walk(tester, 1), ['Top']);
    });
  });
}

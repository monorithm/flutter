import 'dart:async';
import 'dart:ui' show PointerDeviceKind, Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/app/toast_layer.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/components/toast/toast_item.dart';

import '../../base/choice_form.dart';
import '../../common/common_tests.dart';
import 'toast_tester.dart';

void main() {
  testWidgets('toast/root an app with no MonoRoot gets a message that tells where it goes', (tester) async {
    late BuildContext app;
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          app = context;
          return const SizedBox();
        },
      ),
    );
    expect(() => MonoToasts.of(app), throwsA(predicate((error) => '$error'.contains('MonoRoot(child: child!)'))));
  });

  testWidgets('toast/role: a region with a name, a status message, and an alert for danger', (tester) async {
    await page(tester);
    await show(tester, text: 'Black shirt', action: undo);
    final region = tester.getSemantics(
      find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.role == SemanticsRole.region),
    );
    expect(region.label, 'Notifications');
    SemanticsRole? roleOf(String title) => tester
        .widgetList<Semantics>(find.descendant(of: toast(title), matching: find.byType(Semantics)))
        .map((widget) => widget.properties.role)
        .nonNulls
        .first;
    expect(roleOf('Product hidden'), SemanticsRole.status);
    await show(tester, tone: MonoToastTone.danger, title: 'Changes not saved');
    expect(roleOf('Changes not saved'), SemanticsRole.alert);
    final spoken = tester.spoken();
    expect(spoken, containsAllInOrder(['Product hidden\nBlack shirt', 'Undo', 'Close', 'Changes not saved', 'Close']));
  });

  testWidgets('toast/announce toast/moment-queue: the message comes one time, when the toast shows', (tester) async {
    await page(tester);
    final messages = listen(tester);
    await show(tester, text: 'Black shirt', action: undo);
    await wait(tester, 2);
    expect(messages, ['Product hidden. Black shirt. Undo is available.']);
    await show(tester, title: 'B!', action: undo);
    await show(tester, title: 'C', action: undo);
    final fourth = toasts().show(tone: MonoToastTone.info, title: 'Wait');
    await wait(tester, 4);
    expect(messages.skip(1), ['B! Undo is available.', 'C. Undo is available.'], reason: 'The fourth one waits');
    expect(fourth.isClosed, isFalse);
    toasts().closeAll();
    await tester.pumpAndSettle();
  });

  testWidgets('toast/announce-danger: a danger message is assertive where the platform permits it', (tester) async {
    for (final supports in [true, false]) {
      await tester.pumpMono(const SizedBox());
      final calls = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, (
        message,
      ) async {
        calls.add(message);
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(
          SystemChannels.accessibility,
          null,
        ),
      );
      tester.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(supportsAnnounce: supports);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await page(tester, supportsAnnounce: supports);
      final messages = listen(tester);
      await show(tester, tone: MonoToastTone.danger, title: 'Changes not saved');
      final announced = calls.whereType<Map<Object?, Object?>>().where((call) => call['type'] == 'announce').toList();
      expect(announced, hasLength(supports ? 1 : 0));
      if (supports) {
        final data = announced.single['data']! as Map<Object?, Object?>;
        expect((data['message'], data['assertiveness']), ('Changes not saved.', 1));
      }
      expect(messages, supports ? isEmpty : ['Changes not saved.']);
      toasts().closeAll();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('toast/role: with an open sheet, the message comes one time, also after the sheet closes', (
    tester,
  ) async {
    await page(tester, around: phone);
    unawaited(
      showMonoSheet<void>(context: pageKey.currentContext!, title: 'Files', builder: (_) => const Text('Content')),
    );
    await tester.pumpAndSettle();
    final messages = listen(tester);
    await show(tester, tone: MonoToastTone.danger, title: 'Changes not saved', action: undo);
    expect(find.semantics.byLabel('Changes not saved. Undo is available.'), findsOne);
    await wait(tester, 2);
    expect(messages, ['Changes not saved. Undo is available.']);
    expect(tester.spoken(), containsAll(['Changes not saved', 'Undo']), reason: 'The toast is above the sheet');
    expect(
      tester
          .widgetList<Semantics>(find.descendant(of: find.byType(ToastItem), matching: find.byType(Semantics)))
          .map((widget) => widget.properties.role),
      isNot(contains(SemanticsRole.alert)),
    );
    await tester.tap(button('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Files'), findsOneWidget, reason: 'A press on a toast does not close the sheet');
    await show(tester, tone: MonoToastTone.danger, title: 'Again');
    Navigator.of(tester.element(find.text('Files'))).pop();
    await tester.pumpAndSettle();
    await wait(tester, 3);
    expect(messages, ['Changes not saved. Undo is available.', 'Again.']);
    expect(
      tester
          .widgetList<Semantics>(find.descendant(of: find.byType(ToastItem), matching: find.byType(Semantics)))
          .map((widget) => widget.properties.role),
      isNot(contains(SemanticsRole.alert)),
    );
  });

  testWidgets('toast/surface toast/padding toast/density toast/text-color toast/icon-style toast/icon toast/tone-sign '
      'toast/title toast/width: the look', (tester) async {
    for (final density in MonoDensity.values) {
      await tester.pumpMono(const SizedBox());
      final isPointer = density == MonoDensity.pointer;
      await page(
        tester,
        around: Around(size: Windows.desktop, density: density),
      );
      final mono = tester.monoAt(find.byType(ToastPage));
      final color = mono.color;
      for (final (tone, fill, front, icon) in [
        (MonoToastTone.info, color.accentSoft, color.accentText, MonoIcons.info),
        (MonoToastTone.success, color.successSoft, color.successText, MonoIcons.success),
        (MonoToastTone.warning, color.warningSoft, color.warningText, MonoIcons.warning),
        (MonoToastTone.danger, color.dangerSoft, color.dangerText, MonoIcons.error),
      ]) {
        final shown = await show(tester, tone: tone, text: 'Black shirt', action: undo);
        final box = tester.getRect(surface);
        expect(box.width, 340);
        final look = tester.widget<DecoratedBox>(surface).decoration as BoxDecoration;
        expect(look.color, color.raised);
        expect(look.boxShadow, mono.shadow.overlay);
        expect(look.borderRadius, BorderRadius.circular(isPointer ? 12 : 14));

        final sign = find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == icon);
        expect(tester.getSize(sign), const Size(16, 16));
        expect(tester.widget<MonoIcon>(sign).color, front);
        final disc = find.ancestor(of: sign, matching: find.byType(DecoratedBox)).first;
        expect(tester.getSize(disc), const Size(28, 28));
        expect((tester.widget<DecoratedBox>(disc).decoration as BoxDecoration).color, fill);
        expect(tester.getRect(disc).left - box.left, 14);

        final title = find.text('Product hidden'), text = find.text('Black shirt');
        expect(tester.getRect(title).left - tester.getRect(disc).right, 12);
        expect(tester.getRect(text).top - tester.getRect(title).bottom, 1);
        final titleStyle = tester.renderObject<RenderParagraph>(title).text.style!;
        final textStyle = tester.renderObject<RenderParagraph>(text).text.style!;
        expect(
          (titleStyle.fontSize, titleStyle.fontWeight, titleStyle.color),
          (isPointer ? 13 : 14, mono.fontWeight.strong, color.fgStrong),
        );
        expect((textStyle.fontSize, textStyle.color), (isPointer ? 12 : 13, color.fg2));
        expect(box.right - tester.getRect(close).right, 12);
        expect(tester.widget<MonoButton>(button('Undo')).variant, MonoButtonVariant.outline);
        expect(tester.widget<MonoIconButton>(close).variant, MonoIconButtonVariant.ghost);
        shown.close();
        await tester.pumpAndSettle();
        final plain = await show(tester, text: 'Black shirt');
        final texts = tester.getRect(title).expandToInclude(tester.getRect(text));
        expect(texts.top - tester.getRect(surface).top, 12);
        expect(tester.getRect(surface).bottom - texts.bottom, 12);
        plain.close();
        await tester.pumpAndSettle();
      }
    }
  });

  testWidgets('toast/title toast/action: a toast with no title, and an action with no label, give an error', (
    tester,
  ) async {
    await page(tester);
    final loading = await show(tester, tone: MonoToastTone.loading, title: 'Uploading');
    for (final title in ['', ' ']) {
      expect(() => toasts().show(tone: MonoToastTone.success, title: title), throwsAssertionError);
      expect(() => loading.update(tone: MonoToastTone.success, title: title), throwsAssertionError);
    }
    expect(() => MonoToastAction(label: '', onPressed: () {}), throwsAssertionError);
    await tester.pump();
    expect(find.byType(ToastItem), findsOneWidget);
    expect(find.text('Uploading'), findsOneWidget);
  });

  testWidgets('toast/wrap: a long title and a long text go on more lines', (tester) async {
    await page(tester, around: phone.copyWith(size: Windows.narrow, textSize: 2));
    const title = 'The documents of the full project are not in the trash at this time';
    await show(tester, tone: MonoToastTone.danger, title: title, text: title * 2, action: undo);
    expect(tester.takeException(), isNull);
    for (final paragraph in tester.renderObjectList<RenderParagraph>(find.textContaining('The documents'))) {
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(paragraph.text.style!.fontSize, isNotNull);
    }
    expect(tester.getSize(find.text(title)).height, greaterThan(60));
  });

  group('toast/position', () {
    testWidgets('toast/position: a computer has the toasts at the bottom right corner', (tester) async {
      await page(tester);
      await show(tester);
      expect(tester.getRect(surface).bottomRight, const Offset(1280 - 16, 800 - 16));
    });

    testWidgets('toast/direction: in a right-to-left layout, at the bottom left corner', (tester) async {
      await page(tester, around: desktop.copyWith(direction: TextDirection.rtl));
      await show(tester, tone: MonoToastTone.danger, action: undo);
      final box = tester.getRect(surface);
      expect(box.bottomLeft, const Offset(16, 800 - 16));
      expect(tester.getRect(close).left - box.left, 12);
      expect(tester.getRect(close).right, lessThan(tester.getRect(button('Undo')).left));
      expect(tester.getRect(button('Undo')).right, lessThan(tester.getRect(find.text('Product hidden')).left));
    });

    testWidgets('toast/position-phone: in the safe area, 16 px from each side', (tester) async {
      await page(tester, around: phone.copyWith(padding: const EdgeInsets.only(bottom: 34)));
      await show(tester);
      expect(tester.getRect(surface).bottomLeft, const Offset(16, 844 - 34 - 16));
      expect(tester.getRect(surface).width, 390 - 32);
    });

    testWidgets('toast/position-phone: above the tab bar, and at the bottom when the bar goes away', (tester) async {
      final hasBar = ValueNotifier(true);
      addTearDown(hasBar.dispose);
      await page(
        tester,
        around: phone.copyWith(padding: const EdgeInsets.only(bottom: 34)),
        child: ValueListenableBuilder(
          valueListenable: hasBar,
          builder: (context, value, _) => Column(
            children: [
              const Expanded(child: ToastPage()),
              if (value) const ToastSpace(bottom: 56, child: SizedBox(height: 90)),
            ],
          ),
        ),
      );
      await show(tester);
      expect(tester.getRect(surface).bottom, 844 - 34 - 56 - 16);
      hasBar.value = false;
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.getRect(surface).bottom, 844 - 34 - 16);
    });

    testWidgets('toast/position-keyboard: above the keyboard', (tester) async {
      await page(tester, around: phone.copyWith(keyboard: 300));
      await show(tester);
      expect(tester.getRect(surface).bottom, 844 - 300 - 16);
    });

    for (final direction in TextDirection.values) {
      testWidgets('toast/position: next to an open side sheet (${direction.name})', (tester) async {
        await page(tester, around: desktop.copyWith(direction: direction));
        unawaited(
          showMonoSheet<void>(context: pageKey.currentContext!, title: 'Files', builder: (_) => const Text('Content')),
        );
        await tester.pumpAndSettle();
        await show(tester);
        final box = tester.getRect(surface);
        expect(direction == TextDirection.ltr ? 1280 - box.right : box.left, 416);
        expect(box.width, 340);
      });
    }

    testWidgets('three toasts with a large text above the keyboard scroll, and the page below gets each press next to '
        'them', (tester) async {
      var presses = 0;
      await page(
        tester,
        around: phone.copyWith(size: Windows.narrow, textSize: 2, keyboard: 300),
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => presses++,
                child: const ToastPage(),
              ),
            ),
          ],
        ),
      );
      for (final title in ['First result', 'Second result', 'Third result']) {
        await show(tester, title: title, text: 'A detail that is long and goes on two lines', action: undo);
      }
      expect(tester.takeException(), isNull);
      expect(tester.getRect(toast('Third result')).bottom, 640 - 300 - 16);
      await tester.drag(find.text('Third result'), const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(tester.getRect(toast('First result')).top, greaterThanOrEqualTo(0));
      await tester.tapAt(const Offset(8, 200));
      expect(presses, 1);
    });
  });

  testWidgets('toast/not-obscured: the toasts go above the control with the focus', (tester) async {
    await page(tester);
    await tester.tab();
    await tester.tab();
    expect(hasFocus(tester, button('Bottom')), isTrue);
    await show(tester);
    await tester.pump(const Duration(milliseconds: 300));
    final control = tester.getRect(button('Bottom'));
    expect(tester.getRect(surface).overlaps(control), isTrue, reason: 'It covers a part, thus it stays');
    toasts().closeAll();
    await tester.pumpAndSettle();
    // A small control in the area of the toast.
    await page(
      tester,
      child: Stack(
        children: [
          const ToastPage(),
          Positioned(
            right: 40,
            bottom: 30,
            child: MonoButton(size: MonoButtonSize.sm, onPressed: () {}, child: const Text('S')),
          ),
        ],
      ),
    );
    await show(tester, text: 'Black shirt');
    final small = button('S');
    expect(tester.getRect(surface).contains(tester.getCenter(small)), isTrue);
    Focus.of(tester.element(find.text('S'))).requestFocus();
    await tester.pumpAndSettle();
    expect(tester.getRect(surface).bottom, moreOrLessEquals(tester.getRect(small).top - 16, epsilon: 1));
    Focus.of(tester.element(find.text('Top'))).requestFocus();
    await tester.pumpAndSettle();
    expect(tester.getRect(surface).bottom, 800 - 16);
  });

  testWidgets('toast/queue-max: the newest toast is at the bottom, with a gap of 10 px', (tester) async {
    await page(tester);
    for (final title in ['A', 'B', 'C', 'D']) {
      await show(tester, title: title);
    }
    expect(toast('A'), findsNothing);
    final rects = [
      for (final title in ['B', 'C', 'D']) tester.getRect(toast(title)),
    ];
    expect(rects[1].top - rects[0].bottom, 10);
    expect(rects[2].top - rects[1].bottom, 10);
    expect(rects[2].bottom, 800 - 16);
  });

  testWidgets(
    'toast/queue-full toast/loading: a toast that goes out in its first frame shows nothing and tells nothing',
    (tester) async {
      final moments = await page(tester);
      final messages = listen(tester);
      for (final title in ['A', 'B', 'C', 'D']) {
        toasts().show(tone: MonoToastTone.success, title: title);
      }
      final loading = toasts().show(tone: MonoToastTone.loading, title: 'Uploading')..close();
      expect(loading.isClosed, isTrue);
      await tester.pump();
      expect(toast('A'), findsNothing);
      expect(toast('Uploading'), findsNothing);
      expect(moments, hasLength(3 - 1), reason: 'Uploading took the place of B');
      await wait(tester, 4);
      expect(messages, ['C.', 'D.']);
      toasts()
        ..closeAll()
        ..show(tone: MonoToastTone.success, title: 'E')
        ..closeAll();
      await tester.pumpAndSettle();
      expect(find.byType(ToastItem), findsNothing);

      // A toast that shows for one frame, and that closes between its build and its message.
      moments.clear();
      messages.clear();
      toasts().show(tone: MonoToastTone.success, title: 'F');
      await tester.pump();
      toasts().closeAll();
      await tester.pumpAndSettle();
      expect(find.byType(ToastItem), findsNothing);
      expect(moments, hasLength(1));
      final last = toasts().show(tone: MonoToastTone.success, title: 'G');
      tester.binding.addPostFrameCallback((_) => last.close());
      moments.clear();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.byType(ToastItem), findsNothing);
      expect(moments, isEmpty);
    },
  );

  testWidgets('toast/no-repeat: each Undo is there, also with the same text', (tester) async {
    await page(tester);
    final undone = <String>[];
    for (final product in ['shirt', 'shoes']) {
      await show(
        tester,
        action: MonoToastAction(label: 'Undo', onPressed: () => undone.add(product)),
      );
    }
    await tester.tap(button('Undo').last);
    await tester.pumpAndSettle();
    await tester.tap(button('Undo'));
    await tester.pumpAndSettle();
    expect(undone, ['shoes', 'shirt']);
    expect(find.byType(ToastItem), findsNothing);
  });

  testWidgets('toast/no-repeat toast/time: the same toast again stays in its place, and its 5 s start again', (
    tester,
  ) async {
    final moments = await page(tester);
    final messages = listen(tester);
    final first = await show(tester);
    await show(tester, title: 'Below', action: undo);
    final place = tester.getRect(toast('Product hidden'));
    moments.clear();
    await wait(tester, 1);
    // The screen reader reads the first message.
    toasts().show(tone: MonoToastTone.success, title: 'Product hidden');
    await wait(tester, 4);
    expect(messages, ['Product hidden.', 'Below. Undo is available.']);
    final second = toasts().show(tone: MonoToastTone.success, title: 'Product hidden');
    await wait(tester, 4);
    expect(messages.skip(2), ['Product hidden.']);
    expect(moments, isEmpty);
    expect(tester.getRect(toast('Product hidden')), place);
    await wait(tester, 2);
    expect(find.text('Product hidden'), findsNothing);
    expect((first.isClosed, second.isClosed), (true, true));
  });

  testWidgets('toast/no-repeat toast/dismiss: one part of the app does not close the message of a different part', (
    tester,
  ) async {
    await page(tester);
    var dismissals = 0;
    Future<MonoToast> offline() =>
        show(tester, tone: MonoToastTone.danger, title: 'No connection', onDismiss: () => dismissals++);
    final first = await offline(), second = await offline();
    second.close();
    await tester.pumpAndSettle();
    expect((first.isClosed, second.isClosed), (false, true));
    expect(find.text('No connection'), findsOneWidget);
    final third = await offline();
    third.update(tone: MonoToastTone.success, title: 'Connected');
    await tester.pumpAndSettle();
    expect(find.byType(ToastItem), findsNWidgets(2));
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(find.text('No connection'), findsNothing);
    expect(find.text('Connected'), findsOneWidget);
    expect(dismissals, 1);
    third.close();
    await tester.pumpAndSettle();
    expect(find.byType(ToastItem), findsNothing);
  });

  testWidgets(
    'toast/time toast/time-danger toast/close: 5 s, and no timer with an action, for danger, and for loading',
    (tester) async {
      await page(tester);
      toasts().show(tone: MonoToastTone.success, title: 'Short');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 4900));
      expect(find.text('Short'), findsOneWidget);
      expect(close, findsNothing);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(find.text('Short'), findsNothing);
      await show(tester, title: 'Action', action: undo);
      await show(tester, title: 'Danger', tone: MonoToastTone.danger);
      await show(tester, title: 'Loading', tone: MonoToastTone.loading);
      await tester.pump(const Duration(minutes: 5));
      await tester.pump();
      expect(find.byType(ToastItem), findsNWidgets(3));
      expect(close, findsNWidgets(3));
    },
  );

  testWidgets('toast/pause: the timer waits for the pointer, for the focus, and for the app, then it continues', (
    tester,
  ) async {
    await page(tester);
    Future<bool> isThereAfter(int milliseconds) async {
      await tester.pump(Duration(milliseconds: milliseconds));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      return find.text('Product hidden').evaluate().isNotEmpty;
    }

    await show(tester);
    await tester.pump(const Duration(seconds: 3));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(surface));
    expect(await isThereAfter(20000), isTrue, reason: 'The pointer is on the toast');
    await mouse.moveTo(Offset.zero);
    expect(await isThereAfter(1000), isTrue, reason: 'The timer continues');
    expect(await isThereAfter(1000), isFalse);

    // The focus in one toast stops all.
    await show(tester);
    await show(tester, title: 'Other', action: undo);
    Focus.of(tester.element(find.text('Undo'))).requestFocus();
    await tester.pump();
    expect(await isThereAfter(20000), isTrue, reason: 'The focus is in a toast');
    Focus.of(tester.element(find.text('Top'))).requestFocus();
    await tester.pump();
    expect(await isThereAfter(5000), isFalse);

    await show(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.binding.delayed(const Duration(seconds: 20));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(await isThereAfter(1000), isTrue, reason: 'The app was not on the screen');
    expect(await isThereAfter(4000), isFalse);
  });

  testWidgets('toast/pause: the timer also waits while a finger is down on a toast', (tester) async {
    await page(tester, around: phone);
    Future<bool> isThereAfter(int seconds) async {
      await tester.pump(Duration(seconds: seconds));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      return find.text('Product hidden').evaluate().isNotEmpty;
    }

    await show(tester);
    final first = await tester.startGesture(tester.getCenter(surface));
    final second = await tester.startGesture(tester.getRect(surface).topLeft + const Offset(30, 10));
    await first.up();
    expect(await isThereAfter(20), isTrue, reason: 'The second finger is on the toast');
    await second.moveBy(const Offset(0, -300));
    expect(await isThereAfter(20), isTrue, reason: 'The finger is down');
    await second.cancel();
    expect(await isThereAfter(4), isTrue, reason: 'The timer continues');
    expect(await isThereAfter(1), isFalse);
    // A toast that goes away below the finger does not stop the others.
    final loading = await show(tester, tone: MonoToastTone.loading, title: 'Uploading');
    final finger = await tester.startGesture(tester.getCenter(surface));
    loading.close();
    await show(tester);
    expect(await isThereAfter(5), isFalse);
    await finger.up();
  });

  testWidgets('toast/time: with a screen reader, a toast with no action stays for 20 s', (tester) async {
    void set({required bool reader}) => tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(accessibleNavigation: reader);
    Future<bool> isThereAfter(int seconds) async {
      await tester.pump(Duration(seconds: seconds));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      return find.text('Product hidden').evaluate().isNotEmpty;
    }

    await page(tester);
    set(reader: true);
    await show(tester);
    expect(await isThereAfter(18), isTrue);
    expect(await isThereAfter(2), isFalse);
    // The setting changes while the toast shows.
    set(reader: false);
    await show(tester);
    expect(await isThereAfter(3), isTrue);
    set(reader: true);
    await tester.pump();
    expect(await isThereAfter(10), isTrue);
    set(reader: false);
    await tester.pump();
    expect(await isThereAfter(0), isFalse);
  });

  testWidgets('toast/pause: the pointer is on a toast that goes away, and the others get their timers again', (
    tester,
  ) async {
    await page(tester);
    final first = await show(tester, title: 'First', action: undo);
    await show(tester, title: 'Second');
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getRect(toast('First')).topCenter + const Offset(0, 2));
    addTearDown(mouse.removePointer);
    await tester.pump();
    first.close();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(find.text('Second'), findsNothing);
  });

  testWidgets('toast/loading toast/loading-result toast/moment-loading: the toast changes to its result', (
    tester,
  ) async {
    final moments = await page(tester);
    final messages = listen(tester);
    await show(tester, title: 'Below', action: undo);
    moments.clear();
    final upload = await show(tester, tone: MonoToastTone.loading, title: 'Uploading 3 photos');
    expect(moments, isEmpty);
    expect(find.byType(Spinner), findsOneWidget);
    final disc = find.ancestor(of: find.byType(Spinner), matching: find.byType(DecoratedBox)).first;
    expect((tester.widget<DecoratedBox>(disc).decoration as BoxDecoration).color, tester.monoAt(disc).color.selected);
    final place = tester.getRect(toast('Uploading 3 photos'));
    await wait(tester, 30);
    upload.update(tone: MonoToastTone.success, title: '3 photos uploaded');
    await tester.pump();
    expect(moments, [moment(MonoMoment.success, 'toast')]);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getRect(toast('3 photos uploaded')), place);
    expect(find.byType(Spinner), findsNothing);
    await tester.pump(const Duration(milliseconds: 4500));
    expect(find.text('3 photos uploaded'), findsOneWidget, reason: 'The 5 s start with the result');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(find.text('3 photos uploaded'), findsNothing);
    expect(upload.isClosed, isTrue);
    expect(messages.skip(1), ['Uploading 3 photos.', '3 photos uploaded.']);
  });

  testWidgets('toast/loading-result toast/icon: with no tone, a toast confirms a result, also after a loading toast', (
    tester,
  ) async {
    final sign = find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == MonoIcons.success);
    final moments = await page(tester);
    toasts().show(title: 'Product hidden');
    await tester.pump();
    expect(moments, [moment(MonoMoment.success, 'toast')]);
    await tester.pumpAndSettle();
    expect(sign, findsOneWidget);
    toasts().closeAll();
    await tester.pumpAndSettle();
    moments.clear();
    final upload = await show(tester, tone: MonoToastTone.loading, title: 'Uploading 3 photos');
    upload.update(title: '3 photos uploaded');
    await tester.pump();
    expect(moments, [moment(MonoMoment.success, 'toast')]);
    await tester.pumpAndSettle();
    expect(sign, findsOneWidget);
    expect(find.byType(Spinner), findsNothing);
  });

  testWidgets('toast/moment toast/no-open-close toast/button-moment: each tone has its moment', (tester) async {
    final moments = await page(tester);
    for (final (tone, expected) in [
      (MonoToastTone.info, MonoMoment.notify),
      (MonoToastTone.success, MonoMoment.success),
      (MonoToastTone.warning, MonoMoment.warning),
      (MonoToastTone.danger, MonoMoment.error),
    ]) {
      toasts().show(tone: tone, title: 'Result', action: undo);
      await tester.pump();
      expect(moments, [moment(expected, 'toast')], reason: 'At the first frame');
      await tester.pumpAndSettle();
      moments.clear();
      await tester.tap(button('Undo'));
      await tester.pumpAndSettle();
      expect(moments.map((event) => event.moment), [MonoMoment.press]);
      moments.clear();
    }
    await show(tester, tone: MonoToastTone.danger);
    moments.clear();
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(moments.map((event) => event.moment), [MonoMoment.press]);
  });

  testWidgets('toast/moment-queue: a toast that waits has its moment when it shows', (tester) async {
    final moments = await page(tester);
    for (final title in ['A', 'B', 'C']) {
      await show(tester, title: title, action: undo);
    }
    moments.clear();
    await show(tester, tone: MonoToastTone.warning, title: 'D');
    expect(moments, isEmpty);
    await tester.tap(find.descendant(of: toast('A'), matching: close));
    await tester.pump();
    await tester.pump();
    expect(moments.last, moment(MonoMoment.warning, 'toast'));
    await tester.pumpAndSettle();
  });

  testWidgets('toast/action toast/action-press toast/close-press toast/dismiss: a press closes the toast', (
    tester,
  ) async {
    await page(tester);
    var actions = 0, dismissals = 0;
    final action = MonoToastAction(label: 'Undo', onPressed: () => actions++);
    await show(tester, action: action, onDismiss: () => dismissals++);
    await tester.tap(button('Undo'));
    await tester.tap(button('Undo'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect((actions, dismissals), (1, 0));
    expect(find.byType(ToastItem), findsNothing);
    await show(tester, action: action, onDismiss: () => dismissals++);
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect((actions, dismissals), (1, 1));
    expect(find.byType(ToastItem), findsNothing);
    await show(tester, onDismiss: () => dismissals++);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    final byApp = await show(tester, tone: MonoToastTone.loading, onDismiss: () => dismissals++);
    byApp.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(find.byType(ToastItem), findsNothing);
    expect(dismissals, 1);
  });

  testWidgets('toast/action-press: the action can show the same toast again', (tester) async {
    await page(tester);
    late MonoToastAction again;
    void fail() => toasts().show(tone: MonoToastTone.danger, title: 'Changes not saved', action: again);
    again = MonoToastAction(label: 'Try again', onPressed: fail);
    fail();
    await tester.pumpAndSettle();
    await tester.tap(button('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Changes not saved'), findsOneWidget);
  });

  testWidgets('toast/close-name toast/disabled: the names, and the cause of a disabled action', (tester) async {
    await page(tester);
    await show(
      tester,
      text: 'The product is not there',
      action: const MonoToastAction(label: 'Undo', onPressed: null),
    );
    expect(tester.semanticsOf(close).label, 'Close');
    final action = tester.semanticsOf(button('Undo'));
    expect(action.flagsCollection.isEnabled, Tristate.isFalse);
    expect(action.hint, 'The product is not there');
    final opacity = tester
        .widgetList<Opacity>(find.descendant(of: button('Undo'), matching: find.byType(Opacity)))
        .map((widget) => widget.opacity);
    expect(opacity, contains(tester.monoAt(close).opacity.disabled));
    await tester.tap(button('Undo'));
    await tester.pumpAndSettle();
    expect(find.byType(ToastItem), findsOneWidget);
  });

  testWidgets('toast/no-focus-move: a toast that comes, changes, and goes does not move the focus', (tester) async {
    await page(tester);
    await tester.tab();
    expect(hasFocus(tester, button('Top')), isTrue);
    final shown = await show(tester, tone: MonoToastTone.loading, action: undo);
    expect(hasFocus(tester, button('Top')), isTrue);
    shown.update(tone: MonoToastTone.danger, title: 'Changes not saved');
    await tester.pumpAndSettle();
    shown.close();
    await tester.pumpAndSettle();
    expect(hasFocus(tester, button('Top')), isTrue);
  });

  testWidgets('toast/keyboard toast/focus toast/target: Tab goes from the page to the toasts and back', (tester) async {
    await page(tester);
    await show(tester, action: undo);
    final order = [button('Top'), button('Bottom'), button('Undo'), close];
    for (final control in [...order, ...order]) {
      await tester.tab();
      expect(hasFocus(tester, control), isTrue, reason: '$control');
    }
    for (final control in [button('Undo'), button('Bottom'), button('Top'), close]) {
      await tester.tab(back: true);
      expect(hasFocus(tester, control), isTrue, reason: 'Back: $control');
    }
    final ring = find.descendant(of: close, matching: find.byWidgetPredicate((w) => w is FocusRing && w.show));
    expect(ring, findsOneWidget);
    for (final control in [button('Undo'), close]) {
      expect(tester.getSize(control).shortestSide, greaterThanOrEqualTo(24));
    }
    var actions = 0;
    toasts().closeAll();
    await tester.pumpAndSettle();
    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
      await show(
        tester,
        action: MonoToastAction(label: 'Undo', onPressed: () => actions++),
      );
      Focus.of(tester.element(find.text('Undo'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }
    expect(actions, 2);
  });

  testWidgets('toast/keyboard: F6 goes to the newest toast from each place, also from a dialog, and back', (
    tester,
  ) async {
    await page(tester);
    await tester.tab();
    unawaited(
      showMonoDialog(
        context: pageKey.currentContext!,
        title: 'Delete this file?',
        description: 'The file goes to the trash.',
        confirmLabel: 'Delete file',
        cancelLabel: 'Keep file',
      ),
    );
    await tester.pumpAndSettle();
    await show(tester, title: 'Old', action: undo);
    await show(tester, title: 'New', tone: MonoToastTone.danger);
    final newest = find.descendant(of: toast('New'), matching: close);
    await tester.tab();
    await tester.tab();
    expect(hasFocus(tester, button('Keep file')), isTrue, reason: 'Tab stays in the dialog');
    await tester.sendKeyEvent(LogicalKeyboardKey.f6);
    await tester.pumpAndSettle();
    expect(hasFocus(tester, newest), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.f6);
    await tester.pumpAndSettle();
    expect(hasFocus(tester, button('Keep file')), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.f6);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('New'), findsNothing);
    expect(find.text('Delete this file?'), findsOneWidget, reason: 'Escape closes only the toast');
    expect(hasFocus(tester, button('Keep file')), isTrue);
  });

  testWidgets('toast/focus-return toast/dismiss: Escape closes the toast, and the focus goes to its cause', (
    tester,
  ) async {
    var dismissals = 0;
    await page(
      tester,
      child: ToastPage(
        onBottom: () =>
            toasts().show(tone: MonoToastTone.success, title: 'Hidden', action: undo, onDismiss: () => dismissals++),
      ),
    );
    await tester.tab();
    await tester.tab();
    for (final close in [
      () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
      () => tester.sendKeyEvent(LogicalKeyboardKey.enter),
    ]) {
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.tab();
      expect(hasFocus(tester, button('Undo')), isTrue);
      await close();
      await tester.pumpAndSettle();
      expect(find.text('Hidden'), findsNothing);
      expect(hasFocus(tester, button('Bottom')), isTrue);
    }
    expect(dismissals, 1);
  });

  testWidgets('a toast from a page that closes in the same callback, with the focus in a field', (tester) async {
    await tester.pumpWidget(
      MonoApp(
        home: Builder(
          builder: (context) => Center(
            child: MonoButton(
              onPressed: () => Navigator.of(context).push(
                MonoPageRoute<void>(
                  builder: (context) => Column(
                    children: [
                      const MonoTextField(label: 'Name', autofocus: true),
                      MonoButton(
                        onPressed: () {
                          MonoToasts.of(context).show(tone: MonoToastTone.success, title: 'Saved');
                          Navigator.of(context).popUntil((route) => route.isFirst);
                        },
                        child: const Text('Save'),
                      ),
                    ],
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    expect(find.text('Saved'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 1));
  });

  testWidgets('toast/focus-return: with no cause, the focus goes to the start of the page', (tester) async {
    for (final hasHome in [true, false]) {
      final home = GlobalKey();
      Widget child({required bool hasTop}) {
        final page = ToastPage(hasTop: hasTop);
        return hasHome ? FocusHome(key: home, child: page) : page;
      }

      await tester.pumpMono(const SizedBox());
      await page(tester, child: child(hasTop: true));
      await tester.tab();
      await show(tester, tone: MonoToastTone.danger);
      await page(tester, child: child(hasTop: false));
      await tester.sendKeyEvent(LogicalKeyboardKey.f6);
      await tester.pumpAndSettle();
      expect(hasFocus(tester, close), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(ToastItem), findsNothing);
      final nearest = FocusHome.maybeOf(tester.element(find.text('Bottom')));
      expect(nearest, isNotNull, reason: 'Each page has a home, and a part of it can have its own one');
      expect(FocusManager.instance.primaryFocus, nearest);
    }
  });

  testWidgets('toast/focus-return: a result with no button gives the focus back', (tester) async {
    await page(tester);
    await tester.tab();
    final upload = await show(tester, tone: MonoToastTone.loading, title: 'Uploading 3 photos');
    await tester.sendKeyEvent(LogicalKeyboardKey.f6);
    await tester.pump();
    expect(hasFocus(tester, close), isTrue);
    upload.update(tone: MonoToastTone.success, title: '3 photos uploaded');
    await tester.pumpAndSettle();
    expect(hasFocus(tester, button('Top')), isTrue);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(ToastItem), findsNothing, reason: 'The timer runs');
  });

  testWidgets('toast/hover toast/press: the two buttons have the states of the button components', (tester) async {
    await page(tester);
    await show(tester, action: undo);
    final action = tester.widget<MonoButton>(button('Undo')), icon = tester.widget<MonoIconButton>(close);
    expect((action.variant, action.size), (MonoButtonVariant.outline, MonoButtonSize.sm));
    expect((icon.variant, icon.size), (MonoIconButtonVariant.ghost, MonoButtonSize.sm));
    final mono = tester.monoAt(close);
    expect(tester.getSize(button('Undo')).height, mono.size.controlSm);
    expect(tester.getSize(close).height, greaterThanOrEqualTo(mono.size.controlSm));
  });

  testWidgets('toast/motion toast/motion-stack: a toast comes 16 px up and fades, and the others move', (tester) async {
    await page(tester);
    await show(tester, title: 'First');
    final start = tester.getRect(find.text('First'));
    final mono = tester.monoAt(find.text('First'));
    double fade(String title) => tester
        .widget<FadeTransition>(find.ancestor(of: find.text(title), matching: find.byType(FadeTransition)).last)
        .opacity
        .value;
    final second = toasts().show(tone: MonoToastTone.success, title: 'Second');
    await tester.pump();
    expect(fade('Second'), 0);
    expect(tester.getRect(find.text('First')), start, reason: 'The move starts at the old place');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final middle = mono.easing.easeOut.transform(0.5);
    expect(fade('Second'), closeTo(middle, 0.01));
    expect(tester.getRect(toast('Second')).size, tester.getRect(toast('First')).size, reason: 'No scale');
    final up = start.top - tester.getRect(find.text('First')).top;
    final step = tester.getRect(toast('Second')).height + 10;
    expect(up, closeTo(step * mono.easing.easeInOut.transform(0.5), 0.5));
    await tester.pump(const Duration(milliseconds: 110));
    expect(start.top - tester.getRect(find.text('First')).top, moreOrLessEquals(step, epsilon: 0.01));
    expect(tester.getRect(surface.last).bottom, 784);

    second.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    expect(fade('Second'), closeTo(1 - mono.easing.easeIn.transform(0.5), 0.01));
    expect(tester.getRect(find.text('Second')).top, start.top, reason: 'A toast that goes out does not move');
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('Second'), findsNothing);
    expect(tester.getRect(find.text('First')).top, moreOrLessEquals(start.top, epsilon: 0.01));
  });

  testWidgets('toast/reduced-motion: only a fade, and the others go to their places immediately', (tester) async {
    await page(tester, around: desktop.copyWith(reducedMotion: true));
    await show(tester, title: 'First');
    final start = tester.getRect(find.text('First')).top;
    final second = toasts().show(tone: MonoToastTone.loading, title: 'Second');
    await tester.pump();
    final place = tester.getRect(find.text('Second'));
    final moved = tester.getRect(find.text('First')).top;
    expect(moved, lessThan(start));
    await tester.pump(const Duration(milliseconds: 75));
    expect(tester.getRect(find.text('Second')), place);
    expect(tester.getRect(find.text('First')).top, moved);
    final fade = tester
        .widget<FadeTransition>(find.ancestor(of: find.text('Second'), matching: find.byType(FadeTransition)).last)
        .opacity;
    expect(fade.value, inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 76));
    expect(fade.value, 1);
    second.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 101));
    await tester.pump();
    expect(find.text('Second'), findsNothing);
  });

  testWidgets('toast/no-direct-feedback: a toast calls no service of the platform', (tester) async {
    await page(tester);
    await expectNoPlatformFeedback(tester, () async {
      await show(tester, action: undo);
      await tester.tap(close);
      await tester.pumpAndSettle();
    });
  });

  testWidgets('the page goes away: the toast stays, and a toast of an old context shows', (tester) async {
    await page(tester);
    final all = toasts();
    await show(tester);
    Navigator.of(pageKey.currentContext!)
        .pushAndRemoveUntil(PageRouteBuilder<void>(pageBuilder: (_, _, _) => const Text('Next page')), (_) => false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Next page'), findsOneWidget);
    expect(find.text('Product hidden'), findsOneWidget);
    all.show(tone: MonoToastTone.info, title: 'Late');
    await tester.pump();
    expect(find.text('Late'), findsOneWidget);
  });

  testWidgets('the app goes away in the middle of an entrance, and a toast during a build', (tester) async {
    await page(tester);
    toasts().show(tone: MonoToastTone.success, title: 'Product hidden');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
    var isFirst = true;
    await page(
      tester,
      child: Builder(
        builder: (context) {
          if (isFirst) MonoToasts.of(context).show(tone: MonoToastTone.info, title: 'In a build');
          isFirst = false;
          return const ToastPage();
        },
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('In a build'), findsOneWidget);
  });

  testWidgets('toast/contrast: the texts and the icons have the contrast', (tester) async {
    for (final around in [phone, desktop]) {
      for (final brightness in Brightness.values) {
        await tester.pumpMono(const SizedBox());
        await page(tester, around: around.copyWith(brightness: brightness));
        for (final tones in [MonoToastTone.values.take(3), MonoToastTone.values.skip(3)]) {
          for (final tone in tones) {
            await show(tester, tone: tone, title: 'A result with ${tone.name}', text: 'A detail', action: undo);
          }
          await expectTextContrast(tester, reason: '$brightness');
          for (final icon in tester.widgetList<MonoIcon>(
            find.descendant(of: find.byType(ToastItem), matching: find.byType(MonoIcon)),
          )) {
            final color = icon.color;
            if (color == null) continue;
            final disc = tester
                .widgetList<DecoratedBox>(find.ancestor(of: find.byWidget(icon), matching: find.byType(DecoratedBox)))
                .first;
            final mono = tester.monoAt(close.first);
            final fill = Color.alphaBlend((disc.decoration as BoxDecoration).color!, mono.color.raised);
            final (a, b) = (color.computeLuminance() + 0.05, fill.computeLuminance() + 0.05);
            expect(a > b ? a / b : b / a, greaterThanOrEqualTo(3), reason: '${icon.icon} $brightness');
          }
          toasts().closeAll();
          await tester.pumpAndSettle();
        }
      }
    }
  });

  sizeTests(
    'toast',
    {'long texts': (_) => SizedBox(key: pageKey, height: 20)},
    examine: (tester, sample, around) async {
      await show(
        tester,
        tone: MonoToastTone.danger,
        title: 'The changes of the full project are not saved',
        text: 'The connection to the server stopped after 2 minutes.',
        action: MonoToastAction(label: 'Save the changes again', onPressed: () {}),
      );
      expect(tester.takeException(), isNull, reason: '$around');
      final box = tester.getRect(surface);
      expect(box.left >= 16 && box.right <= around.size.width - 16, isTrue, reason: '$around $box');
      toasts().closeAll();
      await tester.pumpAndSettle();
    },
  );

  // n/a toast/forced-colors: a phone and a desktop with Flutter have no forced colors.
  // n/a toast/tv: this package has no TV.
  // n/a toast/car: this package has no car display.
  // n/a toast/watch: this package has no watch.
  // n/a toast/xr: this package has no headset.
}

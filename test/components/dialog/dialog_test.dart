import 'dart:async';
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType, PointerDeviceKind, Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';

import '../../base/choice_form.dart';
import '../../common/common_tests.dart';
import '../../common/mac_text_input.dart';

const _desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);
const _tablet = Around(size: Windows.tablet);
const _phone = Around(size: Windows.phone);

/// A button that opens a dialog, and writes its result.
class _Opener extends StatelessWidget {
  const _Opener({
    super.key,
    this.name = 'Open',
    this.results,
    this.variant = MonoDialogVariant.destructive,
    this.title = 'Delete this file?',
    this.description = 'The file goes to the trash.',
    this.confirmLabel = 'Delete file',
    this.cancelLabel = 'Keep file',
    this.confirmEnabled = true,
    this.reason,
    this.onResult,
  });

  final String name;
  final List<bool>? results;
  final MonoDialogVariant variant;
  final String title;
  final String description;
  final String confirmLabel;
  final String cancelLabel;
  final bool confirmEnabled;
  final String? reason;
  final ValueChanged<bool>? onResult;

  Future<void> _open(BuildContext context) async {
    final result = await showMonoDialog(
      context: context,
      variant: variant,
      title: title,
      description: description,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      confirmEnabled: confirmEnabled,
      confirmDisabledReason: reason,
    );
    results?.add(result);
    onResult?.call(result);
  }

  @override
  Widget build(BuildContext context) => MonoButton(onPressed: () => unawaited(_open(context)), child: Text(name));
}

void main() {
  final open = find.widgetWithText(MonoButton, 'Open');
  final safe = find.widgetWithText(MonoButton, 'Keep file');
  final confirm = find.widgetWithText(MonoButton, 'Delete file');
  final title = find.text('Delete this file?');
  final surface = find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        ((widget.decoration as BoxDecoration).boxShadow?.length ?? 0) > 1,
  );
  bool hasFocus(WidgetTester tester, Finder finder) =>
      tester.semanticsOf(finder).flagsCollection.isFocused == Tristate.isTrue;

  Future<List<MonoMomentEvent>> show(
    WidgetTester tester, {
    Around around = _desktop,
    _Opener opener = const _Opener(),
    bool byKey = false,
  }) async {
    final moments = await tester.pumpMono(opener, around: around);
    if (byKey) {
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    } else {
      await tester.tap(open);
    }
    await tester.pumpAndSettle();
    return moments;
  }

  for (final (name, around) in [('desktop', _desktop), ('phone', _phone)]) {
    testWidgets('dialog/role dialog/title dialog/description: the route has the name of the title, then comes the text '
        '($name)', (tester) async {
      await show(tester, around: around);
      final spoken = tester.spoken();
      final start = spoken.lastIndexOf('Delete this file?');
      expect(spoken.sublist(start), containsAllInOrder(['Delete this file?', 'The file goes to the trash.']));
      expect(tester.semanticsOf(title).headingLevel, 2);
      final route = tester.getSemantics(
        find.byWidgetPredicate((widget) => widget is Semantics && (widget.properties.namesRoute ?? false)).last,
      );
      expect(route, isSemantics(label: 'Delete this file?', scopesRoute: true, namesRoute: true));
    });

    testWidgets('dialog/initial-focus: the focus goes to the safe action ($name)', (tester) async {
      await show(tester, around: around);
      expect(hasFocus(tester, safe), isTrue, reason: 'After a press');
      expect(tester.widgetList<FocusRing>(find.byType(FocusRing)).any((ring) => ring.show), isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(hasFocus(tester, safe), isTrue, reason: 'After a key');
    });

    testWidgets('dialog/focus-stays: Tab moves the focus only between the actions ($name)', (tester) async {
      await show(tester, around: around);
      for (final (back, action) in [(false, confirm), (false, safe), (true, confirm), (true, safe)]) {
        await tester.tab(back: back);
        expect(hasFocus(tester, action), isTrue);
      }
    });

    testWidgets('dialog/inert: a screen reader and a press do not get to the page behind ($name)', (tester) async {
      final moments = await show(tester, around: around);
      expect(tester.spoken(), isNot(contains('Open')));
      final count = moments.length;
      await tester.tap(open, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(moments.skip(count).where((event) => event.moment == MonoMoment.press), isEmpty);
    });

    testWidgets('dialog/escape dialog/safe-action dialog/confirm-action: each close gives its result ($name)', (
      tester,
    ) async {
      final results = <bool>[];
      await tester.pumpMono(_Opener(results: results), around: around);
      for (final (close, result) in <(Future<void> Function(), bool)>[
        (() => tester.sendKeyEvent(LogicalKeyboardKey.escape), false),
        (() => tester.tap(safe), false),
        (() => tester.tap(confirm), true),
        (() => tester.systemBack(), false),
      ]) {
        results.clear();
        await tester.tap(open);
        await tester.pumpAndSettle();
        expect(title, findsOneWidget);
        await close();
        await tester.pumpAndSettle();
        expect(title, findsNothing);
        expect(results, [result]);
      }
    });

    testWidgets('dialog/confirm-action: two quick presses confirm one time and close only the dialog ($name)', (
      tester,
    ) async {
      final results = <bool>[];
      await show(
        tester,
        around: around,
        opener: _Opener(results: results),
      );
      final place = tester.getCenter(confirm);
      await tester.tapAt(place);
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tapAt(place);
      await tester.pumpAndSettle();
      expect(results, [true]);
      expect(open, findsOneWidget);
    });

    testWidgets('dialog/return-focus: the focus goes back to the control that opened the dialog ($name)', (
      tester,
    ) async {
      await tester.pumpMono(
        const Column(
          children: [
            _Opener(name: 'First'),
            _Opener(),
          ],
        ),
        around: around,
      );
      await tester.tap(open);
      await tester.pumpAndSettle();
      await tester.tap(safe);
      await tester.pumpAndSettle();
      expect(hasFocus(tester, open), isTrue, reason: 'After a press');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(hasFocus(tester, open), isTrue, reason: 'After a key');
    });

    testWidgets('dialog/lost-origin: when the row goes away, the focus goes to the next one, then to the previous one '
        '($name)', (tester) async {
      final rows = ValueNotifier(['One', 'Two', 'Three']);
      addTearDown(rows.dispose);
      await tester.pumpMono(
        ValueListenableBuilder(
          valueListenable: rows,
          builder: (context, names, _) => Column(
            children: [
              for (final row in names)
                _Opener(key: ValueKey(row), name: row, onResult: (_) => rows.value = [...rows.value]..remove(row)),
            ],
          ),
        ),
        around: around,
      );
      Finder row(String name) => find.widgetWithText(MonoButton, name);
      for (final (name, next) in [('Two', 'Three'), ('Three', 'One')]) {
        for (final control in [row(name), confirm]) {
          focusIn(tester, control);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
        }
        expect(row(name), findsNothing);
        expect(hasFocus(tester, row(next)), isTrue);
      }
    });

    testWidgets('dialog/moment: open, press for each action, and close ($name)', (tester) async {
      final moments = await show(tester, around: around);
      final press = moment(MonoMoment.press, 'button');
      final opens = moment(MonoMoment.open, 'dialog'), closes = moment(MonoMoment.close, 'dialog');
      expect(moments.map((event) => event.moment), [MonoMoment.press, MonoMoment.open]);
      expect(moments.last, opens);
      moments.clear();
      await tester.tap(confirm);
      expect(moments.map((event) => event.moment), [press.moment, MonoMoment.close], reason: 'At the first frame');
      expect(moments.last, closes);
      await tester.pumpAndSettle();
      expect(moments, hasLength(2));
      await tester.tap(open);
      await tester.pumpAndSettle();
      moments.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(moments, [closes]);
    });

    testWidgets('dialog/disabled: a disabled action does nothing, and the dialog tells why ($name)', (tester) async {
      final results = <bool>[];
      final moments = await show(
        tester,
        around: around,
        opener: _Opener(results: results, confirmEnabled: false, reason: 'Select a folder first'),
      );
      expect(find.text('Select a folder first'), findsOneWidget);
      expect(tester.semanticsOf(confirm).flagsCollection.isEnabled, Tristate.isFalse);
      expect(tester.semanticsOf(confirm).hint, 'Select a folder first');
      final opacity = tester
          .widgetList<Opacity>(find.descendant(of: confirm, matching: find.byType(Opacity)))
          .map((widget) => widget.opacity);
      expect(opacity, contains(tester.monoAt(confirm).opacity.disabled));
      moments.clear();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(title, findsOneWidget);
      expect(results, isEmpty);
      expect(moments, isEmpty);
    });

    testWidgets('dialog/axes dialog/direction: the dialog has the theme and the direction of its place ($name)', (
      tester,
    ) async {
      final brightness = ValueNotifier(Brightness.dark);
      addTearDown(brightness.dispose);
      await tester.pumpMono(
        ValueListenableBuilder(
          valueListenable: brightness,
          builder: (context, value, _) => MonoTheme(
            brightness: value,
            child: const Directionality(textDirection: TextDirection.rtl, child: _Opener()),
          ),
        ),
        around: around,
      );
      await tester.tap(open);
      await tester.pumpAndSettle();
      final dark = tester.monoAt(title).color.raised;
      final window = around.size.width;
      expect(tester.getRect(title).right, greaterThan(window / 2), reason: 'The title starts at the right');
      if (name == 'desktop') {
        expect(tester.getRect(confirm).right, lessThan(tester.getRect(safe).left));
        expect(tester.getRect(confirm).left, moreOrLessEquals(tester.getRect(surface).left + 20, epsilon: 0.5));
      }
      brightness.value = Brightness.light;
      await tester.pumpAndSettle();
      expect(tester.monoAt(title).color.raised, isNot(dark), reason: 'The open dialog follows a change');
    });

    testWidgets('dialog/no-direct-feedback: the dialog calls no service of the platform ($name)', (tester) async {
      await tester.pumpMono(const _Opener(), around: around);
      await expectNoPlatformFeedback(tester, () async {
        await tester.tap(open);
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(4, 4));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      });
    });
  }

  testWidgets(
    'dialog/variant dialog/two-actions dialog/action-name dialog/destructive-sign: the actions have their looks '
    'and their labels',
    (tester) async {
      for (final (variant, look) in [
        (MonoDialogVariant.confirm, MonoButtonVariant.primary),
        (MonoDialogVariant.destructive, MonoButtonVariant.destructive),
      ]) {
        await show(
          tester,
          opener: _Opener(key: ValueKey(variant), variant: variant),
        );
        expect(tester.widget<MonoButton>(safe).variant, MonoButtonVariant.ghost);
        expect(tester.widget<MonoButton>(confirm).variant, look);
        await tester.tap(safe);
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets('dialog/scroll-lock: the page behind does not scroll', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpMono(
      ListView(controller: scroll, children: const [_Opener(), SizedBox(height: 4000)]),
      around: _desktop,
      alignment: null,
    );
    await tester.tap(open);
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(100, 600), const Offset(0, -300));
    final mouse = TestPointer(9, PointerDeviceKind.mouse)..hover(const Offset(100, 600));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 300)));
    await tester.pumpAndSettle();
    expect(scroll.offset, 0);
  });

  testWidgets('dialog/return-focus: the focus stays where the app moved it after the close', (tester) async {
    final field = FocusNode();
    addTearDown(field.dispose);
    await tester.pumpMono(
      Column(
        children: [
          _Opener(onResult: (_) => field.requestFocus()),
          MonoButton(focusNode: field, onPressed: () {}, child: const Text('Next')),
        ],
      ),
      around: _desktop,
    );
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(field.hasPrimaryFocus, isTrue);
  });

  testWidgets('dialog/return-menu: after an item of a closed menu, the focus goes to the trigger of the menu', (
    tester,
  ) async {
    late BuildContext page;
    final trigger = FocusNode();
    addTearDown(trigger.dispose);
    await tester.pumpMono(
      Builder(
        builder: (context) {
          page = context;
          return MonoButton(focusNode: trigger, onPressed: () {}, child: const Text('More'));
        },
      ),
      around: _desktop,
    );
    // The menu gives the focus to its trigger, and then its item opens the dialog.
    trigger.requestFocus();
    await tester.pump();
    unawaited(
      showMonoDialog(
        context: page,
        title: 'Delete this file?',
        description: 'The file goes to the trash.',
        confirmLabel: 'Delete file',
        cancelLabel: 'Keep file',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(safe);
    await tester.pumpAndSettle();
    expect(trigger.hasPrimaryFocus, isTrue);
  });

  testWidgets('dialog/scrim dialog/container dialog/spacing dialog/type dialog/density dialog/width dialog/tablet: the '
      'look in the center of the window', (tester) async {
    for (final (around, button) in [(_desktop, 32.0), (_tablet, 44.0)]) {
      for (final brightness in Brightness.values) {
        await tester.pumpMono(const SizedBox());
        await show(tester, around: around.copyWith(brightness: brightness));
        final mono = tester.monoAt(title);
        final box = tester.getRect(surface);
        expect(box.width, 440);
        expect(box.center.dx, around.size.width / 2);
        expect(box.center.dy, moreOrLessEquals(around.size.height / 2, epsilon: 0.5));
        final look = tester.widget<DecoratedBox>(surface).decoration as BoxDecoration;
        expect(look.color, mono.color.raised);
        expect(look.boxShadow, mono.shadow.overlay);
        expect(look.borderRadius, BorderRadius.circular(mono.radius.lg));
        expect(mono.radius.lg, around.density == MonoDensity.pointer ? 12 : 14);
        final barrier = tester.widget<ModalBarrier>(find.byType(ModalBarrier).last);
        expect(barrier.color, mono.color.scrim);

        final text = find.text('The file goes to the trash.');
        expect(tester.getRect(title).topLeft, box.topLeft + const Offset(20, 20));
        expect(tester.getRect(text).top - tester.getRect(title).bottom, 6);
        expect(tester.getRect(safe).top - tester.getRect(text).bottom, 16);
        final titleStyle = tester.renderObject<RenderParagraph>(title).text.style!;
        final textStyle = tester.renderObject<RenderParagraph>(text).text.style!;
        expect(
          (titleStyle.fontSize, titleStyle.fontWeight, titleStyle.color),
          (mono.fontSize.title3, mono.fontWeight.strong, mono.color.fgStrong),
        );
        expect((textStyle.fontSize, textStyle.color), (mono.fontSize.small, mono.color.fg2));

        // dialog/footer: the actions are at the end side, and the confirm action is last.
        expect(tester.getRect(confirm).right, box.right - 20);
        expect(tester.getRect(confirm).bottom, box.bottom - 20);
        expect(tester.getRect(confirm).left - tester.getRect(safe).right, 8);
        expect((tester.getSize(safe).height, tester.getSize(confirm).height), (button, button));
        await tester.tap(safe);
        await tester.pumpAndSettle();
      }
    }
  });

  testWidgets('dialog/type text/user-size: the title takes 60 % of the change of the text size', (tester) async {
    // At 200 %, the title has the size of the body text.
    for (final (textSize, size) in [(1.1, 17 * 1.06), (2.0, 16 * 2.0)]) {
      await show(tester, around: _phone.copyWith(textSize: textSize));
      final shown = tester.renderObject<RenderParagraph>(title);
      expect(shown.textScaler.scale(shown.text.style!.fontSize!), moreOrLessEquals(size));
      await tester.tap(safe);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('dialog/footer: two long labels go on two lines at the end side', (tester) async {
    await show(
      tester,
      around: _tablet.copyWith(textSize: 2),
      opener: const _Opener(cancelLabel: 'Keep the file in this folder', confirmLabel: 'Delete the file now'),
    );
    final first = tester.getRect(find.widgetWithText(MonoButton, 'Keep the file in this folder'));
    final last = tester.getRect(find.widgetWithText(MonoButton, 'Delete the file now'));
    expect(last.top - first.bottom, 8);
    expect(last.right, first.right);
  });

  testWidgets('dialog/overflow: a text that is higher than the window scrolls, and the dialog stays in the window', (
    tester,
  ) async {
    const long = _Opener(
      description:
          'The file goes to the trash. All people that have a link to the file see a page that tells them that the file is '
          'not there. You can bring the file back from the trash for a period of 30 days. After this period, no person can '
          'bring it back, and all comments of the file are also away. A copy in a different folder stays.',
    );
    for (final around in [
      const Around(size: Size(800, 300), density: MonoDensity.pointer, textSize: 2),
      const Around(size: Windows.narrow, textSize: 2),
      const Around(size: Windows.landscape, textSize: 2),
    ]) {
      await tester.pumpMono(const SizedBox());
      await show(tester, around: around, opener: long);
      expect(tester.takeException(), isNull);
      final isSheet = surface.evaluate().isEmpty;
      final box = isSheet ? tester.getRect(safe) : tester.getRect(surface);
      expect(box.top, greaterThanOrEqualTo(0));
      expect(box.bottom, lessThanOrEqualTo(around.size.height));
      expect(find.byType(Scrollable).hitTestable(), findsWidgets);
      await tester.scrollUntilVisible(confirm, 60, scrollable: find.byType(Scrollable).last);
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(title, findsNothing);
    }
  });

  testWidgets('dialog/overflow: the dialog stays above the keyboard', (tester) async {
    await show(tester, around: const Around(size: Windows.tablet, keyboard: 500));
    expect(tester.getRect(surface).center.dy, moreOrLessEquals((1194 - 500) / 2, epsilon: 0.5));
  });

  testWidgets('dialog/phone dialog/footer-phone: a bottom sheet with a handle and with large actions', (tester) async {
    for (final size in [Windows.phone, Windows.narrow]) {
      await tester.pumpMono(const SizedBox());
      await show(
        tester,
        around: Around(size: size, padding: const EdgeInsets.only(bottom: 34)),
      );
      final mono = tester.monoAt(title);
      expect(tester.getRect(title).left, 16);
      final [first, last] = [tester.getRect(confirm), tester.getRect(safe)];
      expect((first.left, first.width), (16, size.width - 32));
      expect((last.left, last.width), (16, size.width - 32));
      expect(last.top - first.bottom, 12, reason: 'The confirm action is first');
      expect((first.height, last.height), (mono.size.controlLg, mono.size.controlLg));
      expect(first.top - tester.getRect(find.text('The file goes to the trash.')).bottom, 16);
      expect(last.bottom, size.height - 34 - 16, reason: 'Above the safe area');
      expect(tester.widget<MonoButton>(safe).variant, MonoButtonVariant.ghost);
      await tester.tap(safe);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('dialog/phone: also in a window less than 768 px wide on a computer', (tester) async {
    await show(
      tester,
      around: const Around(size: Size(767, 900), density: MonoDensity.pointer),
    );
    expect(tester.getRect(confirm).top, lessThan(tester.getRect(safe).top));
    await tester.tap(safe);
    await tester.pumpAndSettle();
    await show(
      tester,
      around: const Around(size: Size(768, 900), density: MonoDensity.pointer),
    );
    expect(tester.getRect(confirm).top, tester.getRect(safe).top);
  });

  testWidgets('dialog/phone-close: a drag down, a press on the scrim, and Back close the sheet with no change', (
    tester,
  ) async {
    final results = <bool>[];
    await tester.pumpMono(_Opener(results: results), around: _phone);
    for (final close in <Future<void> Function()>[
      () => tester.fling(title, const Offset(0, 160), 1200),
      () => tester.tapAt(const Offset(200, 60)),
      () => tester.systemBack(),
    ]) {
      await tester.tap(open);
      await tester.pumpAndSettle();
      await close();
      await tester.pumpAndSettle();
      expect(title, findsNothing);
    }
    expect(results, [false, false, false]);
  });

  testWidgets('dialog/phone-close: on a computer, a press on the scrim does not close the dialog', (tester) async {
    await show(tester);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(title, findsOneWidget);
    expect(hasFocus(tester, safe), isTrue);
  });

  testWidgets('dialog/focus dialog/target: the ring is around the focused action', (tester) async {
    await show(tester, byKey: true);
    final rings = find.descendant(of: safe, matching: find.byWidgetPredicate((w) => w is FocusRing && w.show));
    expect(rings, findsOneWidget);
    expect(tester.getSize(safe).height, greaterThanOrEqualTo(24));
  });

  testWidgets('dialog/motion dialog/direction-motion: the dialog scales from its center and fades, with its scrim', (
    tester,
  ) async {
    await tester.pumpMono(const _Opener(), around: _desktop);
    await tester.tap(open);
    await tester.pump();
    final mono = tester.monoAt(open);
    double scale() => tester.getRect(surface).width / 440;
    double fade() => tester
        .widget<FadeTransition>(find.ancestor(of: surface, matching: find.byType(FadeTransition)).first)
        .opacity
        .value;
    double scrim() => tester.widget<ModalBarrier>(find.byType(ModalBarrier).last).color!.a / mono.color.scrim.a;
    await tester.pump(const Duration(milliseconds: 1));
    expect(scale(), closeTo(0.96, 0.003));
    await tester.pump(const Duration(milliseconds: 99));
    final middle = mono.easing.easeOut.transform(0.5);
    expect(fade(), closeTo(middle, 0.01));
    expect(scale(), closeTo(0.96 + 0.04 * middle, 0.001));
    expect(scrim(), closeTo(middle, 0.02));
    expect(tester.getRect(surface).center.dx, 640);
    expect(tester.getRect(surface).center.dy, moreOrLessEquals(400, epsilon: 0.5));
    await tester.pump(const Duration(milliseconds: 100));
    expect((fade(), scale()), (1, 1));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    expect(fade(), inExclusiveRange(0, 1));
    expect(scale(), inExclusiveRange(0.96, 1));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pump();
    expect(title, findsNothing);
  });

  testWidgets('dialog/motion-phone: the sheet comes up from the bottom edge and goes down', (tester) async {
    await tester.pumpMono(const _Opener(), around: _phone);
    await tester.tap(open);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final start = tester.getRect(title).top;
    await tester.pump(const Duration(milliseconds: 100));
    final middle = tester.getRect(title).top;
    expect(middle, lessThan(start));
    await tester.pumpAndSettle();
    final end = tester.getRect(title).top;
    expect(end, lessThan(middle));
    await tester.tap(safe);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.getRect(title).top, greaterThan(end));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(title, findsNothing);
  });

  testWidgets('dialog/motion-reduced: only a fade, in 150 ms and out 100 ms', (tester) async {
    await tester.pumpMono(const _Opener(), around: _desktop.copyWith(reducedMotion: true));
    await tester.tap(open);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    expect(tester.getSize(surface).width, 440);
    expect(find.ancestor(of: surface, matching: find.byType(ScaleTransition)), findsNothing);
    final fade = tester.widget<FadeTransition>(find.ancestor(of: surface, matching: find.byType(FadeTransition)).first);
    expect(fade.opacity.value, inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 76));
    expect(fade.opacity.value, 1);
    await tester.tap(safe);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 101));
    await tester.pump();
    expect(title, findsNothing);

    await tester.pumpMono(const SizedBox());
    await tester.pumpMono(const _Opener(), around: _phone.copyWith(reducedMotion: true));
    await tester.tap(open);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final place = tester.getRect(title);
    await tester.pumpAndSettle();
    expect(tester.getRect(title), place, reason: 'The sheet does not move');
  });

  testWidgets('dialog/layer: the dialog is above the page of an inner navigator, and a toast is above the dialog', (
    tester,
  ) async {
    await tester.pumpMono(
      Navigator(
        onGenerateRoute: (_) => PageRouteBuilder<void>(pageBuilder: (_, _, _) => const Center(child: _Opener())),
      ),
      around: _desktop,
      alignment: null,
    );
    await tester.tap(open);
    await tester.pumpAndSettle();
    expect(
      Navigator.of(tester.element(title)),
      Navigator.of(tester.element(open), rootNavigator: true),
      reason: 'The bars of an app shell are below the dialog. The layer of the toasts is above this navigator.',
    );
  });

  testWidgets('dialog/foldable: the dialog stays on the side of the fold that opened it', (tester) async {
    const size = Size(1200, 900);
    for (final (alignment, isStart) in [(Alignment.topLeft, true), (Alignment.topRight, false)]) {
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              displayFeatures: const [
                DisplayFeature(
                  bounds: Rect.fromLTRB(590, 0, 610, 900),
                  type: DisplayFeatureType.hinge,
                  state: DisplayFeatureState.postureFlat,
                ),
              ],
            ),
            child: Navigator(
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (_, _, _) => Align(alignment: alignment, child: const _Opener()),
              ),
            ),
          ),
        ),
        around: const Around(size: size),
        alignment: null,
      );
      tester.view.displayFeatures = [
        DisplayFeature(
          bounds: Rect.fromLTRB(
            590 * tester.view.devicePixelRatio,
            0,
            610 * tester.view.devicePixelRatio,
            900 * tester.view.devicePixelRatio,
          ),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.postureFlat,
        ),
      ];
      addTearDown(tester.view.resetDisplayFeatures);
      await tester.pumpAndSettle();
      await tester.tap(open);
      await tester.pumpAndSettle();
      final box = tester.getRect(surface);
      expect(isStart ? box.right <= 590 : box.left >= 610, isTrue, reason: '$box');
      await tester.tap(safe);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('dialog/surfaces: a phone and a computer have the same title, text, and actions', (tester) async {
    for (final around in [_desktop, _tablet, _phone]) {
      await tester.pumpMono(const SizedBox());
      await show(tester, around: around);
      expect([title, find.text('The file goes to the trash.'), safe, confirm], everyElement(findsOneWidget));
      await tester.tap(safe);
      await tester.pumpAndSettle();
    }
  });

  testWidgets(
    'dialog/lost-origin: a row of a sheet goes away, and after a key the focus goes to the next row of the sheet',
    (tester) async {
      final rows = ValueNotifier(['One', 'Two', 'Three']);
      addTearDown(rows.dispose);
      await tester.pumpMono(
        Builder(
          builder: (context) => MonoButton(
            onPressed: () => unawaited(
              showMonoSheet<void>(
                context: context,
                title: 'Files',
                builder: (context) => ValueListenableBuilder(
                  valueListenable: rows,
                  builder: (context, names, _) => Column(
                    children: [
                      for (final row in names)
                        _Opener(
                          key: ValueKey(row),
                          name: row,
                          onResult: (_) => rows.value = [...rows.value]..remove(row),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
        around: _phone,
      );
      await tester.tap(open);
      await tester.pumpAndSettle();
      final focused = <String, bool>{};
      for (final (row, next, byKey) in [('One', 'Two', true), ('Two', 'Three', false)]) {
        for (final button in [find.widgetWithText(MonoButton, row), confirm]) {
          if (byKey) {
            focusIn(tester, button);
            await tester.pump();
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          } else {
            await tester.tap(button);
          }
          await tester.pumpAndSettle();
        }
        expect(find.text('Files'), findsOneWidget, reason: 'The sheet stays');
        expect(find.text(row), findsNothing);
        focused[next] = hasFocus(tester, find.widgetWithText(MonoButton, next));
      }
      // After a press, the user did not select the next row, and Space must not press it.
      expect(focused, {'Two': true, 'Three': false});
    },
  );

  testWidgets('dialog/focus-stays: on macOS, Tab stays in the dialog, and then it goes through the text fields again', (
    tester,
  ) async {
    await tester.pumpMono(
      const Column(
        children: [
          MonoTextField(label: 'Before'),
          _Opener(),
          MonoTextField(label: 'After'),
        ],
      ),
      around: _desktop,
    );
    for (final byCommand in [false, true]) {
      focusIn(tester, find.byType(EditableText).first);
      await tester.pump();
      await tester.step(byCommand: byCommand);
      expect(focusedName, 'Open');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(focusedName, 'Keep file');
      expect(await tester.wayOfTab(), ['Delete file', 'Keep file']);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(await tester.wayOfTab(byCommand: byCommand), ['After', 'Before', 'Open']);
      expect(await tester.wayOfTab(back: true, byCommand: byCommand), ['Open', 'Before', 'After']);
    }
  }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));

  testWidgets('the page goes away while the dialog is open', (tester) async {
    await tester.pumpMono(const _Opener(), around: _desktop);
    await tester.tap(open);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpMono(const SizedBox(), around: _desktop, settle: false);
    await tester.pump(const Duration(milliseconds: 60));
    if (safe.evaluate().isNotEmpty) await tester.tap(safe);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final (name, around) in [('desktop', _desktop), ('phone', _phone)]) {
    group(name, () {
      backTests(
        'dialog',
        page: (context) => const _Opener(),
        open: (tester) => tester.tap(open),
        surface: () => title,
        around: around,
      );
    });
  }

  for (final (name, around) in [('desktop', _desktop), ('phone', _phone)]) {
    group(name, () {
      changeTests(
        'dialog',
        page: (context) => const _Opener(),
        open: (tester) => tester.tap(open),
        content: () => title,
        around: around,
      );
    });
  }

  // n/a dialog/forced-colors: a phone and a desktop with Flutter have no forced colors.
  // n/a dialog/tv: this package has no TV.
  // n/a dialog/car: this package has no car display.
  // n/a dialog/watch: this package has no watch.
  // n/a dialog/xr: this package has no headset.

  Future<void> openIt(WidgetTester tester, String sample, Around around) async {
    await tester.ensureVisible(find.byType(MonoButton).first);
    await tester.tap(find.byType(MonoButton).first);
    await tester.pumpAndSettle();
    expect(find.byType(MonoButton), findsNWidgets(3), reason: '$sample: $around');
    expect(tester.takeException(), isNull, reason: '$sample: $around');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
  }

  sizeTests('dialog', {
    'long labels': (_) => const _Opener(
      title: 'Delete the documents of the full project?',
      description: 'The documents go to the trash for 30 days, and all people with a link see an empty page.',
      confirmLabel: 'Delete the documents of this project now',
      cancelLabel: 'Keep the documents of this project for now',
    ),
    'a cause': (_) => const _Opener(confirmEnabled: false, reason: 'Ask the owner of the project for the permission.'),
  }, examine: openIt);
  for (final (name, around) in [('desktop', _desktop), ('phone', _phone)]) {
    for (final brightness in Brightness.values) {
      testWidgets('dialog/type: the texts have the contrast ($name, ${brightness.name})', (tester) async {
        await show(
          tester,
          around: around.copyWith(brightness: brightness),
          opener: const _Opener(confirmEnabled: false, reason: 'Ask the owner of the project.'),
        );
        await expectTextContrast(tester, reason: name);
        await tester.picture('dialog-$name-${brightness.name}');
      });
    }
  }
}

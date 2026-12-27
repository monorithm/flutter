import 'dart:ui' show PointerDeviceKind, Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/motion.dart';
import 'package:monorithm_ui/src/base/press_scale.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/stepper/stepper.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/theme/mono_theme.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

// n/a stepper/use: the app selects the component.

const _long = 'A text that is much longer than the space, as a translation can have it';

String _nights(num value) => value == 1 ? '1 night' : '$value nights';
// A word that is longer than the usual space of a number.
String _longNights(num value) => '$value \u00dcbernachtungen';

void main() {
  final samples = <String, WidgetBuilder>{
    'plain': (_) => const MonoStepper(label: _long, max: 9, help: _long),
    'format': (_) => const MonoStepper(label: 'Nights', min: 1, max: 14, initialValue: 2, format: _nights),
    'error': (_) => const MonoStepper(label: 'Rooms', min: 1, max: 5, initialValue: 3, error: _long),
    'disabled': (_) => const MonoStepper(label: 'Quantity', initialValue: 2, enabled: false, disabledReason: _long),
    'long number': (_) =>
        const MonoStepper(label: 'Aufenthalt', max: 14, initialValue: 12, format: _longNights, help: _long),
  };
  sizeTests('stepper', samples);
  targetTests('stepper', samples);
  contrastTests('stepper', {...samples}..remove('disabled'));

  Finder button(int index) => find.byType(Pressable).at(index);
  final minus = button(0), plus = button(1);
  final control = find.byWidgetPredicate(
    (widget) => widget is SmoothBox && widget.position == DecorationPosition.foreground,
  );
  Color line(WidgetTester tester) => (tester.widget<SmoothBox>(control).decoration.border! as Border).top.color;
  double opacity(WidgetTester tester, Finder finder) => tester
      .widgetList<Opacity>(find.ancestor(of: finder, matching: find.byType(Opacity)))
      .fold(1, (all, widget) => all * widget.opacity);
  Finder icon(int index) => find.byType(MonoIcon).at(index);

  group('stepper: the number', () {
    testWidgets('stepper/limits: the number stays in the limits, and a press at a limit does nothing', (tester) async {
      final changes = <int>[];
      await tester.pumpMono(MonoStepper(label: 'Guests', min: 1, max: 3, initialValue: 2, onChanged: changes.add));
      await tester.tap(plus);
      await tester.pumpAndSettle();
      final disabled = tester.element(plus).mono.opacity.disabled;
      expect((opacity(tester, icon(0)), opacity(tester, icon(1))), (1.0, disabled));
      await tester.tap(plus);
      await tester.pump();
      expect(changes, [3]);
      await tester.tap(minus);
      await tester.tap(minus);
      await tester.tap(minus);
      await tester.pumpAndSettle();
      expect(changes, [3, 2, 1]);
      expect((opacity(tester, icon(0)), opacity(tester, icon(1))), (disabled, 1.0));
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('stepper/limits: a new limit corrects a number of the stepper, and the app gets it one time', (
      tester,
    ) async {
      final changes = <int>[];
      Widget page(int max, {int? value}) =>
          MonoStepper(label: 'Quantity', max: max, value: value, initialValue: 8, onChanged: changes.add);
      final moments = await tester.pumpMono(page(9));
      await tester.pumpMono(page(4), moments: moments);
      expect(find.text('4'), findsOneWidget);
      expect(changes, [4]);
      await tester.pumpMono(page(9), moments: moments);
      expect(find.text('4'), findsOneWidget);
      expect(changes, [4]);
      expect(moments, isEmpty);
      // The app controls its number.
      await tester.pumpMono(page(9, value: 8), moments: moments);
      await tester.pumpMono(page(4, value: 8), moments: moments);
      expect(find.text('8'), findsOneWidget);
      expect(changes, [4]);
    });

    testWidgets('stepper/limits: a first number out of the limits stays until the next press', (tester) async {
      final changes = <int>[];
      await tester.pumpMono(MonoStepper(label: 'Quantity', max: 1, initialValue: 3, onChanged: changes.add));
      expect(find.text('3'), findsOneWidget);
      expect(changes, isEmpty);
      await tester.tap(plus);
      await tester.tap(minus);
      await tester.pump();
      expect(changes, [1]);
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('a step with decimals has no error of a sum, and the type of the number stays', (tester) async {
      final changes = <num>[];
      await tester.pumpMono(MonoStepper<double>(label: 'Hours', step: 0.1, max: 0.35, onChanged: changes.add));
      for (var i = 0; i < 4; i++) {
        await tester.tap(plus);
      }
      await tester.pump();
      expect(changes, [0.1, 0.2, 0.3, 0.35]);
      expect(find.text('0.35'), findsOneWidget);
      await tester.pumpMono(const MonoStepper(key: ValueKey(1), label: 'Hours', max: 8, step: 0.5, initialValue: 1.5));
      expect(find.text('1.5'), findsOneWidget);
      await tester.tap(plus);
      await tester.pump();
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('stepper/limits: a step on a decimal number is one step, with no error of the sum', (tester) async {
      final minusOne = minus;
      for (final (first, step, press, results) in [
        (1234567890123.0, null, plus, [1234567890124.0, 1234567890125.0]),
        (1000000.1, 0.1, plus, [1000000.2, 1000000.3, 1000000.4]),
        (0.0, 1e-7, plus, [1e-7, 2e-7, 3e-7]),
        (0.0, 1 / 3, plus, [1 / 3, 2 / 3, 1.0]),
        (0.1 + 0.2, 0.3, minusOne, [0.0]),
        (0.75, 0.25, minusOne, [0.5, 0.25, 0.0]),
      ]) {
        final changes = <double>[];
        await tester.pumpMono(
          MonoStepper<double>(
            key: ValueKey(first),
            label: 'Hours',
            initialValue: first,
            step: step,
            onChanged: changes.add,
          ),
        );
        for (final _ in results) {
          await tester.tap(press);
          await tester.pump();
        }
        expect(changes, results);
        await tester.pumpMono(const SizedBox());
      }
    });

    testWidgets('stepper/limits: the maximum wins when it is below the minimum', (tester) async {
      final form = TestForm();
      Widget page(int max) => FormScope(
        registry: form,
        child: MonoStepper(label: 'Quantity', name: 'quantity', min: 1, max: max, initialValue: 3),
      );
      await tester.pumpMono(page(5));
      await tester.pumpMono(page(0));
      expect(form.values, {'quantity': 0});
      expect(find.text('0'), findsOneWidget);
      await tester.tap(plus);
      await tester.tap(minus);
      await tester.pump();
      expect(form.values, {'quantity': 0});
      // Also at the start.
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(const MonoStepper(label: 'Quantity', min: 1, max: 0));
      expect(find.text('0'), findsOneWidget);
    });

    testWidgets('a step of zero or less is an error, and an infinite maximum is no maximum', (tester) async {
      expect(() => MonoStepper(label: 'Quantity', step: int.parse('0')), throwsAssertionError);
      expect(() => MonoStepper(label: 'Quantity', step: double.parse('-1')), throwsAssertionError);
      await tester.pumpMono(
        MonoStepper<double>(label: 'Hours', max: double.infinity, format: (value) => '${value.round()} h'),
      );
      await tester.tap(plus);
      await tester.pump();
      expect(find.text('1 h'), findsOneWidget);
    });

    testWidgets('two presses in one frame change the number two times, also when the app controls it', (tester) async {
      var value = 1;
      final changes = <int>[];
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) => MonoStepper(
            label: 'Quantity',
            value: value,
            onChanged: (next) {
              changes.add(next);
              setState(() => value = next);
            },
          ),
        ),
      );
      await tester.tap(plus);
      await tester.tap(plus);
      await tester.tap(minus);
      await tester.pump();
      expect(changes, [2, 3, 2]);
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('stepper/minus: a negative number has the true minus sign, and the form gets the plain number', (
      tester,
    ) async {
      final form = TestForm();
      Widget page(num value, {String Function(num value)? format}) => FormScope(
        registry: form,
        child: MonoStepper<num>(label: 'Level', name: 'level', min: -5, max: 5, value: value, format: format),
      );
      await tester.pumpMono(page(-2));
      expect(find.text('\u22122'), findsOneWidget);
      expect(form.values, {'level': -2});
      expect(tester.widget<Text>(find.text('\u22122')).textDirection, TextDirection.ltr);
      await tester.pumpMono(page(-0.0));
      expect(find.text('0'), findsOneWidget);
      await tester.pumpMono(page(-2, format: (value) => '$value C'));
      expect(find.text('-2 C'), findsOneWidget);
    });
  });

  group('stepper: assistive technology and the keyboard', () {
    testWidgets('stepper/role stepper/name: a group with a button, the number, and a button', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpMono(const MonoStepper(label: 'Quantity', initialValue: 3, help: 'A maximum of 9'));
      expect(find.text('Quantity'), findsOneWidget);
      final group = find.semantics.byLabel('Quantity').evaluate().single;
      expect(group.hint, 'A maximum of 9');
      final labels = <String>[];
      group.visitChildren((node) {
        labels.add(node.label);
        return true;
      });
      expect(labels, ['Decrease Quantity', '3', 'Increase Quantity']);
      expect(
        tester.getSemantics(plus),
        isSemantics(label: 'Increase Quantity', isButton: true, isEnabled: true, hasTapAction: true),
      );
      await tester.pumpMono(
        const MonoStepper(label: 'Rooms', decreaseLabel: 'Fewer rooms', increaseLabel: 'More rooms'),
      );
      expect(find.semantics.byLabel('Fewer rooms'), findsOne);
      expect(find.semantics.byLabel('More rooms'), findsOne);
      semantics.dispose();
    });

    testWidgets('stepper/name: the tip of a button is its name', (tester) async {
      await tester.pumpMono(
        const MonoStepper(label: 'Rooms', initialValue: 1),
        around: const Around(density: MonoDensity.pointer),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(minus));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.text('Decrease Rooms'), findsOneWidget);
    });

    testWidgets('stepper/live: the number is a live region, and it has the actions of a value', (tester) async {
      final semantics = tester.ensureSemantics();
      final moments = await tester.pumpMono(const MonoStepper(label: 'Quantity', initialValue: 1, max: 2));
      SemanticsData number(String text) => find.semantics.byLabel(text).evaluate().single.getSemanticsData();
      expect(number('1').flagsCollection.isLiveRegion, isTrue);
      tester.semantics.increase(find.semantics.byLabel('1'));
      await tester.pump();
      expect(number('2').hasAction(SemanticsAction.increase), isFalse);
      expect(moments, [moment(MonoMoment.select, 'stepper')]);
      tester.semantics.decrease(find.semantics.byLabel('2'));
      await tester.pump();
      expect(number('1').flagsCollection.isLiveRegion, isTrue);
      semantics.dispose();
    });

    testWidgets('stepper/keyboard stepper/focus: Tab, Enter, and Space, and the focus stays at a limit', (
      tester,
    ) async {
      await tester.pumpMono(const MonoStepper(label: 'Quantity', min: 1, max: 3, initialValue: 2));
      List<bool> rings() => [for (final ring in tester.widgetList<FocusRing>(find.byType(FocusRing))) ring.show];
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(rings(), [true, false]);
      expect(tester.widget<FocusRing>(find.byType(FocusRing).first).radius, tester.element(minus).mono.radius.md);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('1'), findsOneWidget);
      expect(rings(), [true, false]);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(find.text('2'), findsOneWidget);
      expect(rings(), [false, true]);
      await tester.tap(minus, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(rings(), [false, false]);
    });
  });

  group('stepper: the look', () {
    testWidgets('stepper/target stepper/look stepper/value: the sizes of each density', (tester) async {
      for (final (density, side, font, radius) in [
        (MonoDensity.pointer, 32.0, 14.0, 8.0),
        (MonoDensity.touch, 44.0, 16.0, 10.0),
      ]) {
        await tester.pumpMono(
          MonoStepper(key: ValueKey(density), label: 'Quantity', max: 9, initialValue: 3),
          around: Around(density: density),
        );
        final tokens = tester.element(control).mono;
        for (final finder in [minus, plus]) {
          expect(tester.getSize(finder), Size.square(side));
        }
        expect(tester.getSize(control), Size(2 * side + 36, side));
        final decoration = tester.widget<SmoothBox>(control).decoration;
        expect(decoration.border, Border.all(color: tokens.color.line));
        expect(decoration.borderRadius, BorderRadius.circular(radius));
        final style = tester.widget<Text>(find.text('3')).style!;
        expect(
          (style.fontSize, style.fontWeight, style.color),
          (font, tokens.fontWeight.strong, tokens.color.fgStrong),
        );
        expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
        expect(tester.getCenter(find.text('3')).dx, closeTo(tester.getCenter(control).dx, 0.6));
        // The fill of a pressed button is inside the line.
        final finger = await tester.startGesture(tester.getCenter(plus));
        await tester.pumpAndSettle();
        final fill = find.descendant(of: plus, matching: find.byType(SmoothBox));
        expect(tester.widget<SmoothBox>(fill).decoration.color, tokens.color.pressed);
        expect(tester.getSize(fill), Size.square(side - 2));
        await finger.up();
        await tester.pumpAndSettle();
      }
    });

    for (final options in [false, true]) {
      testWidgets('stepper/value: the buttons do not move at a step${options ? ', with the text options' : ''}', (
        tester,
      ) async {
        if (options) tester.useTextOptions();
        await tester.pumpMono(const MonoStepper(label: 'Nights', min: 1, max: 14, format: _nights));
        final before = tester.getRect(minus);
        for (var i = 0; i < 13; i++) {
          await tester.tap(plus);
          await tester.pump();
          expect(tester.getRect(minus), before);
        }
        expect(find.text('14 nights'), findsOneWidget);
        // The ring of a button covers no digit.
        expect(tester.getRect(find.text('14 nights')).left - before.right, greaterThanOrEqualTo(4));
      });
    }

    testWidgets('stepper/name stepper/value: a long number puts the label above the control, and no word breaks', (
      tester,
    ) async {
      final label = find.text('Aufenthalt'), number = find.text('12 \u00dcbernachtungen');
      for (final (width, textSize, isBelow) in [
        (320.0, 1.0, true),
        (320.0, 1.3, true),
        (320.0, 1.5, true),
        (320.0, 2.0, true),
        (320.0, 3.1, true),
        (430.0, 1.0, false),
      ]) {
        await tester.pumpMono(
          const Padding(
            padding: EdgeInsets.all(16),
            child: MonoStepper(label: 'Aufenthalt', max: 14, initialValue: 12, format: _longNights),
          ),
          around: Around(size: Size(width, 700), textSize: textSize),
        );
        final reason = '$width px, $textSize';
        expect(tester.takeException(), isNull, reason: reason);
        final style = tester.widget<Text>(label).style!;
        final line = style.fontSize! * style.height! * textSize;
        expect(tester.getSize(label).height, closeTo(line, 1), reason: reason);
        expect(tester.getTopLeft(control).dy >= tester.getBottomLeft(label).dy, isBelow, reason: reason);
        final Rect(:left, :right) = tester.getRect(control);
        expect(left, greaterThanOrEqualTo(16), reason: reason);
        expect(right, lessThanOrEqualTo(width - 16 + 0.01), reason: reason);
        // At the largest sizes, the number has more than one line.
        expect(tester.getRect(number).left, greaterThan(tester.getRect(minus).right), reason: reason);
        expect(tester.getRect(number).right, lessThan(tester.getRect(plus).left), reason: reason);
      }
    });

    testWidgets('in a row with no limit, the stepper takes the width of its label and its control', (tester) async {
      Widget page(String? error) => Row(
        children: [
          const Expanded(child: Text('Item')),
          MonoStepper(label: 'Quantity', max: 9, error: error),
        ],
      );
      await tester.pumpMono(page(null));
      expect(tester.takeException(), isNull);
      final before = tester.getRect(control);
      expect(before.left - tester.getRect(find.text('Quantity')).right, greaterThanOrEqualTo(12));
      expect(before.right, closeTo(tester.view.physicalSize.width, 0.01));
      // An error wraps below them.
      await tester.pumpMono(page(_long));
      expect(tester.takeException(), isNull);
      expect(tester.getRect(control).topLeft.dx, before.left);
      expect(tester.getRect(find.text(_long)).right, lessThanOrEqualTo(before.right + 0.01));
      expect(tester.getRect(find.text(_long)).top, greaterThan(tester.getRect(control).bottom));
      // A short label stays at the side, and a parent can ask for more width.
      for (final width in [0.0, 600.0]) {
        await tester.pumpMono(
          UnconstrainedBox(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: width),
              child: const MonoStepper(label: 'Qty', max: 9),
            ),
          ),
          around: const Around(size: Windows.desktop),
        );
        expect(tester.takeException(), isNull);
        expect(tester.getCenter(find.text('Qty')).dy, closeTo(tester.getCenter(control).dy, 1));
        expect(tester.getSize(find.byType(MonoStepper<int>)).width, greaterThanOrEqualTo(width));
      }
      await tester.pumpMono(
        const IntrinsicWidth(
          child: MonoStepper(label: 'Quantity', max: 9, help: _long),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(MonoStepper<int>)).width, lessThan(before.right));
    });

    testWidgets('stepper/direction: right-to-left', (tester) async {
      await tester.pumpMono(
        const MonoStepper(label: 'Quantity', max: 20, initialValue: 12),
        around: const Around(direction: TextDirection.rtl),
      );
      final places = [find.text('Quantity'), minus, find.text('12'), plus].map((finder) => tester.getCenter(finder).dx);
      expect(places.toList(), [...places]..sort((a, b) => b.compareTo(a)));
      expect(tester.widget<Text>(find.text('12')).textDirection, TextDirection.ltr);
    });

    testWidgets('stepper/motion: the number changes at once, and a button has the press scale', (tester) async {
      await tester.pumpMono(const MonoStepper(label: 'Quantity', initialValue: 3));
      final scale = tester.widget<PressScale>(find.byType(PressScale).last);
      expect(scale.scale, tester.element(plus).mono.scale.pressIcon);
      await tester.tap(plus);
      await tester.pump();
      expect(find.text('4'), findsOneWidget);
      expect(find.text('3'), findsNothing);
      expect(find.ancestor(of: find.text('4'), matching: find.byType(PressScale)), findsNothing);
      await tester.pumpMono(
        const MonoStepper(label: 'Quantity', initialValue: 3),
        around: const Around(reducedMotion: true),
      );
      final before = tester.getRect(icon(1));
      final finger = await tester.startGesture(tester.getCenter(plus));
      await tester.pumpAndSettle();
      expect(tester.getRect(icon(1)), before);
      await finger.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a short label stays in the line of the control in a narrow window', (tester) async {
      await tester.pumpMono(
        Padding(
          padding: const EdgeInsets.all(16),
          child: MonoStepper(label: 'Stay', max: 14, initialValue: 12, format: (value) => '$value nights'),
        ),
        around: const Around(size: Size(320, 700), textSize: 1.5),
      );
      final label = tester.getRect(find.text('Stay')), box = tester.getRect(control);
      expect(box.left - 16, lessThan((320 - 32) / 3), reason: 'The label has less than one third of the width');
      expect(label.center.dy, moreOrLessEquals(box.center.dy, epsilon: 1));
      expect(label.right, lessThan(box.left));
      expect(box.right, lessThanOrEqualTo(320 - 16));
    });

    testWidgets('a large text has the label above the control', (tester) async {
      await tester.pumpMono(
        const MonoStepper(label: 'Quantity', max: 9, initialValue: 3),
        around: const Around(textSize: 2),
      );
      expect(tester.getBottomLeft(find.text('Quantity')).dy, lessThan(tester.getTopLeft(control).dy));
      expect(tester.getTopLeft(control).dx, tester.getTopLeft(find.text('Quantity')).dx);
    });
  });

  group('stepper: the states', () {
    testWidgets('stepper/error stepper/moment: the text, the icon, the line, and the group tell the error', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final form = TestForm();
      Widget page(String? error) => FormScope(
        registry: form,
        child: MonoStepper(label: 'Rooms', initialValue: 3, help: 'Help', error: error),
      );
      final moments = await tester.pumpMono(page(null));
      expect(find.text('Help'), findsOneWidget);
      expect(form.check(), isTrue);
      await tester.pumpMono(page('Only 2 rooms are available.'), moments: moments);
      expect(find.text('Help'), findsNothing);
      expect(find.text('Only 2 rooms are available.'), findsOneWidget);
      expect(find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == MonoIcons.error), findsOneWidget);
      expect(line(tester), tester.element(control).mono.color.danger);
      final group = find.semantics.byLabel('Rooms').evaluate().single.getSemanticsData();
      expect(group.validationResult, SemanticsValidationResult.invalid);
      expect(group.hint, contains('Only 2 rooms are available.'));
      expect(form.check(), isFalse);
      expect(moments, [moment(MonoMoment.error, 'stepper')]);
      semantics.dispose();
    });

    testWidgets('stepper/error: an error at the start of a press shows after the press', (tester) async {
      String? error;
      var presses = 0;
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Listener(
                onPointerDown: (event) => setState(() => error = 'Only 2 rooms are available.'),
                child: Column(
                  children: [
                    MonoStepper(label: 'Rooms', error: error),
                    Pressable(
                      key: const ValueKey('send'),
                      source: 'button',
                      onPressed: () => presses++,
                      builder: (context, state) => const SizedBox(width: 100, height: 20),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
      final send = find.byKey(const ValueKey('send'));
      final before = tester.getRect(send);
      final finger = await tester.startGesture(before.center);
      await tester.pump();
      expect(tester.getRect(send), before);
      await finger.up();
      await tester.pumpAndSettle();
      expect(presses, 1);
      expect(find.text('Only 2 rooms are available.'), findsOneWidget);
    });

    testWidgets('stepper/moment stepper/no-direct-feedback: only a press that changes the number gives select', (
      tester,
    ) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final log = <Object>[];
      final moments = await tester.pumpMono(
        MonoStepper(label: 'Quantity', max: 2, initialValue: 1, onChanged: log.add),
      );
      await tester.tap(plus);
      expect(moments, [moment(MonoMoment.select, 'stepper')]);
      await tester.tap(plus);
      await tester.pumpAndSettle();
      await tester.tap(plus);
      await tester.pumpAndSettle();
      expect(log, [2]);
      expect(moments, hasLength(1));
      expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
    });

    testWidgets('stepper/disabled: no change and no error, and the cause replaces the help text', (tester) async {
      final semantics = tester.ensureSemantics();
      final changes = <int>[];
      final moments = await tester.pumpMono(
        MonoStepper(
          label: 'Quantity',
          initialValue: 2,
          enabled: false,
          help: 'Help',
          disabledReason: 'Select a size first.',
          error: 'Error',
          onChanged: changes.add,
        ),
      );
      final tokens = tester.element(control).mono;
      for (final finder in [icon(0), icon(1), find.text('2'), find.byType(Pressable).first]) {
        expect(opacity(tester, finder), tokens.opacity.disabled);
      }
      expect(line(tester), tokens.color.line);
      await tester.tap(plus);
      await tester.tap(minus);
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
      expect(moments, isEmpty);
      expect((find.text('Help').evaluate().length, find.text('Error').evaluate().length), (0, 0));
      expect(find.text('Select a size first.'), findsOneWidget);
      expect(find.semantics.byLabel('Quantity').evaluate().single.hint, 'Select a size first.');
      expect(tester.getSemantics(plus).flagsCollection.isEnabled, Tristate.isFalse);
      semantics.dispose();
    });
  });

  group('stepper: the form', () {
    testWidgets('stepper/form: the form gets the number, and a reset brings the first number into the limits', (
      tester,
    ) async {
      final form = TestForm();
      final changes = <int>[];
      Widget page(int max) => FormScope(
        registry: form,
        child: MonoStepper(
          label: 'Quantity',
          name: 'quantity',
          max: max,
          initialValue: 8,
          locale: const Locale('ar', 'EG'),
          onChanged: changes.add,
        ),
      );
      final moments = await tester.pumpMono(page(9));
      expect(form.values, {'quantity': 8});
      expect(find.text('\u0668'), findsOneWidget);
      await tester.tap(plus);
      await tester.pump();
      expect(form.values, {'quantity': 9});
      moments.clear();
      form.reset();
      await tester.pumpAndSettle();
      expect(form.values, {'quantity': 8});
      await tester.pumpMono(page(2), moments: moments);
      form.reset();
      await tester.pumpAndSettle();
      expect(form.values, {'quantity': 2});
      expect(changes, [9, 8, 2]);
      expect(moments, isEmpty);
    });

    testWidgets('stepper/form: a field that brings the limit back in the same reset', (tester) async {
      final form = TestForm();
      final changes = <int>[];
      var max = 2;
      late StateSetter update;
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return MonoStepper(
                label: 'Quantity',
                name: 'quantity',
                max: max,
                initialValue: 8,
                onChanged: changes.add,
              );
            },
          ),
        ),
      );
      await tester.tap(minus);
      await tester.pump();
      expect(changes, [2]);
      form.reset();
      update(() => max = 9);
      await tester.pumpAndSettle();
      expect(form.values, {'quantity': 8});
      expect(find.text('8'), findsOneWidget);
      expect(changes.last, 8);
    });

    testWidgets('stepper/form: an app that keeps the number gets its first number when the limit comes back', (
      tester,
    ) async {
      // After two presses, the app also takes the number of the reset before the limit comes back.
      for (final (presses, results) in [
        (1, [2, 8]),
        (2, [2, 1, 2, 8]),
      ]) {
        final form = TestForm();
        final changes = <int>[];
        var max = 9, value = 8;
        late StateSetter update;
        final moments = await tester.pumpMono(
          FormScope(
            registry: form,
            child: StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return MonoStepper(
                  label: 'Quantity',
                  name: 'quantity',
                  max: max,
                  value: value,
                  onChanged: (next) {
                    changes.add(next);
                    setState(() => value = next);
                  },
                );
              },
            ),
          ),
        );
        update(() => max = 2);
        await tester.pumpAndSettle();
        for (var i = 0; i < presses; i++) {
          await tester.tap(minus);
          await tester.pumpAndSettle();
        }
        moments.clear();
        form.reset();
        update(() => max = 9);
        await tester.pumpAndSettle();
        expect(changes, results);
        expect(form.values, {'quantity': 8});
        expect(find.text('8'), findsOneWidget);
        expect(moments, isEmpty);
        // The first number stays the same for the next reset.
        await tester.tap(plus);
        await tester.pumpAndSettle();
        form.reset();
        await tester.pumpAndSettle();
        expect(form.values, {'quantity': 8});
        await tester.pumpMono(const SizedBox());
      }
    });

    testWidgets('stepper/focus: the node of the app gives the focus to the first button that operates', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      final focus = <bool>[];
      await tester.pumpMono(
        MonoStepper(label: 'Quantity', max: 1, focusNode: node, autofocus: true, onFocusChange: focus.add),
      );
      bool hasFocus(Finder button) => tester.widget<Pressable>(button).focusNode!.hasPrimaryFocus;
      expect((hasFocus(minus), hasFocus(plus)), (false, true));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      // At the maximum, only the first button operates.
      node.requestFocus();
      await tester.pump();
      expect((hasFocus(minus), hasFocus(plus)), (true, false));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect((hasFocus(minus), hasFocus(plus)), (false, true));
      expect(focus, [true], reason: 'the focus did not go out of the stepper');
    });

    testWidgets('the form moves the focus to the first button that operates', (tester) async {
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: const MonoStepper(label: 'Quantity', max: 9),
        ),
      );
      form.fields.single.takeFocus();
      await tester.pump();
      expect(tester.widget<Pressable>(plus).focusNode!.hasFocus, isTrue);
      await tester.tap(plus);
      await tester.pump();
      form.fields.single.takeFocus();
      await tester.pump();
      expect(tester.widget<Pressable>(minus).focusNode!.hasFocus, isTrue);
    });
  });
}

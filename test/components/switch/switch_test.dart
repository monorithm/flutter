import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/components/switch/switch.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../base/choice_form.dart';
import '../../common/common_tests.dart';

void main() {
  final row = find.byType(MonoSwitch);
  final track = find.descendant(of: row, matching: find.byType(FocusRing));
  // The first box is the track, and the second one is the knob.
  final boxes = find.descendant(of: track, matching: find.byType(DecoratedBox));
  BoxDecoration look(WidgetTester tester) => tester.widget<DecoratedBox>(boxes.first).decoration as BoxDecoration;
  Color edge(WidgetTester tester) => (look(tester).border! as Border).top.color;
  Rect knob(WidgetTester tester) => tester.getRect(boxes.last);
  double opacityOf(WidgetTester tester, Finder finder) => tester
      .widgetList<Opacity>(find.ancestor(of: finder, matching: find.byType(Opacity)))
      .fold(1, (all, widget) => all * widget.opacity);
  Tristate state(WidgetTester tester) => tester.semanticsOf(track).flagsCollection.isToggled;
  final on = moment(MonoMoment.toggle, 'switch', variant: 'on');
  final off = moment(MonoMoment.toggle, 'switch', variant: 'off');

  testWidgets('switch/role switch/name: a screen reader gets a switch with the label, the state, and the help text', (
    tester,
  ) async {
    await tester.pumpMono(const MonoSwitch(label: 'Alerts', help: 'A message for each new comment'));
    Matcher isAlerts({required bool isOn}) => isSemantics(
      label: 'Alerts',
      hint: 'A message for each new comment',
      hasToggledState: true,
      isToggled: isOn,
      hasEnabledState: true,
      isEnabled: true,
      isFocusable: true,
      hasTapAction: true,
      isButton: false,
    );
    expect(tester.getSemantics(track), isAlerts(isOn: false));
    tester.semantics.tap(find.semantics.byLabel('Alerts'));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(track), isAlerts(isOn: true));
    expect(tester.spoken(), ['Alerts | A message for each new comment'], reason: 'One node for the row');
  });

  fingerAndMouse('switch/immediate switch/moment: a press changes the state one time, at once', (tester, press) async {
    final changes = <bool>[];
    final moments = await tester.pumpMono(MonoSwitch(label: 'Alerts', onChanged: changes.add));
    await press(row);
    expect(changes, [true]);
    expect(moments, [on], reason: 'At the change, not at the end of the motion');
    await tester.pumpAndSettle();
    await press(row);
    await tester.pumpAndSettle();
    expect(changes, [true, false]);
    expect(moments, [on, off]);
  });

  testWidgets('switch/immediate: the app gives the state, and a switch that the app does not change stays', (
    tester,
  ) async {
    final changes = <bool>[];
    await tester.pumpMono(MonoSwitch(label: 'Alerts', value: false, onChanged: changes.add));
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(changes, [true]);
    expect(state(tester), Tristate.isFalse);
    final moments = await tester.pumpMono(MonoSwitch(label: 'Alerts', value: true, onChanged: changes.add));
    expect(state(tester), Tristate.isTrue);
    expect(moments, isEmpty, reason: 'A change by the app has no moment');
    expect(changes, [true]);
  });

  testWidgets('switch/keyboard: Tab goes to the switch and away, and only Space changes it', (tester) async {
    final changes = <bool>[];
    final focus = <bool>[];
    final form = ChoiceForm();
    addTearDown(form.dispose);
    await tester.pumpMono(
      FormScope(
        registry: form,
        child: Column(
          children: [
            MonoSwitch(label: 'Alerts', onChanged: changes.add, onFocusChange: focus.add),
            const MonoSwitch(label: 'Backup'),
          ],
        ),
      ),
    );
    await tester.tab();
    expect(focus, [true]);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(changes, [true]);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(changes, [true]);
    expect(form.sends, 1, reason: 'Enter sends the form');
    await tester.tab();
    expect(focus, [true, false]);
  });

  testWidgets('switch/target: the full row is the target, 44 px high or more for touch', (tester) async {
    final changes = <bool>[];
    for (final density in MonoDensity.values) {
      await tester.pumpMono(
        MonoSwitch(label: 'Alerts', onChanged: changes.add),
        around: Around(density: density),
      );
      expect(tester.getSize(row).height, density == MonoDensity.touch ? 44 : 24);
      expect(tester.getSize(row).width, 390);
    }
    await tester.pumpMono(MonoSwitch(label: 'Alerts', help: 'A message', onChanged: changes.add));
    changes.clear();
    final place = tester.getRect(row);
    for (final point in [place.topLeft + const Offset(1, 1), place.center, tester.getCenter(find.text('A message'))]) {
      await tester.tapAt(point);
      await tester.pumpAndSettle();
    }
    expect(changes, [true, false, true]);
  });

  testWidgets('switch/focus: the ring is around the track for the keyboard, and not for a press', (tester) async {
    await tester.pumpMono(const MonoSwitch(label: 'Alerts'));
    bool ring() => tester.widget<FocusRing>(track).show;
    await tester.click(row);
    await tester.pumpAndSettle();
    expect(ring(), isFalse);
    await tester.tab(back: true);
    await tester.tab();
    expect(ring(), isTrue);
    expect(tester.getSize(track), const Size(45, 25));
  });

  testWidgets('switch/on-sign switch/direction: on has the accent fill and the knob at the end side', (tester) async {
    for (final direction in TextDirection.values) {
      final around = Around(direction: direction);
      final isLtr = direction == TextDirection.ltr;
      await tester.pumpMono(const MonoSwitch(label: 'Alerts', value: false), around: around);
      final mono = tester.monoAt(row);
      final place = tester.getRect(track);
      expect(isLtr ? place.right : place.left, isLtr ? 390 : 0, reason: 'The track is at the end side of the row');
      expect(look(tester).color, mono.color.pressed);
      expect(edge(tester), mono.color.lineStrong);
      expect(isLtr ? knob(tester).left - place.left : place.right - knob(tester).right, 2);
      await tester.pumpMono(const MonoSwitch(label: 'Alerts', value: true), around: around);
      expect(look(tester).color, mono.color.accent);
      expect(isLtr ? knob(tester).left - place.left : place.right - knob(tester).right, 22);
    }
  });

  testWidgets('switch/motion: the knob moves with a spring, and with reduced motion only the color changes slowly', (
    tester,
  ) async {
    for (final reduced in [false, true]) {
      Widget sample({required bool value}) => MonoSwitch(key: ValueKey(reduced), label: 'Alerts', value: value);
      final around = Around(reducedMotion: reduced);
      await tester.pumpMono(sample(value: false), around: around);
      final start = knob(tester).left;
      await tester.pumpMono(sample(value: true), around: around, settle: false);
      expect(knob(tester).left - start, reduced ? 20 : 0);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 50));
      expect(knob(tester).left - start, reduced ? 20 : inExclusiveRange(0, 20));
      expect(look(tester).color, isNot(tester.monoAt(row).color.accent), reason: 'The change of color stays');
      await tester.pumpAndSettle();
      expect(knob(tester).left - start, 20);
    }
  });

  testWidgets('switch/moment: the error emits one moment when it shows, and a new text emits nothing', (tester) async {
    final moments = await tester.pumpMono(const MonoSwitch(label: 'Alerts'));
    Future<void> show(String? error, {bool enabled = true}) => tester.pumpMono(
      MonoSwitch(label: 'Alerts', error: error, enabled: enabled),
      moments: moments,
    );
    await show('The change did not apply');
    await show('Try again');
    final error = moment(MonoMoment.error, 'switch');
    expect(moments, [error]);
    await show(null);
    await show('The change did not apply');
    expect(moments, [error, error]);
    await show(null);
    await show('The change did not apply', enabled: false);
    expect(moments, [error, error], reason: 'A disabled switch shows no error');
  });

  errorWaitsTest('switch', (error) => MonoSwitch(label: 'Alerts', error: error));

  testWidgets('switch/no-direct-feedback: the switch calls no service of the platform', (tester) async {
    await tester.pumpMono(const MonoSwitch(label: 'Alerts'));
    await expectNoPlatformFeedback(tester, () => tester.tap(row));
  });

  testWidgets('switch/disabled: the track and the label are dim, the cause is readable, and nothing changes', (
    tester,
  ) async {
    const reason = 'Your organization controls this option';
    final changes = <bool>[];
    final moments = await tester.pumpMono(
      MonoSwitch(label: 'Backup', help: 'Each night', disabledReason: reason, enabled: false, onChanged: changes.add),
    );
    final dim = tester.monoAt(row).opacity.disabled;
    expect(opacityOf(tester, boxes.first), dim);
    expect(opacityOf(tester, find.text('Backup')), dim);
    expect(opacityOf(tester, find.text(reason)), 1);
    expect(find.text('Each night'), findsNothing);
    await tester.tap(row);
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(changes, isEmpty);
    expect(moments, isEmpty);
    expect(
      tester.getSemantics(track),
      isSemantics(label: 'Backup', hint: reason, hasEnabledState: true, isEnabled: false, isFocused: true),
    );
  });

  // n/a switch/forced-colors: Flutter has no forced colors.

  testWidgets('switch/error: it replaces the help text, colors the track, and a screen reader gets it', (tester) async {
    const error = 'The change did not apply. Try again';
    Widget sample({String? error}) => MonoSwitch(label: 'Alerts', help: 'Each day', error: error, initialValue: true);
    await tester.pumpMono(sample());
    await tester.pumpMono(sample(error: error), settle: false);
    await tester.pump();
    expect(tester.spoken(), contains(error), reason: 'A message for the screen reader');
    await tester.pumpAndSettle();
    final mono = tester.monoAt(row);
    expect(find.text('Each day'), findsNothing);
    expect(tester.renderObject<RenderParagraph>(find.text(error)).text.style!.color, mono.color.dangerText);
    expect(tester.widget<MonoIcon>(find.byType(MonoIcon)).icon, MonoIcons.error);
    expect(edge(tester), mono.color.danger);
    expect(tester.semanticsOf(track).hint, 'Not valid, $error');
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text(error), findsOneWidget, reason: 'The app removes the error');
  });

  testWidgets('switch/form: the form gets the state, or the value of the app only while the switch is on', (
    tester,
  ) async {
    final form = ChoiceForm();
    addTearDown(form.dispose);
    Future<void> show({bool enabled = true}) => tester.pumpMono(
      FormScope(
        registry: form,
        child: Column(
          children: [
            MonoSwitch(label: 'Alerts', name: 'alerts', enabled: enabled),
            const MonoSwitch(label: 'Mail', name: 'mail', formValue: 'daily', initialValue: true),
            const MonoSwitch(label: 'No name', initialValue: true),
          ],
        ),
      ),
    );
    await show();
    expect(form.data, {'alerts': false, 'mail': 'daily'});
    await tester.tap(row.first);
    await tester.pumpAndSettle();
    expect(form.data, {'alerts': true, 'mail': 'daily'});
    form.refuse('alerts', 'Not possible now');
    await tester.pumpAndSettle();
    expect(find.text('Not possible now'), findsOneWidget);
    await show(enabled: false);
    expect(form.data, {'mail': 'daily'});
  });

  testWidgets('switch/reset: the first state comes back, the app gets it, and there is no moment', (tester) async {
    final form = ChoiceForm();
    addTearDown(form.dispose);
    final changes = <bool>[];
    final moments = await tester.pumpMono(
      FormScope(
        registry: form,
        child: MonoSwitch(label: 'Alerts', name: 'alerts', initialValue: true, onChanged: changes.add),
      ),
    );
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(form.data, {'alerts': false});
    moments.clear();
    form.reset();
    await tester.pumpAndSettle();
    expect(changes, [false, true]);
    expect(form.data, {'alerts': true});
    expect(state(tester), Tristate.isTrue);
    expect(moments, isEmpty);
  });

  testWidgets('switch/density: the track and the knob follow the control unit', (tester) async {
    for (final (density, size, unit) in [
      (MonoDensity.pointer, const Size(36, 20), 16.0),
      (MonoDensity.touch, const Size(45, 25), 20.0),
    ]) {
      Widget sample({required bool value}) => MonoSwitch(label: 'Alerts', value: value);
      final around = Around(density: density);
      await tester.pumpMono(sample(value: false), around: around);
      expect(tester.getSize(track), size);
      expect(knob(tester).size, Size.square(unit));
      final start = knob(tester).left;
      await tester.pumpMono(sample(value: true), around: around);
      expect(knob(tester).left - start, unit);
    }
  });

  testWidgets('the focus node of the app stays, and the switch can go away in the middle of its motion', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpMono(MonoSwitch(label: 'Alerts', focusNode: node));
    node.requestFocus();
    await tester.pumpAndSettle();
    expect(tester.semanticsOf(track).flagsCollection.isFocused, Tristate.isTrue);
    await tester.tap(row);
    await tester.pump(const Duration(milliseconds: 30));
    await tester.pumpMono(const SizedBox());
    expect(tester.takeException(), isNull);
    node.requestFocus();
  });

  const long = 'Messages about each new comment on the products of the shop';
  final samples = <String, WidgetBuilder>{
    'help': (_) => const MonoSwitch(label: long, help: 'A message for each new comment on each product', value: true),
    'error': (_) => const MonoSwitch(label: long, error: 'The change did not apply. Try again in some minutes'),
    'disabled': (_) => const MonoSwitch(
      label: 'Backup',
      enabled: false,
      disabledReason: 'Your organization controls this option for each member',
    ),
  };
  sizeTests('switch', samples);
  targetTests('switch', samples);
  // A dim label has no contrast rule: the cause below it does.
  contrastTests('switch', {...samples}..remove('disabled'));

  testWidgets('switch/moment: two presses in one frame give on and off, and the state is off again', (tester) async {
    final changes = <bool>[];
    final moments = await tester.pumpMono(MonoSwitch(label: 'Alerts', onChanged: changes.add));
    await tester.tap(find.byType(MonoSwitch));
    await tester.tap(find.byType(MonoSwitch));
    await tester.pumpAndSettle();
    expect(changes, [true, false]);
    expect(moments, [
      moment(MonoMoment.toggle, 'switch', variant: 'on'),
      moment(MonoMoment.toggle, 'switch', variant: 'off'),
    ]);
  });

  test('switch/name: an empty label gives an assertion with a clear text', () {
    final isNameless = throwsA(isA<AssertionError>().having((error) => '${error.message}', 'text', contains('label')));
    const empty = String.fromEnvironment('nothing');
    expect(() => MonoSwitch(label: empty.trim()), isNameless);
  });
}

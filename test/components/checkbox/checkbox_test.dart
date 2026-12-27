import 'dart:ui' show CheckedState;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/check_mark.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/components/checkbox/checkbox.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../base/choice_form.dart';
import '../../common/common_tests.dart';

void main() {
  final row = find.byType(MonoCheckbox);
  final box = find.byType(CheckMark);
  final ring = find.descendant(of: box, matching: find.byType(FocusRing));
  final painted = find.descendant(of: find.byType(Transform), matching: find.byType(CustomPaint));
  BoxDecoration look(WidgetTester tester) =>
      tester.widget<DecoratedBox>(find.descendant(of: box, matching: find.byType(DecoratedBox))).decoration
          as BoxDecoration;
  Color edge(WidgetTester tester) => (look(tester).border! as Border).top.color;
  double opacityOf(WidgetTester tester, Finder finder) => tester
      .widgetList<Opacity>(find.ancestor(of: finder, matching: find.byType(Opacity)))
      .fold(1, (all, widget) => all * widget.opacity);
  CheckedState state(WidgetTester tester, [Finder? of]) => tester.semanticsOf(of ?? box).flagsCollection.isChecked;
  final on = moment(MonoMoment.toggle, 'checkbox', variant: 'on');
  final off = moment(MonoMoment.toggle, 'checkbox', variant: 'off');

  testWidgets('checkbox/role: a screen reader gets a checkbox with the label and its state', (tester) async {
    await tester.pumpMono(const MonoCheckbox(label: 'Send me a copy', help: 'To the address of your account'));
    Matcher isCopy({required bool isOn}) => isSemantics(
      label: 'Send me a copy',
      hint: 'To the address of your account',
      hasCheckedState: true,
      isChecked: isOn,
      hasEnabledState: true,
      isEnabled: true,
      isFocusable: true,
      hasTapAction: true,
      isButton: false,
    );
    expect(tester.getSemantics(box), isCopy(isOn: false));
    tester.semantics.tap(find.semantics.byLabel('Send me a copy'));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(box), isCopy(isOn: true));
    expect(tester.spoken(), ['Send me a copy | To the address of your account'], reason: 'One node for the row');
    await tester.pumpMono(const MonoCheckbox(label: 'All files', help: '1 of 3 selected', value: false, mixed: true));
    expect(state(tester), CheckedState.mixed);
    expect(tester.semanticsOf(box).hint, 'Partly selected, 1 of 3 selected', reason: 'iOS reads mixed as off');
  });

  fingerAndMouse('checkbox/moment: a press changes the state one time, at once', (tester, press) async {
    final changes = <bool>[];
    final moments = await tester.pumpMono(MonoCheckbox(label: 'Send me a copy', onChanged: changes.add));
    await press(row);
    expect(changes, [true]);
    expect(moments, [on], reason: 'At the change, not at the end of the motion');
    await tester.pumpAndSettle();
    await press(row);
    await tester.pumpAndSettle();
    expect(changes, [true, false]);
    expect(moments, [on, off]);
  });

  testWidgets('checkbox/keyboard: Tab goes to the checkbox and away, and only Space changes it', (tester) async {
    final changes = <bool>[];
    final focus = <bool>[];
    final form = ChoiceForm();
    addTearDown(form.dispose);
    await tester.pumpMono(
      FormScope(
        registry: form,
        child: Column(
          children: [
            MonoCheckbox(label: 'Photos', onChanged: changes.add, onFocusChange: focus.add),
            const MonoCheckbox(label: 'Videos'),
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

  testWidgets('checkbox/target: the full row is the target, 44 px high or more for touch', (tester) async {
    final changes = <bool>[];
    for (final density in MonoDensity.values) {
      await tester.pumpMono(
        MonoCheckbox(label: 'Photos', onChanged: changes.add),
        around: Around(density: density),
      );
      expect(tester.getSize(row).height, density == MonoDensity.touch ? 44 : 24);
      expect(tester.getSize(row).width, 390);
    }
    await tester.pumpMono(MonoCheckbox(label: 'Photos', help: 'All of them', nested: true, onChanged: changes.add));
    changes.clear();
    final place = tester.getRect(row);
    for (final point in [
      place.topLeft + const Offset(1, 1),
      place.center,
      tester.getCenter(find.text('All of them')),
    ]) {
      await tester.tapAt(point);
      await tester.pumpAndSettle();
    }
    expect(changes, [true, false, true], reason: 'The space of a nested option is a part of the target');
  });

  testWidgets('a press that becomes a scroll changes nothing', (tester) async {
    final changes = <bool>[];
    await tester.pumpMono(
      ListView(
        children: [
          MonoCheckbox(label: 'Photos', onChanged: changes.add),
          const SizedBox(height: 2000),
        ],
      ),
    );
    await tester.drag(row, const Offset(0, -40));
    await tester.pumpAndSettle();
    expect(changes, isEmpty);
  });

  testWidgets('checkbox/focus: the ring is around the box for the keyboard, and not for a press', (tester) async {
    await tester.pumpMono(const MonoCheckbox(label: 'Photos'));
    bool shows() => tester.widget<FocusRing>(ring).show;
    await tester.click(row);
    await tester.pumpAndSettle();
    expect(shows(), isFalse);
    await tester.tab(back: true);
    await tester.tab();
    expect(shows(), isTrue);
    expect(tester.getSize(ring), const Size.square(20));
  });

  testWidgets('checkbox/on-sign: on has the accent fill and a check, and off has the surface and the field line', (
    tester,
  ) async {
    await tester.pumpMono(const MonoCheckbox(label: 'Photos', value: false));
    final mono = tester.monoAt(row);
    expect(look(tester).color, mono.color.surface);
    expect(edge(tester), mono.color.fieldLine);
    expect(tester.getRect(painted).width, 0);
    await tester.pumpMono(const MonoCheckbox(label: 'Photos', value: true));
    expect(look(tester).color, mono.color.accent);
    expect(edge(tester), mono.color.accent);
    expect(tester.getRect(painted).width, 18, reason: 'The mark, less the border');
    expect(painted, paints..path(color: mono.color.accentFg, style: PaintingStyle.stroke, strokeWidth: 2));
  });

  testWidgets('checkbox/mixed: a parent shows a dash and the count, and a press turns it on', (tester) async {
    const names = ['Photos', 'Videos', 'Documents'];
    var selected = {'Photos'};
    final changes = <bool>[];
    final moments = await tester.pumpMono(
      StatefulBuilder(
        builder: (context, setState) => Column(
          children: [
            MonoCheckbox(
              label: 'All files',
              help: '${selected.length} of ${names.length} selected',
              value: selected.length == names.length,
              mixed: selected.isNotEmpty && selected.length < names.length,
              onChanged: (all) {
                changes.add(all);
                setState(() => selected = all ? {...names} : {});
              },
            ),
            for (final name in names)
              MonoCheckbox(
                nested: true,
                label: name,
                value: selected.contains(name),
                onChanged: (yes) =>
                    setState(() => selected = {...selected.where((other) => other != name), if (yes) name}),
              ),
          ],
        ),
      ),
    );
    List<CheckedState> states() => [for (var i = 0; i < 4; i++) state(tester, box.at(i))];
    const isOn = CheckedState.isTrue, isOff = CheckedState.isFalse;
    expect(tester.widget<CheckMark>(box.first).value, isNull, reason: 'A dash');
    expect(find.text('1 of 3 selected'), findsOneWidget);
    expect(states(), [CheckedState.mixed, isOn, isOff, isOff]);
    await tester.tap(find.text('All files'));
    await tester.pumpAndSettle();
    expect(states(), [isOn, isOn, isOn, isOn]);
    expect(changes, [true]);
    expect(moments, [on], reason: 'Only the pressed checkbox has a moment');
    await tester.tap(find.text('All files'));
    await tester.pumpAndSettle();
    expect(states(), [isOff, isOff, isOff, isOff]);
    await tester.tap(find.text('Videos'));
    await tester.pumpAndSettle();
    expect(states(), [CheckedState.mixed, isOff, isOn, isOff]);
  });

  testWidgets('checkbox/nested checkbox/direction: an option starts at the label of its parent', (tester) async {
    for (final density in MonoDensity.values) {
      for (final direction in TextDirection.values) {
        await tester.pumpMono(
          const Column(
            children: [
              MonoCheckbox(label: 'All files', value: false, mixed: true),
              MonoCheckbox(label: 'Photos', nested: true),
            ],
          ),
          around: Around(density: density, direction: direction),
        );
        final isLtr = direction == TextDirection.ltr;
        final label = tester.getRect(find.text('All files'));
        final parent = tester.getRect(box.first);
        final option = tester.getRect(box.last);
        expect(isLtr ? parent.left : parent.right, isLtr ? 0 : 390);
        expect(isLtr ? option.left : option.right, isLtr ? label.left : label.right);
        final start = density == MonoDensity.touch ? 30 : 26;
        expect(isLtr ? option.left : 390 - option.right, start);
      }
    }
  });

  testWidgets('checkbox/density: the box follows the control unit, and the radius is a quarter of it', (tester) async {
    for (final (density, size) in [(MonoDensity.pointer, 16.0), (MonoDensity.touch, 20.0)]) {
      await tester.pumpMono(
        const MonoCheckbox(label: 'Photos'),
        around: Around(density: density),
      );
      expect(tester.getSize(box), Size.square(size));
      expect(look(tester).borderRadius, BorderRadius.circular(size / 4));
    }
  });

  testWidgets('checkbox/motion: the mark grows with a spring, and with reduced motion only the color changes slowly', (
    tester,
  ) async {
    for (final reduced in [false, true]) {
      Widget sample({required bool value}) => MonoCheckbox(key: ValueKey(reduced), label: 'Photos', value: value);
      final around = Around(reducedMotion: reduced);
      await tester.pumpMono(sample(value: false), around: around);
      await tester.pumpMono(sample(value: true), around: around, settle: false);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.getRect(painted).width, reduced ? 18 : inExclusiveRange(0, 18));
      expect(look(tester).color, isNot(tester.monoAt(row).color.accent), reason: 'The change of color stays');
      await tester.pumpAndSettle();
      expect(tester.getRect(painted).width, closeTo(18, 0.001));
    }
  });

  testWidgets('checkbox/moment: the error emits one moment when it shows, and a new text emits nothing', (
    tester,
  ) async {
    final moments = await tester.pumpMono(const MonoCheckbox(label: 'Photos'));
    Future<void> show(String? error, {bool enabled = true}) => tester.pumpMono(
      MonoCheckbox(label: 'Photos', error: error, enabled: enabled),
      moments: moments,
    );
    await show('Select this option');
    await show('Read the notice');
    final error = moment(MonoMoment.error, 'checkbox');
    expect(moments, [error]);
    await show(null);
    await show('Select this option', enabled: false);
    expect(moments, [error], reason: 'A disabled checkbox shows no error');
  });

  errorWaitsTest('checkbox', (error) => MonoCheckbox(label: 'Alerts', error: error));

  testWidgets('checkbox/no-direct-feedback: the checkbox calls no service of the platform', (tester) async {
    await tester.pumpMono(const MonoCheckbox(label: 'Photos'));
    await expectNoPlatformFeedback(tester, () => tester.tap(row));
  });

  testWidgets('checkbox/disabled: the box and the label are dim, the cause is readable, and nothing changes', (
    tester,
  ) async {
    const reason = 'Your organization controls this option';
    final changes = <bool>[];
    final moments = await tester.pumpMono(
      MonoCheckbox(label: 'Share', help: 'Help', disabledReason: reason, enabled: false, onChanged: changes.add),
    );
    final dim = tester.monoAt(row).opacity.disabled;
    expect(opacityOf(tester, painted), dim);
    expect(opacityOf(tester, find.text('Share')), dim);
    expect(opacityOf(tester, find.text(reason)), 1);
    expect(find.text('Help'), findsNothing);
    await tester.tap(row);
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(changes, isEmpty);
    expect(moments, isEmpty);
    expect(
      tester.getSemantics(box),
      isSemantics(label: 'Share', hint: reason, hasEnabledState: true, isEnabled: false, isFocused: true),
    );
  });

  testWidgets('checkbox/error: it replaces the help text, colors the box, and stays after a change', (tester) async {
    const error = 'Read the notice, then select this option';
    Widget sample({String? error}) => MonoCheckbox(label: 'I read the notice', help: 'Help', error: error);
    await tester.pumpMono(sample());
    await tester.pumpMono(sample(error: error), settle: false);
    await tester.pump();
    expect(tester.spoken(), contains(error), reason: 'A message for the screen reader');
    await tester.pumpAndSettle();
    final mono = tester.monoAt(row);
    expect(find.text('Help'), findsNothing);
    expect(tester.renderObject<RenderParagraph>(find.text(error)).text.style!.color, mono.color.dangerText);
    expect(tester.widget<MonoIcon>(find.byType(MonoIcon)).icon, MonoIcons.error);
    expect(tester.semanticsOf(box).hint, 'Not valid, $error');
    for (final isOn in [false, true]) {
      expect(edge(tester), mono.color.danger, reason: 'on: $isOn');
      expect(find.text(error), findsOneWidget, reason: 'The app removes the error');
      await tester.tap(row);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('checkbox/necessary: a screen reader tells it, and only the validator of the app examines it', (
    tester,
  ) async {
    await tester.pumpMono(const MonoCheckbox(label: 'I accept the terms', isRequired: true));
    expect(tester.semanticsOf(box).label, 'I accept the terms, Required');
    expect(tester.state<State<MonoCheckbox>>(row), isA<FormEntry>().having((field) => field.check(), 'check', isTrue));
    await tester.pumpMono(
      MonoCheckbox(
        label: 'I accept the terms',
        isRequired: true,
        validator: (value) => value ? null : 'Accept the terms to continue',
      ),
    );
    expect((tester.state(row) as FormEntry).check(), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('Accept the terms to continue'), findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('Accept the terms to continue'), findsNothing, reason: 'The check of the field goes away');
  });

  testWidgets('checkbox/form: the form gets the state, or the value of the app only while the checkbox is on', (
    tester,
  ) async {
    final form = ChoiceForm();
    addTearDown(form.dispose);
    await tester.pumpMono(
      FormScope(
        registry: form,
        child: const Column(
          children: [
            MonoCheckbox(label: 'Copy', name: 'copy'),
            MonoCheckbox(label: 'Mail', name: 'mail', formValue: 'daily', initialValue: true),
            MonoCheckbox(label: 'Share', name: 'share', initialValue: true, enabled: false),
          ],
        ),
      ),
    );
    expect(form.data, {'copy': false, 'mail': 'daily'});
    await tester.tap(row.first);
    await tester.pumpAndSettle();
    expect(form.data, {'copy': true, 'mail': 'daily'});
    await tester.tap(row.at(1));
    await tester.pumpAndSettle();
    expect(form.data, {'copy': true});
  });

  testWidgets('checkbox/reset: the first state comes back with no moment, and a parent follows its options', (
    tester,
  ) async {
    final form = ChoiceForm();
    addTearDown(form.dispose);
    final changes = <bool>[];
    final parent = <bool>[];
    final moments = await tester.pumpMono(
      FormScope(
        registry: form,
        child: Column(
          children: [
            MonoCheckbox(label: 'All files', value: true, mixed: false, onChanged: parent.add),
            MonoCheckbox(label: 'Copy', name: 'copy', initialValue: true, onChanged: changes.add),
          ],
        ),
      ),
    );
    await tester.tap(row.last);
    await tester.pumpAndSettle();
    expect(form.data, {'copy': false});
    moments.clear();
    form.reset();
    await tester.pumpAndSettle();
    expect(changes, [false, true]);
    expect(parent, isEmpty);
    expect(form.data, {'copy': true});
    expect(state(tester, box.last), CheckedState.isTrue);
    expect(moments, isEmpty);
  });

  const long = 'A copy of each message about the products of the shop';
  final samples = <String, WidgetBuilder>{
    'help': (_) => const MonoCheckbox(label: long, help: 'To the address of your account in the shop', value: true),
    'nested': (_) => const MonoCheckbox(label: long, nested: true),
    'error': (_) => const MonoCheckbox(label: long, error: 'Read the notice of the shop, then select this option'),
    'disabled': (_) => const MonoCheckbox(
      label: 'Share the usage data',
      enabled: false,
      disabledReason: 'Your organization controls this option for each member',
    ),
  };
  sizeTests('checkbox', samples);
  targetTests('checkbox', samples);
  // A dim label has no contrast rule: the cause below it does.
  contrastTests('checkbox', {...samples}..remove('disabled'));

  testWidgets('checkbox/moment: two presses in one frame give on and off, and the state is off again', (tester) async {
    final changes = <bool>[];
    final moments = await tester.pumpMono(MonoCheckbox(label: 'Alerts', onChanged: changes.add));
    await tester.tap(find.byType(MonoCheckbox));
    await tester.tap(find.byType(MonoCheckbox));
    await tester.pumpAndSettle();
    expect(changes, [true, false]);
    expect(moments, [
      moment(MonoMoment.toggle, 'checkbox', variant: 'on'),
      moment(MonoMoment.toggle, 'checkbox', variant: 'off'),
    ]);
  });

  test('checkbox/mixed: a parent with no value of the app gives an assertion', () {
    expect(() => MonoCheckbox(label: 'All files', mixed: [true].first), throwsAssertionError);
  });

  test('checkbox/name: an empty label gives an assertion with a clear text', () {
    final isNameless = throwsA(isA<AssertionError>().having((error) => '${error.message}', 'text', contains('label')));
    const empty = String.fromEnvironment('nothing');
    expect(() => MonoCheckbox(label: empty.trim()), isNameless);
  });
}

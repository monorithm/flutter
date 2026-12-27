import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/field_value.dart';

import '../../base/choice_form.dart';
import '../../common/common_tests.dart';

Rect _band(WidgetTester tester) => tester.getRect(
  find
      .descendant(
        of: find.byWidgetPredicate((w) => w is MonoSlider || w is MonoSliderRange),
        matching: find.byType(RawGestureDetector),
      )
      .first,
);
Offset _at(WidgetTester tester, double place) {
  final rect = _band(tester);
  return Offset(rect.left + 10 + place * (rect.width - 20), rect.center.dy);
}

void main() {
  testWidgets('slider/direction: the text of a limit with no letter keeps its sequence', (tester) async {
    await tester.pumpMono(
      MonoSlider(
        label: 'Volume',
        max: 100,
        initialValue: 60,
        showLimits: true,
        format: (value) => '${value.round()} %',
      ),
      around: const Around(direction: TextDirection.rtl),
    );
    expect(isBefore(tester, '100 %', '1', '%'), isTrue);
  });

  testWidgets('with no maximum, the value is from 0 to 1 in steps of 0.01', (tester) async {
    final changes = <double>[];
    await tester.pumpMono(MonoSlider(label: 'Volume', initialValue: 0.5, autofocus: true, onChanged: changes.add));
    expect(tester.spoken(), ['Volume | 0.5']);
    await tester.tapAt(_at(tester, 0.37));
    await tester.pumpAndSettle();
    expect(tester.spoken(), ['Volume | 0.37']);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    expect(changes, [0.37, 0.38, 0.48, 1, 0.99, 0]);
    await tester.pumpAndSettle();

    final ranges = <MonoSliderValues>[];
    await tester.pumpMono(MonoSliderRange(label: 'Part', onChanged: ranges.add));
    await tester.tapAt(_at(tester, 0.2));
    expect(ranges, [(start: 0.2, end: 1.0)]);
  });

  testWidgets('the step for each range, and a step of the app', (tester) async {
    for (final (min, max, step, next) in [
      (0.0, 1.0, null, 0.01),
      (0.1, 1.1, null, 0.11),
      (0.0, 0.5, null, 0.01),
      (0.0, 2.0, null, 1.0),
      (0.0, 500.0, null, 1.0),
      (0.0, 499.5, null, 1.0),
      (-50.0, 0.0, null, -49.0),
      (0.5, 1.2, null, 0.51),
      (1.5, 2.5, null, 1.51),
      (1.0, 2.0, null, 2.0),
      (4.0, 5.0, null, 5.0),
      (0.0, 1.0, 0.25, 0.25),
    ]) {
      final changes = <double>[];
      await tester.pumpMono(
        MonoSlider(key: UniqueKey(), label: 'Volume', min: min, max: max, step: step, onChanged: changes.add),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      expect(changes, [next], reason: '$min to $max, $step');
    }
  });

  testWidgets('a quantity from 1 to 2 has whole numbers, the same as from 1 to 3', (tester) async {
    final changes = <double>[];
    for (final stock in [3.0, 2.0]) {
      await tester.pumpMono(
        MonoSlider(
          key: ValueKey(stock),
          label: 'Quantity',
          initialValue: 2,
          min: 1,
          max: stock,
          onChanged: changes.add,
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
    }
    expect(changes, [1, 1]);
    final ranges = <MonoSliderValues>[];
    await tester.pumpMono(MonoSliderRange(label: 'Quantity', min: 1, max: 2, onChanged: ranges.add));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    expect(ranges, [(start: 2.0, end: 2.0)]);
  });

  testWidgets('a value above 1 with no maximum tells the app to give the maximum', (tester) async {
    for (final slider in const [
      MonoSlider(label: 'Volume', value: 40),
      MonoSlider(label: 'Volume', initialValue: 40),
      MonoSliderRange(label: 'Price', value: (start: 0, end: 40)),
      MonoSliderRange(label: 'Price', initialValue: (start: 20, end: 40)),
    ]) {
      await tester.pumpMono(slider);
      expect(
        tester.takeException(),
        isA<AssertionError>().having((error) => error.message, 'message', contains('Give max, for example max: 100')),
      );
      await tester.pumpWidget(const SizedBox());
    }
    // The limits can change below a value of the user, also to 1.
    await tester.pumpMono(const MonoSlider(label: 'Price', value: 400, max: 300));
    expect(tester.spoken(), ['Price | 300']);
    for (final stock in [5.0, 2.0, 1.0]) {
      await tester.pumpMono(MonoSlider(label: 'Quantity', value: 3, min: 1, max: stock, step: 1));
      expect(tester.takeException(), isNull, reason: 'The maximum is $stock');
      expect(tester.spoken(), ['Quantity | ${stock > 3 ? 3 : stock.round()}']);
    }
    await tester.pumpMono(const MonoSliderRange(label: 'Part', value: (start: 0, end: 40), max: 1));
    expect(tester.takeException(), isNull);
    expect(tester.spoken().last, endsWith('| 1'));
  });

  testWidgets('the form has the new value in onChanged, also with two moves in one frame', (tester) async {
    final form = MonoFormController();
    addTearDown(form.dispose);
    final told = <Object?>[], inForm = <Object?>[], ends = <Object?>[];
    void tell(Object? value) {
      told.add(value);
      inForm.add(form.values['part']);
    }

    for (final (slider, last) in [
      (MonoSlider(label: 'Volume', name: 'part', max: 100, onChanged: tell, onChangeEnd: ends.add), 60.0),
      // The app keeps its value: the slider goes back to it in the next frame.
      (MonoSlider(label: 'Volume', name: 'part', value: 10, max: 100, onChanged: tell, onChangeEnd: ends.add), 60.0),
      (
        MonoSliderRange(
          label: 'Price',
          name: 'part',
          max: 100,
          onChanged: (value) => tell([value.start, value.end]),
          onChangeEnd: (value) => ends.add([value.start, value.end]),
        ),
        [60.0, 100.0],
      ),
    ]) {
      told.clear();
      inForm.clear();
      ends.clear();
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(MonoForm(controller: form, onSubmit: (_) => null, children: [slider]));
      final step = Offset((_band(tester).width - 20) / 10, 0);
      final finger = await tester.startGesture(_at(tester, 0.2));
      for (var i = 0; i < 4; i++) {
        await finger.moveBy(step);
      }
      await finger.up();
      await tester.pumpAndSettle();
      expect(told, hasLength(greaterThan(2)));
      expect(inForm, told);
      expect(
        [told.last, ends],
        [
          last,
          [last],
        ],
      );
    }
  });

  testWidgets('slider/reset: a value that the app gives at one reset is the start value of the next reset', (
    tester,
  ) async {
    final form = ChoiceForm();
    addTearDown(form.dispose);
    double value = 100;
    late StateSetter update;
    await tester.pumpMono(
      FormScope(
        registry: form,
        child: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return MonoSlider(
              label: 'Price',
              name: 'price',
              value: value,
              max: 500,
              onChanged: (next) => setState(() => value = next),
            );
          },
        ),
      ),
    );
    await tester.tapAt(_at(tester, 0.9));
    await tester.pumpAndSettle();
    form.reset();
    update(() => value = 200);
    await tester.pumpAndSettle();
    await tester.tapAt(_at(tester, 0.9));
    await tester.pumpAndSettle();
    form.reset();
    await tester.pumpAndSettle();
    expect(value, 200);
  });

  test('a minimum that is more than the maximum gives an assertion', () {
    expect(() => MonoSlider(label: 'Price', min: 10, max: 5), throwsAssertionError);
  });

  testWidgets('slider/value: the text of a small step changes with each step', (tester) async {
    await tester.pumpMono(const MonoSlider(label: 'Rate', max: 0.01, step: 0.0001));
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(tester.semanticsOf(find.byType(MonoSlider)).value, isNot('0'));
  });

  testWidgets('slider/form: the step at zero is exactly zero', (tester) async {
    final changes = <double>[];
    await tester.pumpMono(
      MonoSlider(label: 'Offset', min: -0.3, max: 0.3, step: 0.1, initialValue: -0.1, onChanged: changes.add),
    );
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(changes, [0]);
  });

  testWidgets('slider/form: an arrow key moves a value with more than 12 digits by one step', (tester) async {
    final changes = <double>[];
    await tester.pumpMono(
      MonoSlider(
        label: 'Time',
        min: 1766800000123,
        max: 1766800000923,
        initialValue: 1766800000123,
        onChanged: changes.add,
      ),
    );
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(changes, [1766800000124]);
  });
}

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
      MonoSlider(label: 'Volume', initialValue: 60, showLimits: true, format: (value) => '${value.round()} %'),
      around: const Around(direction: TextDirection.rtl),
    );
    expect(isBefore(tester, '100 %', '1', '%'), isTrue);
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

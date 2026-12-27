import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/meter/meter.dart';

import '../../common/common_tests.dart';

void main() {
  testWidgets('meter/label: when one line has no space for the two, the value goes to the next line', (tester) async {
    await tester.pumpMono(
      const SizedBox(width: 288, child: MonoMeter(label: 'Storage in use on this phone', value: 8420, max: 10000)),
      around: const Around(size: Windows.narrow),
    );
    final label = find.text('Storage in use on this phone');
    final value = find.textContaining('8,420');
    expect(tester.getRect(value).top, greaterThanOrEqualTo(tester.getRect(label).bottom - 0.5));
  });

  testWidgets('meter/no-value: the label shows with the text of the app', (tester) async {
    await tester.pumpMono(const MonoMeter(label: 'Steps today', value: double.nan, max: 10000, noValueText: 'No data'));
    expect(find.text('No data'), findsOneWidget);
    expect(tester.semanticsOf(find.byType(MonoMeter)).value, 'No data');
  });

  testWidgets('a meter in IntrinsicWidth and IntrinsicHeight shows', (tester) async {
    await tester.pumpMono(
      const IntrinsicHeight(
        child: IntrinsicWidth(child: MonoMeter(label: 'Steps', value: 40, max: 100)),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(MonoMeter)).width, greaterThan(50));
  });

  testWidgets('meter/no-goal: a minimum that is not a number gives no bar and no error', (tester) async {
    await tester.pumpMono(const MonoMeter(label: 'Steps', value: 40, min: double.negativeInfinity, max: 100));
    expect(tester.takeException(), isNull);
  });
}

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'common_tests.dart';

void main() {
  Widget text(double lightness, {double opacity = 1}) => Opacity(
    opacity: opacity,
    child: Text.rich(
      TextSpan(
        children: [
          const TextSpan(
            text: 'Strong ',
            style: TextStyle(color: Color(0xffffffff)),
          ),
          TextSpan(
            text: 'small text',
            style: TextStyle(color: HSLColor.fromAHSL(1, 0, 0, lightness).toColor()),
          ),
        ],
      ),
    ),
  );

  testWidgets('the check finds a part of a text with too little contrast', (tester) async {
    await tester.pumpMono(text(0.4));
    await expectLater(expectTextContrast(tester), throwsA(isA<TestFailure>()));
  });

  testWidgets('a strong text and a disabled text are correct', (tester) async {
    await tester.pumpMono(text(0.8));
    await expectTextContrast(tester);
    await tester.pumpMono(text(0.4, opacity: 0.5));
    await expectTextContrast(tester);
  });
}

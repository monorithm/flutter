import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/bar_text.dart';

import '../common/common_tests.dart';

void main() {
  late double now, full;
  final probe = Builder(
    builder: (context) {
      now = MediaQuery.textScalerOf(context).scale(10);
      full = BarText.fullScalerOf(context).scale(10);
      return const SizedBox();
    },
  );

  testWidgets('a bar stops its texts at 130 %, and the full text size stays known', (tester) async {
    for (final (size, limited) in [(1.0, 10.0), (1.2, 12.0), (2.0, 13.0)]) {
      final around = Around(textSize: size);
      await tester.pumpMono(probe, around: around);
      expect((now, full), (10 * size, 10 * size), reason: 'No bar');
      await tester.pumpMono(BarText(child: probe), around: around);
      expect((now, full), (limited, 10 * size));
      await tester.pumpMono(
        BarText(child: BarText(child: probe)),
        around: around,
      );
      expect((now, full), (limited, 10 * size), reason: 'A bar in a bar');
      await tester.pumpMono(
        BarText(child: BarText.none(child: probe)),
        around: around,
      );
      expect((now, full), (10 * size, 10 * size), reason: 'A surface of the bar');
      await tester.pumpMono(
        BarText(
          child: BarText.none(child: BarText(child: probe)),
        ),
        around: around,
      );
      expect((now, full), (limited, 10 * size), reason: 'A bar in a surface of a bar');
    }
  });

  testWidgets('the texts follow a change of the text size of the user', (tester) async {
    await tester.pumpMono(BarText(child: probe));
    expect((now, full), (10, 10));
    await tester.pumpMono(BarText(child: probe), around: const Around(textSize: 1.5));
    expect((now, full), (13, 15));
  });
}

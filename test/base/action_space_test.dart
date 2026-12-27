import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/action_space.dart';

void main() {
  testWidgets('action-space: the nearest part sets the height, and null takes it away', (tester) async {
    final heights = <double>[];
    final reader = Builder(
      builder: (context) {
        heights.add(ActionSpace.of(context));
        return const SizedBox();
      },
    );
    await tester.pumpWidget(reader);
    await tester.pumpWidget(ActionSpace(minHeight: 52, child: reader));
    await tester.pumpWidget(ActionSpace(minHeight: 52, child: ActionSpace(minHeight: null, child: reader)));
    expect(heights, [0, 52, 0]);
  });
}

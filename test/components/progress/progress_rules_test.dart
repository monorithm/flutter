import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/progress/progress.dart';

import '../../common/common_tests.dart';

void main() {
  for (final (size, text) in [(const Size(110, 72), 1.0), (const Size(240, 140), 2.0)]) {
    testWidgets('progress/status-room: a long status in a region of $size at ${text * 100} % has only full lines', (
      tester,
    ) async {
      await tester.pumpMono(
        SizedBox.fromSize(
          size: size,
          child: const MonoSkeleton(
            label: 'Loading the orders of this week and the last week',
            loading: true,
            shapes: MonoSkeletonShape.media(radius: 6),
          ),
        ),
        around: Around(textSize: text),
        settle: false,
      );
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      final status = find.descendant(of: find.byType(MonoSkeleton), matching: find.byType(RichText));
      final box = tester.renderObject<RenderParagraph>(status);
      final line = box.getMinIntrinsicHeight(double.infinity);
      expect(box.size.height, moreOrLessEquals((box.size.height / line).round() * line, epsilon: 0.5));
      expect(box.size.height, greaterThan(line * 1.5), reason: 'It uses the free lines');
      expect(tester.getRect(status).bottom, lessThan(tester.getRect(find.byType(MonoSkeleton)).bottom));
    });
  }

  testWidgets('a bar in a Row with no Expanded shows, as a meter does', (tester) async {
    await tester.pumpMono(const Row(children: [MonoProgressBar(label: 'Uploading', value: 0.4)]));
    final error = tester.takeException();
    expect(error, isNull);
  });
}

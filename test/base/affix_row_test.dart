import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/affix_row.dart';

import '../common/common_tests.dart';

void main() {
  const text = Key('text'), first = Key('first'), last = Key('last');

  /// A part whose own width is [width], and that wraps after each [word].
  Widget part(Key key, double width, [double word = 10]) => Wrap(
    key: key,
    children: [for (var x = 0.0; x < width; x += word) SizedBox(width: word, height: 20)],
  );

  Widget row({double? before, double? after, double word = 10, double height = 44}) => AffixRow(
    prefix: before == null ? null : part(first, before, word),
    content: SizedBox(key: text, height: height),
    suffix: after == null ? null : part(last, after, word),
  );

  Future<List<double>> widths(WidgetTester tester, Widget row, {TextDirection direction = TextDirection.ltr}) async {
    await tester.pumpMono(
      SizedBox(width: 300, child: row),
      around: Around(direction: direction),
    );
    return [
      for (final key in [first, text, last])
        if (find.byKey(key).evaluate().isNotEmpty) tester.getSize(find.byKey(key)).width,
    ];
  }

  testWidgets('a short text has its own width, and the content gets the rest', (tester) async {
    expect(await widths(tester, row(before: 40)), [40, 260]);
    expect(await widths(tester, row(after: 40)), [260, 40]);
    expect(await widths(tester, row(before: 40, after: 60)), [40, 200, 60]);
    expect(await widths(tester, row()), [300]);
  });

  testWidgets('a long text gets half of the width and wraps', (tester) async {
    expect(await widths(tester, row(before: 400)), [150, 150]);
    expect(tester.getSize(find.byType(AffixRow)).height, 60, reason: '27 lines of 10 px in 150 px');
    expect(await widths(tester, row(before: 400, after: 400)), [75, 150, 75]);
    expect(await widths(tester, row(before: 20, after: 400)), [
      20,
      150,
      130,
    ], reason: 'The short text leaves its space');
    expect(await widths(tester, row(before: 400, after: 20)), [130, 150, 20]);
  });

  testWidgets('a word that does not fit in the half gets up to two thirds', (tester) async {
    expect(await widths(tester, row(before: 180, word: 180)), [180, 120]);
    expect(await widths(tester, row(before: 400, word: 200)), [200, 100]);
    expect(await widths(tester, row(before: 200, word: 100)), [150, 150]);
  });

  testWidgets('the parts have the same height, and their sequence follows the direction', (tester) async {
    for (final direction in TextDirection.values) {
      await widths(tester, row(before: 40, after: 60, height: 70), direction: direction);
      final places = [
        for (final key in [first, text, last]) tester.getRect(find.byKey(key)),
      ];
      expect(places.map((place) => place.height), everyElement(70));
      final ordered = direction == TextDirection.ltr ? places : places.reversed.toList();
      expect(ordered[0].right, ordered[1].left);
      expect(ordered[1].right, ordered[2].left);
    }
  });

  testWidgets('it gives its size before the layout', (tester) async {
    await tester.pumpMono(IntrinsicWidth(child: row(before: 40, after: 60)));
    expect(tester.getSize(find.byType(AffixRow)), const Size(200, 44), reason: 'No text wraps');
    await tester.pumpMono(SizedBox(width: 300, child: IntrinsicHeight(child: row(before: 400))));
    expect(tester.getSize(find.byType(AffixRow)), const Size(300, 60));
  });

  testWidgets('a press goes to each part, and the direction can change', (tester) async {
    final presses = <String>[];
    Widget button(String name) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => presses.add(name),
      child: const SizedBox(width: 40, height: 44),
    );
    for (final direction in TextDirection.values) {
      await tester.pumpMono(
        SizedBox(
          width: 300,
          child: AffixRow(prefix: button('first'), content: button('text'), suffix: button('last')),
        ),
        around: Around(direction: direction),
      );
      final box = tester.getRect(find.byType(AffixRow));
      for (final x in [10.0, 150.0, 290.0]) {
        await tester.tapAt(box.topLeft + Offset(x, 20));
      }
    }
    expect(presses, ['last', 'text', 'first', 'first', 'text', 'last'], reason: 'First from right to left');
  });
}

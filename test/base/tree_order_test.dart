import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/tree_order.dart';

import '../common/common_tests.dart';

void main() {
  testWidgets('the items have the sequence of the tree, also after a change of the tree', (tester) async {
    Widget row(String text) => Row(
      key: ValueKey(text),
      children: [
        Text(text),
        Column(children: [Text('$text.1'), Text('$text.2')]),
      ],
    );
    Future<void> show(List<String> rows) => tester.pumpMono(Column(children: [for (final text in rows) row(text)]));
    List<String> order(List<String> items) =>
        inTreeOrder(items, (item) => tester.element(find.text(item, skipOffstage: false)));

    await show(['a', 'c']);
    expect(order(['c.2', 'c', 'a.2', 'a.1']), ['a.1', 'a.2', 'c', 'c.2']);
    await show(['c', 'b', 'a']);
    expect(order(['a', 'b.1', 'c.2', 'c.1', 'b']), ['c.1', 'c.2', 'b', 'b.1', 'a']);
    expect(order(['a']), ['a']);
    expect(order([]), isEmpty);
  });

  testWidgets('a place around a different place comes first, and two items with one place keep their sequence', (
    tester,
  ) async {
    await tester.pumpMono(
      const Center(
        child: Padding(padding: EdgeInsets.zero, child: SizedBox()),
      ),
    );
    final places = {
      'box': tester.element(find.byType(SizedBox).last),
      'center': tester.element(find.byType(Center).first),
      'second': tester.element(find.byType(SizedBox).last),
    };
    expect(inTreeOrder(places.keys, (item) => places[item]!), ['center', 'box', 'second']);
  });
}

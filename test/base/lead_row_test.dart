import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/lead_row.dart';

const _lead = ValueKey('lead');
const _content = ValueKey('content');
const _color = Color(0xff123456);

/// A control of 60 px and a content that needs 100 px. With the line and the two borders, they need 163 px.
Widget _row({
  double? width,
  TextDirection direction = TextDirection.ltr,
  Widget lead = const SizedBox(key: _lead, width: 60, height: 20),
  double contentWidth = 100,
  double contentHeight = 30,
  ValueChanged<bool>? onAbove,
  Widget Function(Widget row)? around,
}) {
  final row = LeadRow(
    lead: lead,
    content: SizedBox(key: _content, height: contentHeight),
    contentWidth: contentWidth,
    minHeight: 44,
    line: 1,
    lineColor: _color,
    border: 1,
    onAbove: onAbove,
  );
  return Directionality(
    textDirection: direction,
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: width, child: around?.call(row) ?? row),
    ),
  );
}

void main() {
  final row = find.byType(LeadRow);
  Rect lead(WidgetTester tester) => tester.getRect(find.byKey(_lead));
  Rect content(WidgetTester tester) => tester.getRect(find.byKey(_content));

  testWidgets('the control has the full height, and the line and the content are in the border', (tester) async {
    await tester.pumpWidget(_row(width: 200));
    expect([lead(tester), content(tester)], [const Rect.fromLTWH(0, 0, 60, 44), const Rect.fromLTRB(61, 1, 199, 43)]);
    expect(row, paints..rect(rect: const Rect.fromLTRB(60, 1, 61, 43), color: _color));
    await tester.pumpWidget(_row(width: 200, direction: TextDirection.rtl));
    expect([lead(tester), content(tester)], [const Rect.fromLTRB(140, 0, 200, 44), const Rect.fromLTRB(1, 1, 139, 43)]);
    expect(row, paints..rect(rect: const Rect.fromLTRB(139, 1, 140, 43), color: _color));
    // A content that is higher than the minimum makes the two parts higher.
    await tester.pumpWidget(_row(width: 200, contentHeight: 60));
    expect([lead(tester).height, content(tester).height], [62, 60]);
  });

  testWidgets('the control goes above the content when the content gets less than it needs', (tester) async {
    final told = <bool>[];
    await tester.pumpWidget(_row(width: 162, onAbove: told.add));
    expect([tester.getSize(row), told], [const Size(162, 44), isEmpty]);
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(_row(width: 161, direction: direction, onAbove: told.add));
      // Each of the two lines has the minimum height.
      expect(tester.getSize(row), const Size(161, 89));
      expect(
        [lead(tester), content(tester)],
        [const Rect.fromLTWH(0, 0, 161, 44), const Rect.fromLTRB(1, 45, 160, 88)],
      );
      expect(row, paints..rect(rect: const Rect.fromLTRB(1, 44, 160, 45), color: _color));
    }
    // One call for each change.
    expect(told, [true]);
    await tester.pumpWidget(_row(width: 300, onAbove: told.add));
    expect(
      [lead(tester).height, told],
      [
        44,
        [true, false],
      ],
    );
  });

  testWidgets('the state of the parts stays when the place changes', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    Widget page(double width) => _row(
      width: width,
      lead: Focus(
        focusNode: node,
        child: const SizedBox(key: _lead, width: 60, height: 20),
      ),
    );
    await tester.pumpWidget(page(200));
    node.requestFocus();
    await tester.pump();
    await tester.pumpWidget(page(120));
    expect([lead(tester).width, node.hasFocus], [120, isTrue]);
  });

  testWidgets('a parent can ask for the size of the content', (tester) async {
    for (final (width, height) in [(200.0, 44.0), (120.0, 89.0)]) {
      await tester.pumpWidget(
        _row(
          width: width,
          around: (row) => IntrinsicHeight(child: row),
        ),
      );
      expect(tester.getSize(row), Size(width, height));
    }
    await tester.pumpWidget(_row(around: (row) => IntrinsicWidth(child: row)));
    expect(tester.getSize(row), const Size(162, 44));
    // A full pixel, thus a text does not wrap in its own width.
    await tester.pumpWidget(_row(width: 200, lead: const SizedBox(key: _lead, width: 60.4, height: 20)));
    expect(lead(tester).width, 61);
  });

  testWidgets('a box with a fixed height gives the free height to the content', (tester) async {
    for (final (width, places) in [(200.0, (100.0, 98.0)), (120.0, (44.0, 54.0))]) {
      await tester.pumpWidget(
        _row(
          width: width,
          around: (row) => SizedBox(height: 100, child: row),
        ),
      );
      expect(tester.getSize(row).height, 100);
      expect((lead(tester).height, content(tester).height), places);
    }
  });
}

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// The texts in which a line ends with the minus sign. The next line then starts with a positive number. An empty list is correct.
List<String> lostSigns(WidgetTester tester) => [
  for (final text in tester.allRenderObjects.whereType<RenderParagraph>().toSet())
    if (text.hasSize && text.text.toPlainText(includeSemanticsLabels: false).contains('\u2212'))
      if (_linesOf(text) case final lines when lines.any((line) => line.trimRight().endsWith('\u2212')))
        lines.join(' // '),
];

/// The lines of [text] as a user sees them, with no invisible marks.
List<String> _linesOf(RenderParagraph text) {
  final data = text.text.toPlainText(includeSemanticsLabels: false);
  final lines = <int, StringBuffer>{};
  for (var i = 0; i < data.length; i++) {
    final code = data.codeUnitAt(i);
    if (code == 0x2060 || (code >= 0x2066 && code <= 0x2069)) continue;
    final boxes = text.getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + 1));
    if (boxes.isEmpty) continue;
    lines.putIfAbsent(boxes.first.toRect().center.dy.round(), StringBuffer.new).write(data[i]);
  }
  return [for (final line in lines.values) line.toString()];
}

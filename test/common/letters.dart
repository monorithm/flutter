import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

RenderParagraph _paragraph(WidgetTester tester, String words) =>
    tester.renderObject(find.descendant(of: find.text(words), matching: find.byType(RichText)));

/// The place of the letters of [words] on the screen, one box for each line. The box of the widget can be higher.
List<Rect> lettersOf(WidgetTester tester, String words) {
  final paragraph = _paragraph(tester, words);
  final all = TextSelection(baseOffset: 0, extentOffset: paragraph.text.toPlainText().length);
  final lines = <Rect>[];
  for (final box in paragraph.getBoxesForSelection(all)) {
    final part = MatrixUtils.transformRect(paragraph.getTransformTo(null), box.toRect());
    if (lines.isNotEmpty && part.center.dy < lines.last.bottom) {
      lines.last = lines.last.expandToInclude(part);
    } else {
      lines.add(part);
    }
  }
  return lines;
}

/// The line below the letters of the first line of [words] on the screen.
double baselineOf(WidgetTester tester, String words) {
  final paragraph = _paragraph(tester, words);
  return paragraph.localToGlobal(Offset.zero).dy +
      paragraph.getDryBaseline(paragraph.constraints, TextBaseline.alphabetic)!;
}

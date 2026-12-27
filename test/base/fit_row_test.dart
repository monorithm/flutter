import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/fit_row.dart';

const _text = ValueKey('text');
const _end = ValueKey('end');

/// A word of [length] letters is [length] times 10 px wide with the font of the tests.
Widget _words(String text, Key key) => Text(text, key: key, style: const TextStyle(fontSize: 10, height: 1));

Widget _row({
  required double width,
  String text = 'aaaa aaaa aaaa aaaa',
  String end = 'bbbb',
  double minTextWidth = 0,
  bool textNeedsThird = false,
  TextDirection direction = TextDirection.ltr,
  CrossAxisAlignment alignment = CrossAxisAlignment.center,
  AlignmentGeometry endAlignment = AlignmentDirectional.centerStart,
  double? endCenter,
  Widget? endPart,
}) => Directionality(
  textDirection: direction,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: width,
      child: FitRow(
        gap: 10,
        runGap: 4,
        minTextWidth: minTextWidth,
        textNeedsThird: textNeedsThird,
        crossAxisAlignment: alignment,
        endAlignment: endAlignment,
        endCenter: endCenter,
        text: _words(text, _text),
        end: endPart ?? _words(end, _end),
      ),
    ),
  ),
);

void main() {
  RenderFitRow row(WidgetTester tester) => tester.renderObject(find.byType(FitRow));

  testWidgets('fit-row/wide: the text takes the free width, and the end part is at the end side', (tester) async {
    await tester.pumpWidget(_row(width: 300));
    expect(row(tester).isBelow, isFalse);
    expect(tester.getRect(find.byKey(_text)), const Rect.fromLTWH(0, 0, 250, 10));
    expect(tester.getRect(find.byKey(_end)), const Rect.fromLTWH(260, 0, 40, 10));
  });

  testWidgets('fit-row/center: the center of the end part is on a line of the text, and never above the text', (
    tester,
  ) async {
    const icon = SizedBox.square(key: _end, dimension: 20);
    Future<(double, double, double)> tops(CrossAxisAlignment alignment, double center, {Widget? end = icon}) async {
      await tester.pumpWidget(_row(width: 300, alignment: alignment, endCenter: center, endPart: end));
      final height = tester.getSize(find.byType(FitRow)).height;
      expect(row(tester).getDryLayout(const BoxConstraints(maxWidth: 300)).height, height);
      return (tester.getRect(find.byKey(_text)).top, tester.getRect(find.byKey(_end)).top, height);
    }

    for (final alignment in [CrossAxisAlignment.start, CrossAxisAlignment.baseline]) {
      expect(await tops(alignment, 5), (0, 0, 20));
      expect(await tops(alignment, 16), (0, 6, 26));
    }
    // An end part with a text has the baseline of the text.
    expect(await tops(CrossAxisAlignment.baseline, 16, end: null), (0, 0, 10));
    expect(await tops(CrossAxisAlignment.start, 16, end: null), (0, 11, 21));
  });

  testWidgets('fit-row/direction: from right to left, the end part is at the left', (tester) async {
    await tester.pumpWidget(_row(width: 300, direction: TextDirection.rtl));
    expect(tester.getRect(find.byKey(_end)).left, 0);
    expect(tester.getRect(find.byKey(_text)).left, 50);
    await tester.pumpWidget(_row(width: 300, direction: TextDirection.rtl, end: 'b' * 25));
    expect(tester.getRect(find.byKey(_end)).right, 300);
  });

  testWidgets('fit-row/third: the end part goes below a text with less than one third of the width', (tester) async {
    await tester.pumpWidget(_row(width: 300, end: 'b' * 19));
    expect(row(tester).isBelow, isFalse, reason: 'The text has 100 of 300 px');
    await tester.pumpWidget(_row(width: 300, end: 'b' * 20));
    expect(row(tester).isBelow, isTrue, reason: 'The text would have 90 of 300 px');
    expect(tester.getRect(find.byKey(_text)).width, 300);
    expect(tester.getRect(find.byKey(_end)), const Rect.fromLTWH(0, 14, 200, 10));
  });

  testWidgets('fit-row/short: a short text stays next to a wide end part', (tester) async {
    await tester.pumpWidget(_row(width: 300, text: 'aaaa', end: 'b' * 24));
    expect(row(tester).isBelow, isFalse, reason: 'The text has 50 px, and it needs 40 px');
    expect(tester.getRect(find.byKey(_text)), const Rect.fromLTWH(0, 0, 50, 10));
    expect(tester.getRect(find.byKey(_end)), const Rect.fromLTWH(60, 0, 240, 10));
    await tester.pumpWidget(_row(width: 300, text: 'aaaa', end: 'b' * 26));
    expect(row(tester).isBelow, isTrue, reason: 'The text would have 30 px');
    await tester.pumpWidget(_row(width: 300, text: 'aaaa aa', end: 'b' * 23));
    expect(row(tester).isBelow, isTrue, reason: 'The two words need 70 px for one line, and they would have 60 px');
    // A part with no own width gets the smallest width of the contract.
    const free = SizedBox(key: _text, width: double.infinity, height: 10);
    Widget build({required bool textNeedsThird}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 300,
          child: FitRow(
            gap: 10,
            minTextWidth: 44,
            textNeedsThird: textNeedsThird,
            text: free,
            end: _words('b' * 20, _end),
          ),
        ),
      ),
    );
    await tester.pumpWidget(build(textNeedsThird: false));
    expect(tester.getSize(find.byKey(_text)).width, 90);
    await tester.pumpWidget(build(textNeedsThird: true));
    expect(tester.getSize(find.byKey(_text)).width, 300, reason: 'The end part is below it');
  });

  testWidgets('fit-row/needs-third: a contract can ask for one third also for a short text', (tester) async {
    Widget short(int letters, {required bool textNeedsThird}) =>
        _row(width: 300, text: 'aaaa', end: 'b' * letters, textNeedsThird: textNeedsThird);
    await tester.pumpWidget(short(19, textNeedsThird: true));
    expect(row(tester).isBelow, isFalse, reason: 'The text has 100 of 300 px');
    await tester.pumpWidget(short(20, textNeedsThird: true));
    expect(row(tester).isBelow, isTrue, reason: 'The text would have 90 of 300 px');
    await tester.pumpWidget(short(20, textNeedsThird: false));
    expect(row(tester).isBelow, isFalse, reason: 'A change of the value makes a new layout');
    for (final (textNeedsThird, width) in [(false, 40.0 + 10 + 90), (true, (10.0 + 90) * 3 / 2)]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: IntrinsicWidth(
              child: FitRow(
                gap: 10,
                textNeedsThird: textNeedsThird,
                text: _words('aaaa', _text),
                end: _words('b' * 9, _end),
              ),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(FitRow)).width, width);
      expect(row(tester).isBelow, isFalse, reason: 'Its natural width has space for the two parts');
    }
  });

  testWidgets('fit-row/word: the text is never narrower than its longest word', (tester) async {
    await tester.pumpWidget(_row(width: 300, text: 'a ${'a' * 24}', end: 'bbbb'));
    expect(row(tester).isBelow, isFalse);
    await tester.pumpWidget(_row(width: 300, text: 'a ${'a' * 26}', end: 'bbbb'));
    expect(row(tester).isBelow, isTrue);
  });

  testWidgets('fit-row/minimum: a contract can give a larger minimum', (tester) async {
    await tester.pumpWidget(_row(width: 300, minTextWidth: 250));
    expect(row(tester).isBelow, isFalse);
    await tester.pumpWidget(_row(width: 300, minTextWidth: 260));
    expect(row(tester).isBelow, isTrue);
    await tester.pumpWidget(_row(width: 300, minTextWidth: 900, endAlignment: AlignmentDirectional.centerEnd));
    expect(tester.getRect(find.byKey(_end)).right, 300);
  });

  testWidgets('fit-row/long-end: an end part that is wider than the row wraps', (tester) async {
    await tester.pumpWidget(_row(width: 100, end: 'bbbbbb bbbbbb bbbbbb'));
    expect(row(tester).isBelow, isTrue);
    expect(tester.getSize(find.byKey(_end)).height, 30);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fit-row/alignment: start, center, end, and baseline', (tester) async {
    const tall = SizedBox(key: _end, width: 40, height: 50);
    for (final (alignment, top) in [
      (CrossAxisAlignment.start, 0.0),
      (CrossAxisAlignment.center, 20.0),
      (CrossAxisAlignment.end, 40.0),
    ]) {
      await tester.pumpWidget(_row(width: 300, alignment: alignment, endPart: tall));
      expect(tester.getRect(find.byKey(_text)).top, top, reason: '$alignment');
    }
    const large = Text('b', key: _end, style: TextStyle(fontSize: 40, height: 1));
    await tester.pumpWidget(_row(width: 300, alignment: CrossAxisAlignment.baseline, endPart: large));
    double line(Key key) =>
        tester.getTopLeft(find.byKey(key)).dy +
        tester
            .renderObject<RenderBox>(find.byKey(key))
            .getDryBaseline(BoxConstraints.tight(tester.getSize(find.byKey(key))), TextBaseline.alphabetic)!;
    expect(line(_text), moreOrLessEquals(line(_end), epsilon: 0.01));
  });

  testWidgets('fit-row/no-end: a text with no end part has the full width, and a change keeps the text', (
    tester,
  ) async {
    Widget build(Widget? end) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: FitRow(gap: 10, text: _words('aaaa', _text), end: end),
      ),
    );
    await tester.pumpWidget(build(null));
    expect(tester.getSize(find.byKey(_text)).width, 800);
    final element = tester.element(find.byKey(_text));
    await tester.pumpWidget(build(_words('bbbb', _end)));
    expect(tester.getSize(find.byKey(_text)).width, 750);
    expect(tester.element(find.byKey(_text)), same(element));
  });

  testWidgets('fit-row/measure: the dry layout, the baseline, and the intrinsic sizes are the same as the layout', (
    tester,
  ) async {
    for (final width in [300.0, 100.0]) {
      await tester.pumpWidget(_row(width: width));
      final box = row(tester);
      final constraints = BoxConstraints(maxWidth: width);
      expect(box.getDryLayout(constraints), box.size);
      expect(box.getMaxIntrinsicHeight(width), box.size.height);
      expect(box.getDryBaseline(constraints, TextBaseline.alphabetic), isNotNull);
    }
    final box = row(tester);
    expect(box.getMinIntrinsicWidth(double.infinity), 40);
    expect(box.getMaxIntrinsicWidth(double.infinity), 190 + 10 + 40);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: IntrinsicWidth(
            child: FitRow(gap: 10, text: _words('aaaa', _text), end: _words('bbbbbbbbb', _end)),
          ),
        ),
      ),
    );
    expect(row(tester).isBelow, isFalse, reason: 'Its natural width has space for the two parts');
  });

  testWidgets('fit-row/natural: a text that does not wrap keeps its width, and the end part gets the rest', (
    tester,
  ) async {
    Widget build(double width, {Widget? end}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: FitRow(
            gap: 10,
            runGap: 4,
            textWraps: false,
            endAddsHeight: false,
            endAlignment: AlignmentDirectional.centerEnd,
            text: _words('aaaa aaaa', _text),
            end: end ?? const SizedBox(key: _end, width: 100, height: 30),
          ),
        ),
      ),
    );
    await tester.pumpWidget(build(200));
    expect(row(tester).isBelow, isFalse);
    expect(tester.getRect(find.byKey(_end)), const Rect.fromLTWH(100, -10, 100, 30));
    expect(tester.getSize(find.byType(FitRow)).height, 10, reason: 'The end part does not add to the height');
    await tester.pumpWidget(build(199));
    expect(row(tester).isBelow, isTrue);
    expect(tester.getRect(find.byKey(_end)), const Rect.fromLTWH(99, 14, 100, 30));
    expect(tester.getSize(find.byType(FitRow)).height, 44);
    // A part with no limit gets all the width next to the text.
    const greedy = SizedBox(key: _end, width: double.infinity, child: SizedBox(width: 100, height: 8));
    await tester.pumpWidget(build(300, end: greedy));
    expect(tester.getRect(find.byKey(_end)).left, 100);
    expect(tester.getSize(find.byKey(_end)).width, 200);
    await tester.pumpWidget(build(150, end: greedy));
    expect(tester.getSize(find.byKey(_end)).width, 150);
  });

  testWidgets('fit-row/press: each part gets its presses', (tester) async {
    final presses = <String>[];
    Widget part(String name, Key key) => GestureDetector(
      key: key,
      onTap: () => presses.add(name),
      child: _words(name, key == _text ? const ValueKey('a') : const ValueKey('b')),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FitRow(text: part('one', _text), end: part('two', _end)),
      ),
    );
    await tester.tapAt(tester.getTopLeft(find.byKey(_text)) + const Offset(5, 5));
    await tester.tap(find.byKey(_end));
    expect(presses, ['one', 'two']);
  });

  testWidgets('fit-row/below: the end part can always be below the text, and keeps its state', (tester) async {
    Widget build({required bool endBelow}) => Directionality(
      textDirection: TextDirection.rtl,
      child: Align(
        alignment: Alignment.topLeft,
        child: IntrinsicWidth(
          child: FitRow(
            gap: 10,
            runGap: 4,
            endBelow: endBelow,
            text: _words('aaaa aaaa', _text),
            end: const SizedBox(key: _end, width: 40, height: 30),
          ),
        ),
      ),
    );
    await tester.pumpWidget(build(endBelow: false));
    expect(row(tester).isBelow, isFalse);
    final element = tester.element(find.byKey(_end));
    await tester.pumpWidget(build(endBelow: true));
    expect(row(tester).isBelow, isTrue);
    expect(tester.getSize(find.byType(FitRow)).width, 90);
    expect(tester.getRect(find.byKey(_end)), const Rect.fromLTWH(50, 14, 40, 30));
    expect(tester.element(find.byKey(_end)), element);
  });
}

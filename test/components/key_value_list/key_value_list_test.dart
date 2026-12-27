import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/tone.dart';
import 'package:monorithm_ui/src/components/avatar/avatar.dart';
import 'package:monorithm_ui/src/components/badge/badge.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';
import 'package:monorithm_ui/src/components/identity_line/identity_line.dart';
import 'package:monorithm_ui/src/components/key_value_list/key_value_list.dart';
import 'package:monorithm_ui/src/components/text/text.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

const _address = '12 Long Street, the second floor, the door on the left side of the stairs';
const _items = [
  MonoKeyValueItem('Customer', 'Alex Kim'),
  MonoKeyValueItem.widget('Status', MonoBadge('Shipped', tone: MonoTone.highlight)),
  MonoKeyValueItem('Note', null),
  MonoKeyValueItem('Address', _address),
  MonoKeyValueItem('Total', '-1,120.00', numeric: true, strong: true),
];

/// A text size that rounds each font size down, as some systems do.
class _Rounded extends TextScaler {
  const _Rounded(this.factor);

  final double factor;

  @override
  double scale(double fontSize) => (fontSize * factor * 64).floor() / 64;

  @override
  double get textScaleFactor => factor;
}

void main() {
  Finder text(String words) => find.textContaining(words, findRichText: true).first;
  Rect box(WidgetTester tester, String words) => tester.getRect(text(words));
  RenderParagraph paragraph(WidgetTester tester, String words) => tester.renderObject(text(words));
  TextStyle style(WidgetTester tester, String words) => paragraph(tester, words).text.style!;
  Rect list(WidgetTester tester) => tester.getRect(find.byType(MonoKeyValueList));
  double baseline(WidgetTester tester, String words) {
    final lines = paragraph(tester, words);
    return lines.localToGlobal(Offset(0, lines.getDryBaseline(lines.constraints, TextBaseline.alphabetic)!)).dy;
  }

  Set<double> lines(WidgetTester tester, String words) {
    final part = paragraph(tester, words);
    final end = part.text.toPlainText(includeSemanticsLabels: false).length;
    return part
        .getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: end))
        .map((it) => it.top.roundToDouble())
        .toSet();
  }

  testWidgets('key-value-list/role: a screen reader gets each key together with its value', (tester) async {
    await tester.pumpMono(const MonoKeyValueList(items: _items));
    expect(tester.spoken(), [
      'Customer\nAlex Kim',
      'Status\nShipped',
      'Note\nNot set',
      'Address\n$_address',
      'Total\n\u22121,120.00',
    ]);
  });

  testWidgets('key-value-list/control: no row is a target, and a link in a value is the only target', (tester) async {
    var opens = 0;
    await tester.pumpMono(
      MonoKeyValueList(
        items: [
          const MonoKeyValueItem('Customer', 'Alex Kim'),
          MonoKeyValueItem.widget('Parcel', MonoTextLink('PX 1048', onPressed: () => opens++)),
        ],
      ),
    );
    expect(tester.spoken(), ['Customer\nAlex Kim', 'Parcel', 'PX 1048']);
    final row = tester.getSemantics(find.bySemanticsLabel('Parcel'));
    expect(row.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    expect(tester.getSemantics(find.bySemanticsLabel('PX 1048')), isSemantics(isLink: true, hasTapAction: true));
    await tester.tapAt(box(tester, 'Parcel').center);
    expect(opens, 0);
    await tester.tap(text('PX 1048'));
    expect(opens, 1);
  });

  group(
    'key-value-list/role key-value-list/control: a value is one part with its key, and a control is a part of its own:',
    () {
      void nothing() {}
      final values = <String, (Widget, List<String>)>{
        'a badge in an Align': (const Align(child: MonoBadge('Paid')), ['Key\nPaid']),
        'a MonoText': (const MonoText('Alex Kim'), ['Key\nAlex Kim']),
        'a Text with parts': (
          const Text.rich(
            TextSpan(
              text: 'Alex ',
              children: [TextSpan(text: 'Kim')],
            ),
          ),
          ['Key\nAlex Kim'],
        ),
        'two texts': (const Column(children: [Text('Alex'), Text('Kim')]), ['Key\nAlex\nKim']),
        'an identity line': (const MonoIdentityLine(name: 'Alex Kim'), ['Key\nAlex Kim']),
        'an identity line with a link': (MonoIdentityLine(name: 'Alex Kim', onPressed: nothing), ['Key', 'Alex Kim']),
        'an avatar': (const MonoAvatar(name: 'Alex Kim'), ['Key\nAlex Kim']),
        'a disabled link': (const MonoTextLink('PX 1048', onPressed: null), ['Key', 'PX 1048']),
        'a link in a text': (
          MonoText.rich([const MonoSpan('See '), MonoSpan.link('the rules', onPressed: nothing)]),
          ['Key', 'See ', 'the rules'],
        ),
        'a text and a button': (
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('PX 1048'),
              MonoIconButton(label: 'Copy', icon: const MonoIcon(MonoIcons.copy), onPressed: nothing),
            ],
          ),
          ['Key\nPX 1048', 'Copy'],
        ),
        'a GestureDetector': (GestureDetector(onTap: nothing, child: const Text('PX 1048')), ['Key', 'PX 1048']),
        'a long press': (GestureDetector(onLongPress: nothing, child: const Text('PX 1048')), ['Key', 'PX 1048']),
        'a button of the app': (
          Semantics(button: true, onTap: nothing, child: const Text('PX 1048')),
          ['Key', 'PX 1048'],
        ),
      };
      for (final MapEntry(key: name, value: (value, expected)) in values.entries) {
        testWidgets(name, (tester) async {
          for (final textSize in [1.0, 1.6]) {
            await tester.pumpMono(
              MonoKeyValueList(items: [MonoKeyValueItem.widget('Key', value)]),
              around: Around(textSize: textSize),
            );
            expect(tester.spoken(), expected, reason: 'Text size $textSize');
            expect(tester.nodeOf(find.text('Key')).getSemanticsData().actions, 0, reason: 'The row is not a target');
          }
        });
      }

      testWidgets('a GestureDetector that starts to act later, and stops', (tester) async {
        late StateSetter change;
        VoidCallback? act;
        for (final textSize in [1.0, 1.6]) {
          act = null;
          await tester.pumpMono(
            StatefulBuilder(
              builder: (context, setState) {
                change = setState;
                return MonoKeyValueList(
                  items: [
                    const MonoKeyValueItem('First', 'One'),
                    MonoKeyValueItem.widget('Key', GestureDetector(onTap: act, child: const Text('PX 1048'))),
                  ],
                );
              },
            ),
            around: Around(textSize: textSize),
          );
          expect(tester.spoken(), ['First\nOne', 'Key\nPX 1048']);
          change(() => act = nothing);
          await tester.pump();
          expect(tester.spoken(), ['First\nOne', 'Key', 'PX 1048']);
          expect(tester.nodeOf(find.text('Key')).getSemanticsData().actions, 0);
          change(() => act = null);
          await tester.pump();
          expect(tester.spoken(), ['First\nOne', 'Key\nPX 1048']);
        }
      });

      testWidgets('from right to left, and in a selection area', (tester) async {
        for (final textSize in [1.0, 1.6]) {
          await tester.pumpMono(
            SelectableRegion(
              selectionControls: emptyTextSelectionControls,
              child: MonoKeyValueList(
                items: [
                  const MonoKeyValueItem('Total', '-5.00', numeric: true),
                  const MonoKeyValueItem.widget('Customer', MonoText('Alex Kim')),
                  MonoKeyValueItem.widget('Key', GestureDetector(onTap: nothing, child: const Text('PX 1048'))),
                  MonoKeyValueItem.widget('Parcel', MonoTextLink('PX 1049', onPressed: nothing)),
                ],
              ),
            ),
            around: Around(textSize: textSize, direction: TextDirection.rtl),
          );
          expect(tester.spoken(), ['Total\n\u22125.00', 'Customer\nAlex Kim', 'Key', 'PX 1048', 'Parcel', 'PX 1049']);
        }
      });
    },
  );

  testWidgets('key-value-list/layout: the key is on the baseline of the name of an identity line', (tester) async {
    for (final variant in MonoIdentityLineVariant.values) {
      for (final density in MonoDensity.values) {
        for (final (textSize, onPressed) in [(1.0, null), (1.0, () {}), (1.5, null)]) {
          await tester.pumpMono(
            MonoKeyValueList(
              items: [
                MonoKeyValueItem.widget(
                  'Customer',
                  MonoIdentityLine(
                    name: 'Sam Rivera',
                    handle: 'Administrator',
                    verified: true,
                    variant: variant,
                    onPressed: onPressed,
                  ),
                ),
              ],
            ),
            around: Around(density: density, textSize: textSize),
          );
          expect(
            baseline(tester, 'Customer') - baseline(tester, 'Sam Rivera'),
            closeTo(0, 0.01),
            reason: '${variant.name}, ${density.name}, text $textSize, link: ${onPressed != null}',
          );
          // A parent that asks for the size before the layout gets the same line.
          final row = tester.renderObject<RenderBox>(find.byType(MonoIdentityLine));
          expect(
            row.getDryBaseline(row.constraints, TextBaseline.alphabetic)! + row.localToGlobal(Offset.zero).dy,
            closeTo(baseline(tester, 'Sam Rivera'), 0.01),
          );
        }
      }
    }
  });

  testWidgets('key-value-list/layout: the two sides, one baseline, and a gap of 8 px', (tester) async {
    await tester.pumpMono(
      const MonoKeyValueList(
        items: [
          MonoKeyValueItem('Customer', 'Alex Kim'),
          MonoKeyValueItem('Delivery', 'Courier'),
          MonoKeyValueItem.widget('Status', MonoBadge('Shipped')),
        ],
      ),
    );
    final area = list(tester);
    expect(area.width, 390);
    for (final (label, value) in [('Customer', 'Alex Kim'), ('Delivery', 'Courier')]) {
      expect(box(tester, label).left, area.left);
      expect(box(tester, value).right, moreOrLessEquals(area.right, epsilon: 0.01));
      expect(baseline(tester, label), moreOrLessEquals(baseline(tester, value), epsilon: 0.01));
    }
    expect(box(tester, 'Delivery').top - box(tester, 'Customer').bottom, moreOrLessEquals(8, epsilon: 0.01));
    expect(tester.getRect(find.byType(MonoBadge)).right, moreOrLessEquals(area.right, epsilon: 0.01));
    expect(baseline(tester, 'Status'), moreOrLessEquals(baseline(tester, 'Shipped'), epsilon: 0.01));
  });

  for (final (name, make) in [
    ('link', (String text) => MonoTextLink(text, onPressed: () {}) as Widget),
    ('MonoText', (String text) => MonoText(text) as Widget),
    ('Text', (String text) => Text(text) as Widget),
  ]) {
    testWidgets('key-value-list/layout: each line of a long $name is at the side of the value', (tester) async {
      for (final direction in TextDirection.values) {
        for (final textSize in [1.0, 1.6]) {
          // An alignment of the app, for example in a dialog, moves no text.
          await tester.pumpMono(
            SizedBox(
              width: 288,
              child: DefaultTextStyle.merge(
                textAlign: TextAlign.center,
                child: MonoKeyValueList(
                  items: [
                    MonoKeyValueItem.widget(
                      'The number of the parcel and its name',
                      make('The parcel with the number PX 1048 and a long name today'),
                    ),
                  ],
                ),
              ),
            ),
            around: Around(direction: direction, textSize: textSize),
          );
          final isLtr = direction == TextDirection.ltr;
          Set<double> edges(String words, {required bool atLeft}) {
            final part = paragraph(tester, words);
            final end = part.text.toPlainText(includeSemanticsLabels: false).length;
            final boxes = part.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: end));
            final edge = tester.getRect(text(words));
            expect(boxes.map((it) => it.top.round()).toSet().length, greaterThan(1), reason: words);
            return {for (final box in boxes) atLeft ? box.left : edge.width - box.right};
          }

          // A line can end with a space. It takes no part in the place of the line.
          final reason = '${direction.name}, $textSize';
          expect(edges('The number of', atLeft: isLtr), everyElement(lessThan(8)), reason: reason);
          final isAtLeft = textSize == 1.6 ? isLtr : !isLtr;
          expect(edges('The parcel', atLeft: isAtLeft), everyElement(lessThan(8)), reason: reason);
        }
      }
    });
  }

  testWidgets('key-value-list/style key-value-list/strong key-value-list/empty-value: the size and the colors', (
    tester,
  ) async {
    await tester.pumpMono(const MonoKeyValueList(items: _items));
    final mono = tester.monoAt(find.byType(MonoKeyValueList));
    final (label, value) = (style(tester, 'Customer'), style(tester, 'Alex Kim'));
    expect((label.fontSize, label.color), (mono.fontSize.small, mono.color.fg2));
    expect((value.fontSize, value.color), (mono.fontSize.small, mono.color.fg));
    final total = style(tester, '1,120.00');
    expect((total.color, total.fontWeight), (mono.color.fgStrong, mono.fontWeight.strong));
    expect(style(tester, 'Not set').color, mono.color.fgMuted);
    await tester.pumpMono(
      const MonoKeyValueList(emptyLabel: 'No note', items: [MonoKeyValueItem('Note', ' ', strong: true)]),
    );
    expect(style(tester, 'No note').color, mono.color.fgMuted);
  });

  testWidgets('key-value-list/number: a number never breaks, and its minus sign stays with it', (tester) async {
    for (final (width, text) in [(130.0, 'EUR -1,234,567.00'), (100.0, '-1,234,567,890.00')]) {
      await tester.pumpMono(
        SizedBox(
          width: width,
          child: MonoKeyValueList(items: [MonoKeyValueItem('Balance', text, numeric: true)]),
        ),
        around: const Around(textSize: 1.3),
      );
      final value = tester.renderObject<RenderParagraph>(
        find.byWidgetPredicate((it) => it is RichText && it.text.toPlainText().contains('00')),
      );
      final plain = value.text.toPlainText(includeSemanticsLabels: false);
      final from = plain.indexOf('\u2212'), to = plain.lastIndexOf('0') + 1;
      final lines = value.getBoxesForSelection(TextSelection(baseOffset: from, extentOffset: to));
      expect(lines.map((it) => it.top.round()).toSet(), hasLength(1), reason: text);
      final paint = MatrixUtils.transformRect(value.getTransformTo(null), Offset.zero & value.size);
      final area = tester.getRect(find.byType(MonoKeyValueList));
      expect(paint.left, greaterThanOrEqualTo(area.left - 0.01), reason: text);
      expect(paint.right, lessThanOrEqualTo(area.right + 0.01), reason: text);
      expect(tester.spoken().join(' '), contains(text.replaceAll('-', '\u2212')));
    }
  });

  testWidgets('key-value-list/number: tabular figures on one line, and the key wraps next to it', (tester) async {
    await tester.pumpMono(
      const SizedBox(
        width: 240,
        child: MonoKeyValueList(
          items: [MonoKeyValueItem('The total with the delivery', 'EUR 1,234,567.00', numeric: true)],
        ),
      ),
    );
    expect(style(tester, '1,234,567').fontFeatures, contains(const FontFeature.tabularFigures()));
    expect(lines(tester, '1,234,567'), hasLength(1));
    expect(lines(tester, 'The total').length, greaterThan(1));
    expect(box(tester, '1,234,567').left - box(tester, 'The total').right, greaterThanOrEqualTo(16));
    await tester.pumpMono(
      const SizedBox(
        width: 120,
        child: MonoKeyValueList(items: [MonoKeyValueItem('Total', 'EUR 1,234,567,890.00', numeric: true)]),
      ),
    );
    expect(box(tester, 'EUR').left, greaterThanOrEqualTo(box(tester, 'Total').right));
    expect(box(tester, 'EUR').right, lessThanOrEqualTo(list(tester).right + 0.01));
  });

  testWidgets('key-value-list/wrap: the key has half of the width or less, and also a long word wraps', (tester) async {
    const word = 'Donaudampfschifffahrtsgesellschaftskapitaensmuetze';
    await tester.pumpMono(
      const SizedBox(
        width: 288,
        child: MonoKeyValueList(items: [MonoKeyValueItem(word, _address), MonoKeyValueItem('Code', '$word$word')]),
      ),
    );
    final area = list(tester);
    expect(box(tester, word).width, lessThanOrEqualTo(144));
    expect(box(tester, '12 Long').left - box(tester, word).right, greaterThanOrEqualTo(16));
    expect(lines(tester, word).length, greaterThan(1));
    expect(box(tester, 'Code').width, lessThan(60), reason: 'A short key keeps its width');
    expect(lines(tester, 'Code'), hasLength(1));
    for (final part in tester.renderObjectList<RenderParagraph>(find.byType(RichText))) {
      expect(part.didExceedMaxLines, isFalse);
      expect(part.size.width, lessThanOrEqualTo(area.width));
    }
  });

  group('key-value-list/large-text:', () {
    testWidgets('from 160 %, each value is below its key at the start side', (tester) async {
      Future<void> show(double textSize) => tester.pumpMono(
        const MonoKeyValueList(items: _items),
        around: Around(size: Windows.narrow, textSize: textSize),
      );
      await show(1.59);
      expect(box(tester, 'Alex Kim').top, lessThan(box(tester, 'Customer').bottom));
      final sequence = tester.spoken();
      await show(1.6);
      final (label, value) = (box(tester, 'Customer'), box(tester, 'Alex Kim'));
      expect(value.top - label.bottom, moreOrLessEquals(2, epsilon: 0.01));
      expect(value.left, label.left);
      expect(tester.getRect(find.byType(MonoBadge)).left, label.left);
      expect(
        tester.getRect(find.byType(MonoBadge)).top - box(tester, 'Status').bottom,
        moreOrLessEquals(2, epsilon: 0.01),
      );
      expect(box(tester, 'Status').top - value.bottom, moreOrLessEquals(16, epsilon: 0.01));
      expect(box(tester, _address).width, greaterThan(200), reason: 'The full width');
      expect(tester.spoken(), sequence);
    });

    for (final density in MonoDensity.values) {
      testWidgets('a text size that the system rounds, density ${density.name}', (tester) async {
        await tester.pumpMono(
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: const _Rounded(1.6)),
              child: const MonoKeyValueList(items: _items),
            ),
          ),
          around: Around(density: density),
        );
        expect(box(tester, 'Alex Kim').top, greaterThan(box(tester, 'Customer').bottom));
      });
    }
  });

  testWidgets('key-value-list/direction: the sides change, and each text keeps its direction', (tester) async {
    for (final textSize in [1.0, 1.6]) {
      await tester.pumpMono(
        const MonoKeyValueList(items: _items),
        around: Around(direction: TextDirection.rtl, textSize: textSize),
      );
      final area = list(tester);
      expect(box(tester, 'Customer').right, moreOrLessEquals(area.right, epsilon: 0.01));
      final value = box(tester, 'Alex Kim');
      textSize == 1 ? expect(value.left, area.left) : expect(value.right, moreOrLessEquals(area.right, epsilon: 0.01));
      expect(paragraph(tester, _address).textDirection, TextDirection.ltr);
    }
  });

  testWidgets('key-value-list/direction: a phone number keeps its sequence from right to left', (tester) async {
    await tester.pumpMono(
      const MonoKeyValueList(items: [MonoKeyValueItem('Phone', '+233 24 555 0100')]),
      around: const Around(direction: TextDirection.rtl),
    );
    final number = paragraph(tester, '+233');
    double left(int at) => number.getBoxesForSelection(TextSelection(baseOffset: at, extentOffset: at + 1)).single.left;
    expect(left(1), lessThan(left(13)));
  });

  testWidgets('key-value-list/sequence: the rows have the sequence of the app', (tester) async {
    await tester.pumpMono(const MonoKeyValueList(items: _items));
    final tops = [for (final item in _items) box(tester, item.label).top];
    expect(tops, [...tops]..sort());
  });

  testWidgets('key-value-list: it can have the width of its content, for example in a popover', (tester) async {
    await tester.pumpMono(
      const IntrinsicWidth(
        child: MonoKeyValueList(
          items: [MonoKeyValueItem('Customer', 'Alex Kim'), MonoKeyValueItem('A longer key', 'Yes')],
        ),
      ),
    );
    expect(list(tester).width, lessThan(250));
    expect(lines(tester, 'A longer key'), hasLength(1));
    expect(lines(tester, 'Alex Kim'), hasLength(1));
  });

  final samples = <String, WidgetBuilder>{'a record': (_) => const MonoKeyValueList(items: _items)};
  sizeTests('key-value-list', samples);
  contrastTests('key-value-list', samples);
}

import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/charts.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/components/chart/chart_share.dart';
import 'package:monorithm_ui/src/components/chart/chart_table.dart';

import '../../common/common_tests.dart';
import 'chart_samples.dart';

const _desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);

/// The texts of the table, row by row.
List<List<String>> _cells(WidgetTester tester) => [
  for (final row in tester.widget<Table>(find.byType(Table)).children)
    [
      for (final cell in row.children)
        [
          for (final text in tester.widgetList<RichText>(
            find.descendant(of: find.byWidget(cell), matching: find.byType(RichText)),
          ))
            plain(text.text.toPlainText(includeSemanticsLabels: false)),
        ].join(' '),
    ],
];

/// On a phone, the text directly before a group has the name of the group.
const _computer = TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.windows});

void main() {
  testWidgets('a date of the table stays on one line, at each width and text size', (tester) async {
    for (final (width, textSize) in [(1200.0, 1.0), (320.0, 1.0), (320.0, 2.0)]) {
      await tester.pumpChart(
        trips(count: 3, projectedFrom: 2),
        around: Around(size: Size(width, 800), textSize: textSize),
      );
      if (plotFinder.evaluate().isNotEmpty) await tester.tap(viewButton('Table'));
      await tester.pumpAndSettle();
      for (final date in ['January 2026', 'February 2026']) {
        final text = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.descendant(of: find.byType(Table), matching: find.textContaining(date)).first,
            matching: find.byType(RichText),
          ),
        );
        // The text of a browser can be wider than the width that it asks for, thus it must not break at all.
        expect(text.softWrap, isFalse, reason: '$date, $width');
        expect(text.size.width, greaterThanOrEqualTo(text.getMaxIntrinsicWidth(double.infinity) - 0.01));
      }
    }
  });

  testWidgets('chart/table: the same data in the same order, and the view stays', (tester) async {
    await tester.pumpChart(trips(count: 3, projectedFrom: 2, goal: const MonoChartGoal(label: 'Goal', value: 5)));
    await tester.tap(viewButton('Table'));
    await tester.pumpAndSettle();
    expect(plotFinder, findsNothing);
    expect(_cells(tester), [
      ['Month', 'Bus', 'Train'],
      ['January 2026', '32,000', '21,000'],
      ['February 2026', '34,000', '20,000'],
      ['March 2026  Projected', '33,000', '24,000'],
    ]);
    // chart/goal: the table also tells the goal.
    expect(tester.heard, contains(allOf(contains('Goal'), contains('5 trips'))));
    expect(tester.heard, contains('Bus, January 2026, 32,000'));
    await tester.pumpChart(trips(count: 3, series: letters(1)));
    expect(_cells(tester).last, ['March 2026', '12']);
  });

  testWidgets('chart/table: a value has two digits more than its axis', (tester) async {
    await tester.pumpChart(
      trips(
        count: 4,
        unit: null,
        initialView: MonoChartView.table,
        format: const MonoChartFormat.percent(),
        series: const [
          MonoChartSeries(label: 'Service', values: [0.004, 0.012, 0.0145, 0.031]),
        ],
      ),
    );
    final values = _cells(tester).skip(1).map((row) => row.last).toList();
    expect(values, isNot(contains('0%')));
    expect(values.first, '0.40%');
    expect(values[2], '1.45%');
  });

  testWidgets('chart/table: a larger text makes the view switch higher', (tester) async {
    await tester.pumpChart(trips());
    final usual = tester.getSize(viewButton('Table')).height;
    await tester.pumpChart(trips(), around: const Around(textSize: 3));
    final button = tester.getRect(find.byType(FocusRing).first);
    final text = tester.getRect(viewButton('Chart'));
    expect(text.height, greaterThan(usual * 2));
    expect(button.top, lessThan(text.top));
    expect(button.bottom, greaterThan(text.bottom));
  });

  testWidgets('chart/table: with the option for bold text, the word projected is bold too', (tester) async {
    tester.useTextOptions();
    await tester.pumpChart(trips(count: 3, projectedFrom: 2, initialView: MonoChartView.table));
    final text = tester.widget<RichText>(find.textContaining('March 2026', findRichText: true));
    final weights = <FontWeight?>{};
    text.text.visitChildren((span) {
      weights.add(span.style?.fontWeight);
      return true;
    });
    expect(weights, contains(FontWeight.bold));
    expect(weights.difference({FontWeight.bold, null}), isEmpty);
  });

  testWidgets('chart/stacked-total: the total is the last column', (tester) async {
    await tester.pumpChart(stacks(series: refunds, initialView: MonoChartView.table));
    final cells = _cells(tester);
    expect(cells.first, ['Month', 'Shop', 'Services', 'Refunds', 'Total']);
    expect(cells[1], ['January 2026', '1,200', '400', '\u2212200', '1,400']);
    // chart/missing: a dash, and no total.
    expect(cells[5], ['May 2026', '\u2013', '\u2013', '\u2013', '\u2013']);
    expect(tester.heard, contains('Shop, May 2026, No value'));
    expect(tester.heard, isNot(contains('\u2013')));
  });

  testWidgets('chart/locale: the figures are tabular', (tester) async {
    await tester.pumpChart(trips(initialView: MonoChartView.table));
    final value = tester.widget<Text>(find.text('32,000'));
    expect(value.style!.fontFeatures, contains(const FontFeature.tabularFigures()));
  });

  testWidgets('chart/table: a wide table scrolls with the arrow keys, and it is a Tab stop', (tester) async {
    await tester.pumpChart(
      trips(series: letters(5, length: 10), initialView: MonoChartView.table),
      around: _desktop,
    );
    await tester.tab(times: 3);
    expect(tester.widget<FocusRing>(find.byType(FocusRing).last).show, isFalse);
    await tester.pumpMono(const SizedBox());
    await tester.pumpChart(trips(series: letters(8, length: 10), initialView: MonoChartView.table));
    await tester.pumpAndSettle();
    final first = find.text('Month', findRichText: true);
    final start = tester.getTopLeft(first).dx;
    await tester.tab(times: 3);
    await tester.type(LogicalKeyboardKey.arrowRight);
    expect(tester.getTopLeft(first).dx, lessThan(start));
    await tester.type(LogicalKeyboardKey.arrowLeft);
    expect(tester.getTopLeft(first).dx, start);
    // No date and no value is cut.
    for (final text in tester.renderObjectList<RenderParagraph>(
      find.descendant(of: find.byType(Table), matching: find.byType(RichText)),
    )) {
      expect(text.size.width, greaterThanOrEqualTo(text.getMinIntrinsicWidth(double.infinity) - 0.01));
      expect(text.didExceedMaxLines, isFalse);
    }
  });

  testWidgets(
    'chart/table: the cells build one time, also when the table finds that it scrolls and when it gets the focus',
    (tester) async {
      Iterable<Widget> cellsIn(List<Widget> built) => built.whereType<ValueText>();
      await tester.pumpChart(trips(series: letters(8, length: 10), initialView: MonoChartView.table), settle: false);
      for (var frame = 0; frame < 4; frame++) {
        expect(cellsIn(await tester.buildsAfter(() {})), isEmpty, reason: 'frame $frame');
      }
      final node = tester.widget<ChartTable>(find.byType(ChartTable)).focusNode!;
      expect(cellsIn(await tester.buildsAfter(node.requestFocus)), isEmpty);
      expect(node.hasPrimaryFocus, isTrue);
    },
  );

  testWidgets('chart/table: a screen reader knows that a wide table has the focus', variant: _computer, (tester) async {
    final focused = find.semantics.byPredicate((node) => node.flagsCollection.isFocused == Tristate.isTrue);
    await tester.pumpChart(trips(series: letters(8, length: 10), initialView: MonoChartView.table));
    await tester.pumpAndSettle();
    await tester.tab(times: 3);
    await tester.pumpAndSettle();
    final table = focused.evaluate().single;
    expect(tester.widget<ChartTable>(find.byType(ChartTable)).title, table.label);
    expect(table.label, isNotEmpty);
    await tester.tab(back: true);
    await tester.pumpAndSettle();
    expect(table.flagsCollection.isFocused, Tristate.isFalse);
  });

  testWidgets('chart/table: on a phone, a screen reader stops at a wide table only when the table has the focus', (
    tester,
  ) async {
    final groups = find.semantics.byPredicate((node) => node.flagsCollection.isFocused != Tristate.none);
    await tester.pumpChart(trips(series: letters(8, length: 10), initialView: MonoChartView.table));
    await tester.pumpAndSettle();
    final widget = tester.widget<ChartTable>(find.byType(ChartTable));
    Iterable<String> names() => groups.evaluate().map((node) => node.label);
    expect(names(), isNot(contains(widget.title)));
    widget.focusNode!.requestFocus();
    await tester.pumpAndSettle();
    expect(names(), contains(widget.title));
  });

  testWidgets('chart/minus: a copy of the table has a hyphen and tabs', (tester) async {
    String? copied;
    await tester.pumpChart(
      SelectableRegion(
        selectionControls: emptyTextSelectionControls,
        onSelectionChanged: (content) => copied = content?.plainText,
        child: Column(
          children: [
            const Text('A sentence before the chart with a range of 2\u22124.'),
            stacks(series: refunds, count: 2, initialView: MonoChartView.table),
          ],
        ),
      ),
    );
    tester.state<SelectableRegionState>(find.byType(SelectableRegion)).selectAll();
    await tester.pumpAndSettle();
    final text = plain(copied!);
    expect(text, contains('January 2026\t1,200\t400\t-200\t1,400\nFebruary 2026\t1,500\t0\t-450\t1,050'));
    expect(text, contains('2\u22124'));
  });

  testWidgets('chart/table: a copy has the same rows after the table scrolls out of a lazy list', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final copies = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copies.add((call.arguments as Map)['text'] as String);
        return null;
      });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpMono(
      SelectableRegion(
        selectionControls: emptyTextSelectionControls,
        child: ListView.builder(
          controller: scroll,
          itemCount: 40,
          itemBuilder: (_, index) => index == 0
              ? stacks(series: refunds, count: 2, initialView: MonoChartView.table)
              : const SizedBox(height: 100),
        ),
      ),
      alignment: null,
    );
    tester.state<SelectableRegionState>(find.byType(SelectableRegion)).selectAll();
    for (final offset in [0.0, 2500.0]) {
      scroll.jumpTo(offset);
      await tester.pumpAndSettle();
      Actions.invoke(tester.element(find.byType(Scrollable).first), CopySelectionTextIntent.copy);
      await tester.pumpAndSettle();
    }
    expect(find.byType(MonoChart), findsNothing);
    expect(plain(copies.first), contains('January 2026\t1,200\t400\t-200\t1,400\nFebruary 2026\t1,500'));
    expect(copies.last, copies.first);
  });

  testWidgets('chart/direction: in a right-to-left layout, each value reads from left to right', (tester) async {
    await tester.pumpChart(
      trips(
        count: 3,
        projectedFrom: 2,
        goal: const MonoChartGoal(label: 'Goal', value: 5),
        series: const [
          MonoChartSeries(label: 'Change', values: [-200, 300, 450]),
        ],
        initialView: MonoChartView.both,
      ),
      around: _desktop.copyWith(direction: TextDirection.rtl),
    );
    void expectSequence(List<Rect> places) => expect(places.first.right, lessThanOrEqualTo(places.last.left + 0.01));
    expectSequence(tester.partsOf('\u2212200', ['\u2212', '200']));
    expectSequence(tester.partsOf('5 trips', ['5', 'trips']));
    // The category is at the start side, and the word after it is at its left side.
    expectSequence(tester.partsOf('Projected', ['March', 'Projected']).reversed.toList());
    final tick = tester.plot.ticks.first.text;
    expectSequence(placesIn(tick.plainText, ['\u2212', '2'], tick.getBoxesForSelection));
  });

  testWidgets('chart/minus: a copy has no marks for the direction', (tester) async {
    String? copied;
    await tester.pumpChart(
      SelectableRegion(
        selectionControls: emptyTextSelectionControls,
        onSelectionChanged: (content) => copied = content?.plainText,
        child: trips(count: 3, projectedFrom: 2, series: letters(7), initialView: MonoChartView.table),
      ),
    );
    tester.state<SelectableRegionState>(find.byType(SelectableRegion)).selectAll();
    await tester.pumpAndSettle();
    final table = copied!.substring(copied!.indexOf('Month'));
    expect(table, contains('F (Other)'));
    expect(table, contains('March 2026  Projected'));
    expect(table, isNot(contains(RegExp('[\u2066-\u2069]'))));
  });

  group('chart/share:', () {
    const share = MonoChartShare(
      label: 'Storage by file type',
      unit: 'GB',
      parts: [
        MonoChartPart(label: 'Videos', value: 96.5),
        MonoChartPart(label: 'Photos', value: 48.2),
        MonoChartPart(label: 'Music', value: 22.8),
        MonoChartPart(label: 'Archives', value: 0.1),
        MonoChartPart(label: 'Texts', value: 0),
        MonoChartPart(label: 'Tools', value: 12),
        MonoChartPart(label: 'Fonts', value: 10.4),
      ],
    );

    testWidgets('one bar of 6 px with a list', (tester) async {
      await tester.pumpChart(share);
      final bar = find.byWidgetPredicate((w) => w is CustomPaint && w.painter is ShareBarPainter);
      expect(tester.getSize(bar), Size(Windows.phone.width - 32, 6));
      expect(tester.heard, [
        'Storage by file type',
        allOf(contains('Videos'), contains('96.5 GB'), contains('51%')),
        allOf(contains('Photos'), contains('25%')),
        allOf(contains('Music'), contains('12%')),
        allOf(contains('Archives'), contains('<1%')),
        allOf(contains('Texts'), contains('0%')),
        allOf(contains('Other'), contains('22.4 GB')),
      ]);
      final widths = (tester.widget<CustomPaint>(bar).painter! as ShareBarPainter).widthsIn(tester.getSize(bar));
      expect(widths.length, 5);
      expect(widths.every((width) => width >= 6), isTrue);
      expect(widths.fold(0.0, (a, b) => a + b) + 4 * 2, closeTo(Windows.phone.width - 32, 0.01));
    });

    testWidgets('parts with no value', (tester) async {
      await tester.pumpChart(const MonoChartShare(label: 'Storage', parts: []));
      expect(tester.takeException(), isNull);
      await tester.pumpChart(
        const MonoChartShare(
          label: 'Storage',
          parts: [MonoChartPart(label: 'Videos', value: 0)],
        ),
      );
      expect(tester.heard.last, contains('0%'));
    });

    testWidgets('a long value goes below its name, and nothing is cut', (tester) async {
      for (final textSize in [1.0, 2.0, 3.0]) {
        for (final direction in TextDirection.values) {
          await tester.pumpChart(
            _amounts,
            around: Around(size: Windows.narrow, textSize: textSize, direction: direction),
          );
          expect(tester.takeException(), isNull, reason: '$textSize');
          final name = tester.getRect(find.text('Groceries and household articles'));
          final value = tester.getRect(find.textContaining('12,345,678.50'));
          final percent = tester.getRect(find.text('84%'));
          for (final box in [name, value, percent]) {
            expect(box.left >= 16 && box.right <= 304, isTrue, reason: '$textSize: $box');
          }
          expect(name.width, greaterThan(90));
          expect(value.top >= name.bottom, textSize > 1, reason: '$textSize: $name $value');
          expect(value.overlaps(percent), isFalse);
          // The values stay in one column at the end side.
          final isRtl = direction == TextDirection.rtl;
          expect(isRtl ? percent.left : percent.right, closeTo(isRtl ? 16 : 304, 0.5), reason: '$textSize');
        }
      }
    });

    testWidgets('a narrow place breaks no word', (tester) async {
      for (final (width, textSize) in [(120.0, 1.0), (240.0, 2.0), (288.0, 2.0)]) {
        await tester.pumpChart(
          const MonoChartShare(
            label: 'Sales by category',
            format: MonoChartFormat.money('EUR', decimals: 0),
            parts: [
              MonoChartPart(label: 'Fashion', value: 7740),
              MonoChartPart(label: 'Beauty', value: 4790),
              MonoChartPart(label: 'Home', value: 3130),
            ],
          ),
          width: width,
          around: Around(size: Windows.narrow, textSize: textSize),
        );
        expect(tester.takeException(), isNull, reason: '$width px, $textSize');
        for (final name in ['Fashion', 'Beauty', 'Home']) {
          final text = tester.renderObject<RenderParagraph>(find.text(name, findRichText: true).last);
          expect(text.size.width, greaterThanOrEqualTo(text.getMinIntrinsicWidth(double.infinity)), reason: name);
        }
      }
    });

    testWidgets('two parts with the same name stop with a clear text', (tester) async {
      const part = MonoChartPart(label: 'Videos', value: 5);
      await tester.pumpChart(const MonoChartShare(label: 'Storage', parts: [part, part]));
      final error = tester.takeException() as AssertionError;
      expect(error.message, contains('Two parts of the chart "Storage" have the name "Videos"'));
    });

    testWidgets('it has a width and a height with no layout', (tester) async {
      await tester.pumpMono(const IntrinsicWidth(child: IntrinsicHeight(child: _amounts)));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(MonoChartShare)).width, lessThanOrEqualTo(Windows.phone.width));
    });

    testWidgets('chart/direction: the unit comes after the number', (tester) async {
      await tester.pumpChart(share, around: const Around(direction: TextDirection.rtl));
      final [number, unit] = tester.partsOf('96.5 GB', ['96.5', 'GB']);
      expect(number.right, lessThanOrEqualTo(unit.left));
    });

    sizeTests('chart share', {
      'share': (_) => const SingleChildScrollView(child: share),
      'long values': (_) => const SingleChildScrollView(child: _amounts),
    });
    contrastTests('chart share', {'share': (_) => share});
  });

  testWidgets('chart/sparkline: one image with a name', (tester) async {
    await tester.pumpChart(const MonoChartSparkline(label: 'Trips increased', values: [1, 2, null, 4]));
    expect(tester.heard, ['Trips increased']);
    // chart/sparkline-name: no focus stop.
    final node = find.semantics.byLabel('Trips increased').evaluate().single.getSemanticsData();
    expect(node.flagsCollection.isImage, isTrue);
    await tester.tab();
    expect(FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<MonoChartSparkline>(), isNull);
  });
}

const _amounts = MonoChartShare(
  label: 'Sales',
  format: MonoChartFormat.money('EUR'),
  parts: [
    MonoChartPart(label: 'Groceries and household articles', value: 12345678.5),
    MonoChartPart(label: 'Books', value: 2345678.25),
  ],
);

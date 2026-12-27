import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/charts.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../common/common_tests.dart';

/// An app can open with a page above a different page, for example from a link. The lower page has no layout until the user goes
/// back.
void main() {
  final navigator = GlobalKey<NavigatorState>();
  Future<void> open(WidgetTester tester, Widget lower) async {
    await tester.pumpMono(
      Navigator(
        key: navigator,
        pages: [
          MonoPage<void>(key: const ValueKey(1), child: lower),
          const MonoPage<void>(key: ValueKey(2), child: Text('Help')),
        ],
        onDidRemovePage: (_) {},
      ),
      alignment: null,
    );
    expect(tester.takeException(), isNull);
  }

  Future<void> goBack(WidgetTester tester) async {
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Help'), findsNothing);
  }

  final bar = MonoActionBar(
    primary: MonoButton(variant: MonoButtonVariant.primary, onPressed: () {}, child: const Text('Save')),
  );
  for (final (name, page) in <(String, Widget)>[
    (
      'a form',
      MonoForm(
        submitLabel: 'Save',
        onSubmit: (_) => null,
        children: const [MonoTextField(label: 'Name', name: 'name')],
      ),
    ),
    ('an action bar', MonoActionBarView(bar: bar, child: const SizedBox(height: 1200))),
    ('a page body with an action bar', MonoPageBody(actionBar: bar, child: const SizedBox(height: 1200))),
  ]) {
    testWidgets('$name in a lower page has its place after Back, and a toast shows above it', (tester) async {
      await open(tester, page);
      await goBack(tester);
      final save = tester.getRect(find.widgetWithText(MonoButton, 'Save'));
      MonoToasts.of(tester.element(find.text('Save'))).show(title: 'Not saved', tone: MonoToastTone.danger);
      for (var frame = 0; frame < 4; frame++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(tester.getRect(find.text('Not saved')).bottom, lessThanOrEqualTo(save.top));
    });
  }

  testWidgets('tabs in a lower page show the selected tab after Back', (tester) async {
    await open(
      tester,
      MonoTabs<int>(
        label: 'Parts',
        initialValue: 9,
        tabs: [
          for (var number = 0; number < 10; number++)
            MonoTab(value: number, label: 'Part number $number', panel: Text('Content $number')),
        ],
      ),
    );
    await goBack(tester);
    final tab = tester.getRect(find.text('Part number 9'));
    expect(tab.left, greaterThanOrEqualTo(0));
    expect(tab.right, lessThanOrEqualTo(const Around().size.width));
  });

  testWidgets('the table of a chart in a lower page shows after Back', (tester) async {
    await open(
      tester,
      const MonoChart(
        title: 'Trips',
        view: MonoChartView.table,
        categories: MonoChartCategories.names(['North', 'South', 'West']),
        categoryLabel: 'Region',
        series: [
          MonoChartSeries(label: 'Bus', values: [3, 9, 5]),
          MonoChartSeries(label: 'Train', values: [4, 2, 6]),
        ],
      ),
    );
    await goBack(tester);
    // Only the table has the name of this region.
    expect(find.textContaining('West'), findsOneWidget);
  });

  testWidgets('a part of a lower page tells its place before the layout, for example to a selection', (tester) async {
    await open(tester, const Text('First line'));
    final part = tester.renderObject<RenderBox>(find.text('First line', skipOffstage: false));
    expect(part.hasSize, isFalse);
    expect(() => part.getTransformTo(null), returnsNormally);
    await goBack(tester);
    expect(find.text('First line'), findsOneWidget);
  });
}

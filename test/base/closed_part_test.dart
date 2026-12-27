import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/charts.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../common/common_tests.dart';
import 'announcements.dart';
import 'fake_playback.dart';

const _alert = MonoAlert(tone: MonoTone.danger, title: 'Address not found', text: 'Correct the street.');

MonoChart _chart(MonoChartState state) => MonoChart(
  title: 'Sales',
  categoryLabel: 'Month',
  categories: const MonoChartCategories.names(['May', 'June']),
  series: const [
    MonoChartSeries(label: 'Orders', values: [2, 3]),
  ],
  state: state,
);

MonoDataTable<String> _table(MonoDataTableState state) => MonoDataTable(
  label: 'Orders',
  rows: state == MonoDataTableState.ready ? const ['SK-1', 'SK-2'] : const [],
  rowId: (row) => row,
  columns: [MonoDataTableColumn.text(id: 'id', header: 'Order', value: (row) => row)],
  empty: const MonoDataTableMessage(title: 'No orders', text: 'New orders show here.'),
  state: state,
);

/// The content of a closed tab and of a closed section is in the tree when a form is around it. The user does not see it, thus
/// it tells nothing.
void main() {
  Widget page(String kind, Widget content) => MonoForm(
    scrolls: false,
    onSubmit: (_) => null,
    children: [
      if (kind == 'section')
        MonoAccordion<int>(
          sections: [MonoAccordionSection(value: 1, title: 'Delivery', content: content)],
        )
      else
        MonoTabs<int>(
          label: 'Parts',
          tabs: [
            const MonoTab(value: 1, label: 'Contact', panel: Text('Sam Rivera')),
            MonoTab(value: 2, label: 'Delivery', panel: content),
          ],
        ),
    ],
  );

  /// Longer than the delay of a spinner and the limit of a skeleton, in the steps of the announcer.
  Future<void> wait(WidgetTester tester, [int seconds = 8]) async {
    for (var i = 0; i < seconds * 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  final failed = FakeVideo()..fail();
  final parts = <String, (Widget, List<String> told, List<MonoMoment> moments)>{
    'alert/announce alert/moment: an alert': (_alert, [], [MonoMoment.error]),
    'alert/announce alert/moment: a warning': (
      const MonoAlert(tone: MonoTone.warning, title: 'Far away', text: 'It needs 5 days.'),
      ['Far away, It needs 5 days.'],
      [MonoMoment.warning],
    ),
    'progress-bar/announce: a progress bar': (const MonoProgressBar(label: 'Sending', value: 0.4), ['Sending'], []),
    'spinner/announce: a spinner': (const MonoSpinner(label: 'Saving'), ['Saving'], []),
    'skeleton/announce: a skeleton': (
      const MonoSkeleton(label: 'Loading products', loading: true, shapes: MonoSkeletonShape()),
      ['Loading products'],
      [],
    ),
    'card/loading: a card that loads': (
      const MonoCard(loading: true, children: [MonoCardHeader(title: 'Storage', headingLevel: 2)]),
      ['Loading'],
      [],
    ),
    'chart/states chart/moment: a chart with an error': (
      _chart(MonoChartState.error),
      ['Cannot load'],
      [MonoMoment.error],
    ),
    'data-table/announce: a table that loads': (_table(MonoDataTableState.loading), ['Loading'], []),
    'notification-list/loading: a list that loads': (
      MonoNotificationList(groups: null, onOpen: (_) {}),
      ['Loading'],
      [],
    ),
    'a video with an error': (MonoVideoPlayer(label: 'The bag', playback: failed), [], []),
    'a deadline notice': (
      MonoDeadlineNotice(
        title: (left) => 'Send the proof in $left',
        deadline: DateTime.utc(2026, 1, 1),
        clock: () => DateTime.utc(2025),
      ),
      [],
      [],
    ),
    'a count, an upload, and an empty state': (
      const Column(
        children: [
          MonoBadgeCount(12, semanticLabel: '12 new orders'),
          MonoDocumentRow.uploading(name: 'note.pdf', size: 240000, uploaded: 96000),
          MonoEmptyState(title: 'No orders', text: 'New orders show here.'),
        ],
      ),
      [],
      [],
    ),
    'form/error-time: a field with an error': (
      const MonoTextField(label: 'Street', error: 'Enter the street.'),
      ['Enter the street.'],
      [MonoMoment.error],
    ),
    'a composer with an error': (
      MonoComposer(label: 'Message', error: 'Not sent.', onSend: (_) {}),
      ['Not sent.'],
      [MonoMoment.error],
    ),
    'a field with a warning': (
      const MonoTextField(label: 'City', warning: 'The city is far away.'),
      ['The city is far away.'],
      [MonoMoment.warning],
    ),
  };

  for (final kind in ['tab', 'section']) {
    for (final MapEntry(key: name, value: (part, told, expected)) in parts.entries) {
      testWidgets('$name in a closed $kind tells nothing before the user opens it', (tester) async {
        final messages = listen(tester);
        final moments = await tester.pumpMono(page(kind, part), settle: false);
        await wait(tester);
        expect(messages, isEmpty);
        expect(moments, isEmpty);

        await tester.tap(find.text('Delivery'));
        await wait(tester);
        final own = [
          for (final event in moments)
            if (!const {'tabs', 'accordion'}.contains(event.source)) event.moment,
        ];
        expect(own, expected);
        for (final text in told) {
          expect(messages.where((message) => message.startsWith(text)), hasLength(1), reason: '$messages');
        }

        // Closed and open again: one time is sufficient.
        final count = messages.length;
        await tester.tap(find.text(kind == 'tab' ? 'Contact' : 'Delivery'));
        await wait(tester, 1);
        await tester.tap(find.text('Delivery'));
        await wait(tester, 2);
        expect(messages, hasLength(count), reason: '$messages');
      });
    }

    testWidgets('alert/announce: an alert that changes in a closed $kind tells its newest text', (tester) async {
      final messages = listen(tester);
      final moments = <MonoMomentEvent>[];
      Future<void> show(String text) async {
        final alert = MonoAlert(tone: MonoTone.warning, title: 'Far away', text: text);
        await tester.pumpMono(page(kind, alert), moments: moments, settle: false);
        await wait(tester, 1);
      }

      await show('It needs 5 days.');
      await show('It needs 6 days.');
      expect(messages, isEmpty);
      expect(moments, isEmpty);
      await tester.tap(find.text('Delivery'));
      await wait(tester, 3);
      expect(messages, ['Far away, It needs 6 days.']);
      expect(moments.where((event) => event.source == 'alert'), hasLength(1));

      await tester.tap(find.text(kind == 'tab' ? 'Contact' : 'Delivery'));
      await wait(tester, 1);
      await show('It needs 7 days.');
      await show('It needs 8 days.');
      expect(messages, hasLength(1));
      await tester.tap(find.text('Delivery'));
      await wait(tester, 3);
      expect(messages, ['Far away, It needs 6 days.', 'Far away, It needs 8 days.']);
    });

    testWidgets('data-table/announce: a load that ends in a closed $kind tells nothing', (tester) async {
      final messages = listen(tester);
      await tester.pumpMono(page(kind, _table(MonoDataTableState.loading)), settle: false);
      await tester.pumpMono(page(kind, _table(MonoDataTableState.ready)), settle: false);
      await tester.tap(find.text('Delivery'));
      await wait(tester, 3);
      expect(messages, isEmpty);
    });
  }
}

import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

const _british = Locale('en', 'GB');
const _today = MonoDate(2026, 10, 28);
final _october = MonoDateRange(const MonoDate(2026, 10, 1), const MonoDate(2026, 10, 27));

class _Controlled extends StatefulWidget {
  const _Controlled();

  @override
  State<_Controlled> createState() => _ControlledState();
}

class _ControlledState extends State<_Controlled> {
  MonoDateRange? _range = _october;

  @override
  Widget build(BuildContext context) => MonoDateRangePicker(
    label: 'Period',
    locale: _british,
    today: _today,
    max: _today,
    value: _range,
    onChanged: (range) => setState(() => _range = range),
    help: switch (_range) {
      final range? => 'The value is ${range.start} to ${range.end}',
      null => 'The value is null',
    },
  );
}

final page = GalleryPage(
  title: 'Date range picker',
  group: GalleryGroup.inputs,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const GallerySection(title: 'A filter for the past: no day after today', children: [_Controlled()]),
      const GallerySection(
        title: 'No range, and no limits',
        children: [MonoDateRangePicker(label: 'Travel dates', locale: _british, today: _today, optional: true)],
      ),
      GallerySection(
        title: 'The locale',
        children: [
          _Column([
            MonoDateRangePicker(
              label: 'United States',
              locale: const Locale('en', 'US'),
              today: _today,
              initialValue: MonoDateRange(const MonoDate(2026, 9, 28), const MonoDate(2026, 10, 27)),
            ),
            MonoDateRangePicker(
              label: 'Germany',
              locale: const Locale('de', 'DE'),
              today: _today,
              initialValue: _october,
            ),
            MonoDateRangePicker(
              label: 'Egypt',
              locale: const Locale('ar', 'EG'),
              today: _today,
              initialValue: _october,
            ),
          ]),
        ],
      ),
      GallerySection(
        title: 'The presets of the app, and no presets',
        children: [
          _Column([
            MonoDateRangePicker(
              label: 'Quarter',
              locale: _british,
              today: _today,
              presets: [
                MonoDateRangePreset(
                  id: 'q2',
                  label: 'Quarter 2',
                  range: (_) => MonoDateRange(const MonoDate(2026, 4, 1), const MonoDate(2026, 6, 30)),
                ),
                MonoDateRangePreset(
                  id: 'q3',
                  label: 'Quarter 3',
                  range: (_) => MonoDateRange(const MonoDate(2026, 7, 1), const MonoDate(2026, 9, 30)),
                ),
              ],
            ),
            const MonoDateRangePicker(label: 'Event dates', locale: _british, today: _today, min: _today, presets: []),
          ]),
        ],
      ),
      GallerySection(
        title: 'Error and disabled',
        children: [
          _Column([
            MonoDateRangePicker(
              label: 'Period',
              locale: _british,
              error: 'Select a period of 31 days or less',
              initialValue: _october,
            ),
            MonoDateRangePicker(
              label: 'Period',
              locale: _british,
              initialValue: _october,
              enabled: false,
              disabledReason: 'The report is complete',
            ),
          ]),
        ],
      ),
    ],
  ),
);

class _Column extends StatelessWidget {
  const _Column(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: context.mono.space.x5, children: children);
}

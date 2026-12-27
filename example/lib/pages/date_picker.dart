import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

const _british = Locale('en', 'GB');
const _today = MonoDate(2026, 10, 28);

class _Controlled extends StatefulWidget {
  const _Controlled();

  @override
  State<_Controlled> createState() => _ControlledState();
}

class _ControlledState extends State<_Controlled> {
  MonoDate? _date = const MonoDate(2026, 10, 27);

  @override
  Widget build(BuildContext context) => MonoDatePicker(
    label: 'Start date',
    locale: _british,
    value: _date,
    onChanged: (date) => setState(() => _date = date),
    help: 'The value is ${_date ?? 'null'}',
    optional: true,
  );
}

class _GermanLetters extends MonoLocalizations {
  const _GermanLetters();

  @override
  String get datePickerDayLetters => 'TT';

  @override
  String get datePickerYearLetters => 'JJJJ';
}

final page = GalleryPage(
  title: 'Date picker',
  group: GalleryGroup.inputs,
  builder: (context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'A typed date, or a day in the calendar',
        children: [
          _Column([
            MonoDatePicker(
              label: 'Delivery date',
              locale: _british,
              today: _today,
              help: 'Type the date, or open the calendar',
              name: 'delivery',
            ),
            _Controlled(),
          ]),
        ],
      ),
      GallerySection(
        title: 'Limits, and days that are not available',
        children: [
          MonoDatePicker(
            label: 'Collection date',
            locale: _british,
            today: _today,
            initialValue: MonoDate(2026, 10, 27),
            min: MonoDate(2026, 10, 12),
            max: MonoDate(2026, 11, 20),
            isDateUnavailable: _isWeekend,
            help: 'Monday to Friday, from 12 October to 20 November',
          ),
        ],
      ),
      GallerySection(
        title: 'The locale',
        children: [
          _Column([
            MonoDatePicker(
              label: 'United States',
              locale: Locale('en', 'US'),
              today: _today,
              initialValue: MonoDate(2026, 10, 27),
            ),
            MonoWords(
              words: _GermanLetters(),
              child: MonoDatePicker(label: 'Germany', locale: Locale('de', 'DE'), today: _today),
            ),
            MonoDatePicker(
              label: 'Egypt',
              locale: Locale('ar', 'EG'),
              today: _today,
              initialValue: MonoDate(2026, 10, 27),
            ),
            MonoDatePicker(
              label: 'Japan',
              locale: Locale('ja', 'JP'),
              today: _today,
              initialValue: MonoDate(2026, 10, 27),
            ),
          ]),
        ],
      ),
      GallerySection(
        title: 'A different calendar, with the same value',
        children: [
          _Column([
            MonoDatePicker(
              label: 'Persian calendar',
              locale: Locale('fa', 'IR'),
              calendar: MonoCalendar.persian,
              today: _today,
              initialValue: MonoDate(2026, 10, 27),
            ),
            MonoDatePicker(
              label: 'Buddhist calendar',
              locale: Locale('th', 'TH'),
              calendar: MonoCalendar.buddhist,
              today: _today,
              initialValue: MonoDate(2026, 10, 27),
            ),
          ]),
        ],
      ),
      GallerySection(
        title: 'Error and disabled',
        children: [
          _Column([
            MonoDatePicker(
              label: 'End date',
              locale: _british,
              error: 'Select a date after 27 October',
              initialValue: MonoDate(2026, 10, 20),
            ),
            MonoDatePicker(
              label: 'End date',
              locale: _british,
              initialValue: MonoDate(2026, 10, 20),
              enabled: false,
              disabledReason: 'The order is complete',
            ),
          ]),
        ],
      ),
    ],
  ),
);

bool _isWeekend(MonoDate date) => date.weekday >= DateTime.saturday;

class _Column extends StatelessWidget {
  const _Column(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: context.mono.space.x5, children: children);
}

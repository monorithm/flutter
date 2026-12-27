import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/rich_text.dart';

import '../../common/common_tests.dart';
import 'form_tester.dart';

/// The types in the table of `MonoFormData`: each field of the package in one form.
void main() {
  const format = MonoAddressFieldFormat(
    country: 'DE',
    parts: [MonoAddressFieldPart(part: 'city', label: 'City')],
    lines: ['{city}'],
  );

  /// The fields with a value, or with none.
  List<Widget> fields({required bool full}) => [
    MonoTextField(label: 'Text', name: 'text', initialValue: full ? 'Sam' : null),
    MonoComposer(label: 'Message', name: 'message', initialValue: full ? 'Hello' : null, onSend: (_) => true),
    MonoRichTextEditor(label: 'Story', name: 'story', initialValue: full ? '**New**' : null),
    MonoCodeEntry(label: 'Code', name: 'code', initialValue: full ? '123456' : null),
    MonoPhoneField(label: 'Phone', name: 'phone', initialValue: full ? '+233241234567' : null),
    MonoMoneyField(label: 'Price', name: 'price', currency: 'EUR', initialValue: full ? 1250 : null),
    MonoStepper<int>(label: 'Count', name: 'count', initialValue: full ? 3 : 0),
    MonoSlider(label: 'Volume', max: 100, name: 'volume', initialValue: full ? 40 : null),
    MonoSliderRange(label: 'Range', max: 100, name: 'range', initialValue: full ? (start: 20.0, end: 60.0) : null),
    MonoSwitch(label: 'Alerts', name: 'alerts', initialValue: full),
    MonoSwitch(label: 'Mail', name: 'mail', formValue: 'daily', initialValue: full),
    MonoCheckbox(label: 'Terms', name: 'terms', initialValue: full),
    MonoCheckbox(label: 'News', name: 'news', formValue: 'weekly', initialValue: full),
    MonoRadioGroup<String>(
      label: 'Plan',
      name: 'plan',
      initialValue: full ? 'year' : null,
      options: const [MonoRadioGroupOption(value: 'year', label: 'Year')],
    ),
    MonoOptionGroup<String>(
      label: 'Size',
      name: 'size',
      initialValue: full ? 'm' : null,
      options: const [MonoOptionGroupOption(value: 'm', label: 'Medium')],
    ),
    MonoSelect<String>(
      label: 'Color',
      name: 'color',
      initialValue: full ? 'blue' : null,
      options: const [MonoSelectOption(value: 'blue', label: 'Blue')],
    ),
    MonoCombobox<String>(
      label: 'Town',
      name: 'town',
      initialValue: full ? 'accra' : null,
      options: const [MonoComboboxOption(value: 'accra', label: 'Accra')],
    ),
    const MonoSegmentedControl<String>(
      label: 'View',
      name: 'view',
      initialValue: 'list',
      segments: [
        MonoSegment(value: 'list', label: 'List'),
        MonoSegment(value: 'map', label: 'Map'),
      ],
    ),
    MonoMultiCombobox<String>(
      label: 'Towns',
      name: 'towns',
      initialValue: [if (full) 'accra'],
      options: const [MonoComboboxOption(value: 'accra', label: 'Accra')],
    ),
    MonoDatePicker(label: 'Day', name: 'day', initialValue: full ? const MonoDate(2030, 1, 2) : null),
    MonoDateRangePicker(
      label: 'Period',
      startName: 'from',
      endName: 'to',
      initialValue: full ? MonoDateRange(const MonoDate(2026, 10, 1), const MonoDate(2026, 10, 27)) : null,
    ),
    const MonoLocalePicker(
      name: 'locale',
      languages: [Locale('en')],
      regions: ['DE'],
      systemLocales: [Locale('en', 'DE')],
      preview: false,
    ),
    MonoFileUpload(
      label: 'Files',
      name: 'files',
      onPick: (_) async => const [],
      onUpload: (_, _) async => null,
      initialValue: [
        if (full)
          const MonoUploadItem(
            id: 1,
            file: MonoUploadFile(name: 'a.jpg'),
            value: 'a',
          ),
      ],
    ),
    MonoAddressField(
      label: 'Delivery',
      name: 'delivery',
      formats: const [format],
      location: MonoAddressFieldLocationSpec(
        label: 'Zone',
        areas: (_) => const [MonoAddressFieldOption(value: 'port', label: 'Port')],
      ),
      initialValue: full
          ? const MonoAddressFieldValue(country: 'DE', values: {'city': 'Bonn'}, location: MonoAddressFieldArea('port'))
          : const MonoAddressFieldValue(country: 'DE'),
    ),
  ];

  Future<Map<String, Object?>> valuesOf(WidgetTester tester, {required bool full}) async {
    final controller = MonoFormController();
    addTearDown(controller.dispose);
    await show(
      tester,
      MonoForm(
        controller: controller,
        onSubmit: (_) => null,
        children: fields(full: full),
      ),
      around: const Around(size: Size(1000, 6000), density: MonoDensity.pointer),
    );
    return controller.values;
  }

  testWidgets('form/send switch/form checkbox/form date-picker/value: each value has the type of its field', (
    tester,
  ) async {
    final values = await valuesOf(tester, full: true);
    expect(values, {
      'text': 'Sam',
      'message': 'Hello',
      'story': '**New**',
      'code': '123456',
      'phone': '+233241234567',
      'price': 1250,
      'count': 3,
      'volume': 40.0,
      'range': [20.0, 60.0],
      'alerts': true,
      'mail': 'daily',
      'terms': true,
      'news': 'weekly',
      'plan': 'year',
      'size': 'm',
      'color': 'blue',
      'town': 'accra',
      'view': 'list',
      'towns': ['accra'],
      'day': const MonoDate(2030, 1, 2),
      'from': const MonoDate(2026, 10, 1),
      'to': const MonoDate(2026, 10, 27),
      'locale': 'en-DE',
      'files': ['a'],
      'delivery.country': 'DE',
      'delivery.city': 'Bonn',
      'delivery.location': {'area': 'port'},
    });
    expect(values['volume'], isA<double>());
    expect(values['range'], isA<List<double>>());
    expect(values['towns'], isA<List<String>>());
    expect(values['files'], isA<List<Object?>>());
    // The app can send it to its server.
    final json = jsonDecode(jsonEncode(values)) as Map<String, Object?>;
    expect((json['day'], json['from'], json['to']), ('2030-01-02', '2026-10-01', '2026-10-27'));
    expect(
      jsonEncode(MonoDateRange(const MonoDate(2026, 10, 1), const MonoDate(2026, 10, 27))),
      '"2026-10-01/2026-10-27"',
    );
  });

  testWidgets('form/send switch/form checkbox/form date-picker/value: a field with no value also has its type', (
    tester,
  ) async {
    expect(await valuesOf(tester, full: false), {
      for (final name in ['text', 'message', 'story', 'code', 'delivery.city']) name: '',
      for (final name in ['phone', 'price', 'mail', 'news', 'plan', 'size', 'color', 'town', 'towns']) name: null,
      for (final name in ['day', 'from', 'to', 'delivery.location']) name: null,
      for (final name in ['alerts', 'terms']) name: false,
      'count': 0,
      'volume': 0.0,
      'range': [0.0, 100.0],
      'view': 'list',
      'locale': 'en-DE',
      'files': <Object?>[],
      'delivery.country': 'DE',
    });
  });

  testWidgets('form/summary-field date-range-picker/value: a range with two names is one field in the summary', (
    tester,
  ) async {
    Future<List<String>> errors(MonoFormErrors answer) async {
      await show(
        tester,
        MonoForm(
          key: UniqueKey(),
          onSubmit: (_) => answer,
          children: const [MonoDateRangePicker(label: 'Period', startName: 'from', endName: 'to')],
        ),
      );
      await tester.click(save());
      await tester.pumpAndSettle();
      return rows(tester);
    }

    expect(await errors({'to': 'Too late.'}), ['Correct 1 field to continue', 'Period Too late.']);
    expect(await errors({'from': 'Not free.', 'to': 'Not free.'}), ['Correct 1 field to continue', 'Period Not free.']);
    // The field shows only the first one of two errors.
    expect(await errors({'from': 'Too early.', 'to': 'Too late.'}), [
      'Correct 1 field to continue',
      'Period Too early.',
    ]);
  });
}

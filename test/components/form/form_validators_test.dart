import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/rich_text.dart';

import '../../common/common_tests.dart';
import 'form_tester.dart';

const _large = Around(size: Size(1000, 5000), density: MonoDensity.pointer);

const _photo = MonoUploadFile(name: 'a.jpg');

typedef _Check = String? Function(Object? value);

/// Each field that has `isRequired`, with a value or with none.
List<Widget> _fields({required bool full, _Check? validator, bool isRequired = true}) => [
  MonoTextField(
    label: 'Text',
    name: 'text',
    isRequired: isRequired,
    validator: validator,
    initialValue: full ? 'Sam' : '  ',
  ),
  MonoRichTextEditor(
    label: 'Story',
    name: 'story',
    isRequired: isRequired,
    validator: validator,
    initialValue: full ? '**New**' : null,
  ),
  MonoCodeEntry(
    label: 'Code',
    name: 'code',
    isRequired: isRequired,
    validator: validator,
    initialValue: full ? '123456' : '123',
  ),
  MonoPhoneField(
    label: 'Phone',
    name: 'phone',
    isRequired: isRequired,
    validator: validator,
    initialValue: full ? '+233241234567' : null,
  ),
  MonoMoneyField(
    label: 'Price',
    name: 'price',
    currency: 'EUR',
    isRequired: isRequired,
    validator: validator,
    initialValue: full ? 0 : null,
  ),
  MonoCheckbox(label: 'Terms', name: 'terms', isRequired: isRequired, validator: validator, initialValue: full),
  MonoRadioGroup<String>(
    label: 'Plan',
    name: 'plan',
    isRequired: isRequired,
    validator: validator,
    initialValue: full ? 'year' : null,
    options: const [MonoRadioGroupOption(value: 'year', label: 'Year')],
  ),
  MonoOptionGroup<String>(
    label: 'Size',
    name: 'size',
    isRequired: isRequired,
    validator: validator,
    initialValue: full ? 'm' : null,
    options: const [MonoOptionGroupOption(value: 'm', label: 'Medium')],
  ),
  MonoSelect<String>(
    label: 'Color',
    name: 'color',
    isRequired: isRequired,
    validator: validator,
    initialValue: full ? 'blue' : null,
    options: const [MonoSelectOption(value: 'blue', label: 'Blue')],
  ),
  MonoCombobox<String>(
    label: 'Town',
    name: 'town',
    isRequired: isRequired,
    validator: validator,
    initialValue: full ? 'accra' : null,
    options: const [MonoComboboxOption(value: 'accra', label: 'Accra')],
  ),
  MonoMultiCombobox<String>(
    label: 'Towns',
    name: 'towns',
    isRequired: isRequired,
    validator: validator,
    initialValue: [if (full) 'accra'],
    options: const [MonoComboboxOption(value: 'accra', label: 'Accra')],
  ),
  MonoDatePicker(
    label: 'Day',
    name: 'day',
    isRequired: isRequired,
    validator: validator,
    initialValue: full ? const MonoDate(2030, 1, 2) : null,
  ),
  MonoDateRangePicker(
    label: 'Period',
    startName: 'from',
    endName: 'to',
    isRequired: isRequired,
    validator: validator,
    initialValue: full ? MonoDateRange(const MonoDate(2026, 10, 1), const MonoDate(2026, 10, 27)) : null,
  ),
  MonoFileUpload(
    label: 'Files',
    name: 'files',
    isRequired: isRequired,
    validator: validator,
    onPick: (_) async => const [],
    onUpload: (_, _) async => null,
    initialValue: [
      const MonoUploadItem(id: 1, file: _photo, state: MonoUploadState.failed),
      if (full) const MonoUploadItem(id: 2, file: _photo, value: 'a'),
    ],
  ),
];

/// The names of the fields of [_fields].
const _names = [
  'text',
  'story',
  'code',
  'phone',
  'price',
  'terms',
  'plan',
  'size',
  'color',
  'town',
  'towns',
  'day',
  'from',
  'files',
];

void main() {
  test('MonoValidators.notEmpty: only a value with data has no error', () {
    final check = MonoValidators.notEmpty(noValue);
    for (final empty in [
      null,
      '',
      ' \n\u00A0',
      false,
      const <String>[],
      const <String>{},
      const [MonoUploadItem(id: 1, file: _photo, state: MonoUploadState.uploading)],
      const <String, String>{},
      const {'city': '', 'street': ' '},
      const MonoAddressFieldValue(country: 'DE'),
      const MonoAddressFieldValue(country: 'DE', values: {'city': ''}),
    ]) {
      expect(check(empty), noValue, reason: '$empty');
    }
    for (final full in [
      '0',
      0,
      0.0,
      true,
      const [''],
      const [false],
      const [MonoUploadItem(id: 1, file: _photo, state: MonoUploadState.failed), MonoUploadItem(id: 2, file: _photo)],
      const {'city': 'Bonn', 'street': ''},
      const MonoAddressFieldValue(values: {'city': 'Bonn'}),
      const MonoAddressFieldValue(location: MonoAddressFieldArea('port')),
      const MonoDate(2030, 1, 2),
      const Locale('en'),
    ]) {
      expect(check(full), isNull, reason: '$full');
    }
  });

  testWidgets('form/send: MonoValidators.notEmpty stops the form for each type of field', (tester) async {
    MonoFormData? sent;
    Widget form({required bool full}) => MonoForm(
      key: ValueKey(full),
      onSubmit: (data) {
        sent = data;
        return null;
      },
      children: _fields(full: full, validator: MonoValidators.notEmpty(noValue)),
    );
    await show(tester, form(full: false), around: _large);
    await tester.click(save());
    await tester.pumpAndSettle();
    expect(sent, isNull);
    expect(rows(tester).skip(1), hasLength(_names.length));
    expect(rows(tester).skip(1), everyElement(endsWith(noValue)));
    await show(tester, form(full: true), around: _large);
    await tester.click(save());
    await tester.pumpAndSettle();
    expect(summary(), findsNothing);
    expect(sent?.values, containsPair('price', 0));
  });

  testWidgets('form/send: a phone number with only the country code stops the form', (tester) async {
    MonoFormData? sent;
    await show(
      tester,
      MonoForm(
        onSubmit: (data) {
          sent = data;
          return null;
        },
        children: [
          MonoPhoneField(
            label: 'Phone',
            name: 'phone',
            isRequired: true,
            validator: MonoValidators.notEmpty('Enter your phone number'),
          ),
        ],
      ),
    );
    await tester.enterText(find.byType(EditableText), '+233 ');
    await tester.click(save());
    await tester.pumpAndSettle();
    expect([sent, summary().evaluate().length], [null, 1]);
    await tester.enterText(find.byType(EditableText), '');
    await tester.click(save());
    await tester.pumpAndSettle();
    expect(rows(tester).last, contains('Enter your phone number'));
  });

  group('a necessary field with no check:', () {
    /// Runs [body], and gives the messages for the developer.
    Future<List<String>> messages(Future<void> Function() body) async {
      final lines = <String>[];
      final before = debugPrint;
      debugPrint = (text, {wrapWidth}) => lines.add(text ?? '');
      try {
        await body();
      } finally {
        debugPrint = before;
      }
      return [
        for (final line in lines)
          if (line.contains('MonoValidators')) line,
      ];
    }

    /// Sends a form with [fields] two times.
    Future<List<String>> send(
      WidgetTester tester,
      List<Widget> fields, {
      MonoFormErrors? Function(MonoFormData data)? validator,
      bool validate = true,
    }) => messages(() async {
      final controller = MonoFormController();
      addTearDown(controller.dispose);
      await show(
        tester,
        MonoForm(controller: controller, validator: validator, onSubmit: (_) => null, children: fields),
        around: _large,
      );
      for (var i = 0; i < 2; i++) {
        controller.submit(validate: validate);
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('each field tells it to the developer one time, with its component and its name', (tester) async {
      final lines = await send(tester, _fields(full: false));
      expect(lines, hasLength(_names.length));
      const components = [
        'MonoTextField',
        'MonoRichTextEditor',
        'MonoCodeEntry',
        'MonoPhoneField',
        'MonoMoneyField',
        'MonoCheckbox',
        'MonoRadioGroup<String>',
        'MonoOptionGroup<String>',
        'MonoSelect<String>',
        'MonoCombobox<String>',
        'MonoMultiCombobox<String>',
        'MonoDatePicker',
        'MonoDateRangePicker',
        'MonoFileUpload',
      ];
      for (final (i, component) in components.indexed) {
        expect(lines, contains(startsWith('$component with the name "${_names[i]}": ')));
      }
    });

    testWidgets('a field with a value, with a check, or that is not necessary tells nothing', (tester) async {
      expect(await send(tester, _fields(full: true)), isEmpty);
      expect(await send(tester, _fields(full: false, isRequired: false)), isEmpty);
      expect(await send(tester, _fields(full: false, validator: (_) => null)), isEmpty);
    });

    testWidgets('a draft, a disabled field, and an error from the check of the form tell nothing', (tester) async {
      const name = MonoTextField(label: 'Name', name: 'name', isRequired: true);
      expect(await send(tester, const [name], validate: false), isEmpty);
      expect(
        await send(tester, const [MonoTextField(label: 'Name', name: 'name', isRequired: true, enabled: false)]),
        isEmpty,
      );
      expect(await send(tester, const [name], validator: (_) => {'name': noValue}), isEmpty);
      expect(await send(tester, const [name]), hasLength(1));
    });

    testWidgets('the parts of an address tell nothing, because the address examines them', (tester) async {
      final lines = await send(tester, const [
        MonoAddressField(
          label: 'Delivery',
          name: 'delivery',
          formats: [
            MonoAddressFieldFormat(
              country: 'DE',
              parts: [
                MonoAddressFieldPart(part: 'city', label: 'City'),
                MonoAddressFieldPart(part: 'phone', label: 'Phone'),
              ],
              lines: ['{city}'],
            ),
          ],
        ),
      ]);
      expect(lines, isEmpty);
      expect(rows(tester), hasLength(3));
    });
  });
}

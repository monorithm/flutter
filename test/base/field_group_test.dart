import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/field_group.dart';

import '../common/mono_tester.dart';

void main() {
  testWidgets('a group of fields is one field for the focus, and its parts are not in the form', (tester) async {
    final told = <String>[];
    Map<String, Object?>? sent;
    final form = MonoFormController();
    addTearDown(form.dispose);
    await tester.pumpMono(
      MonoForm(
        controller: form,
        onSubmit: (submission) {
          sent = submission.values;
          return null;
        },
        children: [
          MonoTextField(
            label: 'Before',
            name: 'before',
            onFocusChange: (focused) => told.add(focused ? 'before in' : 'before out'),
          ),
          FieldGroup(
            onFocusChange: (focused) => told.add(focused ? 'group in' : 'group out'),
            builder: (context, tell) => Column(
              children: [
                MonoTextField(label: 'One', name: 'one', onFocusChange: (focused) => tell('one', focused)),
                MonoSelect<String>(
                  label: 'Two',
                  name: 'two',
                  options: const [MonoSelectOption(value: 'a', label: 'Alpha')],
                  onFocusChange: (focused) => tell('two', focused),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final texts = find.byType(EditableText);
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(texts.at(0));
    await tap(texts.at(1));
    // The list of a select on a phone is a sheet, thus it is not below the group.
    await tap(find.text('Two'));
    await tester.tap(find.byWidgetPredicate((widget) => widget is MonoSelect<String>), warnIfMissed: false);
    await tester.pumpAndSettle();
    if (find.text('Alpha').evaluate().isNotEmpty) await tap(find.text('Alpha').last);
    await tap(texts.at(1));
    expect(told, ['before in', 'before out', 'group in']);
    await tap(texts.at(0));
    expect(told, ['before in', 'before out', 'group in', 'group out', 'before in']);
    form.submit();
    await tester.pumpAndSettle();
    expect(sent!.keys, ['before']);
  });

  testWidgets('a field that is not below its form is a field of it', (tester) async {
    Map<String, Object?>? sent;
    final form = MonoFormController();
    addTearDown(form.dispose);
    const day = MonoDate(2026, 10, 28);
    await tester.pumpMono(
      SingleChildScrollView(
        child: Column(
          children: [
            MonoForm(
              controller: form,
              scrolls: false,
              onSubmit: (submission) {
                sent = submission.values;
                return null;
              },
              children: const [],
            ),
            MonoTextField(label: 'A', name: 'text', form: form, initialValue: 'Text'),
            MonoCodeEntry(label: 'B', name: 'code', form: form),
            MonoStepper<int>(label: 'C', name: 'number', form: form, initialValue: 2),
            MonoSelect<String>(
              label: 'D',
              name: 'select',
              form: form,
              initialValue: 'a',
              options: const [MonoSelectOption(value: 'a', label: 'Alpha')],
            ),
            MonoCombobox<String>(
              label: 'E',
              name: 'combobox',
              form: form,
              initialValue: 'a',
              options: const [MonoComboboxOption(value: 'a', label: 'Alpha')],
            ),
            MonoPhoneField(label: 'F', name: 'phone', form: form, initialValue: '+493012345678'),
            MonoDatePicker(label: 'G', name: 'date', form: form, initialValue: day),
            MonoDateRangePicker(
              label: 'H',
              startName: 'from',
              endName: 'to',
              form: form,
              initialValue: MonoDateRange(day, day.addDays(2)),
            ),
            MonoLocalePicker(
              languages: const [Locale('en')],
              regions: const ['GB'],
              name: 'locale',
              form: form,
              initialValue: const Locale('en', 'GB'),
            ),
          ],
        ),
      ),
    );
    form.submit();
    await tester.pumpAndSettle();
    expect(sent, {
      'text': 'Text',
      'code': '',
      'number': 2,
      'select': 'a',
      'combobox': 'a',
      'phone': '+493012345678',
      'date': '2026-10-28',
      'from': '2026-10-28',
      'to': '2026-10-30',
      'locale': 'en-GB',
    });
  });
}

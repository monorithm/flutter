import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/field_value.dart';

import 'common_tests.dart';
import 'field_cases.g.dart';

void main() {
  for (final field in fieldCases) {
    field.typed(fieldTests);
  }

  test('each field of the package is in the list', () {
    final names = {for (final field in fieldCases) field.id.replaceAll('-', '_')};
    final missing = {
      for (final file in Directory('lib/src/components').listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') && file.readAsStringSync().contains(RegExp(r'(with|,)\s+FieldValue<')))
          file.parent.uri.pathSegments.lastWhere((part) => part.isNotEmpty),
    }.difference(names);
    expect(missing, isEmpty, reason: 'Each field has a file test/components/<name>/field_case.dart');
  });

  group('a form with all fields', () {
    Widget page(TestForm form, {Map<String, Object>? values, String? error}) => FormScope(
      registry: form,
      child: Column(
        children: [
          for (final field in fieldCases)
            KeyedSubtree(
              key: ValueKey(field.id),
              child: field.typed(
                <T extends Object>(field) => field.build(
                  FieldProps(name: field.id, label: 'Name of ${field.id}', initialValue: field.first, error: error),
                ),
              ),
            ),
        ],
      ),
    );

    testWidgets('each change is in the values of the form, and a reset gives the first values', (tester) async {
      final form = TestForm();
      const around = Around(size: Size(390, 6000));
      await tester.pumpMono(page(form), around: around);
      final first = {for (final field in fieldCases) field.id: field.typed(<T extends Object>(f) => f.inForm(f.first))};
      final second = {
        for (final field in fieldCases) field.id: field.typed(<T extends Object>(f) => f.inForm(f.second)),
      };
      for (var i = 0; i < 2; i++) {
        expect(form.values, first);
        for (final field in fieldCases) {
          await field.enter(tester, find.byKey(ValueKey(field.id)));
          await tester.pumpAndSettle();
        }
        expect(form.values, second);
        form.reset();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('an error of the server shows in its own field only', (tester) async {
      final form = TestForm();
      await tester.pumpMono(page(form), around: const Around(size: Size(390, 6000)));
      for (final field in fieldCases.where((field) => field.hasError)) {
        form.serverErrors = {field.id: 'Only here'};
        await tester.pumpAndSettle();
        expect(find.textContaining('Only here'), findsOneWidget, reason: field.id);
        expect(
          find.descendant(of: find.byKey(ValueKey(field.id)), matching: find.textContaining('Only here')),
          findsOneWidget,
        );
      }
    });

    testWidgets('Tab goes to the fields in their sequence', (tester) async {
      final form = TestForm();
      await tester.pumpMono(page(form), around: const Around(size: Size(390, 6000)));
      final visited = <String>[];
      for (var i = 0; i < fieldCases.length * 4 && visited.length < fieldCases.length; i++) {
        await tester.tab();
        final id = fieldCases
            .where((field) => isInField(find.byKey(ValueKey(field.id))))
            .map((field) => field.id)
            .firstOrNull;
        if (id != null && !visited.contains(id)) visited.add(id);
      }
      expect(visited, [for (final field in fieldCases) field.id]);
    });
  });

  sizeTests('all-fields', {
    'with an error': (_) => FormScope(
      registry: TestForm(),
      child: Column(
        children: [
          for (final field in fieldCases)
            field.typed(
              <T extends Object>(field) => field.build(
                FieldProps(
                  label: 'A long name of a field that goes to a second line on a narrow phone',
                  initialValue: field.first,
                  error: 'A long text that tells the person how to correct the value of this field',
                ),
              ),
            ),
        ],
      ),
    ),
  });
}

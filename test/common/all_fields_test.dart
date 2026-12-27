import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/form/form.dart';
import 'package:monorithm_ui/src/components/form/form_summary.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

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
    const around = Around(size: Size(390, 6000));
    late MonoFormController form;
    setUp(() => form = MonoFormController());
    tearDown(() => form.dispose());

    Finder place(String id) => find.byKey(ValueKey(id));
    String labelOf(String id) => 'Name of $id';
    Widget one(FieldCase field) => KeyedSubtree(
      key: ValueKey(field.id),
      child: field.typed(
        <T extends Object>(field) =>
            field.build(FieldProps(name: field.id, label: labelOf(field.id), initialValue: field.first)),
      ),
    );
    Widget page({MonoFormSubmit? onSubmit}) => MonoForm(
      controller: form,
      onSubmit: onSubmit ?? (_) => null,
      children: [for (final field in fieldCases) one(field)],
    );

    testWidgets('each change is in the values of the form, and a reset gives the first values', (tester) async {
      await tester.pumpMono(page(), around: around);
      final first = {for (final field in fieldCases) field.id: field.typed(<T extends Object>(f) => f.inForm(f.first))};
      final second = {
        for (final field in fieldCases) field.id: field.typed(<T extends Object>(f) => f.inForm(f.second)),
      };
      for (var i = 0; i < 2; i++) {
        expect(form.values, first);
        expect(form.isChanged, isFalse);
        for (final field in fieldCases) {
          await field.enter(tester, place(field.id));
          await tester.pumpAndSettle();
        }
        expect(form.values, second);
        expect(form.isChanged, isTrue);
        form.reset();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('form/send: a page that scrolls keeps the change of each field', (tester) async {
      for (final field in fieldCases) {
        // The controller gets a new form.
        await tester.pumpMono(const SizedBox(), around: around);
        await tester.pumpMono(
          ListView(
            children: [
              MonoForm(controller: form, scrolls: false, onSubmit: (_) => null, children: [one(field)]),
              const SizedBox(height: 20000),
            ],
          ),
          alignment: null,
          around: around,
        );
        expect(form.isChanged, isFalse, reason: field.id);
        await field.enter(tester, place(field.id));
        await tester.pumpAndSettle();
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        final list = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
        for (final offset in [15000.0, 0.0]) {
          list.jumpTo(offset);
          await tester.pumpAndSettle();
          final value = field.typed(<T extends Object>(field) => field.inForm(field.second));
          expect(form.values, {field.id: value}, reason: field.id);
          expect(form.isChanged, isTrue, reason: field.id);
        }
      }
    });

    testWidgets('form/draft: a press on an action with no check shows no error of the field with the focus', (
      tester,
    ) async {
      var drafts = 0;
      await tester.pumpMono(
        MonoForm(
          controller: form,
          validator: (_) => {for (final field in fieldCases) field.id: 'Not correct'},
          onSubmit: (_) {
            drafts++;
            return null;
          },
          secondary: const [
            MonoButton.submit(validate: false, variant: MonoButtonVariant.secondary, child: Text('Save the draft')),
          ],
          children: [for (final field in fieldCases) one(field)],
        ),
        around: const Around(size: Size(900, 6000), density: MonoDensity.pointer),
      );
      for (final field in fieldCases) {
        findField(tester, place(field.id)).takeFocus();
        await tester.pumpAndSettle();
        expect(isInField(place(field.id)), isTrue, reason: field.id);
        await tester.click(find.text('Save the draft'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Not correct', findRichText: true), findsNothing, reason: field.id);
      }
      expect(drafts, fieldCases.length);
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));

    testWidgets('an error of the server shows in its own field only, and in the summary', (tester) async {
      var id = '';
      await tester.pumpMono(page(onSubmit: (_) => {id: 'Only here'}), around: around);
      for (final field in fieldCases) {
        id = field.id;
        form.submit();
        await tester.pumpAndSettle();
        final summary = find.byType(FormSummary);
        final text = find.textContaining('Only here', findRichText: true);
        expect(
          find.descendant(of: summary, matching: text),
          findsOneWidget,
          reason: id,
        );
        for (final other in fieldCases) {
          final shows = other == field && field.hasError;
          expect(
            find.descendant(of: place(other.id), matching: text),
            shows ? findsWidgets : findsNothing,
            reason: id,
          );
        }
      }
    });

    testWidgets('the summary has the sequence of the fields, and each error goes to its field', (tester) async {
      await tester.pumpMono(
        page(onSubmit: (_) => {for (final field in fieldCases.reversed) field.id: 'Not correct'}),
        around: around,
      );
      form.submit();
      await tester.pumpAndSettle();
      final summary = find.byType(FormSummary);
      Finder row(String id) =>
          find.descendant(of: summary, matching: find.textContaining('${labelOf(id)} ', findRichText: true));
      final tops = [for (final field in fieldCases) tester.getTopLeft(row(field.id)).dy];
      expect(tops, [...tops]..sort());
      for (final field in fieldCases) {
        await tester.tap(row(field.id));
        await tester.pumpAndSettle();
        expect(isInField(place(field.id)), isTrue, reason: field.id);
      }
      // The first input corrects each error, and the last one removes the summary.
      for (final field in fieldCases) {
        expect(row(field.id), findsOneWidget);
        await field.enter(tester, place(field.id));
        await tester.pumpAndSettle();
        expect(row(field.id), findsNothing, reason: field.id);
      }
      expect(summary, findsNothing);
    });

    testWidgets('Tab goes to the fields in their sequence', (tester) async {
      await tester.pumpMono(page(), around: around);
      final visited = <String>[];
      for (var i = 0; i < fieldCases.length * 4 && visited.length < fieldCases.length; i++) {
        await tester.tab();
        final id = fieldCases.where((field) => isInField(place(field.id))).map((field) => field.id).firstOrNull;
        if (id != null && !visited.contains(id)) visited.add(id);
      }
      expect(visited, [for (final field in fieldCases) field.id]);
    });
  });

  sizeTests('all-fields', {
    'with an error': (_) => MonoForm(
      scrolls: false,
      onSubmit: (_) => null,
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
  });
}

// The form must also know a field of a different package.
// ignore: deprecated_member_use
import 'package:flutter/material.dart'
    show DropdownButtonFormField, InputDecoration, MaterialApp, Scaffold, TextFormField;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/common_tests.dart';
import 'field_case.dart';
import 'form_tester.dart';

const _noStars = 'Select the number of stars';

void main() {
  late MonoFormController controller;
  setUp(() => controller = MonoFormController());
  tearDown(() => controller.dispose());

  Widget form(List<Widget> children, {MonoFormSubmit? onSubmit}) =>
      MonoForm(controller: controller, onSubmit: onSubmit ?? (_) => null, children: children);

  Finder place(String label) => find.byWidgetPredicate((widget) => widget is MonoFormField && widget.label == label);
  Finder inField(String text) => find.descendant(of: place('Rating'), matching: find.text(text));

  group('a field that the app draws:', () {
    testWidgets(
      'form/summary-field form/correct form/server-errors form/reset: the form knows it as each other field',
      (tester) async {
        final sent = <Map<String, Object?>>[];
        final changes = <int?>[];
        await show(
          tester,
          form(
            [
              const MonoTextField(label: 'Name', name: 'name', initialValue: 'Sam'),
              MonoFormField<int>(
                label: 'Rating',
                name: 'rating',
                help: 'Five stars are the best',
                isRequired: true,
                validator: MonoValidators.notEmpty(_noStars),
                onChanged: changes.add,
                builder: stars,
              ),
              const MonoTextField(label: 'Note', name: 'note'),
            ],
            onSubmit: (data) {
              sent.add(data.values);
              return {'rating': data['rating'] == 1 ? 'Write a note for one star' : null};
            },
          ),
        );
        expect(controller.values, {'name': 'Sam', 'rating': null, 'note': ''});
        expect(inField('Five stars are the best'), findsOneWidget);

        await tester.click(save());
        await tester.pumpAndSettle();
        expect(sent, isEmpty);
        expect(rows(tester), ['Correct 1 field to continue', 'Rating $_noStars']);
        expect(inField(_noStars), findsOneWidget);
        expect(inField('Five stars are the best'), findsNothing);
        await tester.tap(rowOf('Rating'));
        await tester.pumpAndSettle();
        expect(hasFocus(starOf(1)), isTrue);

        await tester.tap(starOf(1));
        await tester.pumpAndSettle();
        expect(summary(), findsNothing);
        expect(inField(_noStars), findsNothing);
        expect(controller.values['rating'], 1);
        expect(controller.isChanged, isTrue);
        await tester.click(save());
        await tester.pumpAndSettle();
        expect(sent.last, {'name': 'Sam', 'rating': 1, 'note': ''});
        expect(rows(tester), ['Correct 1 field to continue', 'Rating Write a note for one star']);
        expect(inField('Write a note for one star'), findsOneWidget);

        await tester.tap(starOf(3));
        await tester.pumpAndSettle();
        expect(summary(), findsNothing);
        await tester.click(save());
        await tester.pumpAndSettle();
        expect(sent, hasLength(2));
        expect(controller.isChanged, isFalse);

        await tester.tap(starOf(5));
        await tester.pumpAndSettle();
        expect(controller.isChanged, isTrue);
        expect(changes, [1, 3, 5]);
        controller.reset();
        await tester.pumpAndSettle();
        expect(controller.values['rating'], isNull);
        expect(controller.isChanged, isFalse);
        expect(changes, [1, 3, 5, null]);
      },
    );

    testWidgets('form/error-time: its error shows after the user leaves the field, and not while the focus is in it', (
      tester,
    ) async {
      await show(
        tester,
        form([
          MonoFormField<int>(
            label: 'Rating',
            name: 'rating',
            validator: MonoValidators.notEmpty(_noStars),
            builder: stars,
          ),
          const MonoTextField(label: 'Note', name: 'note'),
        ]),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(hasFocus(starOf(2)), isTrue);
      expect(inField(_noStars), findsNothing);
      await tester.showKeyboard(entry('Note'));
      await tester.pumpAndSettle();
      expect(inField(_noStars), findsOneWidget);
    });

    testWidgets('the form sends the value of formValue, and the validator gets the value itself', (tester) async {
      final seen = <Color?>[];
      Map<String, Object?>? sent;
      await show(
        tester,
        form(
          [
            MonoFormField<Color>(
              label: 'Color',
              name: 'color',
              initialValue: const Color(0xFF102030),
              formValue: (color) => color?.toARGB32().toRadixString(16),
              validator: (color) {
                seen.add(color);
                return null;
              },
              builder: (context, field) => GestureDetector(
                onTap: () => field.didChange(const Color(0xFF405060)),
                child: ColoredBox(
                  key: const ValueKey('color'),
                  color: field.value!,
                  child: const SizedBox.square(dimension: 44),
                ),
              ),
            ),
          ],
          onSubmit: (data) {
            sent = data.values;
            return null;
          },
        ),
      );
      final color = find.byKey(const ValueKey('color'));
      expect(tester.getSize(color), const Size.square(44), reason: 'A small control keeps its size');
      await tester.tap(color);
      await tester.pumpAndSettle();
      await tester.click(save());
      await tester.pumpAndSettle();
      expect(sent, {'color': 'ff405060'});
      expect(seen, [const Color(0xFF405060)]);
    });

    testWidgets(
      'form/summary-field: the focus goes to the control with the node, else to the first one, else to the field',
      (tester) async {
        Widget box(String name, {FocusNode? node}) => Focus(
          focusNode: node,
          child: SizedBox(height: 44, child: Text(name)),
        );
        final fields = <String, Widget Function(BuildContext context, MonoFormFieldState<int> field)>{
          'Second': (_, field) => Row(
            children: [
              box('one'),
              box('two', node: field.focusNode),
              box('three'),
            ],
          ),
          'First': (_, _) => Row(children: [box('one'), box('two')]),
          'None': (_, _) => const SizedBox(height: 44),
        };
        await show(
          tester,
          form([
            for (final MapEntry(key: label, value: builder) in fields.entries)
              MonoFormField<int>(label: label, name: label, builder: builder),
          ], onSubmit: (_) => {for (final label in fields.keys) label: 'Not correct'}),
        );
        await tester.click(save());
        await tester.pumpAndSettle();
        Finder control(String label, String name) => find.ancestor(
          of: find.descendant(of: place(label), matching: find.text(name)),
          matching: find.byType(Focus),
        );
        await tester.tap(rowOf('Second'));
        await tester.pumpAndSettle();
        expect(primaryFocus?.context?.widget, tester.widget(control('Second', 'two').first));
        await tester.tap(rowOf('First'));
        await tester.pumpAndSettle();
        expect(primaryFocus?.context?.widget, tester.widget(control('First', 'one').first));
        await tester.tap(rowOf('None'));
        await tester.pumpAndSettle();
        expect(hasFocus(place('None')), isTrue);
        // Tab continues from there.
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(hasFocus(save()), isTrue);
      },
    );

    testWidgets('a press on the label gives the focus to the control', (tester) async {
      await show(tester, form([const MonoFormField<int>(label: 'Rating', name: 'rating', builder: stars)]));
      await tester.click(find.text('Rating'));
      await tester.pumpAndSettle();
      expect(hasFocus(starOf(1)), isTrue);
    });

    testWidgets('a screen reader reads the label, the state, and the message with the group', (tester) async {
      Future<SemanticsData> group(MonoFormField<int> field) async {
        await tester.pumpMono(field);
        expect(find.bySemanticsLabel('3 of 5'), findsOneWidget);
        return tester.semanticsOf(find.byType(MonoFormField<int>));
      }

      const label = 'Rating', help = 'Five stars are the best';
      var node = await group(const MonoFormField(label: label, help: help, isRequired: true, builder: stars));
      expect([node.label, node.hint], ['Rating, Required', help]);
      node = await group(const MonoFormField(label: label, help: help, optional: true, builder: stars));
      expect([node.label, node.hint], ['Rating (optional)', help]);
      node = await group(const MonoFormField(label: label, help: help, error: _noStars, builder: stars));
      expect([node.label, node.hint], ['Rating', 'Not valid, $_noStars']);
      node = await group(
        const MonoFormField(
          label: label,
          help: help,
          enabled: false,
          disabledReason: 'Only after the delivery',
          builder: stars,
        ),
      );
      expect([node.label, node.hint], ['Rating', 'Only after the delivery']);
    });

    testWidgets('a disabled field gets no press and no focus, and its control is less visible', (tester) async {
      final changes = <int?>[];
      await show(
        tester,
        form([
          MonoFormField<int>(
            label: 'Rating',
            name: 'rating',
            enabled: false,
            initialValue: 2,
            disabledReason: 'Only after the delivery',
            onChanged: changes.add,
            builder: stars,
          ),
        ]),
      );
      expect(inField('Only after the delivery'), findsOneWidget);
      await tester.tap(starOf(4), warnIfMissed: false);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
      expect(hasFocus(save()), isTrue);
      expect(controller.values, isEmpty);
      final opacity = tester
          .widget<Opacity>(find.ancestor(of: starOf(1), matching: find.byType(Opacity)).first)
          .opacity;
      expect(opacity, lessThan(1));
    });
  });

  // An app can disable its fields during a save. The user then continues at the same place.
  testWidgets('a field of the app that becomes disabled keeps the focus, and then its control has it again', (
    tester,
  ) async {
    Widget page({bool enabled = true}) => form([
      const MonoTextField(label: 'Name', name: 'name'),
      MonoFormField<int>(label: 'Rating', name: 'rating', enabled: enabled, builder: stars),
      const MonoTextField(label: 'Note', name: 'note'),
    ]);
    await show(tester, page());
    await tester.showKeyboard(entry('Name'));
    for (var star = 1; star <= 3; star++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    }
    await tester.pumpAndSettle();
    expect(hasFocus(starOf(3)), isTrue);

    await show(tester, page(enabled: false));
    expect(hasFocus(place('Rating')), isTrue);
    expect(tester.testTextInput.isVisible, isFalse, reason: 'The field before it does not get the focus');
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await show(tester, page());
    expect(hasFocus(starOf(3)), isTrue);
    expect(controller.values['rating'], isNull);

    await show(tester, page(enabled: false));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(hasFocus(entry('Note')), isTrue, reason: 'Tab continues from the field');
    await show(tester, page());
    expect(hasFocus(entry('Note')), isTrue);
  });

  group('a field of a different package:', () {
    Future<void> showMaterial(WidgetTester tester, Widget child) => tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MonoRoot(child: child!),
        home: Scaffold(body: child),
      ),
    );

    Widget nickname({String? initialValue, bool enabled = true}) => MonoFormField<String>.raw(
      label: 'Nickname',
      name: 'nickname',
      initialValue: initialValue,
      enabled: enabled,
      validator: MonoValidators.notEmpty('Enter a nickname'),
      builder: (context, field) => TextFormField(
        initialValue: field.value,
        focusNode: field.focusNode,
        decoration: InputDecoration(labelText: 'Nickname', errorText: field.error),
        onChanged: field.didChange,
        onFieldSubmitted: (_) => MonoForm.of(context).submit(),
      ),
    );

    testWidgets('a TextFormField gives its value and its errors to the form, and a reset gives the first text', (
      tester,
    ) async {
      final sent = <Object?>[];
      await showMaterial(
        tester,
        form(
          [nickname(initialValue: 'Sam')],
          onSubmit: (data) {
            sent.add(data['nickname']);
            return {'nickname': data['nickname'] == 'Alex' ? 'This nickname is not free' : null};
          },
        ),
      );
      final text = find.byType(TextFormField);
      String shown() => tester.widget<EditableText>(find.byType(EditableText)).controller.text;
      Finder errorBelow(String error) => find.descendant(of: text, matching: find.text(error));
      expect(find.text('Nickname'), findsOneWidget, reason: 'Only the label of the TextFormField');

      await tester.enterText(text, '');
      expect(controller.isChanged, isTrue);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(sent, isEmpty);
      expect(rows(tester), ['Correct 1 field to continue', 'Nickname Enter a nickname']);
      expect(errorBelow('Enter a nickname'), findsOneWidget);
      await tester.tap(rowOf('Nickname'));
      await tester.pumpAndSettle();
      expect(hasFocus(text), isTrue);
      expect(tester.testTextInput.isVisible, isTrue);

      await tester.enterText(text, 'Alex');
      await tester.pumpAndSettle();
      expect(summary(), findsNothing);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(sent, ['Alex']);
      expect(errorBelow('This nickname is not free'), findsOneWidget);

      await tester.showKeyboard(text);
      controller.reset();
      await tester.pumpAndSettle();
      expect(shown(), 'Sam');
      expect(errorBelow('This nickname is not free'), findsNothing);
      expect(controller.values, {'nickname': 'Sam'});
      expect(controller.isChanged, isFalse);
      // The new control has the focus, and the user can continue.
      expect(hasFocus(text), isTrue);
      tester.testTextInput.enterText('Kim');
      await tester.pumpAndSettle();
      expect(controller.values, {'nickname': 'Kim'});
    });

    testWidgets('a disabled one gets no text, because the form does not send it', (tester) async {
      await showMaterial(tester, form([nickname(initialValue: 'Sam', enabled: false)]));
      await tester.tap(find.byType(TextFormField), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(hasFocus(save()), isTrue);
      expect(controller.values, isEmpty);
    });

    testWidgets('a developer gets one message about a field that the form does not know', (tester) async {
      final messages = <String>[];
      final print = debugPrint;
      debugPrint = (message, {wrapWidth}) => messages.add(message!);
      addTearDown(() => debugPrint = print);
      Future<void> send() async {
        controller.submit();
        await tester.pumpAndSettle();
      }

      await showMaterial(tester, form([nickname(initialValue: 'Sam'), const MonoTextField(label: 'Name')]));
      await send();
      expect(messages, isEmpty);

      final unknown = DropdownButtonFormField<int>(items: const [], onChanged: null);
      await showMaterial(tester, Form(child: form([unknown])));
      await send();
      await showMaterial(tester, form([Form(child: unknown)]));
      await send();
      expect(messages, isEmpty, reason: 'The app examines these fields with its own Form');

      await showMaterial(
        tester,
        form([
          MonoFormSection(title: 'More', children: [unknown, TextFormField()]),
        ]),
      );
      await send();
      await send();
      expect(messages, [allOf(contains('DropdownButtonFormField<int>'), contains('MonoFormField.raw'))]);
      debugPrint = print;
    });
  });
}

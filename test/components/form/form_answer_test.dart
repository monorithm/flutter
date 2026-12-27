import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/checkbox/checkbox.dart';
import 'package:monorithm_ui/src/components/form/form.dart';
import 'package:monorithm_ui/src/components/text_field/text_field.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/feedback/moments.dart';

import '../../common/common_tests.dart';
import 'form_tester.dart';

const _notFree = 'This name is not free.';

/// The answer of the app to a send, and the changes that the form did not send.
void main() {
  late MonoFormController controller;
  late List<Completer<MonoFormErrors?>> answers;
  setUp(() {
    controller = MonoFormController();
    answers = [];
  });
  tearDown(() => controller.dispose());

  Future<MonoFormErrors?> later(MonoFormData _) {
    answers.add(Completer());
    return answers.last.future;
  }

  MonoForm form({
    Key? key,
    MonoFormSubmit? onSubmit,
    List<Widget>? children,
    TextEditingController? text,
    MonoFormErrors? Function(MonoFormData)? validator,
  }) => MonoForm(
    key: key,
    controller: controller,
    onSubmit: onSubmit ?? later,
    validator: validator,
    children:
        children ??
        [
          MonoTextField(label: 'Name', name: 'name', controller: text),
          const MonoTextField(label: 'City', name: 'city'),
        ],
  );
  TextEditingController editor() {
    final text = TextEditingController();
    addTearDown(text.dispose);
    return text;
  }

  Iterable<MonoMoment> ends(List<MonoMomentEvent> moments) =>
      moments.where((it) => it.source == 'form').map((it) => it.moment);

  group('a late answer:', () {
    testWidgets('form/reset form/loading: after a reset, its errors do not show, and the loading state ends', (
      tester,
    ) async {
      final moments = await show(tester, form());
      await tester.enterText(entry('Name'), 'Sam');
      await send(tester);
      expect(controller.isSending, isTrue);
      controller.reset();
      await tester.pump();
      expect(textOf(tester, 'Name'), '');
      // The app still works on the first send.
      controller.submit();
      await tester.pump(const Duration(seconds: 1));
      expect((answers.length, controller.isSending), (1, true));
      answers.single.complete({'name': _notFree});
      await tester.pumpAndSettle();
      expect((controller.isSending, summary().evaluate().length), (false, 0));
      expect(find.text(_notFree), findsNothing);
      expect(ends(moments), isEmpty);
      // The next send is a new one.
      await tester.enterText(entry('Name'), 'Alex');
      await send(tester);
      answers.last.complete({'name': _notFree});
      await tester.pumpAndSettle();
      expect(rows(tester), ['Correct 1 field to continue', 'Name $_notFree']);
      expect(ends(moments), [MonoMoment.error]);
    });

    testWidgets('form/reset form/failure: after a reset, a failure goes only to the log', (tester) async {
      await show(tester, form());
      await send(tester);
      controller.reset();
      answers.single.completeError(const FormatException('late'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isFormatException);
      expect((controller.isSending, summary().evaluate().length), (false, 0));
    });

    testWidgets('form/moment-success: an app that resets the form after it saved the data gives one moment', (
      tester,
    ) async {
      final moments = await show(
        tester,
        form(
          onSubmit: (data) async {
            controller.reset();
            return null;
          },
        ),
      );
      await tester.enterText(entry('Name'), 'Sam');
      await send(tester);
      await tester.pumpAndSettle();
      expect((textOf(tester, 'Name'), controller.isChanged, controller.isSending), ('', false, false));
      expect(ends(moments), [MonoMoment.success]);
    });

    testWidgets('form/send: it does not go to the next form of the controller', (tester) async {
      final log = <bool>[];
      controller.addListener(() => log.add(controller.isSending));
      final moments = await show(tester, form(key: const ValueKey(1)));
      await tester.enterText(entry('Name'), 'Sam');
      await send(tester);
      // The two forms are in the tree in the same frame.
      await show(tester, form(key: const ValueKey(2)), moments: moments);
      expect((controller.isSending, controller.isChanged, log.last), (false, false, false));
      await tester.enterText(entry('Name'), 'Alex');
      await send(tester);
      expect(answers, hasLength(2));
      answers.first.complete({'name': _notFree});
      await tester.pump(const Duration(seconds: 1));
      expect((controller.isSending, summary().evaluate().length), (true, 0));
      answers.last.complete(null);
      await tester.pumpAndSettle();
      expect(ends(moments), [MonoMoment.success]);
      // A page that closes, and comes back later.
      await send(tester);
      await show(tester, const SizedBox());
      expect(controller.isSending, isFalse);
      await show(tester, form(), moments: moments);
      answers.last.complete({'name': _notFree});
      await tester.pumpAndSettle();
      expect(summary(), findsNothing);
      expect(ends(moments), hasLength(1));
    });

    testWidgets('form/server-errors: a value that the user corrected during the send keeps no error', (tester) async {
      final moments = await show(tester, form());
      await tester.enterText(entry('Name'), 'Sam');
      await tester.enterText(entry('City'), 'X');
      await send(tester);
      await tester.enterText(entry('Name'), 'Alex');
      answers.last.complete({'name': _notFree, 'city': 'Not a city.'});
      await tester.pumpAndSettle();
      expect(rows(tester), ['Correct 1 field to continue', 'City Not a city.']);
      expect(find.text(_notFree), findsNothing);
      // With no other error, there is no summary, and the user can send again.
      await tester.enterText(entry('City'), 'Accra');
      await send(tester);
      await tester.enterText(entry('Name'), 'Robin');
      moments.clear();
      answers.last.complete({'name': _notFree});
      await tester.pumpAndSettle();
      expect((summary().evaluate().length, controller.isSending), (0, false));
      expect(hasFocus(find.widgetWithText(MonoTextField, 'Name')), isTrue);
      expect(ends(moments), [MonoMoment.error]);
      await send(tester);
      expect(answers, hasLength(3));
      // A value that is the same again keeps its error.
      await tester.enterText(entry('Name'), 'Kim');
      await tester.enterText(entry('Name'), 'Robin');
      answers.last.complete({'name': _notFree});
      await tester.pumpAndSettle();
      expect(find.text(_notFree), findsOneWidget);
    });

    testWidgets('form/server-errors: a change by the app during the send does not remove the error', (tester) async {
      final text = editor();
      await show(tester, form(text: text));
      await tester.enterText(entry('Name'), 'Sam ');
      await send(tester);
      text.text = 'Sam';
      answers.single.complete({'name': _notFree});
      await tester.pumpAndSettle();
      expect(rows(tester), ['Correct 1 field to continue', 'Name $_notFree']);
    });
  });

  group('isChanged:', () {
    testWidgets('a value that the app gave before the change of the user is no change', (tester) async {
      final text = editor();
      await show(tester, form(text: text));
      // The answer of the server comes later than the form.
      text.text = 'Sam Rivera';
      await tester.pumpAndSettle();
      expect(controller.isChanged, isFalse);
      await tester.enterText(entry('Name'), '');
      expect(controller.isChanged, isTrue, reason: 'Back must ask before it closes the page');
      await tester.enterText(entry('Name'), 'Sam Riveraa');
      await tester.enterText(entry('Name'), 'Sam Rivera');
      expect(controller.isChanged, isFalse);
    });

    testWidgets('a value that the app keeps, and that it changes to capital letters, is a change of the user', (
      tester,
    ) async {
      var value = '';
      await show(
        tester,
        StatefulBuilder(
          builder: (context, setState) => form(
            children: [
              MonoTextField(
                label: 'Code',
                name: 'code',
                value: value,
                onChanged: (text) => setState(() => value = text.toUpperCase()),
              ),
            ],
          ),
        ),
      );
      await tester.enterText(entry('Code'), 'ab');
      await tester.pumpAndSettle();
      expect((textOf(tester, 'Code'), controller.isChanged), ('AB', true));
      await tester.enterText(entry('Code'), '');
      await tester.pumpAndSettle();
      expect(controller.isChanged, isFalse);
    });

    testWidgets('a change that the app does not take is no change', (tester) async {
      await show(
        tester,
        form(
          children: [MonoCheckbox(label: 'Send news', name: 'news', value: false, onChanged: (_) {})],
        ),
      );
      await tester.click(find.text('Send news'));
      await tester.pumpAndSettle();
      expect(controller.isChanged, isFalse);
    });

    testWidgets('after a send, the clean value of the app is no change', (tester) async {
      final text = editor();
      await show(
        tester,
        form(
          text: text,
          onSubmit: (data) async {
            text.text = (data['name']! as String).trim();
            return null;
          },
        ),
      );
      await tester.enterText(entry('Name'), 'Sam ');
      await send(tester);
      await tester.pumpAndSettle();
      expect((text.text, controller.isChanged), ('Sam', false));
      // The next value of the server also comes later.
      text.text = 'Sam Rivera';
      await tester.pumpAndSettle();
      expect(controller.isChanged, isFalse);
      await tester.enterText(entry('Name'), 'Sam');
      expect(controller.isChanged, isTrue);
    });

    testWidgets('a change in a field that was disabled during the send is still a change', (tester) async {
      Widget page({required bool hasCity}) => form(
        onSubmit: (_) => null,
        children: [
          const MonoTextField(label: 'Name', name: 'name'),
          MonoTextField(label: 'City', name: 'city', enabled: hasCity),
        ],
      );
      await show(tester, page(hasCity: true));
      await tester.enterText(entry('Name'), 'Sam');
      await tester.enterText(entry('City'), 'Accra');
      await show(tester, page(hasCity: false));
      await send(tester);
      await tester.pumpAndSettle();
      expect(controller.isChanged, isFalse);
      await show(tester, page(hasCity: true));
      expect((textOf(tester, 'City'), controller.isChanged), ('Accra', true), reason: 'The app does not have the city');
    });

    testWidgets('a draft that the app got is no change, and a change during a send that failed stays', (tester) async {
      await show(tester, form());
      await tester.enterText(entry('Name'), 'Sam');
      controller.submit(validate: false);
      await tester.pump();
      await tester.pump();
      answers.last.complete(null);
      await tester.pumpAndSettle();
      expect(controller.isChanged, isFalse);
      await tester.enterText(entry('City'), 'Accra');
      await send(tester);
      await tester.enterText(entry('Name'), 'Alex');
      answers.last.complete({'city': 'Not a city.'});
      await tester.pumpAndSettle();
      await tester.enterText(entry('Name'), 'Sam');
      expect(controller.isChanged, isTrue, reason: 'The app does not have the city');
      await tester.enterText(entry('City'), '');
      expect(controller.isChanged, isFalse);
    });

    // The app keeps the text, and it can put the field in a row, or in the place of a different one with an animation.
    late StateSetter set;
    late String name;
    late bool isWide;
    Widget page({required bool moves, MonoFormSubmit? onSubmit}) => StatefulBuilder(
      key: ValueKey(moves),
      builder: (context, setState) {
        set = setState;
        final field = MonoTextField(
          key: ValueKey(isWide),
          label: 'Name',
          name: 'name',
          value: name,
          onChanged: (text) => setState(() => name = text),
        );
        return MonoForm(
          controller: controller,
          onSubmit: onSubmit ?? (_) => null,
          children: [
            if (moves)
              AnimatedSwitcher(duration: const Duration(seconds: 1), child: field)
            else if (isWide)
              Row(children: [Expanded(child: field)])
            else
              field,
          ],
        );
      },
    );

    for (final moves in [false, true]) {
      testWidgets('a change stays when the field goes to a different layout, with an animation: $moves', (
        tester,
      ) async {
        name = 'Sam';
        isWide = true;
        await show(tester, page(moves: moves));
        await tester.enterText(entry('Name'), 'Sam Rivera');
        await tester.pumpAndSettle();
        final log = <bool>[];
        void listen() => log.add(controller.isChanged);
        controller.addListener(listen);
        for (final value in [false, true]) {
          set(() => isWide = value);
          await tester.pumpAndSettle();
          expect((controller.values['name'], controller.isChanged), ('Sam Rivera', true));
        }
        expect(log, everyElement(isTrue), reason: 'The change does not go away for a moment');
        controller.removeListener(listen);
        // The form still knows the value from before the first change.
        await tester.enterText(entry('Name'), 'Sam');
        await tester.pumpAndSettle();
        expect(controller.isChanged, isFalse);
        for (final (end, text) in [(controller.submit, 'Alex'), (controller.reset, 'Alex Kim')]) {
          await tester.enterText(entry('Name'), text);
          await tester.pumpAndSettle();
          expect(controller.isChanged, isTrue);
          end();
          await tester.pumpAndSettle();
          set(() => isWide = !isWide);
          await tester.pumpAndSettle();
          expect(controller.isChanged, isFalse, reason: 'A send and a reset end the change');
        }
      });
    }

    testWidgets('a change during the send stays when the field goes to a different layout', (tester) async {
      name = 'Sam';
      isWide = true;
      await show(tester, page(moves: false, onSubmit: later));
      await tester.enterText(entry('Name'), 'Sam Rivera');
      controller.submit();
      await tester.pump();
      await tester.pump();
      expect(controller.isSending, isTrue);
      await tester.enterText(entry('Name'), 'Alex Kim');
      await tester.pump();
      set(() => isWide = false);
      await tester.pump();
      await tester.pump();
      answers.last.complete(null);
      await tester.pumpAndSettle();
      expect(controller.isChanged, isTrue, reason: 'The app does not have the new name');
      await tester.enterText(entry('Name'), 'Sam Rivera');
      await tester.pumpAndSettle();
      expect(controller.isChanged, isFalse);
    });

    testWidgets('a change does not go to the next form of the controller', (tester) async {
      name = 'Sam';
      isWide = true;
      await show(tester, page(moves: false));
      await tester.enterText(entry('Name'), 'Sam Rivera');
      await tester.pumpAndSettle();
      expect(controller.isChanged, isTrue);
      await show(tester, page(moves: true));
      expect(controller.isChanged, isFalse);
    });
  });

  for (final label in ['Name', 'City']) {
    testWidgets('form/draft: a mouse press on Save the draft shows no error of the field with the focus, $label', (
      tester,
    ) async {
      final moments = await show(
        tester,
        MonoForm(
          controller: controller,
          onSubmit: later,
          validator: (data) => {if (data['city'] == '') 'city': noValue},
          secondary: const [
            MonoButton.submit(
              action: 'draft',
              validate: false,
              variant: MonoButtonVariant.ghost,
              child: Text('Save the draft'),
            ),
          ],
          children: const [
            MonoTextField(label: 'Name', name: 'name', validator: need),
            MonoTextField(label: 'City', name: 'city'),
          ],
        ),
      );
      await tester.click(entry(label));
      await tester.pumpAndSettle();
      await tester.click(find.text('Save the draft'));
      await tester.pump(const Duration(milliseconds: 100));
      expect((answers.length, find.text(noValue).evaluate().length), (1, 0));
      answers.last.complete(null);
      await tester.pumpAndSettle();
      expect(find.text(noValue), findsNothing);
      expect(ends(moments), [MonoMoment.success]);
      // Without a send, the field shows its error.
      await tester.click(entry(label));
      await tester.click(entry(label == 'Name' ? 'City' : 'Name'));
      await tester.pumpAndSettle();
      expect(find.text(noValue), findsOneWidget);
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));
  }
}

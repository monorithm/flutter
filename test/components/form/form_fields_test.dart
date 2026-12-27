import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/accordion/accordion.dart';
import 'package:monorithm_ui/src/components/form/form.dart';
import 'package:monorithm_ui/src/components/radio_group/radio_group.dart';
import 'package:monorithm_ui/src/components/tabs/tabs.dart';
import 'package:monorithm_ui/src/components/text_field/text_field.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';

import '../../common/common_tests.dart';
import 'form_tester.dart';

/// The fields of a form in a closed section, in a tab, in a lazy list, and in an animation.
void main() {
  const name = MonoTextField(label: 'Name', name: 'name', initialValue: 'Sam');
  const tax = MonoTextField(label: 'Tax number', name: 'tax', validator: need);
  const time = MonoRadioGroup<String>(
    label: 'Each time',
    name: 'time',
    validator: _select,
    options: [
      MonoRadioGroupOption(value: 'week', label: 'Each week'),
      MonoRadioGroupOption(value: 'month', label: 'Each month'),
    ],
  );
  final sent = <Map<String, Object?>>[];
  setUp(sent.clear);

  MonoForm form(List<Widget> children, {MonoFormController? controller, bool? scrolls}) => MonoForm(
    controller: controller,
    scrolls: scrolls,
    onSubmit: (data) {
      sent.add(data.values);
      return null;
    },
    children: children,
  );

  group('a closed part:', () {
    MonoAccordion<String> sections({
      Set<String>? value,
      ValueChanged<Set<String>>? onChanged,
      Widget first = const Text('A text'),
      Widget more = tax,
    }) => MonoAccordion(
      value: value,
      initialValue: value == null ? {'first'} : const {},
      onChanged: onChanged,
      sections: [
        MonoAccordionSection(value: 'first', title: 'First', content: first),
        MonoAccordionSection(value: 'more', title: 'More', content: more),
        const MonoAccordionSection(value: 'plan', title: 'Plan', content: time),
      ],
    );
    MonoTabs<String> views({String? value, ValueChanged<String>? onChanged, Widget more = tax}) => MonoTabs(
      label: 'Account',
      value: value,
      onChanged: onChanged,
      tabs: [
        const MonoTab(value: 'first', label: 'First', panel: Text('A text')),
        MonoTab(value: 'more', label: 'More', panel: more),
        const MonoTab(
          value: 'off',
          label: 'Off',
          enabled: false,
          disabledReason: 'Only an owner sees it',
          panel: MonoTextField(label: 'Never', name: 'never', validator: need),
        ),
      ],
    );
    final field = find.widgetWithText(MonoTextField, 'Tax number');

    testWidgets('form/send form/summary-field: the summary opens a section that the user never opened', (tester) async {
      final open = <Set<String>>[];
      final moments = await show(tester, form([name, sections(onChanged: open.add)]));
      expect(entry('Tax number').hitTestable(), findsNothing);
      await tester.click(save());
      await tester.pumpAndSettle();
      expect(sent, isEmpty);
      expect(rows(tester), ['Correct 2 fields to continue', 'Tax number $noValue', 'Each time Select a time.']);
      expect(open, isEmpty);
      moments.clear();
      for (final (label, field, section) in [
        ('Tax number', field, 'more'),
        ('Each time', find.byType(MonoRadioGroup<String>), 'plan'),
      ]) {
        await tester.click(rowOf(label));
        await tester.pumpAndSettle();
        expect(hasFocus(field), isTrue, reason: label);
        expect(field.hitTestable(), findsOneWidget, reason: label);
        expect(open.last, {section});
      }
      expect(open, hasLength(2));
      expect(moments.map((it) => it.source).toSet(), isNot(contains('accordion')));
      await tester.click(find.text('Each week'));
      await tester.pumpAndSettle();
      await tester.click(rowOf('Tax number'));
      await tester.pumpAndSettle();
      await tester.enterText(entry('Tax number'), '12');
      await send(tester);
      expect(sent.single, {'name': 'Sam', 'tax': '12', 'time': 'week'});
    });

    testWidgets('form/send form/summary-field: the summary opens a tab that the user never opened', (tester) async {
      final open = <String>[];
      final moments = await show(tester, form([name, views(onChanged: open.add)]));
      expect(entry('Tax number').hitTestable(), findsNothing);
      expect(find.text('Never', skipOffstage: false), findsNothing, reason: 'The user cannot open this tab');
      await tester.click(save());
      await tester.pumpAndSettle();
      expect(sent, isEmpty);
      expect(rows(tester), ['Correct 1 field to continue', 'Tax number $noValue']);
      moments.clear();
      await tester.click(rowOf('Tax number'));
      await tester.pumpAndSettle();
      expect((hasFocus(field), field.hitTestable().evaluate().length), (true, 1));
      expect(open, ['more']);
      expect(moments.where((it) => it.moment == MonoMoment.select), isEmpty);
    });

    testWidgets('form/summary-field: a section in a tab, and the app keeps the open parts', (tester) async {
      var section = {'first'};
      var tab = 'first';
      await show(
        tester,
        StatefulBuilder(
          builder: (context, setState) => form([
            views(
              value: tab,
              onChanged: (value) => setState(() => tab = value),
              more: sections(value: section, onChanged: (value) => setState(() => section = value)),
            ),
          ]),
        ),
      );
      await tester.click(save());
      await tester.pumpAndSettle();
      await tester.click(rowOf('Tax number'));
      await tester.pumpAndSettle();
      expect(tab, 'more');
      expect(section, {'more'});
      expect((hasFocus(field), field.hitTestable().evaluate().length), (true, 1));
    });

    testWidgets('form/summary-field: on a phone, the field is in view when a long section above it closes', (
      tester,
    ) async {
      await show(
        tester,
        form([sections(first: const SizedBox(height: 900, child: Text('A text')))]),
        around: const Around(),
      );
      await tester.tap(save());
      await tester.pumpAndSettle();
      await tester.tap(rowOf('Tax number'));
      await tester.pumpAndSettle();
      expect((hasFocus(field), field.hitTestable().evaluate().length), (true, 1));
    });

    testWidgets('form/summary: the errors of a closed part have the sequence of the page', (tester) async {
      Widget page({required bool shows}) => form([
        views(
          more: Column(
            children: [
              const MonoTextField(label: 'First', name: 'first', validator: need),
              if (shows) const MonoTextField(key: ValueKey('middle'), label: 'Middle', name: 'middle', validator: need),
              const MonoTextField(key: ValueKey('last'), label: 'Last', name: 'last', validator: need),
            ],
          ),
        ),
        name,
      ]);
      await show(tester, page(shows: false));
      await show(tester, page(shows: true));
      await tester.click(save());
      await tester.pumpAndSettle();
      expect(rows(tester).skip(1), ['First $noValue', 'Middle $noValue', 'Last $noValue']);
    });

    testWidgets('form/focus-kept: when the summary goes away, the first field that shows gets the focus', (
      tester,
    ) async {
      final text = TextEditingController();
      addTearDown(text.dispose);
      await show(
        tester,
        form([
          MonoAccordion<String>(
            sections: [
              MonoAccordionSection(
                value: 'more',
                title: 'More',
                content: MonoTextField(label: 'Tax number', name: 'tax', validator: need, controller: text),
              ),
            ],
          ),
          name,
        ]),
      );
      await tester.click(save());
      await tester.pumpAndSettle();
      expect(onSummary(), isTrue);
      text.text = '12';
      await tester.pumpAndSettle();
      expect(summary(), findsNothing);
      expect(hasFocus(find.widgetWithText(MonoTextField, 'Name')), isTrue);
    });

    testWidgets('accordion/closed tabs/panel: the keys and a screen reader do not go to a closed field', (
      tester,
    ) async {
      await show(
        tester,
        form([
          sections(),
          views(
            more: const MonoTextField(label: 'Company', name: 'company'),
          ),
          name,
        ]),
      );
      expect(find.byType(MonoTextField, skipOffstage: false), findsNWidgets(3));
      final spoken = tester.spoken().join(' ');
      expect(spoken, contains('Name'));
      for (final label in ['Tax number', 'Each time', 'Company']) {
        expect(spoken, isNot(contains(label)));
      }
      final visited = <String>[];
      for (var i = 0; i < 7; i++) {
        await tester.tab();
        visited.add(
          [
            for (final label in ['Name', 'Tax number', 'Company'])
              if (hasFocus(find.widgetWithText(MonoTextField, label, skipOffstage: false))) label,
          ].join(),
        );
      }
      // Three headers, the selected tab with its panel, the name, and Save.
      expect(visited, ['', '', '', '', '', 'Name', '']);
    });

    // The user corrects a field in one part, and then goes to the next error from the summary.
    for (final kind in ['tab', 'section']) {
      for (final around in [const Around(), computer]) {
        testWidgets('form/summary-field: from a field in one $kind to a field in a different one, $around', (
          tester,
        ) async {
          const street = MonoTextField(label: 'Street', name: 'street', validator: need);
          const account = MonoTextField(label: 'Account', name: 'account', validator: need);
          await show(
            tester,
            form([
              if (kind == 'tab')
                const MonoTabs<int>(
                  label: 'Parts',
                  tabs: [
                    MonoTab(value: 1, label: 'Contact', panel: account),
                    MonoTab(value: 2, label: 'Delivery', panel: street),
                  ],
                )
              else
                const MonoAccordion<int>(
                  initialValue: {1},
                  sections: [
                    MonoAccordionSection(value: 1, title: 'Contact', content: account),
                    MonoAccordionSection(value: 2, title: 'Delivery', content: street),
                  ],
                ),
            ]),
            around: around,
          );
          await tester.tap(save());
          await tester.pumpAndSettle();
          await tester.tap(entry('Account'));
          await tester.enterText(entry('Account'), '123');
          await tester.pumpAndSettle();
          await tester.tap(rowOf('Street'));
          await tester.pumpAndSettle();
          expect(hasFocus(find.widgetWithText(MonoTextField, 'Street')), isTrue);
          // With no control in the focus, a closed part must not take it back.
          primaryFocus!.unfocus();
          await tester.pumpAndSettle();
          expect(FocusManager.instance.primaryFocus, isA<FocusScopeNode>());
        });
      }
    }

    testWidgets('form/send: a tab that becomes disabled before the user opens it is not in the form', (tester) async {
      Widget page({required bool enabled}) => form([
        name,
        MonoTabs<String>(
          label: 'Account',
          tabs: [
            const MonoTab(value: 'first', label: 'First', panel: Text('A text')),
            MonoTab(value: 'more', label: 'More', enabled: enabled, panel: tax),
          ],
        ),
      ]);
      await show(tester, page(enabled: true));
      await show(tester, page(enabled: false));
      await send(tester);
      expect(sent.single, {'name': 'Sam'});
    });

    testWidgets('with no form around it, a part gets its content when the user opens it', (tester) async {
      await show(tester, Column(children: [sections(), views()]));
      expect(find.byType(MonoTextField, skipOffstage: false), findsNothing);
    });
  });

  group('a lazy list:', () {
    MonoTextField line(int i, {bool isRequired = false}) =>
        MonoTextField(label: 'Field $i', name: 'f$i', validator: isRequired ? need : null);
    Future<void> scroll(WidgetTester tester, double distance) async {
      await tester.drag(find.byType(ListView), Offset(0, distance));
      await tester.pumpAndSettle();
    }

    testWidgets('form/send form/summary-field: a field that scrolls away stays in the form', (tester) async {
      final controller = MonoFormController();
      addTearDown(controller.dispose);
      await show(
        tester,
        form(controller: controller, [
          SizedBox(
            height: 400,
            child: ListView.builder(itemCount: 60, itemBuilder: (_, i) => line(i, isRequired: i == 1)),
          ),
          const MonoTextField(label: 'Note', name: 'note'),
        ]),
      );
      await tester.enterText(entry('Field 0'), 'Sam');
      // The focus goes out of the list.
      await tester.showKeyboard(entry('Note'));
      await scroll(tester, -2500);
      expect(find.text('Sam'), findsNothing);
      expect((controller.values['f0'], controller.values['f1'], controller.isChanged), ('Sam', '', true));
      expect(controller.values, isNot(contains('f59')), reason: 'The list did not build it');
      await tester.click(save());
      await tester.pumpAndSettle();
      expect(rows(tester), ['Correct 1 field to continue', 'Field 1 $noValue']);
      await tester.click(rowOf('Field 1'));
      await tester.pumpAndSettle();
      expect(hasFocus(find.widgetWithText(MonoTextField, 'Field 1')), isTrue);
      expect(entry('Field 1').hitTestable(), findsOneWidget);
      await tester.enterText(entry('Field 1'), 'Alex');
      await send(tester);
      expect((sent.single['f0'], sent.single['f1']), ('Sam', 'Alex'));
    });

    testWidgets('form/send: a form that is a row of a page keeps the change of the user', (tester) async {
      await show(
        tester,
        ListView(
          children: [
            form([line(0), line(1)], scrolls: false),
            for (var i = 0; i < 40; i++) SizedBox(height: 100, child: Text('Comment $i')),
          ],
        ),
        around: const Around(),
      );
      await scroll(tester, -3000);
      expect(find.byType(MonoForm, skipOffstage: false), findsNothing, reason: 'There is nothing to keep');
      await scroll(tester, 3500);
      await tester.enterText(entry('Field 1'), 'Sam');
      primaryFocus!.unfocus();
      await tester.pumpAndSettle();
      await scroll(tester, -3000);
      await scroll(tester, 3500);
      expect(textOf(tester, 'Field 1'), 'Sam');
    });

    for (final (window, size) in [('a phone', Windows.phone), ('a tablet', Windows.tablet)]) {
      testWidgets('form/send: on $window, a form in a page that the user swipes away keeps the change', (tester) async {
        final pages = PageController();
        addTearDown(pages.dispose);
        await show(
          tester,
          PageView(
            controller: pages,
            children: [
              for (var i = 0; i < 3; i++) form([line(i)]),
            ],
          ),
          around: Around(size: size),
        );
        await tester.enterText(entry('Field 0'), 'Sam');
        final place = tester.getRect(save());
        pages.jumpToPage(2);
        await tester.pumpAndSettle();
        await tester.showKeyboard(entry('Field 2'));
        tester.view.viewInsets = const FakeViewPadding(bottom: 336);
        await tester.pumpAndSettle();
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pumpAndSettle();
        pages.jumpToPage(0);
        await tester.pumpAndSettle();
        expect((textOf(tester, 'Field 0'), tester.getRect(save())), ('Sam', place));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('two fields with the same name:', () {
    MonoTextField contact(String label) =>
        MonoTextField(key: ValueKey(label), label: label, name: 'contact', validator: need);

    testWidgets('form/send: only the new field counts while it takes the place of the old one', (tester) async {
      Widget page(String label) =>
          form([AnimatedSwitcher(duration: const Duration(milliseconds: 300), child: contact(label))]);
      await show(tester, page('Email'));
      await tester.enterText(entry('Email'), 'sam@example.com');
      await show(tester, page('Phone'), settle: false);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(MonoTextField), findsNWidgets(2));
      await tester.click(save());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(sent, isEmpty);
      expect(rows(tester), ['Correct 1 field to continue', 'Phone $noValue']);
      // The first field comes back during the animation.
      await tester.enterText(entry('Phone'), '024');
      await show(tester, page('Email'), settle: false);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.enterText(entry('Email'), 'alex@example.com');
      await tester.pump(const Duration(milliseconds: 50));
      await send(tester);
      expect(sent.single, {'contact': 'alex@example.com'});
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('form/send: a page reads the values in the build in which one field takes the place of the other', (
      tester,
    ) async {
      final controller = MonoFormController();
      addTearDown(controller.dispose);
      final read = <Object?>[];
      Widget page(String label) => form(controller: controller, [
        contact(label),
        Builder(
          builder: (context) {
            read.add(controller.values);
            return const SizedBox();
          },
        ),
      ]);
      await show(tester, page('Email'));
      await tester.enterText(entry('Email'), 'sam@example.com');
      read.clear();
      await show(tester, page('Phone'));
      expect(tester.takeException(), isNull);
      expect(read, everyElement({'contact': ''}));
      expect(read, isNotEmpty);
    });

    testWidgets('form/send: a clear error, and the next send operates', (tester) async {
      await show(tester, form([contact('Email'), contact('Phone')]));
      for (final label in ['Email', 'Phone']) {
        await tester.enterText(entry(label), '1');
      }
      await send(tester);
      expect(tester.takeException().toString(), contains('Two fields of the form have the name "contact"'));
      expect(sent, isEmpty);
      await show(tester, form([contact('Email')]));
      await send(tester);
      expect(sent.single, {'contact': '1'});
    });
  });
}

String? _select(String? value) => value == null ? 'Select a time.' : null;

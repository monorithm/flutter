import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';

import 'address_samples.dart';

Finder _suggestion(String text) => find.widgetWithText(FocusRing, text);
const _arabic = '\u0627\u0644\u0645\u064a\u0646\u0627\u0621';

void main() {
  MonoAddressFieldFormat slow(Completer<MonoAddressFieldTexts?> answer) => germany(fill: (_) => answer.future);
  AddressAppState app(WidgetTester tester) => tester.state<AddressAppState>(find.byType(AddressApp));

  for (final (name, next) in [
    ('of the same country', const MonoAddressFieldValue(country: 'DE', values: {'name': 'Alex Kim'})),
    ('of a different country', const MonoAddressFieldValue(country: 'GH', values: {'name': 'Alex Kim'})),
  ]) {
    testWidgets('address-field/fill: a late answer changes nothing in a different address of the app $name', (
      tester,
    ) async {
      final answer = Completer<MonoAddressFieldTexts?>();
      await tester.pumpMono(
        AddressApp(
          start: const MonoAddressFieldValue(country: 'DE'),
          formats: [ghana, slow(answer)],
        ),
        around: tall,
      );
      await tester.typeIn('Postal code', '10115');
      await tester.leave();
      app(tester).give(next);
      await tester.pumpAndSettle();
      answer.complete({'city': 'Berlin'});
      await tester.pumpAndSettle();
      expect(app(tester).value.values, next.values);
    });
  }

  testWidgets('address-field/keep: a name that the user removed does not come back', (tester) async {
    MonoAddressFieldValue clean(MonoAddressFieldValue value) => MonoAddressFieldValue(
      country: value.country,
      location: value.location,
      values: {
        for (final MapEntry(:key, :value) in value.values.entries)
          if (value.isNotEmpty) key: value,
      },
    );
    await tester.pumpMono(
      AddressApp(
        start: const MonoAddressFieldValue(country: 'DE', values: {'name': 'Sam Rivera'}),
        correct: clean,
      ),
      around: tall,
    );
    await tester.select('Country or region', 'Ghana');
    await tester.typeIn('Contact name', '');
    await tester.select('Country or region', 'Germany');
    expect(textIn(tester, 'Full name'), '');
  });

  testWidgets('address-field/summary: a phone number that went away with its country is not an error', (tester) async {
    final controller = MonoAddressFieldController();
    await tester.pumpMono(
      AddressApp(
        start: MonoAddressFieldValue(country: 'DE', values: {...berlin.values, 'phone': ''}),
        formats: [germany(isPhoneOptional: true), egypt],
        controller: controller,
      ),
      around: tall,
    );
    expect(controller.isComplete, isTrue);
    await tester.typeIn('Phone', '030');
    expect(controller.isComplete, isFalse);
    await tester.select('Country or region', 'Egypt');
    await tester.select('Country or region', 'Germany');
    expect((textIn(tester, 'Phone'), controller.isComplete), ('', true));
  });

  testWidgets('address-field/autofill: with a country in the same autofill, each part stays in each sequence', (
    tester,
  ) async {
    final results = <String>[];
    for (final isCountryFirst in [true, false]) {
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(
        const AddressApp(start: MonoAddressFieldValue(country: 'GH')),
        around: tall,
      );
      final group = tester.state<AutofillGroupState>(find.byType(AutofillGroup));
      AutofillClient of(String hint) => group.autofillClients.firstWhere(
        (one) => one.textInputConfiguration.autofillConfiguration.autofillHints.contains(hint),
      );
      final country = of(AutofillHints.countryName);
      final city = of(AutofillHints.addressCity);
      void fill(AutofillClient client, String text) => client.autofill(TextEditingValue(text: text));
      if (isCountryFirst) fill(country, 'Germany');
      fill(city, 'Berlin');
      if (!isCountryFirst) fill(country, 'Germany');
      await tester.pumpAndSettle();
      results.add('${app(tester).value.country} ${app(tester).value.textOf('city')}');
    }
    expect(results, ['DE Berlin', 'DE Berlin']);
  });

  testWidgets('address-field/autofill: with autofill false, the system does not fill the texts', (tester) async {
    await tester.pumpMono(
      MonoAddressField(label: 'A', formats: [germany()], autofill: false),
      around: tall,
    );
    await tester.showKeyboard(input('City'));
    final group = tester.state<AutofillGroupState>(find.byType(AutofillGroup));
    expect([
      for (final one in group.autofillClients) one.textInputConfiguration.autofillConfiguration.enabled,
    ], everyElement(isFalse));
  });

  testWidgets('address-field/phone: an empty number has the country of the new address of the app', (tester) async {
    await tester.pumpMono(
      const AddressApp(start: MonoAddressFieldValue(country: 'GH')),
      around: tall,
    );
    app(tester).give(const MonoAddressFieldValue(country: 'DE', values: {'name': 'Alex Kim'}));
    await tester.pumpAndSettle();
    expect(find.text('DE +49', findRichText: true), findsOneWidget);
  });

  testWidgets('address-field/error-timing: a number that is not complete does not get the error of an empty part', (
    tester,
  ) async {
    await tester.pumpMono(
      MonoForm(
        onSubmit: (_) => null,
        children: [
          MonoAddressField(
            label: 'A',
            name: 'a',
            formats: [germany()],
            initialValue: MonoAddressFieldValue(country: 'DE', values: {...berlin.values, 'phone': ''}),
          ),
        ],
      ),
      around: tall,
    );
    await tester.typeIn('Phone', '030');
    MonoForm.of(tester.element(input('Phone'))).submit();
    await tester.pumpAndSettle();
    expect(find.textContaining('Type a value.', findRichText: true), findsNothing);
  });

  testWidgets('a controller goes to a field with a different key', (tester) async {
    final controller = MonoAddressFieldController();
    for (final id in [1, 2]) {
      await tester.pumpMono(
        MonoAddressField(key: ValueKey(id), label: 'A', formats: [germany()], controller: controller),
        around: tall,
      );
      expect(tester.takeException(), isNull);
    }
    expect(controller.check(), isFalse);
    await tester.pumpAndSettle();
  });

  test('address-field/privacy: the text of a line for a log has no address', () {
    const line = MonoAddressFieldLine('12 Long Street', textDirection: TextDirection.ltr);
    expect('$line', isNot(contains('Long Street')));
  });

  testWidgets('address-field/lines: an empty part leaves no sign before a sign of the next part', (tester) async {
    final results = <String>[];
    await tester.pumpMono(
      Builder(
        builder: (context) {
          for (final line in [
            '{line1}, Flat {line2}',
            '{city} - \u3012{line2}',
            '{line1} (Flat {line2}, {city})',
            '{line2} {city} CEDEX',
          ]) {
            final format = MonoAddressFieldFormat(country: 'US', parts: const [], lines: [line]);
            results.addAll(format.linesOf(context, const {'line2': '3'}).map((line) => line.text));
          }
          return const SizedBox();
        },
      ),
    );
    expect(results, ['Flat 3', '\u30123', '(Flat 3)', '3 CEDEX']);
  });

  testWidgets('address-field/language: an area has the language of its text', (tester) async {
    final format = MonoAddressFieldFormat(
      country: 'EG',
      locale: const Locale('ar'),
      parts: [
        MonoAddressFieldPart(part: 'region', label: 'Region', options: (_) => optionsOf([_arabic])),
      ],
      lines: const [],
    );
    await tester.pumpMono(
      MonoAddressField(
        label: 'A',
        formats: [format],
        location: MonoAddressFieldLocationSpec(label: 'Place', areas: (_) => optionsOf([_arabic])),
      ),
      around: tall,
    );
    final text = tester.widget<RichText>(find.text(_arabic, findRichText: true).last);
    expect((text.text.style?.locale ?? text.locale)?.languageCode, 'ar');
  });

  testWidgets('address-field/keep: a number that is not complete does not stay in a different address of the app', (
    tester,
  ) async {
    await tester.pumpMono(
      const AddressApp(start: MonoAddressFieldValue(country: 'DE')),
      around: tall,
    );
    await tester.typeIn('Phone', '030');
    await tester.leave();
    app(tester).give(const MonoAddressFieldValue(country: 'DE', values: {'name': 'Alex Kim'}));
    await tester.pumpAndSettle();
    expect((textIn(tester, 'Full name'), textIn(tester, 'Phone')), ('Alex Kim', ''));
  });

  testWidgets('address-field/country: a draft has the saved address of a country with no format', (tester) async {
    final form = MonoFormController();
    await tester.pumpMono(
      MonoForm(
        controller: form,
        onSubmit: (_) => null,
        children: [
          MonoAddressField(
            label: 'A',
            name: 'a',
            formats: [germany()],
            initialValue: const MonoAddressFieldValue(country: 'FR', values: {'city': 'Paris'}),
          ),
        ],
      ),
      around: tall,
    );
    expect(form.values, {'a.country': 'FR', 'a.city': 'Paris'});
    await tester.pumpWidget(const SizedBox());
    form.dispose();
  });

  testWidgets('address-field/refused: a late refusal after 30 seconds gives no second error moment', (tester) async {
    final answer = Completer<MonoAddressFieldPin>();
    final moments = await tester.pumpMono(
      MonoAddressField(
        label: 'A',
        formats: [germany()],
        location: MonoAddressFieldLocationSpec(label: 'Place', locate: () => answer.future),
      ),
      around: tall,
    );
    await tester.tap(find.text('Use the current location'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    answer.completeError(const MonoAddressFieldLocationException(MonoAddressFieldLocationProblem.notAvailable));
    await tester.pumpAndSettle();
    expect(moments.where((one) => one.moment == MonoMoment.error), hasLength(1));
  });

  for (final textSize in [1.0, 2.0]) {
    testWidgets('address-field/free-text: the suggestions show above the keyboard, text $textSize', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final child = SingleChildScrollView(
        controller: scroll,
        child: const Column(
          children: [
            SizedBox(height: 700),
            AddressApp(
              start: MonoAddressFieldValue(country: 'GH', values: {'region': 'South'}),
            ),
            SizedBox(height: 700),
          ],
        ),
      );
      await tester.pumpMono(child, alignment: null, around: Around(textSize: textSize));
      scroll.jumpTo(scroll.offset + tester.getRect(input('City or town')).top - 650);
      await tester.pumpAndSettle();
      await tester.tap(input('City or town'));
      await tester.pump();
      for (final keyboard in [100.0, 200.0, 300.0]) {
        await tester.pumpMono(
          child,
          alignment: null,
          around: Around(textSize: textSize, keyboard: keyboard),
        );
      }
      await tester.pumpAndSettle();
      final list = tester.getRect(_suggestion('Tema'));
      expect(list.bottom, lessThanOrEqualTo(844 - 300));
    });
  }

  testWidgets('address-field/fill: a postal code from the autofill of the system starts the search', (tester) async {
    final asked = <String>[];
    final own = germany(
      fill: (text) async {
        asked.add(text);
        return {'city': 'Berlin'};
      },
    );
    await tester.pumpMono(
      AddressApp(
        start: const MonoAddressFieldValue(country: 'DE'),
        formats: [own],
      ),
      around: tall,
    );
    await tester.showKeyboard(input('Full name'));
    tester
        .state<AutofillGroupState>(find.byType(AutofillGroup))
        .autofillClients
        .firstWhere(
          (one) => one.textInputConfiguration.autofillConfiguration.autofillHints.contains(AutofillHints.postalCode),
        )
        .autofill(const TextEditingValue(text: '10115'));
    await tester.pumpAndSettle();
    await tester.leave();
    expect(
      [textIn(tester, 'Postal code'), asked, textIn(tester, 'City')],
      [
        '10115',
        ['10115'],
        'Berlin',
      ],
    );
  });

  for (final (from, to) in [('Contact name', 'Phone'), ('Phone', 'City or town')]) {
    testWidgets('address-field/autofill: the key Next goes from $from to the text of $to', (tester) async {
      await tester.pumpMono(
        MonoAddressField(label: 'A', formats: [ghana]),
        around: tall,
      );
      await tester.tap(input(from));
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(input(to)).focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    });
  }

  testWidgets('address-field/phone: a number of a different country, and two addresses do not mix', (tester) async {
    final sent = <Map<String, Object?>>[];
    await tester.pumpMono(
      MonoForm(
        onSubmit: (data) {
          sent.add(data.values);
          return null;
        },
        children: [
          for (final name in ['shipping', 'billing'])
            MonoAddressField(label: name, name: name, formats: [germany(), ghana], initialValue: berlin),
        ],
      ),
      around: tall,
    );
    await tester.typeIn('Phone', '+233 23 123 4567');
    await tester.leave();
    MonoForm.of(tester.element(input('Phone'))).submit();
    await tester.pumpAndSettle();
    expect(
      [sent.single['shipping.phone'], sent.single['billing.phone'], sent.single.length],
      ['+233231234567', '+4930123456', 14],
    );
  });

  testWidgets('an address operates in a Row with no width', (tester) async {
    await tester.pumpMono(
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MonoAddressField(label: 'A', formats: [germany()]),
        ],
      ),
      around: wide,
    );
    expect(tester.takeException(), isNull);
  });

  AutofillClient clientOf(WidgetTester tester, String hint) => tester
      .state<AutofillGroupState>(find.byType(AutofillGroup))
      .autofillClients
      .firstWhere((one) => one.textInputConfiguration.autofillConfiguration.autofillHints.contains(hint));

  testWidgets('address-field/fill: the answer keeps the texts that came in the same autofill', (tester) async {
    final answer = Completer<MonoAddressFieldTexts?>();
    await tester.pumpMono(
      AddressApp(
        start: const MonoAddressFieldValue(country: 'DE'),
        formats: [slow(answer)],
      ),
      around: tall,
    );
    clientOf(tester, AutofillHints.postalCode).autofill(const TextEditingValue(text: '10115'));
    clientOf(tester, AutofillHints.addressCity).autofill(const TextEditingValue(text: 'Berlin Mitte'));
    await tester.pumpAndSettle();
    answer.complete({'city': 'Berlin', 'line1': 'Long Street'});
    await tester.pumpAndSettle();
    expect([textIn(tester, 'City'), textIn(tester, 'Street')], ['Berlin Mitte', 'Long Street']);
  });

  testWidgets(
    'address-field/fill: in a different address of the app, the end of an edit with no change starts no search',
    (tester) async {
      final asked = <String>[];
      final own = germany(
        fill: (text) async {
          asked.add(text);
          return const {};
        },
      );
      await tester.pumpMono(
        AddressApp(
          start: const MonoAddressFieldValue(country: 'DE'),
          formats: [own],
        ),
        around: tall,
      );
      await tester.showKeyboard(input('Postal code'));
      app(tester).give(berlin);
      await tester.pumpAndSettle();
      await tester.leave();
      expect(asked, isEmpty);
    },
  );

  testWidgets('address-field/keep: an autofill with a new country changes nothing in the address of the old country', (
    tester,
  ) async {
    await tester.pumpMono(
      const AddressApp(
        start: MonoAddressFieldValue(country: 'GH', values: {'region': 'South', 'city': 'Accra'}),
      ),
      around: tall,
    );
    clientOf(tester, AutofillHints.addressCity).autofill(const TextEditingValue(text: 'Berlin'));
    clientOf(tester, AutofillHints.countryName).autofill(const TextEditingValue(text: 'Germany'));
    await tester.pumpAndSettle();
    expect(app(tester).value, const MonoAddressFieldValue(country: 'DE', values: {'city': 'Berlin'}));
    await tester.select('Country or region', 'Ghana');
    expect(app(tester).value, const MonoAddressFieldValue(country: 'GH', values: {'region': 'South', 'city': 'Accra'}));
  });

  testWidgets('address-field/focus-stays: the focus stays in the phone number when the app gives a different address', (
    tester,
  ) async {
    await tester.pumpMono(const AddressApp(start: berlin), around: tall);
    await tester.showKeyboard(input('Phone'));
    app(tester).give(const MonoAddressFieldValue(country: 'GH', values: {'name': 'Alex Kim'}));
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(input('Phone')).focusNode.hasPrimaryFocus, isTrue);
    expect(find.text('GH +233', findRichText: true), findsOneWidget);
  });

  testWidgets('address-field/country: the texts of a saved address go out of the form with a new country', (
    tester,
  ) async {
    final form = MonoFormController();
    addTearDown(form.dispose);
    await tester.pumpMono(
      MonoForm(
        controller: form,
        onSubmit: (_) => null,
        children: [
          MonoAddressField(
            label: 'A',
            name: 'a',
            formats: [egypt],
            initialValue: const MonoAddressFieldValue(country: 'FR', values: {'name': 'Sam Rivera', 'county': 'Seine'}),
          ),
        ],
      ),
      around: tall,
    );
    expect(form.values, {'a.country': 'FR', 'a.name': 'Sam Rivera', 'a.county': 'Seine'});
    await tester.select('Country or region', 'Egypt');
    expect(form.values, {'a.country': 'EG', 'a.name': 'Sam Rivera', 'a.city': '', 'a.postalCode': ''});
  });

  testWidgets('address-field/refused: a late refusal tells its exact cause in the text', (tester) async {
    final answer = Completer<MonoAddressFieldPin>();
    final moments = await tester.pumpMono(
      MonoAddressField(
        label: 'A',
        formats: [germany()],
        location: MonoAddressFieldLocationSpec(label: 'Place', locate: () => answer.future),
      ),
      around: tall,
    );
    await tester.tap(find.text('Use the current location'));
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    answer.completeError(const MonoAddressFieldLocationException(MonoAddressFieldLocationProblem.refused));
    await tester.pumpAndSettle();
    expect(find.textContaining('No permission for the location.'), findsOneWidget);
    expect(moments.where((one) => one.moment == MonoMoment.error), hasLength(1));
  });

  testWidgets('address-field/free-text: new suggestions also show above the open keyboard', (tester) async {
    const around = Around(keyboard: 300);
    var names = const <String>[];
    Widget page() => SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 420),
          MonoAddressField(
            label: 'A',
            formats: [
              MonoAddressFieldFormat(
                country: 'GH',
                parts: [
                  const MonoAddressFieldPart(part: 'name', label: 'Name'),
                  MonoAddressFieldPart(part: 'city', label: 'City', suggestions: (_) => names),
                ],
                lines: const [],
              ),
            ],
          ),
          const SizedBox(height: 700),
        ],
      ),
    );
    await tester.pumpMono(page(), alignment: null, around: around);
    await tester.showKeyboard(input('City'));
    await tester.pumpAndSettle();
    names = const ['Accra', 'Tema'];
    await tester.pumpMono(page(), alignment: null, around: around);
    await tester.pumpAndSettle();
    expect(tester.getRect(_suggestion('Tema')).bottom, lessThanOrEqualTo(844 - 300));
  });

  testWidgets('address-field/free-text: the error of the part before keeps the suggestions above the keyboard', (
    tester,
  ) async {
    Widget page() => SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 420),
          MonoAddressField(
            label: 'A',
            formats: [
              MonoAddressFieldFormat(
                country: 'GH',
                parts: [
                  const MonoAddressFieldPart(part: 'name', label: 'Name'),
                  MonoAddressFieldPart(part: 'city', label: 'City', suggestions: (_) => const ['Accra', 'Tema']),
                ],
                lines: const [],
              ),
            ],
          ),
          const SizedBox(height: 700),
        ],
      ),
    );
    const around = Around(keyboard: 300);
    await tester.pumpMono(page(), alignment: null, around: around);
    await tester.showKeyboard(input('Name'));
    await tester.pumpAndSettle();
    await tester.tap(input('City'));
    await tester.pumpAndSettle();
    expect(find.text('Type a value.'), findsOneWidget);
    double bottom() => tester.getRect(_suggestion('Tema')).bottom;
    expect(bottom(), lessThanOrEqualTo(844 - 300));
    // The user looks at a different part of the page, and the app builds the page again.
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -120));
    await tester.pumpAndSettle();
    final place = bottom();
    await tester.pumpMono(page(), alignment: null, around: around);
    await tester.pumpAndSettle();
    expect(bottom(), place);
  });

  testWidgets('two address fields cannot have the same controller', (tester) async {
    final controller = MonoAddressFieldController();
    await tester.pumpMono(
      Column(
        children: [
          for (final label in ['A', 'B']) MonoAddressField(label: label, formats: [germany()], controller: controller),
        ],
      ),
      around: tall,
    );
    expect(tester.takeException(), isAssertionError);
  });

  testWidgets('address-field/keep: the form still has the change after a different country and back', (tester) async {
    final form = MonoFormController();
    addTearDown(form.dispose);
    await tester.pumpMono(
      MonoForm(
        controller: form,
        onSubmit: (_) => null,
        children: [
          MonoAddressField(
            label: 'Delivery',
            name: 'delivery',
            formats: [germany(), ghana],
            initialValue: const MonoAddressFieldValue(country: 'DE'),
          ),
        ],
      ),
      around: tall,
    );
    await tester.typeIn('City', 'Berlin');
    await tester.pumpAndSettle();
    expect(form.isChanged, isTrue);
    for (final country in ['Ghana', 'Germany']) {
      await tester.select('Country or region', country);
      expect(form.isChanged, isTrue);
    }
    expect(form.values['delivery.city'], 'Berlin');
    await tester.typeIn('City', '');
    await tester.pumpAndSettle();
    expect(form.isChanged, isFalse);
  });

  testWidgets('address-field/form: in a lazy list with no form, an address with no change goes away after a scroll', (
    tester,
  ) async {
    await tester.pumpMono(
      ListView.builder(
        itemCount: 40,
        itemBuilder: (context, index) => MonoAddressField(label: 'Address $index', formats: [ghana]),
      ),
      alignment: null,
    );
    final all = find.byType(MonoAddressField, skipOffstage: false);
    final atStart = all.evaluate().length;
    for (var i = 0; i < 6; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();
    }
    expect(all.evaluate().length, lessThanOrEqualTo(atStart + 2));
  });

  testWidgets('address-field/form: in a lazy list with no form, an address with a change stays after a scroll', (
    tester,
  ) async {
    await tester.pumpMono(
      ListView.builder(
        itemCount: 40,
        itemBuilder: (context, index) => index == 0
            ? MonoAddressField(label: 'Delivery', formats: [germany()])
            : SizedBox(height: 400, child: Text('$index')),
      ),
      around: tall,
      alignment: null,
    );
    await tester.typeIn('City', 'Berlin');
    primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    for (final distance in [-6000.0, 6000.0]) {
      await tester.drag(find.byType(ListView), Offset(0, distance));
      await tester.pumpAndSettle();
    }
    expect(find.text('Berlin'), findsOneWidget);
  });
}

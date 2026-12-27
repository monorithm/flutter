import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/components/form/form_summary.dart';

import 'address_samples.dart';

// n/a address-field/tv: a TV does not show the field. The documentation of the class tells it.
// n/a address-field/car: a car does not show the field. The documentation of the class tells it.
// n/a address-field/watch: a watch does not show the field. The documentation of the class tells it.
// n/a address-field/forced-colors: Flutter has no forced colors on Android and iOS.

const _long = 'A text that is much longer than the space, as a translation can have it';

MonoAddressField _field({
  Key? key,
  List<MonoAddressFieldFormat>? own,
  MonoAddressFieldValue? initialValue,
  ValueChanged<MonoAddressFieldValue>? onChanged,
  ValueChanged<bool>? onCompleteChanged,
  MonoAddressFieldController? controller,
  MonoAddressFieldLocationSpec? location,
  Locale? locale,
  Map<String, String> errors = const {},
  bool autofill = true,
  bool enabled = true,
  String? disabledReason,
  String? name,
  bool autofocus = false,
  ValueChanged<bool>? onFocusChange,
}) => MonoAddressField(
  key: key,
  label: 'Delivery address',
  formats: own ?? formats,
  initialValue: initialValue,
  onChanged: onChanged,
  onCompleteChanged: onCompleteChanged,
  controller: controller,
  location: location,
  locale: locale,
  errors: errors,
  autofill: autofill,
  enabled: enabled,
  disabledReason: disabledReason,
  name: name,
  autofocus: autofocus,
  onFocusChange: onFocusChange,
);

Finder _suggestion(String text) => find.widgetWithText(FocusRing, text);
final Finder _alert = find.byType(MonoAlert);
final Finder _country = find.byKey(const ValueKey('country')).first;

void main() {
  sizeTests('address-field', {
    'with an error in each part': (_) => _field(
      errors: {
        for (final part in ['country', 'name', 'phone', 'region', 'city', 'address', 'location']) part: _long,
      },
      initialValue: const MonoAddressFieldValue(country: 'GH', values: {'region': 'South'}),
      location: MonoAddressFieldLocationSpec(
        label: _long,
        pin: true,
        pinHelp: _long,
        areas: (values) => optionsOf([_long]),
      ),
    ),
    'with a pin, disabled': (_) => _field(
      enabled: false,
      disabledReason: _long,
      initialValue: berlin,
      location: MonoAddressFieldLocationSpec(label: _long, pinHelp: _long, locate: () async => throw 0),
    ),
  });

  const south = MonoAddressFieldValue(country: 'GH', values: {'region': 'South'});
  targetTests('address-field', {'with suggestions': (_) => _field(initialValue: south)});
  contrastTests('address-field', {
    'with suggestions': (_) => _field(initialValue: south),
    'disabled': (_) => _field(initialValue: south, enabled: false, disabledReason: 'The invoice has this address.'),
  });

  group('autofocus:', () {
    // A list with more than 12 countries is a combobox. A shorter one is a select.
    final many = [
      for (final country in ['GH', 'DE', 'FR', 'IT', 'ES', 'PT', 'NL', 'BE', 'AT', 'CH', 'PL', 'CZ', 'DK'])
        MonoAddressFieldFormat(country: country, parts: formats.first.parts, lines: formats.first.lines),
    ];
    bool isInCountry(WidgetTester tester) {
      final focus = primaryFocus!.context!;
      return tester.any(find.ancestor(of: find.byElementPredicate((it) => it == focus), matching: _country));
    }

    for (final (name, around) in [
      ('phone', const Around(size: Windows.phone)),
      ('computer', const Around(size: Windows.desktop, density: MonoDensity.pointer)),
    ]) {
      for (final (kind, own) in [('short', formats), ('long', many)]) {
        testWidgets('on a $name, the country has the focus at the start, and its $kind list stays closed', (
          tester,
        ) async {
          final changes = <bool>[];
          await tester.pumpMono(
            _field(own: own, onFocusChange: changes.add),
            around: around,
          );
          expect(isInCountry(tester), isFalse);
          expect(changes, isEmpty);

          await tester.pumpMono(
            _field(key: const ValueKey('autofocus'), own: own, autofocus: true, onFocusChange: changes.add),
            around: around,
          );
          expect(isInCountry(tester), isTrue);
          expect(changes, [true]);
          expect(find.text('Germany'), findsNothing);
          if (name == 'phone') expect(tester.testTextInput.isVisible, isFalse);
        });
      }
    }

    testWidgets('a later list of countries does not take the focus back', (tester) async {
      Future<void> show(List<MonoAddressFieldFormat> own) =>
          tester.pumpMono(_field(own: own, autofocus: true), around: tall);
      await show(formats);
      expect(isInCountry(tester), isTrue);
      primaryFocus!.unfocus();
      await tester.pumpAndSettle();
      await show(many);
      expect(tester.any(find.descendant(of: _country, matching: find.byType(MonoCombobox<String>))), isTrue);
      expect(isInCountry(tester), isFalse);
    });
  });

  group('address-field/country', () {
    testWidgets(
      'address-field/country, address-field/labels: the country sets the parts, the labels, and the sequence',
      (tester) async {
        final changes = <MonoAddressFieldValue>[];
        await tester.pumpMono(
          _field(locale: const Locale('en', 'DE'), onChanged: changes.add),
          around: tall,
        );
        expect(labels(tester), [
          'Country or region',
          'Full name',
          'Street',
          'Address line 2',
          'Postal code',
          'City',
          'Phone',
        ]);
        await tester.select('Country or region', 'Ghana');
        expect(labels(tester), [
          'Country or region',
          'Contact name',
          'Phone',
          'Region',
          'City or town',
          'Address',
          'Instructions',
        ]);
        expect(find.text('The region sets the cities.'), findsOneWidget);
        expect(changes, const [MonoAddressFieldValue(country: 'GH')]);
      },
    );

    testWidgets('address-field/country: the default is the region of the locale, else the first country', (
      tester,
    ) async {
      Future<String?> country(Locale locale) async {
        await tester.pumpMono(
          _field(key: ValueKey(locale), locale: locale),
          around: tall,
        );
        return choiceIn(tester, 'Country or region');
      }

      expect([await country(const Locale('ar', 'EG')), await country(const Locale('fr', 'FR'))], ['EG', 'GH']);
    });

    testWidgets('address-field/country: a saved address of a country with no format shows no country', (tester) async {
      final changes = <MonoAddressFieldValue>[];
      const saved = MonoAddressFieldValue(country: 'FR', values: {'name': 'Sam Rivera', 'city': 'Paris'});
      final controller = MonoAddressFieldController();
      await tester.pumpMono(
        _field(initialValue: saved, onChanged: changes.add, controller: controller),
        around: tall,
      );
      expect(
        [labels(tester), choiceIn(tester, 'Country or region'), changes, controller.isComplete],
        [
          ['Country or region'],
          null,
          isEmpty,
          false,
        ],
      );
      expect(controller.check(), isFalse);
      await tester.pumpAndSettle();
      expect(errorIn(tester, 'Country or region'), 'Select an option.');
      await tester.select('Country or region', 'Germany');
      expect(changes, const [
        MonoAddressFieldValue(country: 'DE', values: {'name': 'Sam Rivera'}),
      ]);
      expect(errorIn(tester, 'Country or region'), isNull);
    });
  });

  group('address-field/formats', () {
    testWidgets('address-field/formats: the field has only the countries of the app, and the app can give them later', (
      tester,
    ) async {
      await tester.pumpMono(_field(own: const []), around: tall);
      expect(labels(tester), ['Country or region']);
      await tester.pumpMono(_field(own: [ghana, germany()]), around: tall);
      expect(choiceIn(tester, 'Country or region'), 'GH');
      expect(tester.widget<MonoSelect<String>>(part('Country or region')).options.map((one) => one.label), [
        'Germany',
        'Ghana',
      ]);
    });

    testWidgets('address-field/formats: a long list of countries has a search, also by the region code', (
      tester,
    ) async {
      const codes = ['DE', 'GH', 'EG', 'US', 'FR', 'IT', 'ES', 'PT', 'NL', 'BE', 'AT', 'CH', 'GB'];
      final many = [for (final code in codes) MonoAddressFieldFormat(country: code, parts: const [], lines: const [])];
      final changes = <MonoAddressFieldValue>[];
      await tester.pumpMono(
        _field(own: many, onChanged: changes.add),
        around: wide,
      );
      expect(find.byType(MonoCombobox<String>), findsOneWidget);
      await tester.enterText(input('Country or region'), 'gb');
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(changes, const [MonoAddressFieldValue(country: 'GB')]);
    });

    test('address-field/formats: two formats of one country, and a part with a name of the field, are an error', () {
      expect(() => MonoAddressFieldLocationSpec(label: 'Place'), throwsAssertionError);
    });

    testWidgets('address-field/formats: the field examines the formats of the app', (tester) async {
      await tester.pumpMono(_field(own: [ghana, ghana]), around: tall);
      expect(tester.takeException(), isAssertionError);
    });
  });

  group('address-field/keep', () {
    testWidgets('address-field/keep: the name stays, and the texts and the location of a country come back', (
      tester,
    ) async {
      final changes = <MonoAddressFieldValue>[];
      final location = MonoAddressFieldLocationSpec(label: 'Place', areas: (values) => optionsOf(['Harbor']));
      await tester.pumpMono(
        _field(initialValue: berlin, onChanged: changes.add, location: location),
        around: tall,
      );
      await tester.pressOn(find.text('Harbor'));
      const place = MonoAddressFieldArea('Harbor');
      await tester.select('Country or region', 'Ghana');
      const personal = {'name': 'Sam Rivera', 'phone': '+4930123456'};
      expect(changes.last, const MonoAddressFieldValue(country: 'GH', values: personal));
      expect(textIn(tester, 'Phone'), '30 123456');
      await tester.typeIn('Contact name', 'Alex Kim');
      // Egypt has no phone number. It gets only the parts that it shows, and the number comes back later.
      await tester.select('Country or region', 'Egypt');
      expect(changes.last, const MonoAddressFieldValue(country: 'EG', values: {'name': 'Alex Kim'}));
      await tester.select('Country or region', 'Germany');
      expect(
        changes.last,
        MonoAddressFieldValue(country: 'DE', values: {...berlin.values, 'name': 'Alex Kim'}, location: place),
      );
      expect([textIn(tester, 'City'), textIn(tester, 'Full name')], ['Berlin', 'Alex Kim']);
    });

    testWidgets('address-field/keep: the instructions go to the next country, and stay for one with no instructions', (
      tester,
    ) async {
      final app = GlobalKey<AddressAppState>();
      const kept = {'name': 'Sam Rivera', 'phone': '+4930123456', 'instructions': 'Call on arrival'};
      const kenya = MonoAddressFieldFormat(
        country: 'KE',
        parts: [
          MonoAddressFieldPart(part: 'name', label: 'Name'),
          MonoAddressFieldPart(part: 'phone', label: 'Phone'),
          MonoAddressFieldPart(part: 'instructions', label: 'Notes', optional: true),
        ],
        lines: [],
      );
      await tester.pumpMono(
        AddressApp(
          key: app,
          start: const MonoAddressFieldValue(country: 'GH', values: kept),
          formats: [ghana, kenya, egypt],
        ),
        around: tall,
      );
      await tester.select('Country or region', 'Kenya');
      expect(app.currentState!.value, const MonoAddressFieldValue(country: 'KE', values: kept));
      expect(textIn(tester, 'Notes'), 'Call on arrival');
      await tester.select('Country or region', 'Egypt');
      await tester.select('Country or region', 'Ghana');
      expect(app.currentState!.value, const MonoAddressFieldValue(country: 'GH', values: kept));
    });

    testWidgets('address-field/keep: a different address of the app gets no value of the old one', (tester) async {
      final app = GlobalKey<AddressAppState>();
      await tester.pumpMono(
        AddressApp(key: app, start: berlin),
        around: tall,
      );
      await tester.select('Country or region', 'Ghana');
      await tester.typeIn('Address', 'Near the market');
      app.currentState!.give(const MonoAddressFieldValue(country: 'GH', values: {'name': 'Alex Kim'}));
      await tester.pumpAndSettle();
      expect(textIn(tester, 'Address'), '');
      await tester.select('Country or region', 'Germany');
      expect(app.currentState!.value, const MonoAddressFieldValue(country: 'DE', values: {'name': 'Alex Kim'}));
      expect([textIn(tester, 'City'), textIn(tester, 'Phone')], ['', '']);
    });

    testWidgets('address-field/keep: the values also come back when the app corrects each text', (tester) async {
      final app = GlobalKey<AddressAppState>();
      await tester.pumpMono(
        AddressApp(
          key: app,
          start: berlin,
          correct: (next) => MonoAddressFieldValue(
            country: next.country,
            values: {for (final MapEntry(:key, :value) in next.values.entries) key: value.toUpperCase()},
          ),
        ),
        around: tall,
      );
      await tester.typeIn('City', 'Bonn');
      expect(app.currentState!.value.textOf('city'), 'BONN');
      await tester.select('Country or region', 'Ghana');
      await tester.select('Country or region', 'Germany');
      expect(app.currentState!.value.textOf('city'), 'BONN');
    });

    testWidgets('address-field/keep: an app that does not take a new country keeps the parts and the errors', (
      tester,
    ) async {
      final controller = MonoAddressFieldController();
      await tester.pumpMono(
        AddressApp(
          start: const MonoAddressFieldValue(country: 'DE'),
          correct: (_) => const MonoAddressFieldValue(country: 'DE'),
          controller: controller,
        ),
        around: tall,
      );
      controller.check();
      await tester.pumpAndSettle();
      await tester.select('Country or region', 'Ghana');
      expect([choiceIn(tester, 'Country or region'), errorIn(tester, 'City')], ['DE', 'Type a value.']);
    });
  });

  group('address-field/free-text', () {
    testWidgets('address-field/free-text, address-field/dependent: suggestions, each other text, and a new region', (
      tester,
    ) async {
      final changes = <MonoAddressFieldValue>[];
      await tester.pumpMono(
        _field(
          initialValue: const MonoAddressFieldValue(country: 'GH'),
          onChanged: changes.add,
        ),
        around: tall,
      );
      expect(_suggestion('Accra'), findsNothing);
      await tester.select('Region', 'South');
      expect([_suggestion('Accra'), _suggestion('Tamale')], [findsOneWidget, findsNothing]);
      await tester.pressOn(_suggestion('Accra'));
      expect(textIn(tester, 'City or town'), 'Accra');
      await tester.typeIn('City or town', 'Kokrobite');
      await tester.typeIn('Address', 'Near the lighthouse');
      expect(changes.last.values, {'region': 'South', 'city': 'Kokrobite', 'address': 'Near the lighthouse'});
      // The region removes the city, and the city removes its address.
      await tester.select('Region', 'North');
      expect(changes.last, const MonoAddressFieldValue(country: 'GH', values: {'region': 'North'}));
      expect([textIn(tester, 'City or town'), textIn(tester, 'Address')], ['', '']);
      expect(_suggestion('Tamale'), findsOneWidget);
    });

    testWidgets('address-field/free-text: a saved value that the list does not have stays, and the form sends it', (
      tester,
    ) async {
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _field(
            name: 'home',
            initialValue: const MonoAddressFieldValue(country: 'GH', values: {'region': 'Volta'}),
          ),
        ),
        around: tall,
      );
      expect(find.text('Volta'), findsOneWidget);
      expect(form.values['home.region'], 'Volta');
    });

    testWidgets('address-field/dependent: an area goes away with its region, and stays while its list loads', (
      tester,
    ) async {
      final changes = <MonoAddressFieldValue>[];
      var hasAreas = false;
      Widget field() => _field(
        initialValue: const MonoAddressFieldValue(
          country: 'GH',
          values: {'region': 'South'},
          location: MonoAddressFieldArea('Harbor'),
        ),
        onChanged: changes.add,
        location: MonoAddressFieldLocationSpec(
          label: 'Place',
          areas: (values) => hasAreas ? optionsOf(areas[values['region']]) : const [],
        ),
      );
      await tester.pumpMono(field(), around: tall);
      await tester.typeIn('City or town', 'Accra');
      expect(changes.last.location, const MonoAddressFieldArea('Harbor'));
      hasAreas = true;
      await tester.pumpMono(field(), around: tall);
      await tester.select('Region', 'North');
      expect(changes.last, const MonoAddressFieldValue(country: 'GH', values: {'region': 'North'}));
      expect(find.text('Hill side'), findsOneWidget);
    });

    testWidgets('address-field/dependent, address-field/autofill: a region and a city of one autofill stay', (
      tester,
    ) async {
      for (final sequence in [
        ['region', 'city'],
        ['city', 'region'],
      ]) {
        final changes = <MonoAddressFieldValue>[];
        final format = const MonoAddressFieldFormat(
          country: 'GH',
          parts: [
            MonoAddressFieldPart(part: 'region', label: 'Region', clears: ['city']),
            MonoAddressFieldPart(part: 'city', label: 'City'),
          ],
          lines: [],
        );
        await tester.pumpMono(
          _field(
            key: ValueKey(sequence.first),
            own: [format],
            initialValue: const MonoAddressFieldValue(country: 'GH', values: {'region': 'North', 'city': 'Tamale'}),
            onChanged: changes.add,
          ),
          around: tall,
        );
        const news = {'region': 'South', 'city': 'Accra'};
        for (final id in sequence) {
          tester.widget<MonoTextField>(part(id == 'region' ? 'Region' : 'City')).onChanged!(news[id]!);
        }
        await tester.pumpAndSettle();
        expect(changes.last.values, news, reason: '$sequence');
      }
    });
  });

  group('address-field/fill', () {
    late List<String> asked;
    late List<Completer<MonoAddressFieldTexts?>> answers;
    late List<MonoAddressFieldValue> changes;
    setUp(() {
      asked = [];
      answers = [];
      changes = [];
    });
    Widget field({MonoAddressFieldValue? initialValue, String? name, bool enabled = true}) => _field(
      own: [
        germany(
          fill: (value) {
            asked.add(value);
            return (answers..add(Completer())).last.future;
          },
        ),
        ghana,
      ],
      initialValue: initialValue ?? const MonoAddressFieldValue(country: 'DE'),
      onChanged: changes.add,
      name: name,
      enabled: enabled,
    );

    testWidgets('address-field/fill: a correct postal code fills the parts, and a late answer changes nothing', (
      tester,
    ) async {
      await tester.pumpMono(field(), around: tall);
      await tester.typeIn('Postal code', '101');
      await tester.leave();
      expect(asked, isEmpty);
      await tester.typeIn('Postal code', '10115');
      await tester.leave();
      await tester.typeIn('Postal code', '53111');
      answers[0].complete({'city': 'Berlin'});
      await tester.pumpAndSettle();
      expect(textIn(tester, 'City'), '');
      await tester.leave();
      answers[1].complete({'city': 'Bonn', 'line2': ''});
      await tester.pumpAndSettle();
      expect(asked, ['10115', '53111']);
      expect(changes.last.values, {'postalCode': '53111', 'city': 'Bonn'});
      expect(textIn(tester, 'City'), 'Bonn');
    });

    testWidgets('address-field/fill: a text that the user did not change starts no search', (tester) async {
      await tester.pumpMono(field(initialValue: berlin), around: tall);
      await tester.showKeyboard(input('Postal code'));
      await tester.leave();
      await tester.typeIn('Postal code', '1011');
      await tester.typeIn('Postal code', '10115');
      await tester.leave();
      expect(asked, isEmpty);
    });

    testWidgets('address-field/fill: a search that fails starts again at the next end of the edit', (tester) async {
      await tester.pumpMono(field(), around: tall);
      await tester.typeIn('Postal code', '10115');
      await tester.leave();
      answers.single.completeError(StateError('No connection'));
      await tester.pumpAndSettle();
      expect(errorIn(tester, 'Postal code'), isNull);
      await tester.showKeyboard(input('Postal code'));
      await tester.leave();
      expect(asked, ['10115', '10115']);
    });

    testWidgets('address-field/fill: the text that the user types during the search stays', (tester) async {
      await tester.pumpMono(field(), around: tall);
      await tester.typeIn('Postal code', '10115');
      await tester.typeIn('City', 'Berlin Mitte');
      answers.single.complete({'city': 'Berlin', 'line1': 'Long Street'});
      await tester.pumpAndSettle();
      expect([textIn(tester, 'City'), textIn(tester, 'Street')], ['Berlin Mitte', 'Long Street']);
    });

    testWidgets('address-field/fill: an answer during a press waits for its end, and the form sends it', (
      tester,
    ) async {
      MonoFormData? sent;
      await tester.pumpMono(
        MonoForm(
          onSubmit: (data) {
            sent = data;
            return null;
          },
          children: [
            field(
              name: 'home',
              initialValue: MonoAddressFieldValue(
                country: 'DE',
                values: {...berlin.values}
                  ..remove('city')
                  ..remove('postalCode'),
              ),
            ),
          ],
        ),
        around: tall,
      );
      await tester.typeIn('Postal code', '10115');
      final press = await tester.startGesture(tester.getCenter(find.text('Save')));
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      answers.single.complete({'city': 'Berlin'});
      await tester.pump();
      expect(textIn(tester, 'City'), '');
      await press.up();
      await tester.pumpAndSettle();
      expect([sent?.values['home.city'], textIn(tester, 'City')], ['Berlin', 'Berlin']);
    });

    testWidgets('address-field/fill, address-field/disabled: a late answer changes nothing in a disabled address', (
      tester,
    ) async {
      await tester.pumpMono(field(), around: tall);
      await tester.typeIn('Postal code', '10115');
      await tester.leave();
      changes.clear();
      await tester.pumpMono(field(enabled: false), around: tall);
      answers.single.complete({'city': 'Berlin'});
      await tester.pumpAndSettle();
      expect([changes, textIn(tester, 'City')], [isEmpty, '']);
    });
  });

  group('address-field/error-timing', () {
    testWidgets('address-field/error-timing: at the end of the edit, not at a key', (tester) async {
      await tester.pumpMono(
        _field(initialValue: const MonoAddressFieldValue(country: 'DE')),
        around: tall,
      );
      await tester.typeIn('Postal code', '101');
      expect(errorIn(tester, 'Postal code'), isNull);
      await tester.leave();
      expect(errorIn(tester, 'Postal code'), 'Type 5 digits.');
      await tester.typeIn('Postal code', '1011');
      expect(errorIn(tester, 'Postal code'), 'Type 5 digits.');
      await tester.typeIn('Postal code', '10115');
      expect(errorIn(tester, 'Postal code'), isNull);
      // No new error at a key.
      await tester.typeIn('Postal code', '101');
      expect(errorIn(tester, 'Postal code'), isNull);
      expect(errorIn(tester, 'City'), isNull);
    });

    testWidgets('address-field/error-timing: a list and a phone number also, and a different country has no error', (
      tester,
    ) async {
      await tester.pumpMono(
        _field(initialValue: const MonoAddressFieldValue(country: 'GH')),
        around: wide,
      );
      for (var i = 0; i < 9; i++) {
        await tester.tab();
      }
      expect(
        [
          for (final label in ['Contact name', 'Phone', 'Region', 'City or town']) errorIn(tester, label),
        ],
        ['Type a value.', 'Type a value.', 'Select an option.', 'Type the city or the town.'],
      );
      await tester.select('Country or region', 'Germany');
      expect([errorIn(tester, 'Full name'), errorIn(tester, 'Phone')], [null, null]);
    });

    testWidgets('address-field/error-timing: a text and its suggestions are one part, and an error waits for a press', (
      tester,
    ) async {
      await tester.pumpMono(
        _field(
          initialValue: const MonoAddressFieldValue(country: 'GH', values: {'region': 'South'}),
        ),
        around: wide,
      );
      await tester.tap(input('City or town'));
      await tester.pumpAndSettle();
      await tester.tab();
      expect(errorIn(tester, 'City or town'), isNull);
      await tester.tab();
      await tester.tab();
      await tester.pumpAndSettle();
      expect(errorIn(tester, 'City or town'), 'Type the city or the town.');
      await tester.pressOn(_suggestion('Accra'));
      expect(errorIn(tester, 'City or town'), isNull);
      await tester.tap(input('Contact name'));
      await tester.pumpAndSettle();
      final press = await tester.startGesture(tester.getCenter(input('Address')), kind: PointerDeviceKind.mouse);
      await tester.pump();
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pumpAndSettle();
      expect(errorIn(tester, 'Contact name'), isNull);
      await press.up();
      await tester.pumpAndSettle();
      expect(errorIn(tester, 'Contact name'), 'Type a value.');
    });

    testWidgets('address-field/error-timing: the error of the app shows at its part, after the error of the field', (
      tester,
    ) async {
      await tester.pumpMono(
        _field(initialValue: berlin, errors: const {'city': 'We do not deliver to Berlin.', 'country': 'Not now'}),
        around: tall,
      );
      expect(
        [errorIn(tester, 'City'), errorIn(tester, 'Country or region')],
        ['We do not deliver to Berlin.', 'Not now'],
      );
      await tester.typeIn('City', '');
      await tester.leave();
      expect(errorIn(tester, 'City'), 'Type a value.');
      // The user corrects the text: no error at a key. The error of the app comes back at the end of the edit.
      await tester.typeIn('City', 'Bonn');
      expect(errorIn(tester, 'City'), isNull);
      await tester.leave();
      expect(errorIn(tester, 'City'), 'We do not deliver to Berlin.');
    });

    testWidgets(
      'address-field/error-timing: a new region removes the error of the city, and a part can correct another',
      (tester) async {
        final format = MonoAddressFieldFormat(
          country: 'GH',
          parts: [
            const MonoAddressFieldPart(part: 'region', label: 'Region', clears: ['city']),
            MonoAddressFieldPart(
              part: 'city',
              label: 'City',
              validator: (value, values) => values['region'] == 'South' ? null : 'Not in this region',
            ),
          ],
          lines: const [],
        );
        await tester.pumpMono(_field(own: [format]), around: tall);
        await tester.typeIn('City', 'Accra');
        await tester.leave();
        expect(errorIn(tester, 'City'), 'Not in this region');
        await tester.typeIn('Region', 'South');
        expect([errorIn(tester, 'City'), textIn(tester, 'City')], [null, '']);
      },
    );

    testWidgets('address-field/error-timing: an error of the server shows at its part and in the summary of the form', (
      tester,
    ) async {
      await tester.pumpMono(
        MonoForm(
          onSubmit: (_) => {'home.city': 'We do not deliver to Berlin.'},
          children: [_field(name: 'home', initialValue: berlin)],
        ),
        around: tall,
      );
      await tester.pressOn(find.text('Save'));
      expect(errorIn(tester, 'City'), 'We do not deliver to Berlin.');
      expect(find.byType(FormSummary), findsOneWidget);
      await tester.typeIn('City', 'Bonn');
      expect([errorIn(tester, 'City'), find.byType(FormSummary)], [null, findsNothing]);
    });
  });

  testWidgets('address-field/error-timing: an address in a different place of the page belongs to its form', (
    tester,
  ) async {
    final form = MonoFormController();
    addTearDown(form.dispose);
    Widget page({bool hasAddress = true}) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasAddress)
          MonoAddressField(label: 'Delivery address', formats: formats, initialValue: berlin, name: 'home', form: form),
        MonoForm(
          controller: form,
          scrolls: false,
          onSubmit: (_) => {'home.city': 'We do not deliver to Berlin.'},
          children: const [MonoTextField(label: 'Note', name: 'note')],
        ),
      ],
    );
    await tester.pumpMono(page(), around: tall);
    expect(form.values['home.city'], 'Berlin');
    form.submit();
    await tester.pumpAndSettle();
    expect(errorIn(tester, 'City'), 'We do not deliver to Berlin.');
    await tester.pumpMono(page(hasAddress: false), around: tall);
    expect(form.values, {'note': ''});
  });

  group('address-field/summary', () {
    testWidgets('address-field/summary: the number and the names of the fields, and the focus on the first one', (
      tester,
    ) async {
      final controller = MonoAddressFieldController();
      final complete = <bool>[];
      final moments = await tester.pumpMono(
        AddressApp(
          start: const MonoAddressFieldValue(country: 'DE', values: {'name': 'Sam Rivera', 'postalCode': '10'}),
          controller: controller,
          onCompleteChanged: complete.add,
        ),
        around: tall,
      );
      expect(_alert, findsNothing);
      expect(controller.check(), isFalse);
      await tester.pumpAndSettle();
      expect(find.text('Correct 4 fields to continue.'), findsOneWidget);
      expect(find.text('Street, Postal code, City, and Phone'), findsOneWidget);
      expect(tester.widget<EditableText>(input('Street')).focusNode.hasPrimaryFocus, isTrue);
      expect(moments.map((event) => (event.moment, event.source)), [(MonoMoment.error, 'alert')]);
      expect(tester.getBottomLeft(_alert).dy, lessThan(tester.getTopLeft(part('Full name')).dy));

      await tester.typeIn('Street', '12 Long Street');
      expect(find.text('Correct 3 fields to continue.'), findsOneWidget);
      await tester.typeIn('Postal code', '10115');
      await tester.typeIn('City', 'Berlin');
      expect(complete, isEmpty);
      await tester.typeIn('Phone', '030123456');
      expect(
        [_alert, complete, controller.isComplete, controller.check()],
        [
          findsNothing,
          [true],
          true,
          true,
        ],
      );
      // After the errors are corrected, the summary does not come back at a key.
      await tester.typeIn('City', '');
      expect(
        [_alert, complete],
        [
          findsNothing,
          [true, false],
        ],
      );
    });

    testWidgets(
      'address-field/summary, address-field/phone: a number that is not complete is an error, also optional',
      (tester) async {
        final controller = MonoAddressFieldController();
        final complete = <bool>[];
        final changes = <MonoAddressFieldValue>[];
        await tester.pumpMono(
          _field(
            own: [germany(isPhoneOptional: true)],
            initialValue: MonoAddressFieldValue(country: 'DE', values: {...berlin.values}..remove('phone')),
            controller: controller,
            onChanged: changes.add,
            onCompleteChanged: complete.add,
          ),
          around: tall,
        );
        expect(controller.isComplete, isTrue);
        await tester.typeIn('Phone', '03');
        expect(
          [controller.isComplete, complete],
          [
            false,
            [false],
          ],
        );
        expect(controller.check(), isFalse);
        await tester.pumpAndSettle();
        expect(find.text('Correct 1 field to continue.'), findsOneWidget);
        expect(find.descendant(of: _alert, matching: find.text('Phone')), findsOneWidget);
        expect(find.textContaining('digits', findRichText: true), findsWidgets);
        expect(tester.widget<EditableText>(input('Phone')).focusNode.hasPrimaryFocus, isTrue);
        await tester.typeIn('Phone', '030123456');
        expect(
          [changes.last.textOf('phone'), complete],
          [
            '+4930123456',
            [false, true],
          ],
        );
        expect(_alert, findsNothing);
      },
    );

    testWidgets('address-field/summary: a saved number that is not correct is an error, with no message of the field', (
      tester,
    ) async {
      final controller = MonoAddressFieldController();
      final complete = <bool>[];
      final changes = <MonoAddressFieldValue>[];
      await tester.pumpMono(
        _field(
          initialValue: MonoAddressFieldValue(country: 'DE', values: {...berlin.values, 'phone': '+4930'}),
          controller: controller,
          onChanged: changes.add,
          onCompleteChanged: complete.add,
        ),
        around: tall,
      );
      await tester.pumpAndSettle();
      expect([controller.isComplete, complete, changes], [false, isEmpty, isEmpty]);
      expect(controller.check(), isFalse);
      await tester.pumpAndSettle();
      expect(find.text('Correct 1 field to continue.'), findsOneWidget);
    });

    testWidgets('address-field/summary: a form shows the errors in its own summary, and the address shows no alert', (
      tester,
    ) async {
      var sends = 0;
      final moments = await tester.pumpMono(
        MonoForm(
          onSubmit: (_) {
            sends++;
            return null;
          },
          children: [
            const MonoTextField(label: 'Note', name: 'note'),
            _field(
              name: 'home',
              initialValue: const MonoAddressFieldValue(
                country: 'GH',
                values: {'region': 'South', 'phone': '+233231234567'},
              ),
              location: MonoAddressFieldLocationSpec(
                label: 'Place',
                isRequired: true,
                areas: (_) => optionsOf(['Harbor']),
              ),
            ),
          ],
        ),
        around: tall,
      );
      await tester.pressOn(find.text('Save'));
      final summary = find.byType(FormSummary);
      Finder row(String label) =>
          find.descendant(of: summary, matching: find.textContaining(label, findRichText: true));
      expect([sends, summary, _alert], [0, findsOneWidget, findsNothing]);
      for (final label in ['Contact name', 'City or town', 'Address', 'Place']) {
        expect(row(label), findsOneWidget, reason: label);
      }
      expect(moments.map((event) => event.moment), [MonoMoment.press, MonoMoment.error]);
      await tester.pressOn(row('City or town'));
      expect(tester.widget<EditableText>(input('City or town')).focusNode.hasPrimaryFocus, isTrue);
      await tester.pressOn(row('Place'));
      expect(
        FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<MonoRadioGroup<String>>(),
        isNotNull,
      );

      // A part that loses its text after the send stays in the summary.
      await tester.typeIn('Address', 'Near the market');
      expect(row('Address'), findsNothing);
      await tester.typeIn('Contact name', 'Sam Rivera');
      await tester.pressOn(find.text('Harbor'));
      await tester.pressOn(_suggestion('Accra'));
      expect(summary, findsNothing);
      await tester.typeIn('Address', 'Near the market');
      await tester.pressOn(find.text('Save'));
      expect(sends, 1);
    });
  });

  group('address-field/phone', () {
    testWidgets('address-field/phone: an empty number starts with the country of the address, and a typed text stays', (
      tester,
    ) async {
      await tester.pumpMono(
        _field(initialValue: const MonoAddressFieldValue(country: 'GH')),
        around: tall,
      );
      expect(find.text('GH +233'), findsOneWidget);
      await tester.select('Country or region', 'Germany');
      expect(find.text('DE +49'), findsOneWidget);
      await tester.typeIn('Phone', '03');
      await tester.select('Country or region', 'Ghana');
      expect([find.text('DE +49'), textIn(tester, 'Phone')], [findsOneWidget, '03']);
    });
  });

  group('address-field/autofill', () {
    testWidgets('address-field/autofill: each part has its autofill and its keyboard, and an address is a group', (
      tester,
    ) async {
      Widget page({bool autofill = true}) => Column(
        children: [
          _field(initialValue: berlin, autofill: autofill),
          _field(key: const ValueKey('second'), initialValue: berlin, autofill: autofill),
        ],
      );
      await tester.pumpMono(page(), around: tall);
      EditableText entry(String label) => tester.widget<EditableText>(input(label));
      expect(
        [
          for (final label in ['Full name', 'Street', 'Address line 2', 'Postal code', 'City'])
            entry(label).autofillHints,
        ],
        [
          [AutofillHints.name],
          [AutofillHints.streetAddressLine1],
          [AutofillHints.streetAddressLine2],
          [AutofillHints.postalCode],
          [AutofillHints.addressCity],
        ],
      );
      expect(entry('Phone').autofillHints, isNotEmpty);
      expect(entry('Postal code').keyboardType, TextInputType.number);
      expect(entry('Street').keyboardType, TextInputType.streetAddress);
      expect(entry('City').textInputAction, TextInputAction.next);
      final groups = {for (final element in find.byType(EditableText).evaluate()) AutofillGroup.maybeOf(element)};
      expect(groups, hasLength(2));
      await tester.pumpMono(page(autofill: false), around: tall);
      for (final one in tester.widgetList<EditableText>(find.byType(EditableText))) {
        expect(one.autofillHints ?? const [], isEmpty);
      }
    });
  });

  group('address-field/language', () {
    testWidgets('address-field/language: a text has its own language, and the other texts have the one of the page', (
      tester,
    ) async {
      await tester.pumpMono(
        _field(
          initialValue: const MonoAddressFieldValue(
            country: 'EG',
            values: {'name': 'Sam Rivera', 'city': cairo, 'postalCode': '11511'},
          ),
        ),
        around: tall,
      );
      expect(
        [
          for (final label in ['Full name', 'City', 'Postal code'])
            tester.widget<MonoTextField>(part(label)).valueLocale,
        ],
        [null, const Locale('ar'), null],
      );
      expect(
        tester.widget<Text>(find.descendant(of: _suggestion(cairo), matching: find.byType(Text))).locale,
        const Locale('ar'),
      );
      expect(tester.widget<Text>(find.descendant(of: _suggestion('Giza'), matching: find.byType(Text))).locale, isNull);
      await tester.typeIn('Full name', cairo);
      expect(tester.widget<MonoTextField>(part('Full name')).valueLocale, const Locale('ar'));
    });
  });

  group('address-field/privacy', () {
    testWidgets('address-field/privacy, address-field/no-direct-feedback: a moment has no data of the address', (
      tester,
    ) async {
      final platform = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        platform.add(call);
        return null;
      });
      final controller = MonoAddressFieldController();
      final moments = await tester.pumpMono(
        _field(
          initialValue: const MonoAddressFieldValue(country: 'GH', values: {'region': 'South'}),
          controller: controller,
        ),
        around: tall,
      );
      await tester.pressOn(_suggestion('Accra'));
      expect(moments, isEmpty);
      controller.check();
      await tester.pumpAndSettle();
      expect(moments.map((event) => '$event').join(), isNot(contains('Accra')));
      expect(platform.where((call) => call.method.contains('Haptic') || call.method.contains('Sound')), isEmpty);
    });
  });

  group('address-field/layout', () {
    testWidgets('address-field/layout, address-field/direction: short parts are on one row from 480 px', (
      tester,
    ) async {
      Future<List<Offset>> places(
        double width, {
        TextDirection direction = TextDirection.ltr,
        double textSize = 1,
      }) async {
        await tester.pumpMono(
          Align(
            alignment: AlignmentDirectional.topStart,
            child: SizedBox(
              width: width,
              child: _field(initialValue: berlin),
            ),
          ),
          around: Around(size: const Size(900, 3000), direction: direction, textSize: textSize),
        );
        return [
          for (final label in ['Full name', 'Postal code', 'City'])
            direction == TextDirection.rtl ? tester.getTopRight(part(label)) : tester.getTopLeft(part(label)),
        ];
      }

      var [name, code, city] = await places(700);
      expect([code.dx, code.dy], [name.dx, city.dy]);
      expect(city.dx, greaterThan(code.dx));
      expect(tester.getSize(part('Full name')).width, closeTo(560, 0.1));
      expect(tester.getSize(part('Postal code')).width, closeTo(176, 0.1));
      final element = tester.element(input('City'));
      [name, code, city] = await places(479);
      expect([code.dx, city.dx], [name.dx, name.dx]);
      expect(city.dy, greaterThan(code.dy));
      // The fields keep their state when the layout changes.
      expect(tester.element(input('City')), element);
      [name, code, city] = await places(700, direction: TextDirection.rtl);
      expect([code.dx, code.dy], [name.dx, city.dy]);
      expect(city.dx, lessThan(code.dx));
      [name, code, city] = await places(700, textSize: 2);
      expect(city.dy, greaterThan(code.dy));
    });

    testWidgets('in a sheet, the fields have the full width of the sheet, alone and in a form', (tester) async {
      late BuildContext page;
      await tester.pumpMono(
        Builder(
          builder: (context) {
            page = context;
            return const SizedBox.expand();
          },
        ),
        around: const Around(size: Size(768, 1024)),
        alignment: null,
      );
      for (final child in [
        _field(initialValue: berlin),
        MonoForm(
          onSubmit: (_) => null,
          children: [
            const MonoTextField(label: 'Company', name: 'company'),
            _field(initialValue: berlin),
          ],
        ),
      ]) {
        unawaited(showMonoSheet<void>(context: page, title: 'Address', builder: (_) => child));
        await tester.pumpAndSettle();
        expect(tester.getSize(part('Full name')).width, closeTo(640 - 32, 0.1));
        Navigator.pop(page);
        await tester.pumpAndSettle();
      }
    });
  });

  group('address-field/role', () {
    testWidgets(
      'address-field/role, address-field/required: one group with its name, and each necessary part tells it',
      (tester) async {
        final semantics = tester.ensureSemantics();
        await tester.pumpMono(_field(initialValue: berlin), around: tall);
        expect(find.bySemanticsLabel('Delivery address'), findsOneWidget);
        final group = tester.getSemantics(find.bySemanticsLabel('Delivery address'));
        final names = <String>[];
        void visit(SemanticsNode node) {
          final data = node.getSemanticsData();
          if (data.flagsCollection.isTextField || data.flagsCollection.isButton) names.add(data.label);
          node.visitChildren((child) {
            visit(child);
            return true;
          });
        }

        visit(group);
        final parts = {
          for (final label in labels(tester))
            label: names.where((name) => name.startsWith(label)).firstOrNull ?? 'no name',
        };
        expect(
          [
            for (final MapEntry(:key, :value) in parts.entries)
              if (value.contains('Required')) key,
          ],
          ['Country or region', 'Full name', 'Street', 'Postal code', 'City', 'Phone'],
        );
        expect(parts['Address line 2'], isNot('no name'));
        semantics.dispose();
      },
    );
  });

  group('address-field/density', () {
    testWidgets('address-field/density: a suggestion has the minimum target of the density', (tester) async {
      for (final (around, target) in [(tall, 44.0), (wide, 24.0)]) {
        await tester.pumpMono(
          _field(
            initialValue: const MonoAddressFieldValue(country: 'GH', values: {'region': 'South'}),
          ),
          around: around,
        );
        final look = tester.getSize(_suggestion('Tema'));
        final context = tester.element(part('City or town'));
        expect(look.height, closeTo(1.75 * context.mono.size.controlUnit, 0.01));
        expect(context.mono.size.targetMin, greaterThanOrEqualTo(target));
        expect(look.width, greaterThanOrEqualTo(context.mono.size.targetMin));
        // A press at the edge of the target.
        final edge = Offset(0, context.mono.size.targetMin / 2 - 1);
        await tester.tapAt(tester.getCenter(_suggestion('Tema')) + edge);
        await tester.pumpAndSettle();
        expect(textIn(tester, 'City or town'), 'Tema');
        await tester.pumpMono(const SizedBox());
      }
    });
  });

  group('address-field/disabled', () {
    testWidgets('address-field/disabled: no part accepts a change, the form sends nothing, and the cause shows', (
      tester,
    ) async {
      final form = TestForm();
      final changes = <MonoAddressFieldValue>[];
      final controller = MonoAddressFieldController();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _field(
            name: 'home',
            enabled: false,
            disabledReason: 'The invoice has this address.',
            initialValue: const MonoAddressFieldValue(country: 'GH', values: {'region': 'South'}),
            errors: const {'city': 'Not correct'},
            onChanged: changes.add,
            controller: controller,
            location: MonoAddressFieldLocationSpec(label: 'Place', isRequired: true, locate: () async => throw 0),
          ),
        ),
        around: tall,
      );
      expect(find.text('The invoice has this address.'), findsOneWidget);
      expect([errorIn(tester, 'City or town'), _suggestion('Accra')], [null, findsNothing]);
      expect([form.values, form.check(), controller.check()], [isEmpty, true, true]);
      await tester.tap(find.text('Use the current location'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect([changes, find.text('No pin')], [isEmpty, findsOneWidget]);
    });
  });

  group('address-field/field-focus', () {
    testWidgets('address-field/field-focus: one message when the focus comes in, and one when it goes out', (
      tester,
    ) async {
      final told = <bool>[];
      await tester.pumpMono(
        Column(
          children: [
            _field(
              initialValue: const MonoAddressFieldValue(country: 'GH', values: {'region': 'South'}),
              onFocusChange: told.add,
              location: MonoAddressFieldLocationSpec(label: 'Place', areas: (_) => optionsOf(['Harbor'])),
            ),
            const MonoTextField(label: 'Note'),
          ],
        ),
        around: tall,
      );
      await tester.pressOn(input('Contact name'));
      await tester.pressOn(input('Phone'));
      await tester.select('Region', 'North');
      await tester.pressOn(input('City or town'));
      await tester.pressOn(_suggestion('Yendi'));
      await tester.pressOn(find.text('Harbor'));
      await tester.select('Country or region', 'Germany');
      expect(told, [true]);
      await tester.pressOn(input('Note'));
      expect(told, [true, false]);
    });
  });

  group('address-field/focus-stays', () {
    testWidgets('address-field/focus-stays: the focus goes to the same part of a new country, or to the country', (
      tester,
    ) async {
      final app = GlobalKey<AddressAppState>();
      final told = <bool>[];
      Widget page() => AddressApp(key: app, start: berlin);
      await tester.pumpMono(page(), around: tall);
      await tester.pressOn(input('City'));
      app.currentState!.give(const MonoAddressFieldValue(country: 'EG'));
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(input('City')).focusNode.hasPrimaryFocus, isTrue);
      app.currentState!.give(berlin);
      await tester.pumpAndSettle();
      await tester.pressOn(input('Street'));
      app.currentState!.give(const MonoAddressFieldValue(country: 'GH'));
      await tester.pumpAndSettle();
      final focused = FocusManager.instance.primaryFocus!.context!;
      expect(focused.findAncestorWidgetOfExactType<MonoSelect<String>>()?.label, 'Country or region');
      expect(told, isEmpty);
    });

    testWidgets('address-field/focus-stays: a suggestion keeps the focus in a disabled address, and it does nothing', (
      tester,
    ) async {
      final changes = <MonoAddressFieldValue>[];
      Widget field({bool enabled = true, String region = 'South'}) => MonoAddressField(
        label: 'Delivery address',
        formats: formats,
        value: MonoAddressFieldValue(country: 'GH', values: {'region': region}),
        onChanged: changes.add,
        enabled: enabled,
      );
      await tester.pumpMono(field(), around: wide);
      await tester.pressOn(input('City or town'));
      await tester.tab();
      final ring = _suggestion('Accra');
      expect(tester.widget<FocusRing>(ring).show, isTrue);
      await tester.pumpMono(field(enabled: false), around: wide);
      expect(tester.widget<FocusRing>(ring).show, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
      await tester.tab(back: true);
      expect(ring, findsNothing);
      // The suggestions of a different region: the text gets the focus.
      await tester.pumpMono(field(), around: wide);
      await tester.pressOn(input('City or town'));
      await tester.tab();
      await tester.pumpMono(field(region: 'North'), around: wide);
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(input('City or town')).focusNode.hasPrimaryFocus, isTrue);
    });
  });

  group('address-field/reset', () {
    testWidgets('address-field/reset: the first address comes back with no error, no moment, and no kept value', (
      tester,
    ) async {
      final form = MonoFormController();
      addTearDown(form.dispose);
      final changes = <MonoAddressFieldValue>[];
      final moments = await tester.pumpMono(
        MonoForm(
          controller: form,
          onSubmit: (_) => null,
          children: [_field(name: 'home', initialValue: berlin, onChanged: changes.add)],
        ),
        around: tall,
      );
      await tester.typeIn('City', '');
      await tester.typeIn('Phone', '12');
      await tester.pressOn(find.text('Save'));
      await tester.select('Country or region', 'Ghana');
      await tester.typeIn('Address', 'Near the market');
      changes.clear();
      moments.clear();
      expect(form.isChanged, isTrue);
      form.reset();
      await tester.pumpAndSettle();
      expect(
        [changes, moments, form.isChanged],
        [
          [berlin],
          isEmpty,
          false,
        ],
      );
      expect([textIn(tester, 'City'), textIn(tester, 'Phone'), errorIn(tester, 'City')], ['Berlin', '30 123456', null]);
      expect(find.byType(FormSummary), findsNothing);
      await tester.select('Country or region', 'Ghana');
      expect(textIn(tester, 'Address'), '');
      form.reset();
      await tester.pumpAndSettle();
      changes.clear();
      form.reset();
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
    });

    testWidgets('address-field/reset: the same part keeps the focus, and a reset of the controller operates', (
      tester,
    ) async {
      final controller = MonoAddressFieldController();
      await tester.pumpMono(
        _field(
          initialValue: const MonoAddressFieldValue(country: 'DE'),
          controller: controller,
        ),
        around: tall,
      );
      await tester.typeIn('Phone', '03');
      controller.reset();
      await tester.pumpAndSettle();
      expect(textIn(tester, 'Phone'), '');
      expect(tester.widget<EditableText>(input('Phone')).focusNode.hasPrimaryFocus, isTrue);
    });

    testWidgets('address-field/reset: an address of the app goes back to its first value', (tester) async {
      final app = GlobalKey<AddressAppState>();
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: AddressApp(key: app, start: berlin),
        ),
        around: tall,
      );
      await tester.typeIn('City', 'Bonn');
      form.reset();
      await tester.pumpAndSettle();
      expect([app.currentState!.value, textIn(tester, 'City')], [berlin, 'Berlin']);
    });
  });

  group('in a form', () {
    late MonoFormController form;
    setUp(() => form = MonoFormController());
    tearDown(() => form.dispose());

    testWidgets('address-field/value form/send: a change of a part and of the country is a change of the form', (
      tester,
    ) async {
      final answer = Completer<MonoFormErrors?>();
      await tester.pumpMono(
        MonoForm(
          controller: form,
          onSubmit: (_) => answer.future,
          children: [_field(name: 'home', initialValue: berlin)],
        ),
        around: tall,
      );
      expect(form.isChanged, isFalse);
      await tester.typeIn('City', 'Bonn');
      expect(form.isChanged, isTrue);
      await tester.typeIn('City', 'Berlin');
      expect(form.isChanged, isFalse);
      await tester.select('Country or region', 'Ghana');
      expect(form.isChanged, isTrue);
      await tester.select('Country or region', 'Germany');
      expect(form.isChanged, isFalse);
      await tester.typeIn('City', 'Bon');
      form.submit();
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(form.isSending, isTrue);
      // The user corrects the city during the send, thus an error for the old city does not show.
      await tester.showKeyboard(input('City'));
      tester.testTextInput.enterText('Bonn');
      answer.complete({'home.city': 'We do not know Bon.', 'home.name': 'Type the full name.'});
      await tester.pumpAndSettle();
      expect([errorIn(tester, 'City'), errorIn(tester, 'Full name')], [null, 'Type the full name.']);
      expect(form.isChanged, isTrue);
    });

    testWidgets('address-field/error-timing form/draft: a press on Save the draft shows no error of the part', (
      tester,
    ) async {
      var drafts = 0;
      await tester.pumpMono(
        MonoForm(
          controller: form,
          onSubmit: (_) {
            drafts++;
            return null;
          },
          secondary: const [
            MonoButton.submit(
              action: 'draft',
              validate: false,
              variant: MonoButtonVariant.secondary,
              child: Text('Save the draft'),
            ),
          ],
          children: [_field(name: 'home', initialValue: berlin)],
        ),
        around: wide,
      );
      await tester.typeIn('City', '');
      await tester.click(find.text('Save the draft'));
      await tester.pumpAndSettle();
      expect([drafts, errorIn(tester, 'City')], [1, null]);
      await tester.typeIn('City', '');
      await tester.leave();
      expect(errorIn(tester, 'City'), isNotNull, reason: 'With no send, the error of the part shows');
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));

    testWidgets('address-field/value: a list of the page keeps an address that the user changed', (tester) async {
      Widget page({bool hasForm = true}) => ListView.builder(
        itemCount: 40,
        itemBuilder: (context, i) => i > 0
            ? const SizedBox(height: 200)
            : hasForm
            ? MonoForm(
                scrolls: false,
                onSubmit: (_) => null,
                children: [_field(name: 'home', initialValue: berlin)],
              )
            : _field(initialValue: berlin),
      );
      Future<void> scrollAwayAndBack() async {
        final list = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
        list.jumpTo(list.maxScrollExtent);
        await tester.pumpAndSettle();
        list.jumpTo(0);
        await tester.pumpAndSettle();
      }

      for (final hasForm in [true, false]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(page(hasForm: hasForm), alignment: null, around: tall);
        await tester.typeIn('City', 'Bonn');
        await tester.leave();
        await scrollAwayAndBack();
        expect(textIn(tester, 'City'), 'Bonn', reason: 'In a form: $hasForm');
      }
    });
  });
}

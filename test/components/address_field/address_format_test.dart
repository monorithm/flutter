import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/components/address_field/address_format.dart' show addressLines;
import 'package:monorithm_ui/src/components/address_field/row_widths.dart';
import 'package:monorithm_ui/src/l10n/text_script.dart';

import '../../common/mono_tester.dart';

const _cairo = '\u0627\u0644\u0642\u0627\u0647\u0631\u0629';
const _tokyo = '\u6771\u4eac\u90fd';

MonoAddressFieldFormat _format(List<String> lines, {String country = 'DE', Locale? locale}) =>
    MonoAddressFieldFormat(country: country, locale: locale, parts: const [], lines: lines);

List<String> _lines(List<String> lines, Map<String, String> values, {String country = 'DE', String home = 'DE'}) => [
  for (final line in addressLines(
    _format(lines, country: country),
    values,
    home: home,
    countryName: 'Germany',
  ))
    line.text,
];

void main() {
  test('address-field/lines: an empty part leaves no empty line, no sign, and no brackets', () {
    const values = {'name': 'Sam Rivera', 'city': ' Berlin ', 'postalCode': '10115'};
    expect(_lines(['{name}', '{line1}', '{postalCode} {city}'], values), ['Sam Rivera', '10115 Berlin']);
    expect(_lines(['{line1}, {city}', '{city}, {region}', '{city} ({region})'], values), [
      'Berlin',
      'Berlin',
      'Berlin',
    ]);
    expect(_lines(['{city} ({name})', '{city} [{name}, {region}]', '\uff08{name}\uff09'], values), [
      'Berlin (Sam Rivera)',
      'Berlin [Sam Rivera]',
      '\uff08Sam Rivera\uff09',
    ]);
    expect(_lines(['{line1} - {region}', '({line1})', '{city} ({region}) {postalCode}'], values), ['Berlin 10115']);
    // A sign that does not divide two parts belongs to its part.
    expect(_lines(['\u3012{postalCode}', '\u3012{line1}', '{name}, c/o {city}'], values), [
      '\u301210115',
      'Sam Rivera, c/o Berlin',
    ]);
    expect(_lines(['{name}', ''], const {}), isEmpty);
  });

  test('address-field/lines: the name of the country is for a reader in a different country', () {
    const values = {'city': 'Berlin', 'phone': '+4930123456'};
    expect(_lines(['{city}', '{phone}'], values), ['Berlin', '030\u00a0123456']);
    expect(_lines(['{city}', '{phone}'], values, home: 'GH'), ['Berlin', '+49\u00a030\u00a0123456', 'Germany']);
  });

  testWidgets(
    'address-field/lines, address-field/language: the lines have the language and the direction of their text',
    (tester) async {
      late BuildContext context;
      await tester.pumpMono(
        Builder(
          builder: (inner) {
            context = inner;
            return const SizedBox();
          },
        ),
      );
      final format = _format(['{city}', '{postalCode}', '{name}'], country: 'EG', locale: const Locale('ar'));
      const values = {'city': _cairo, 'postalCode': '11511', 'name': 'Sam Rivera'};
      expect(format.linesOf(context, values, locale: const Locale('en', 'GH')), const [
        MonoAddressFieldLine(_cairo, locale: Locale('ar'), textDirection: TextDirection.rtl),
        MonoAddressFieldLine('11511', textDirection: TextDirection.ltr),
        MonoAddressFieldLine('Sam Rivera', textDirection: TextDirection.ltr),
        MonoAddressFieldLine('Egypt', textDirection: TextDirection.ltr),
      ]);
      expect(format.linesOf(context, values, locale: const Locale('en', 'EG')).length, 3);
      final named = MonoAddressFieldFormat(
        country: 'EG',
        name: 'Cairo office',
        parts: format.parts,
        lines: format.lines,
      );
      expect(named.linesOf(context, values).last.text, 'Cairo office');
    },
  );

  test('address-field/language: a text is in the script of a language when it has one of its letters', () {
    const arabic = Locale('ar');
    const japanese = Locale('ja');
    expect(
      [
        isInScriptOf(japanese, _tokyo),
        isInScriptOf(japanese, '\u3042'),
        isInScriptOf(japanese, '\u30a2'),
        isInScriptOf(japanese, '150-0001'),
        isInScriptOf(japanese, 'Tokyo'),
        isInScriptOf(japanese, _cairo),
        isInScriptOf(arabic, _cairo),
        isInScriptOf(arabic, '\u0661\u0662'),
        isInScriptOf(const Locale('de'), 'Berlin'),
        isInScriptOf(const Locale('ko'), '\uc11c\uc6b8'),
        isInScriptOf(const Locale('zh', 'TW'), _tokyo),
        isInScriptOf(const Locale('sr'), 'Beograd'),
        isInScriptOf(const Locale.fromSubtags(languageCode: 'sr', scriptCode: 'Latn'), 'Beograd'),
        // A language with no data: each letter counts.
        isInScriptOf(const Locale('tlh'), 'a'),
        isInScriptOf(const Locale('tlh'), '1'),
      ],
      [true, true, true, false, false, false, true, false, true, true, true, false, true, true, false],
    );
    expect([localeOfText(null, _tokyo), localeOfText(japanese, '1')], [null, null]);
  });

  test('address-field/layout: short parts are in one row, and a row that is not full has no empty space', () {
    List<int> widths(List<double> shares) => [for (final width in rowWidths(shares, 560, 16)) width.round()];
    expect(widths([1, 1 / 2, 1 / 2]), [560, 272, 272]);
    expect(widths([1 / 3, 2 / 3, 1]), [176, 368, 560]);
    expect(widths([1 / 3, 1 / 3, 1 / 3]), [176, 176, 176]);
    expect(widths([1 / 2, 1, 1 / 3]), [560, 560, 560]);
    expect(widths([1 / 2, 2 / 3]), [560, 560]);
    expect(widths([1 / 3, 1 / 3, 1 / 2]), [272, 272, 560]);
    expect(widths([]), isEmpty);
    // A row never needs more than the width.
    for (var width = 480.0; width < 561; width += 0.7) {
      final row = rowWidths([1 / 3, 1 / 3, 1 / 3], width, 16);
      expect(row.reduce((a, b) => a + b) + 32, lessThanOrEqualTo(width));
    }
  });

  test('two values with the same content are equal, and a value shows no address in a log', () {
    const one = MonoAddressFieldValue(country: 'DE', values: {'city': 'Berlin', 'line2': ''});
    const two = MonoAddressFieldValue(country: 'DE', values: {'city': 'Berlin'});
    expect([one, one.hashCode], [two, two.hashCode]);
    expect(one == const MonoAddressFieldValue(country: 'DE', values: {'city': 'Bonn'}), isFalse);
    expect(
      one ==
          const MonoAddressFieldValue(
            country: 'DE',
            values: {'city': 'Berlin'},
            location: MonoAddressFieldArea('North'),
          ),
      isFalse,
    );
    const pin = MonoAddressFieldPin(latitude: 52.5, longitude: 13.4, accuracy: 8);
    expect(pin == const MonoAddressFieldPin(latitude: 52.5, longitude: 13.4), isFalse);
    expect(
      [pin.toMap(), const MonoAddressFieldArea('North').toMap()],
      [
        {'latitude': 52.5, 'longitude': 13.4},
        {'area': 'North'},
      ],
    );
    for (final text in ['$one', '$pin', '${const MonoAddressFieldArea('North')}']) {
      expect(text, isNot(matches('Berlin|52|North')));
    }
  });
}

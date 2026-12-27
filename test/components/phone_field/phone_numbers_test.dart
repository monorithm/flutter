import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/phone_field/phone_numbers.dart';

void main() {
  String? read(String text, [String? region]) {
    final number = parsePhone(text, region);
    return number == null ? null : e164Of(number);
  }

  test('phone-field: a number in the format of its country', () {
    for (final (text, region, value) in [
      ('030 123456', 'DE', '+4930123456'),
      ('(030) 12-34-56', 'DE', '+4930123456'),
      ('30/123456', 'DE', '+4930123456'),
      ('024 123 4567', 'GH', '+233241234567'),
      ('07400 123456', 'GB', '+447400123456'),
      ('(202) 555-0143', 'US', '+12025550143'),
      ('1 202 555 0143', 'US', '+12025550143'),
      ('8 (912) 345-67-89', 'RU', '+79123456789'),
      ('02 1234 5678', 'IT', '+390212345678'),
      ('+49 30 123456', 'GH', '+4930123456'),
      ('+49 (0)30 123456', 'GH', '+4930123456'),
      ('0049 30 123456', 'GH', '+4930123456'),
      ('011 49 30 123456', 'US', '+4930123456'),
      ('tel:+4930123456', null, '+4930123456'),
      ('+800 1234 5678', 'DE', '+80012345678'),
    ]) {
      expect(read(text, region), value, reason: '$text in $region');
    }
  });

  test('phone-field: a text that is not a complete number', () {
    for (final (text, region) in [
      ('', 'DE'),
      ('30', 'GH'),
      ('+', 'DE'),
      ('+49', 'DE'),
      ('+0 30 123456', 'DE'),
      ('+999 30 123456', 'DE'),
      ('call me', 'DE'),
      ('030 123456 ext. 5', 'DE'),
      ('30 123+456', 'DE'),
      ('30 123456', null),
      ('+800 1234', 'DE'),
      ('241 234 567 890 123 456', 'GH'),
    ]) {
      expect(read(text, region), isNull, reason: '$text in $region');
    }
  });

  test('phone-field: the digits of each script, and the signs that do not show', () {
    expect(read('\u0660\u0662\u0664 \u0661\u0662\u0663 \u0664\u0665\u0666\u0667', 'GH'), '+233241234567');
    expect(read('\u202a+49\u00a030\u00a0123456\u202c', 'GH'), '+4930123456');
    expect(read('\uff0b\uff14\uff19 \uff13\uff10 \uff11\uff12\uff13\uff14\uff15\uff16', 'GH'), '+4930123456');
  });

  test('phone-field: the region of a shared code comes from the digits', () {
    for (final (text, region) in [
      ('+1 202 555 0143', 'US'),
      ('+1 416 555 0143', 'CA'),
      ('+1 876 555 0143', 'JM'),
      ('+7 701 234 5678', 'KZ'),
      ('+44 1534 123456', 'JE'),
    ]) {
      expect(parsePhone(text)?.region, region, reason: text);
    }
  });

  test('phone-field: the groups of a number', () {
    expect(nationalGroups(parsePhone('+4930123456')!), '30 123456');
    expect(nationalGroups(parsePhone('+12025550143')!), '202 555 0143');
    expect(internationalGroups(parsePhone('+33612345678')!), '+33 6 12 34 56 78');
    expect(internationalGroups(parsePhone('+80012345678')!), '+800 123 456 78');
  });

  test('phone-field: each country has a code, an example, and digits', () {
    expect(allPhoneCountries.length, greaterThan(240));
    for (final region in allPhoneCountries) {
      final (:min, :max) = digitCounts(region);
      expect(callingCodeOf(region), matches(r'^[1-9]\d{0,2}$'), reason: region);
      expect([min, max], [greaterThan(1), lessThanOrEqualTo(15 - callingCodeOf(region).length)], reason: region);
      expect(min, lessThanOrEqualTo(max), reason: region);
      final example = exampleNumber(region);
      expect(read('+${callingCodeOf(region)} $example'), isNotNull, reason: '$region $example');
    }
  });

  test('phone-field: a number for a reader', () {
    expect(formatPhone('+4930123456', home: 'DE'), '030\u00a0123456');
    expect(formatPhone('+4930123456', home: 'FR'), '+49\u00a030\u00a0123456');
    expect(formatPhone('no number', home: 'FR'), 'no number');
    expect(formatPhone('', home: 'FR'), '');
  });

  test('phone-field: the country of a locale', () {
    expect(localeCountry(const Locale('en', 'GH')), 'GH');
    // The locale of the test program is en_US.
    expect(localeCountry(const Locale('en')), 'US');
  });
}

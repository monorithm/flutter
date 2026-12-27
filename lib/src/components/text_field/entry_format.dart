import 'package:flutter/widgets.dart';

import '../../l10n/localizations.dart';
import '../../l10n/money.dart';
import '../../l10n/true_minus.dart';

/// The rule between the text of a field and its value.
@immutable
abstract class EntryFormat<T> {
  /// Makes a rule.
  const EntryFormat();

  /// True: the text is the value, thus the field always shows the value of the app. False: the field writes the value only
  /// at the end of the edit, and the text of the user stays while the user types.
  bool get isText => false;

  /// The text of [value].
  String write(T value);

  /// The value of [text]. [from] is the last value that the app gave.
  T read(String text, T from);

  /// The keyboard for an edit that starts with [from]. Null: the keyboard of the field.
  TextInputType? keyboardFor(T from) => null;

  /// True for a text that is not a value.
  bool isWrong(String text, T value) => false;

  /// True: a text that is not a value stays with its error, also when the app keeps its value. False: the value of the app
  /// comes back at the end of the edit.
  bool get keepsWrongText => false;

  /// The error of a text that is not a value.
  String wrongText(BuildContext context) => '';

  /// The text that goes to the clipboard. Null: the text of the screen.
  String Function(String text)? get copyText => null;

  /// True when a text that was not a value can be one now: [old] was the rule before.
  bool readsAgain(EntryFormat<T> old) => false;

  /// Changes the text of the user at once, for example takes a country code out of it. [before] is the last text.
  TextEditingValue edit(String before, TextEditingValue now) => now;

  /// Changes the text at the end of the edit, before the field writes the value.
  String leave(String text) => text;

  /// Called at a reset of the form, before the field writes the first value.
  void reset() {}

  /// The value that the form sends.
  Object? formValue(T value) => value;
}

/// The text is the value.
class PlainFormat extends EntryFormat<String> {
  /// Makes the rule.
  const PlainFormat();

  @override
  bool get isText => true;

  @override
  String write(String value) => value;

  @override
  String read(String text, String from) => text;
}

/// The value is an integer of the minor unit of a currency.
class MoneyFormat extends EntryFormat<int?> {
  /// Makes the rule for [currency] in [locale].
  const MoneyFormat(this.currency, this.locale, {this.allowsNegative = false, this.invalidLabel});

  /// The ISO 4217 code.
  final String currency;

  /// The locale of the digits and the signs.
  final Locale locale;

  /// True: the user can type a negative amount.
  final bool allowsNegative;

  /// The error of a text that is not an amount.
  final String Function(String sample)? invalidLabel;

  // The amount of the sample has each decimal digit of the currency: 25.50 EUR, 2,550 JPY, 2.550 KWD.
  static const int _sample = 2550;

  @override
  String write(int? value) => value == null ? '' : MonoMoney.formatMinor(value, currency, locale: locale);

  @override
  int? read(String text, int? from) {
    final minor = MonoMoney.parseMinor(text, currency, locale: locale);
    return minor != null && minor < 0 && !allowsNegative && minor != from ? null : minor;
  }

  /// The user can write a negative amount of the app again, thus the keyboard must have the sign.
  @override
  TextInputType keyboardFor(int? from) =>
      TextInputType.numberWithOptions(decimal: true, signed: allowsNegative || (from ?? 0) < 0);

  @override
  bool get keepsWrongText => true;

  @override
  bool isWrong(String text, int? value) => value == null && text.trim().isNotEmpty;

  @override
  String wrongText(BuildContext context) =>
      (invalidLabel ?? MonoLocalizations.of(context).textFieldNotAmount)(write(_sample));

  @override
  String Function(String text) get copyText => withPlainMinus;

  @override
  bool readsAgain(EntryFormat<int?> old) => old is MoneyFormat && old.currency != currency;

  @override
  bool operator ==(Object other) => other is MoneyFormat && other.currency == currency && other.locale == locale;

  @override
  int get hashCode => Object.hash(currency, locale);
}

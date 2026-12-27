import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/field_surface.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/lead_row.dart';
import 'package:monorithm_ui/src/base/motion.dart';
import 'package:monorithm_ui/src/base/text_entry.dart';
import 'package:monorithm_ui/src/base/option_row.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/combobox/search_box.dart';
import 'package:monorithm_ui/src/components/phone_field/phone_numbers.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';

import '../../common/common_tests.dart';
import '../../common/mac_text_input.dart';

// n/a phone-field/forced-colors: Flutter has no forced colors on Android and iOS.
// n/a phone-field/early-text: only for the web. The program runs before the user can type.
// n/a phone-field/tv: only for a TV.
// n/a phone-field/car: only for a car display.
// n/a phone-field/watch: only for a watch.

const _long = 'A text that is much longer than the space, as a translation can have it';
const _desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);

MonoPhoneField _phone({
  Key? key,
  String label = 'Phone number',
  String? value,
  String? initialValue,
  ValueChanged<String?>? onChanged,
  String? defaultCountry = 'GH',
  ValueChanged<String>? onCountryChanged,
  ValueChanged<bool>? onIncompleteChanged,
  List<String>? countries,
  Locale? locale,
  String? help,
  String? error,
  String? disabledReason,
  bool enabled = true,
  bool isRequired = false,
  String? name,
  ValueChanged<bool>? onFocusChange,
  ValueChanged<bool>? onOpenChanged,
  String? Function(String?)? validator,
}) => MonoPhoneField(
  key: key,
  label: label,
  value: value,
  initialValue: initialValue,
  onChanged: onChanged,
  defaultCountry: defaultCountry,
  onCountryChanged: onCountryChanged,
  onIncompleteChanged: onIncompleteChanged,
  countries: countries,
  locale: locale,
  help: help,
  error: error,
  disabledReason: disabledReason,
  enabled: enabled,
  isRequired: isRequired,
  name: name,
  onFocusChange: onFocusChange,
  onOpenChanged: onOpenChanged,
  validator: validator,
);

/// The number comes first in the page, and the search of an open list comes after it.
final Finder _number = find.byType(EditableText).first;
final Finder _search = find.descendant(of: find.byType(SearchBar), matching: find.byType(EditableText));
final Finder _rows = find.byType(OptionRow);
final Finder _button = find.byWidgetPredicate((widget) => widget is Pressable && widget.source == 'phone-field').first;

const _down = LogicalKeyboardKey.arrowDown;
const _enter = LogicalKeyboardKey.enter;
const _escape = LogicalKeyboardKey.escape;
const _tab = LogicalKeyboardKey.tab;

/// Words from right to left.
class _Arabic extends MonoLocalizations {
  const _Arabic();

  @override
  String phoneFieldIncomplete(String count, int amount, {required String code, required String example}) =>
      '\u0623\u062f\u062e\u0644 $count $code $example';
}

void main() {
  final samples = <String, WidgetBuilder>{
    'plain': (_) => _phone(label: _long, help: _long),
    'value': (_) => _phone(initialValue: '+4930123456'),
    'error': (_) => _phone(initialValue: '+12025550143', error: _long),
    'disabled': (_) => _phone(initialValue: '+447400123456', enabled: false, disabledReason: _long),
  };
  sizeTests('phone-field', samples);
  targetTests('phone-field', samples);
  contrastTests('phone-field', {...samples}..remove('disabled'));

  String text(WidgetTester tester) => tester.widget<EditableText>(_number).controller.text;
  String query(WidgetTester tester) => tester.widget<EditableText>(_search).controller.text;
  String code(WidgetTester tester) =>
      tester.widget<Text>(find.descendant(of: _button, matching: find.byType(Text)).first).data!;
  String nameOf(OptionRow row) => row.label.string.split(', ').first;
  List<OptionRow> rows(WidgetTester tester) => tester.widgetList<OptionRow>(_rows).toList();
  List<String> names(WidgetTester tester) => [for (final row in rows(tester)) nameOf(row)];
  String? active(WidgetTester tester) => rows(tester).where((row) => row.isActive).map(nameOf).firstOrNull;
  bool numberHasFocus(WidgetTester tester) => tester.widget<EditableText>(_number).focusNode.hasPrimaryFocus;
  bool searchHasFocus(WidgetTester tester) => tester.widget<EditableText>(_search).focusNode.hasPrimaryFocus;
  bool buttonHasFocus(WidgetTester tester) => tester.widget<Pressable>(_button).focusNode!.hasPrimaryFocus;
  BoxDecoration box(WidgetTester tester) => tester.widget<SmoothBox>(find.byType(SmoothBox).first).decoration;
  Color line(WidgetTester tester) => (box(tester).border! as Border).top.color;

  Finder option(String name) => find.byWidgetPredicate((widget) => widget is OptionRow && nameOf(widget) == name);

  Future<void> open(WidgetTester tester) async {
    await tester.tap(_button);
    await tester.pumpAndSettle();
  }

  Future<void> find_(WidgetTester tester, String query) async {
    await tester.enterText(_search, query);
    await tester.pump();
  }

  Future<void> write(WidgetTester tester, String text) async {
    await tester.enterText(_number, text);
    await tester.pump();
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  /// Types each character at the caret, as a user does it.
  Future<void> type(WidgetTester tester, String characters, {int? at}) async {
    var caret = at;
    for (final character in characters.split('')) {
      final now = tester.widget<EditableText>(_number).controller.value;
      final place = caret ?? now.text.length;
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: now.text.replaceRange(place, place, character),
          selection: TextSelection.collapsed(offset: place + 1),
        ),
      );
      if (caret != null) caret++;
      await tester.pump();
    }
  }

  /// Moves the focus out of the field.
  Future<void> leave(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
  }

  backTests('phone-field', page: (_) => _phone(), open: open, surface: () => option('Ghana'));
  endTests('phone-field', build: (_) => _phone(), act: (tester) => tester.tap(_button), around: _desktop);

  group('phone-field: the value', () {
    testWidgets('phone-field/value: E.164 for a complete number, and else no value', (tester) async {
      final form = TestForm();
      final changes = <String?>[];
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _phone(name: 'phone', onChanged: changes.add),
        ),
      );
      expect(form.values, {'phone': null});
      await write(tester, '024 123 4567');
      expect(form.values, {'phone': '+233241234567'});
      await write(tester, '024 123 45');
      expect(form.values, {'phone': null});
      await write(tester, '');
      expect(changes, ['+233241234567', null]);
    });

    testWidgets('phone-field/value: the value of the app shows', (tester) async {
      await tester.pumpMono(_phone(value: '+4930123456'));
      expect([code(tester), text(tester)], ['DE +49', '30 123456']);
      await tester.pumpMono(_phone(value: '+33612345678'));
      expect([code(tester), text(tester)], ['FR +33', '6 12 34 56 78']);
      await tester.pumpMono(_phone(value: ''));
      expect([code(tester), text(tester)], ['FR +33', '']);
    });

    testWidgets('phone-field/value: a change to null or to an empty text removes the number', (tester) async {
      for (final number in ['+4930123456', '+4930', '30 1']) {
        for (final empty in [null, '']) {
          await tester.pumpMono(const SizedBox());
          final told = <Object?>[];
          Widget page(String? value) => _phone(
            defaultCountry: 'DE',
            value: value,
            onIncompleteChanged: told.add,
            onCountryChanged: told.add,
            onChanged: told.add,
          );
          await tester.pumpMono(page(number));
          await tester.showKeyboard(_number);
          await leave(tester);
          final wasPartial = number != '+4930123456';
          expect(
            [text(tester), told],
            [
              isNotEmpty,
              wasPartial ? [true] : isEmpty,
            ],
            reason: number,
          );
          expect(find.textContaining('digits after'), wasPartial ? findsOneWidget : findsNothing);
          told.clear();
          await tester.pumpMono(page(empty));
          expect(
            [text(tester), told],
            [
              '',
              wasPartial ? [false] : isEmpty,
            ],
            reason: '$number to $empty',
          );
          expect(find.textContaining('digits after'), findsNothing);
          // Nothing of the old number stays: a different country has nothing to tell.
          told.clear();
          await open(tester);
          await find_(tester, 'france');
          await tester.tap(_rows.first);
          await tester.pumpAndSettle();
          expect(
            [code(tester), text(tester), told],
            [
              'FR +33',
              '',
              ['FR'],
            ],
            reason: '$number to $empty',
          );
        }
      }
    });

    testWidgets('phone-field/value: the text of the user stays when the app gives its own answer back', (tester) async {
      for (final empty in [null, '']) {
        await tester.pumpMono(const SizedBox());
        String? value = '+33612345678';
        Widget page() => _phone(value: value, onChanged: (next) => value = next ?? empty);
        await tester.pumpMono(page());
        await tester.showKeyboard(_number);
        await write(tester, '6 12');
        await tester.pumpMono(page());
        expect([value, text(tester)], [empty, '6 12']);
        await leave(tester);
        await tester.pumpMono(page());
        expect(text(tester), '6 12');
        expect(find.textContaining('digits after'), findsOneWidget);
        await tester.showKeyboard(_number);
        await write(tester, '06 98 76 54 32');
        await tester.pumpMono(page());
        expect([value, text(tester)], ['+33698765432', '06 98 76 54 32']);
      }
    });

    testWidgets('phone-field/value: a different number of the app shows at once, also while the user types', (
      tester,
    ) async {
      await tester.pumpMono(_phone(defaultCountry: 'DE'));
      await tester.showKeyboard(_number);
      await write(tester, '30 1');
      await tester.pumpMono(_phone(defaultCountry: 'DE', value: '+33612345678'));
      expect([code(tester), text(tester), numberHasFocus(tester)], ['FR +33', '6 12 34 56 78', isTrue]);
      await write(tester, '6 12');
      await tester.pumpMono(_phone(defaultCountry: 'DE'));
      expect([code(tester), text(tester)], ['FR +33', '6 12']);
      await tester.pumpMono(_phone(defaultCountry: 'DE', value: '+4930'));
      expect([code(tester), text(tester)], ['FR +33', '+4930']);
      await tester.pumpMono(_phone(defaultCountry: 'DE', value: '+49301'));
      expect(text(tester), '+49301');
    });

    testWidgets('phone-field/value: an app that does not take a number keeps its own', (tester) async {
      final changes = <String?>[];
      await tester.pumpMono(_phone(value: '+4930123456', onChanged: changes.add));
      await tester.showKeyboard(_number);
      await write(tester, '30 1234567');
      expect(changes, ['+49301234567']);
      // The text of the user stays until the end of the edit.
      expect(text(tester), '30 1234567');
      await leave(tester);
      expect(text(tester), '30 123456');
    });

    testWidgets('phone-field/default-country: the value, the country of the app, then the locale', (tester) async {
      await tester.pumpMono(_phone(defaultCountry: null, locale: const Locale('de', 'AT')));
      expect(code(tester), 'AT +43');
      await tester.pumpMono(_phone(key: UniqueKey(), defaultCountry: null));
      expect(code(tester), 'US +1');
      await tester.pumpMono(_phone(key: UniqueKey(), defaultCountry: 'ch'));
      expect(code(tester), 'CH +41');
      await tester.pumpMono(_phone(key: UniqueKey(), initialValue: '+4930123456'));
      expect(code(tester), 'DE +49');
      await tester.pumpMono(_phone(key: UniqueKey(), countries: ['DE', 'AT']));
      expect(code(tester), 'AT +43');
      // The country of the app is not in the list, thus the one of the locale comes before the first of the list.
      await tester.pumpMono(
        _phone(key: UniqueKey(), countries: ['AT', 'DE', 'CH'], defaultCountry: 'FR', locale: const Locale('de', 'CH')),
      );
      expect(code(tester), 'CH +41');
    });

    testWidgets('phone-field/default-country: a code that no country has tells the developer', (tester) async {
      for (final field in [
        _phone(key: UniqueKey(), defaultCountry: 'UK'),
        _phone(key: UniqueKey(), countries: ['DE', 'UK']),
      ]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(field);
        final error = tester.takeException();
        expect(error, isAssertionError);
        expect('$error', contains('"Phone number" does not know the country "UK"'));
      }
    });

    testWidgets('phone-field/international: a code at the start goes to the button at once', (tester) async {
      final told = <Object?>[];
      await tester.pumpMono(_phone(onCountryChanged: told.add, onChanged: told.add));
      await tester.showKeyboard(_number);
      await type(tester, '+49');
      expect([code(tester), text(tester)], ['DE +49', '']);
      await type(tester, '30 123456');
      expect([code(tester), text(tester)], ['DE +49', '30 123456']);
      // Each change of the value comes one time, and the country comes before the value.
      expect([told.first, told.last], ['DE', '+4930123456']);
    });

    testWidgets('phone-field/international: a pasted number replaces the text and selects its country', (tester) async {
      await tester.pumpMono(_phone(initialValue: '+233241234567'));
      await tester.showKeyboard(_number);
      final now = text(tester);
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: '$now+44 7400 123456',
          selection: TextSelection.collapsed(offset: now.length + 15),
        ),
      );
      await tester.pump();
      expect([code(tester), text(tester)], ['GB +44', '7400 123456']);
      expect(tester.widget<EditableText>(_number).controller.selection, const TextSelection.collapsed(offset: 11));
    });

    /// The text after a change of the system in one step, for example a paste. The caret is at [caret], or at the end.
    Future<void> give(WidgetTester tester, String text, {int? caret}) async {
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: caret ?? text.length),
        ),
      );
      await tester.pump();
    }

    testWidgets(
      'phone-field/international: a full number over a number with the same last digits keeps all its digits',
      (tester) async {
        final changes = <String?>[];
        await tester.pumpMono(_phone(initialValue: '+4930123456', onChanged: changes.add));
        await tester.showKeyboard(_number);
        await give(tester, '+4930123456');
        expect([code(tester), text(tester), changes], ['DE +49', '30 123456', isEmpty]);
        await give(tester, '+49 40 123456');
        expect(
          [code(tester), text(tester), changes],
          [
            'DE +49',
            '40 123456',
            ['+4940123456'],
          ],
        );
      },
    );

    testWidgets('phone-field/input: the autofill of a full number replaces the number that the user typed', (
      tester,
    ) async {
      final changes = <String?>[];
      await tester.pumpMono(_phone(defaultCountry: 'GB', onChanged: changes.add));
      await tester.showKeyboard(_number);
      for (final typed in ['07400 123456', '456', '07500 12']) {
        await write(tester, typed);
        await give(tester, '+44 7500 123456');
        expect([code(tester), text(tester), changes.last], ['GB +44', '7500 123456', '+447500123456'], reason: typed);
        await write(tester, '');
      }
    });

    testWidgets('phone-field/international: a full number that comes in one step replaces the text at each place', (
      tester,
    ) async {
      const paste = '+49 30 123456';
      await tester.pumpMono(_phone());
      await tester.showKeyboard(_number);
      for (final (before, start, end) in [
        // At the end, in front, in the middle, and in the place of a part.
        ('24 123 4567', 11, 11),
        ('24 123 4567', 0, 0),
        ('1', 0, 0),
        ('24 123 4567', 3, 3),
        ('24 123 4567', 3, 11),
        ('call the office', 15, 15),
      ]) {
        await write(tester, before);
        await give(tester, before.replaceRange(start, end, paste), caret: start + paste.length);
        expect([code(tester), text(tester)], ['DE +49', '30 123456'], reason: '$before, $start to $end');
        await write(tester, '+233');
        expect([code(tester), text(tester)], ['GH +233', '']);
      }
    });

    testWidgets('phone-field/international: a pasted country code in front of a number keeps the number', (
      tester,
    ) async {
      for (final (before, paste) in [('30 123456', '+49 '), ('123456', '+49 30 '), ('30 123456', '0049 ')]) {
        await tester.pumpMono(_phone(key: UniqueKey(), defaultCountry: 'GB'));
        await tester.showKeyboard(_number);
        await write(tester, before);
        await give(tester, '$paste$before', caret: paste.length);
        expect([code(tester), text(tester)], ['GB +44', '$paste$before']);
        await leave(tester);
        expect([code(tester), text(tester)], ['DE +49', '30 123456'], reason: '$paste$before');
      }
    });

    testWidgets('phone-field/international: a part of a number that comes in one step after a number replaces it', (
      tester,
    ) async {
      await tester.pumpMono(_phone());
      await tester.showKeyboard(_number);
      await write(tester, '24 123 4567');
      await give(tester, '24 123 4567+49 30');
      expect([code(tester), text(tester)], ['DE +49', '30']);
      // With no digits of a number after its code, the text stays.
      await give(tester, '30+49');
      expect([code(tester), text(tester)], ['DE +49', '30+49']);
    });

    testWidgets('phone-field/international: a code in front of a number waits until the user moves away', (
      tester,
    ) async {
      await tester.pumpMono(_phone(defaultCountry: 'DE'));
      await tester.showKeyboard(_number);
      await type(tester, '24 123 4567');
      await type(tester, '+233', at: 0);
      expect([code(tester), text(tester)], ['DE +49', '+23324 123 4567']);
      await leave(tester);
      expect([code(tester), text(tester)], ['GH +233', '24 123 4567']);
    });

    testWidgets('phone-field/international: a number with no country keeps its code', (tester) async {
      final changes = <String?>[];
      await tester.pumpMono(_phone(onChanged: changes.add));
      await tester.showKeyboard(_number);
      await write(tester, '+800 1234 5678');
      await leave(tester);
      expect(changes, ['+80012345678']);
      expect([code(tester), text(tester)], ['GH +233', '+800 123 456 78']);
      expect(find.textContaining('digits after'), findsNothing);
    });

    testWidgets('phone-field/international: a shared code gets the country of its digits', (tester) async {
      await tester.pumpMono(_phone());
      await tester.showKeyboard(_number);
      await type(tester, '+1');
      expect(code(tester), 'US +1');
      await type(tester, '4165550143');
      await leave(tester);
      expect([code(tester), text(tester)], ['CA +1', '416 555 0143']);
    });

    testWidgets('phone-field/international: a country that shares its form of the numbers stays', (tester) async {
      // Their numbers are also numbers of FI, NO, GB, GP, MA, AU, and IT.
      for (final region in ['AX', 'SJ', 'IM', 'MF', 'EH', 'CX', 'VA']) {
        for (final countries in [
          null,
          [region],
          ['DE', region],
        ]) {
          await tester.pumpMono(const SizedBox());
          final told = <Object?>[];
          await tester.pumpMono(
            _phone(defaultCountry: region, countries: countries, onCountryChanged: told.add, onChanged: told.add),
          );
          final sample = exampleNumber(region);
          await tester.showKeyboard(_number);
          await write(tester, sample);
          await leave(tester);
          expect([code(tester), text(tester)], [startsWith('$region +'), sample], reason: '$region in $countries');
          expect(told, [e164Of(parsePhone(sample, region)!)], reason: '$region in $countries');
          expect(
            find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == MonoIcons.error),
            findsNothing,
          );
        }
      }
    });

    testWidgets('phone-field/international: a free number of a shared code in a field with some countries', (
      tester,
    ) async {
      for (final (countries, first, after) in [
        (['CA'], 'CA +1', 'CA +1'),
        (['CA', 'DE'], 'DE +49', 'CA +1'),
        (['JM', 'US', 'DE'], 'DE +49', 'US +1'),
      ]) {
        await tester.pumpMono(const SizedBox());
        final changes = <String?>[];
        await tester.pumpMono(_phone(countries: countries, defaultCountry: 'DE', onChanged: changes.add));
        expect(code(tester), first);
        await tester.showKeyboard(_number);
        await write(tester, '+1 800 234 5678');
        await leave(tester);
        expect(
          [code(tester), text(tester), changes],
          [
            after,
            '800 234 5678',
            ['+18002345678'],
          ],
        );
      }
    });

    testWidgets('phone-field/international: a new list of the countries applies to the number', (tester) async {
      const german = '+4930123456';
      for (final isControlled in [false, true]) {
        await tester.pumpMono(const SizedBox());
        final form = TestForm();
        final told = <Object?>[];
        String? value = german;
        Widget page(List<String>? countries) => FormScope(
          registry: form,
          child: _phone(
            name: 'phone',
            defaultCountry: 'AT',
            value: isControlled ? value : null,
            initialValue: isControlled ? null : german,
            countries: countries,
            onCountryChanged: told.add,
            onIncompleteChanged: told.add,
            onChanged: (next) => told.add(value = next),
          ),
        );
        await tester.pumpMono(page(null));
        // The country of the number is in the new list.
        await tester.pumpMono(page(['CH', 'DE']));
        await tester.pump();
        expect([code(tester), text(tester), told], ['DE +49', '30 123456', isEmpty]);
        // It is not in the list. The number stays the same number, but the form does not send it.
        await tester.pumpMono(page(['AT', 'CH']));
        await tester.pump();
        expect(
          [code(tester), text(tester), told],
          [
            'AT +43',
            '+49 30 123456',
            ['AT', true, null],
          ],
        );
        expect(form.check(), isFalse);
        await tester.pumpMono(page(['AT', 'CH']));
        expect(
          [text(tester), form.values],
          [
            '+49 30 123456',
            {'phone': null},
          ],
        );
        expect(find.text(const MonoLocalizations().phoneFieldOtherCountry), findsOneWidget);
        // It is in the list again.
        told.clear();
        await tester.pumpMono(page(['DE', 'CH']));
        await tester.pump();
        expect(
          [code(tester), text(tester), told],
          [
            'DE +49',
            '30 123456',
            ['DE', false, german],
          ],
        );
        expect(form.check(), isTrue);
        expect(
          [form.values, find.text(const MonoLocalizations().phoneFieldOtherCountry)],
          [
            {'phone': german},
            findsNothing,
          ],
        );
      }
    });

    testWidgets('phone-field/international: a new list of the countries, for an empty field and a part of a number', (
      tester,
    ) async {
      final told = <Object?>[];
      Widget page(List<String>? countries) => _phone(
        defaultCountry: 'FR',
        countries: countries,
        onCountryChanged: told.add,
        onIncompleteChanged: told.add,
        onChanged: told.add,
      );
      await tester.pumpMono(page(null));
      await tester.pumpMono(page(['CH', 'DE']));
      await tester.pump();
      // The locale of the test is en_US, thus the first country of the list comes.
      expect(
        [code(tester), text(tester), told],
        [
          'DE +49',
          '',
          ['DE'],
        ],
      );
      await tester.pumpMono(page(['CH', 'FR']));
      await tester.pump();
      expect(
        [code(tester), told],
        [
          'FR +33',
          ['DE', 'FR'],
        ],
      );
      await tester.showKeyboard(_number);
      await write(tester, '6 12');
      told.clear();
      await tester.pumpMono(page(['CH', 'DE']));
      await tester.pump();
      expect(
        [code(tester), text(tester), told],
        [
          'DE +49',
          '+33 6 12',
          ['DE'],
        ],
      );
      await tester.pumpMono(page(null));
      await tester.pump();
      expect(
        [code(tester), text(tester), told],
        [
          'FR +33',
          '612',
          ['DE', 'FR'],
        ],
      );
      // The value and the list are new in the same build.
      told.clear();
      await tester.pumpMono(_phone(countries: ['CH'], value: '+41446681800', onChanged: told.add));
      await tester.pump();
      expect([code(tester), text(tester), told], ['CH +41', '44 668 18 00', isEmpty]);
    });

    testWidgets('phone-field/international: a country that the app does not accept', (tester) async {
      final changes = <String?>[];
      await tester.pumpMono(_phone(countries: ['DE', 'AT'], onChanged: changes.add));
      await tester.showKeyboard(_number);
      await write(tester, '+33 6 12 34 56 78');
      await leave(tester);
      expect(changes, isEmpty);
      expect([code(tester), text(tester)], ['AT +43', '+33 6 12 34 56 78']);
      expect(find.text(const MonoLocalizations().phoneFieldOtherCountry), findsOneWidget);
    });

    testWidgets('phone-field/signs: spaces, brackets, the national prefix, and hidden signs', (tester) async {
      final changes = <String?>[];
      await tester.pumpMono(_phone(defaultCountry: 'DE', onChanged: changes.add));
      for (final typed in [
        '(030) 123-456',
        '\u202d030\u00a0123456\u202c',
        '\u0660\u0663\u0660 \u0661\u0662\u0663\u0664\u0665\u0666',
      ]) {
        await write(tester, typed);
        expect(changes, ['+4930123456'], reason: typed);
        changes.clear();
        await write(tester, '');
        changes.clear();
      }
    });

    testWidgets('phone-field/format: only when the focus goes away', (tester) async {
      await tester.pumpMono(_phone(defaultCountry: 'DE'));
      await tester.showKeyboard(_number);
      await type(tester, '030123456');
      expect(text(tester), '030123456');
      await leave(tester);
      expect(text(tester), '30 123456');
      await tester.showKeyboard(_number);
      await write(tester, '03(0');
      await leave(tester);
      expect(text(tester), '03(0');
    });
  });

  group('phone-field: the country', () {
    testWidgets('phone-field/country-button: the region, the code, and the height of the box', (tester) async {
      await tester.pumpMono(_phone(), around: _desktop);
      expect(code(tester), 'GH +233');
      final outer = tester.getRect(find.byType(SmoothBox).first);
      final inner = tester.getRect(_button);
      expect(inner.height, outer.height);
      // The line is inside the border of the box.
      final mono = tester.element(_button).mono;
      final line = Rect.fromLTRB(inner.width, 1, inner.width + 1, outer.height - 1);
      expect(find.byType(LeadRow), paints..rect(rect: line, color: mono.color.line));
      final semantics = tester.getSemantics(_button);
      expect(semantics.label, 'Country of the phone number: Ghana, +233. Change the country.');
      expect(semantics.flagsCollection.isButton, isTrue);
    });

    testWidgets('text/user-size: the button goes above the number when the sample does not fit next to it', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        for (final number in ['', '+4915123456789', '+233241234567']) {
          for (final (width, size, isAbove) in [
            (Windows.phone, 1.0, false),
            (Windows.narrow, 1.0, false),
            (Windows.narrow, 2.0, true),
            (Windows.phone, 3.0, true),
          ]) {
            final reason = '"$number", $width, $size, $direction';
            await tester.pumpMono(
              _phone(key: UniqueKey(), defaultCountry: 'DE', initialValue: number),
              around: Around(size: width, textSize: size, direction: direction),
            );
            await tester.pump();
            expect(tester.takeException(), isNull, reason: reason);
            final outer = tester.getRect(find.byType(SmoothBox).first);
            final button = tester.getRect(_button);
            final input = tester.getRect(_number);
            expect(button.bottom <= input.top, isAbove, reason: reason);
            // The user sees the full number, and also the full sample.
            expect(tester.state<EditableTextState>(_number).renderEditable.maxScrollExtent, 0, reason: reason);
            if (number.isEmpty) {
              final sample = tester.renderObject<RenderParagraph>(
                find.descendant(of: find.text(exampleNumber('DE')), matching: find.byType(RichText)),
              );
              expect(sample.didExceedMaxLines, isFalse, reason: reason);
            }
            // The border or the line has 1 px, and the padding of the contract is 10 px.
            final isLtr = direction == TextDirection.ltr;
            final space = isLtr
                ? input.left - (isAbove ? outer.left : button.right)
                : (isAbove ? outer.right : button.left) - (input.right - TextEntry.caretSpace);
            expect(space, moreOrLessEquals(11), reason: reason);
            if (isAbove) {
              // The text of the button starts at the same place.
              final name = tester.getRect(find.descendant(of: _button, matching: find.byType(RichText)).first);
              expect(
                isLtr ? name.left - outer.left : outer.right - name.right,
                moreOrLessEquals(space),
                reason: reason,
              );
              expect([button.left, button.top, button.right], [outer.left, outer.top, outer.right], reason: reason);
              expect(button.height, greaterThanOrEqualTo(44), reason: reason);
              expect(outer.bottom - button.bottom, greaterThanOrEqualTo(44), reason: reason);
            } else {
              expect(button.height, outer.height, reason: reason);
            }
          }
        }
      }
    });

    testWidgets('text/user-size: a new text size during the edit keeps the focus and the number', (tester) async {
      Future<void> pump(double size) => tester.pumpMono(
        _phone(defaultCountry: 'DE'),
        around: Around(size: Windows.narrow, textSize: size),
      );
      await pump(1);
      await tester.showKeyboard(_number);
      await write(tester, '1512 34');
      final heights = <double>[];
      for (final size in [1.0, 2.0, 1.0]) {
        await pump(size);
        await tester.pumpAndSettle();
        heights.add(tester.getSize(find.byType(SmoothBox).first).height);
        expect([text(tester), numberHasFocus(tester)], ['1512 34', isTrue], reason: '$size');
      }
      expect([heights.first, heights.last], [44, 44]);
      expect(heights[1], greaterThan(88));
      // The list opens from the button above the number.
      await pump(2);
      await open(tester);
      expect(searchHasFocus(tester), isTrue);
    });

    testWidgets('text/user-size: with more space between the letters, the sample is also complete', (tester) async {
      tester.useTextOptions();
      final places = <bool>{};
      for (var width = 200.0; width <= 480; width += 20) {
        await tester.pumpMono(
          SizedBox(
            width: width,
            child: _phone(key: UniqueKey(), defaultCountry: 'DE'),
          ),
          around: _desktop,
        );
        await tester.pump();
        final sample = tester.renderObject<RenderParagraph>(
          find.descendant(of: find.text(exampleNumber('DE')), matching: find.byType(RichText)),
        );
        expect(sample.didExceedMaxLines, isFalse, reason: '$width px');
        places.add(tester.getRect(_button).bottom <= tester.getRect(_number).top);
      }
      expect(places, {true, false}, reason: 'the button is above the number in a small width only');
    });

    testWidgets('text/user-size: fields in a narrow row do not go out of it, and the button wraps', (tester) async {
      for (final (count, size) in [(3, 1.0), (3, 2.0), (5, 1.0), (1, 3.0)]) {
        await tester.pumpMono(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var index = 0; index < count; index++)
                Expanded(
                  child: _phone(label: '$index', help: ''),
                ),
            ],
          ),
          around: Around(size: Windows.narrow, textSize: size),
        );
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$count fields, $size');
        final name = tester.renderObject<RenderParagraph>(
          find.descendant(of: _button, matching: find.byType(RichText)).first,
        );
        expect(name.didExceedMaxLines, isFalse, reason: '$count fields, $size');
      }
    });

    testWidgets('phone-field/country-button: a key opens the list with its character', (tester) async {
      final moments = await tester.pumpMono(_phone(), around: _desktop);
      tester.widget<Pressable>(_button).focusNode!.requestFocus();
      await tester.pump();
      // The second key comes before the search has the focus.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyU);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.pumpAndSettle();
      expect([query(tester), active(tester)], ['uk', 'United Kingdom']);
      expect(moments.map((event) => event.moment), [MonoMoment.open]);
      await press(tester, _enter);
      expect([code(tester), numberHasFocus(tester)], ['GB +44', true]);
    });

    testWidgets('phone-field/list: a directional pad and a game controller also select the country', (tester) async {
      for (final key in [LogicalKeyboardKey.select, LogicalKeyboardKey.gameButtonA]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(_phone(), around: _desktop);
        tester.widget<Pressable>(_button).focusNode!.requestFocus();
        await tester.pump();
        await press(tester, key);
        await tester.enterText(_search, 'sweden');
        await tester.pumpAndSettle();
        await press(tester, key);
        expect([code(tester), numberHasFocus(tester)], ['SE +46', true], reason: '$key');
      }
    });

    testWidgets('phone-field/list: names, codes, and a check for the selected country', (tester) async {
      await tester.pumpMono(_phone(countries: ['CH', 'SE', 'GH', 'AX', 'DE']), around: _desktop);
      await open(tester);
      expect(names(tester), ['\u00c5land Islands', 'Germany', 'Ghana', 'Sweden', 'Switzerland']);
      expect(find.text('+233'), findsOneWidget);
      expect(find.text('5 countries'), findsOneWidget);
      final check = find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == MonoIcons.check);
      expect(find.ancestor(of: check, matching: option('Ghana')), findsOneWidget);
      expect(check, findsOneWidget);
    });

    testWidgets('phone-field/list: the selected country is in view when the list opens', (tester) async {
      for (final around in [_desktop, const Around()]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(_phone(defaultCountry: 'ZW'), around: around);
        await open(tester);
        expect(option('Zimbabwe').hitTestable(), findsOneWidget, reason: '$around');
      }
    });

    testWidgets('phone-field/search: the name, the code, the region, and the short name', (tester) async {
      await tester.pumpMono(_phone(), around: _desktop);
      await open(tester);
      expect(searchHasFocus(tester), isTrue);
      final look = tester.widget<SmoothBox>(
        find.descendant(of: find.byType(SearchBar), matching: find.byType(SmoothBox)).first,
      );
      expect((look.decoration.border! as Border).top.color, tester.element(_number).mono.color.ring);
      for (final (query, first) in [
        ('united k', 'United Kingdom'),
        ('GB', 'United Kingdom'),
        ('UK', 'United Kingdom'),
        ('usa', 'United States'),
        ('UAE', 'United Arab Emirates'),
        ('india', 'India'),
        ('+49', 'Germany'),
        ('49', 'Germany'),
        ('+1', 'United States'),
        ('+ 233', 'Ghana'),
        ('\u0662\u0663\u0663', 'Ghana'),
        ('cote', 'C\u00f4te d\u2019Ivoire'),
        ('cote divoire', 'C\u00f4te d\u2019Ivoire'),
        ("cote d'ivoire", 'C\u00f4te d\u2019Ivoire'),
        // The names that people type, and that do not show.
        ('Ivory Coast', 'C\u00f4te d\u2019Ivoire'),
        ('Turkey', 'T\u00fcrkiye'),
        ('czech republic', 'Czechia'),
        ('Trinidad and Tobago', 'Trinidad & Tobago'),
        ('bosnia and h', 'Bosnia & Herzegovina'),
        ('Saint Lucia', 'St. Lucia'),
        ('st lucia', 'St. Lucia'),
        ('US Virgin Islands', 'U.S. Virgin Islands'),
        ('Saint Vincent and the Grenadines', 'St. Vincent & Grenadines'),
      ]) {
        await find_(tester, query);
        expect(names(tester).first, first, reason: query);
      }
      await find_(tester, '+4');
      expect([find.text('+49'), find.text('+233')], [findsWidgets, findsNothing]);
      await find_(tester, 'qqq');
      await tester.pumpAndSettle();
      expect(_rows, findsNothing);
      expect(find.text(const MonoLocalizations().phoneFieldEmpty), findsOneWidget);
    });

    testWidgets('phone-field/select: the focus goes to the number, and the typed number stays', (tester) async {
      final countries = <String>[];
      final changes = <String?>[];
      await tester.pumpMono(
        _phone(onCountryChanged: countries.add, onChanged: changes.add),
        around: _desktop,
      );
      await tester.showKeyboard(_number);
      await write(tester, '30 123456');
      changes.clear();
      await open(tester);
      await find_(tester, 'germ');
      await tester.click(option('Germany'));
      // The next key is for the number, also while the list fades out.
      await tester.pump();
      expect(numberHasFocus(tester), isTrue);
      await type(tester, '7');
      await tester.pumpAndSettle();
      expect(
        [code(tester), text(tester), countries, changes.last],
        [
          'DE +49',
          '30 1234567',
          ['DE'],
          '+49301234567',
        ],
      );
    });

    testWidgets('phone-field/select: a quick double press on the button selects no country', (tester) async {
      for (final wait in [30, 150, 250]) {
        await tester.pumpMono(const SizedBox());
        final countries = <String>[];
        final moments = await tester.pumpMono(_phone(onCountryChanged: countries.add));
        final place = tester.getCenter(_button);
        await tester.tapAt(place);
        await tester.pump();
        await tester.pump(Duration(milliseconds: wait));
        await tester.tapAt(place);
        await tester.pumpAndSettle();
        expect([countries, code(tester)], [isEmpty, 'GH +233'], reason: '$wait ms');
        expect(moments.map((event) => event.moment), [MonoMoment.open]);
        expect(_rows, findsWidgets);
      }
    });

    testWidgets('phone-field/select: after Escape, the button has the focus', (tester) async {
      for (final around in [_desktop, const Around()]) {
        await tester.pumpMono(const SizedBox());
        final countries = <String>[];
        await tester.pumpMono(_phone(onCountryChanged: countries.add), around: around);
        await open(tester);
        await find_(tester, 'germ');
        await press(tester, _escape);
        expect([_rows, buttonHasFocus(tester), countries], [findsNothing, true, isEmpty], reason: '$around');
      }
    });

    testWidgets('phone-field/layer: above a dialog, a press outside closes only the list', (tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpMono(const SizedBox(), around: _desktop, navigatorKey: key);
      final sheet = showMonoSheet<void>(
        context: key.currentContext!,
        title: 'Contact',
        // The line of the error is below the box.
        builder: (_) => _phone(initialValue: '+4930123456', error: 'An account with this number exists.'),
      );
      await tester.pumpAndSettle();
      await open(tester);
      expect(_rows.hitTestable(), findsWidgets);
      await tester.click(_number);
      await tester.pumpAndSettle();
      expect(find.text('Contact'), findsOneWidget);
      if (_rows.evaluate().isEmpty) await open(tester);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect([_rows, find.text('Contact')], [findsNothing, findsOneWidget]);
      key.currentState!.pop();
      await tester.pumpAndSettle();
      await sheet;
    });

    testWidgets(
      'with the largest text, the placeholder of the search has two lines, and the text of the user has all',
      (tester) async {
        const around = Around(size: Size(320, 640), textSize: 3);
        final words = const MonoLocalizations().phoneFieldSearch;
        await tester.pumpMono(const MonoPhoneField(label: 'Phone'), around: around);
        await open(tester);
        final placeholder = find.descendant(of: find.byType(SearchBar), matching: find.text(words));
        final text = tester.renderObject<RenderParagraph>(
          find.descendant(of: placeholder, matching: find.byType(RichText)),
        );
        final line = text.getFullHeightForCaret(const TextPosition(offset: 0));
        expect((text.didExceedMaxLines, (text.size.height / line).round()), (true, 2));
        final bar = tester.getRect(find.byType(SearchBar));
        final shown = tester.getRect(placeholder);
        expect(bar.expandToInclude(shown), bar, reason: 'Each line shows');
        expect(tester.semanticsOf(_search).label, words, reason: 'A screen reader gets the full text');
        await tester.enterText(_search, words);
        await tester.pumpAndSettle();
        expect(tester.renderObject<RenderBox>(_search).size.height, greaterThan(2.5 * line));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('phone-field/screen: a search of the full window, or a list of 320 px', (tester) async {
      const phone = Around(padding: EdgeInsets.only(top: 40, bottom: 20));
      await tester.pumpMono(_phone(), around: phone);
      await open(tester);
      expect(tester.getRect(find.byType(SearchBar)).top, 40);
      expect(tester.getRect(_rows.first).width, greaterThan(300));
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(SizedBox(width: 400, child: _phone()), around: _desktop);
      await open(tester);
      final surface = tester.getRect(find.byType(RaisedBox));
      final field = tester.getRect(find.byType(SmoothBox).first);
      expect([surface.width, surface.top, surface.left], [320, field.bottom + 4, field.left]);
    });

    testWidgets('phone-field/screen: a long text in the search scrolls, and the message stays above the keyboard', (
      tester,
    ) async {
      const small = Around(size: Windows.narrow, textSize: 2, keyboard: 260);
      for (final (around, half) in [
        // The free height is 640 - 260 px.
        (small, 190),
        (small.copyWith(direction: TextDirection.rtl), 190),
        // The list is a layer of 400 px at most.
        (const Around(size: Windows.tablet, textSize: 2), 200),
        (_desktop.copyWith(textSize: 2), 200),
      ]) {
        for (final length in [120, 200]) {
          final reason = '$length characters, $around';
          await tester.pumpMono(const SizedBox());
          await tester.pumpMono(_phone(), around: around, alignment: Alignment.topCenter);
          await open(tester);
          await find_(tester, ('$_long ' * 3).substring(0, length));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: reason);
          expect(tester.getRect(find.byType(SearchBar)).height, lessThanOrEqualTo(half), reason: reason);
          // The user can read all of the message.
          final message = find.textContaining('No country matches');
          await tester.drag(
            find.ancestor(of: message, matching: find.byType(Scrollable)).first,
            const Offset(0, -2000),
          );
          await tester.pumpAndSettle();
          final layer = find.byType(RaisedBox);
          final end = around.keyboard > 0 ? around.size.height - around.keyboard : tester.getRect(layer).bottom;
          expect(tester.getRect(message).bottom, lessThanOrEqualTo(end), reason: reason);
          expect(searchHasFocus(tester), isTrue, reason: reason);
        }
      }
    });
  });

  group('phone-field: the errors', () {
    final incomplete = find.textContaining('digits after +49');

    testWidgets('phone-field/error-timing: at the end of the edit, and never while the user types', (tester) async {
      await tester.pumpMono(_phone(defaultCountry: 'FR'));
      await tester.showKeyboard(_number);
      await type(tester, '6 12');
      expect(find.textContaining('9 digits'), findsNothing);
      await leave(tester);
      expect(find.textContaining('9 digits'), findsOneWidget);
      await tester.showKeyboard(_number);
      await type(tester, '34 56 7');
      expect(find.textContaining('9 digits'), findsOneWidget);
      await type(tester, '8');
      await tester.pumpAndSettle();
      expect(find.textContaining('9 digits'), findsNothing);
      // The next key does not bring the error back.
      await write(tester, '6 12');
      expect(find.textContaining('9 digits'), findsNothing);
    });

    testWidgets('phone-field/error-timing: a press on the button of the field gives no error', (tester) async {
      await tester.pumpMono(_phone(defaultCountry: 'FR'), around: _desktop);
      await tester.showKeyboard(_number);
      await type(tester, '6 12');
      await open(tester);
      await press(tester, _escape);
      expect(find.textContaining('9 digits'), findsNothing);
      await leave(tester);
      expect(find.textContaining('9 digits'), findsOneWidget);
    });

    testWidgets('phone-field/error-timing: the error waits for the end of the press', (tester) async {
      await tester.pumpMono(
        Column(
          children: [
            _phone(),
            const MonoTextField(label: 'Name'),
          ],
        ),
      );
      await tester.showKeyboard(_number);
      await type(tester, '6 12');
      final gesture = await tester.startGesture(tester.getCenter(find.byType(EditableText).last));
      tester.widget<EditableText>(find.byType(EditableText).last).focusNode.requestFocus();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.textContaining('9 digits'), findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.textContaining('9 digits'), findsOneWidget);
    });

    testWidgets('phone-field/error-timing: an error of the app is not for a part of a number', (tester) async {
      const error = 'An account with this number exists.';
      await tester.pumpMono(_phone(initialValue: '+33612345678', error: error));
      expect(find.text(error), findsOneWidget);
      await tester.showKeyboard(_number);
      await type(tester, '\u0020');
      await write(tester, '6 12');
      await tester.pumpAndSettle();
      expect(find.text(error), findsNothing);
      // The next key does not bring it back.
      await write(tester, '6 123');
      await tester.pumpAndSettle();
      expect(find.text(error), findsNothing);
    });

    testWidgets('phone-field/incomplete: the app knows it one time, and before the value', (tester) async {
      final told = <Object?>[];
      await tester.pumpMono(_phone(defaultCountry: 'FR', onIncompleteChanged: told.add, onChanged: told.add));
      await tester.showKeyboard(_number);
      await type(tester, '61234567');
      expect(told, [true]);
      await type(tester, '8');
      expect(told, [true, false, '+33612345678']);
      told.clear();
      await write(tester, '24');
      expect(told, [true, null]);
      told.clear();
      await write(tester, '');
      expect(told, [false]);
    });

    testWidgets('phone-field/incomplete: a value of the app that is not complete', (tester) async {
      final told = <bool>[];
      await tester.pumpMono(_phone(value: '+4930', onIncompleteChanged: told.add));
      expect(
        [text(tester), told],
        [
          '+4930',
          [true],
        ],
      );
      await tester.pumpMono(_phone(value: '+4930123456', onIncompleteChanged: told.add));
      expect(
        [text(tester), told],
        [
          '30 123456',
          [true, false],
        ],
      );
    });

    testWidgets('phone-field/incomplete: the form does not send', (tester) async {
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _phone(defaultCountry: 'DE', name: 'phone', initialValue: '30'),
        ),
      );
      expect(incomplete, findsNothing);
      expect(form.check(), isFalse);
      await tester.pumpAndSettle();
      expect(incomplete, findsOneWidget);
      form.fields.single.takeFocus();
      await tester.pump();
      expect(numberHasFocus(tester), isTrue);
      await write(tester, '');
      expect(form.check(), isTrue);
    });

    testWidgets('phone-field/error-text: a line does not break in the number of an example', (tester) async {
      await tester.pumpMono(
        _phone(defaultCountry: 'DE'),
        around: const Around(size: Windows.narrow, textSize: 2),
      );
      await tester.showKeyboard(_number);
      // The help, and then the error in its place.
      for (final error in [false, true]) {
        if (error) {
          await write(tester, '1');
          await leave(tester);
          expect(incomplete, findsOneWidget);
        }
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: find.textContaining('3456789.'), matching: find.byType(RichText)),
        );
        final written = paragraph.text.toPlainText();
        final start = written.indexOf('1512');
        final boxes = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: start, extentOffset: start + '1512 3456789'.length),
        );
        expect({for (final box in boxes) box.top}, hasLength(1), reason: written);
      }
    });

    testWidgets('phone-field/error-text: the digits, an example, the icon, and the colors', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpMono(_phone(defaultCountry: 'FR'));
      await tester.showKeyboard(_number);
      await write(tester, '6');
      await leave(tester);
      const message = 'Enter 9 digits after +33. For example, 6\u00a012\u00a034\u00a056\u00a078.';
      expect(find.text(message), findsOneWidget);
      final mono = tester.element(_number).mono;
      expect(line(tester), mono.color.danger);
      expect(find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == MonoIcons.error), findsOneWidget);
      final node = tester.getSemantics(_number);
      expect('${node.label} ${node.hint}', contains(message));
      await tester.pumpMono(_phone(key: UniqueKey(), defaultCountry: 'DE', initialValue: '3'));
      await tester.showKeyboard(_number);
      await leave(tester);
      // Germany has numbers of 4 to 13 digits, thus the sample gives the count.
      expect(find.text('Enter 11 digits after +49. For example, 1512\u00a03456789.'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('phone-field/error-text: the error is true for each number of digits', (tester) async {
      for (final (region, digits, message) in [
        ('GB', '7400 1234', 'Enter 7, 9, or 10 digits after +44. For example, 7400\u00a0123456.'),
        ('BZ', '222 12345', 'Enter 7 or 11 digits after +501. For example, 622\u00a01234.'),
      ]) {
        await tester.pumpMono(_phone(key: UniqueKey(), defaultCountry: region));
        await tester.showKeyboard(_number);
        await write(tester, digits);
        await leave(tester);
        expect(find.textContaining('Enter '), findsOneWidget);
        expect(tester.widget<Text>(find.textContaining('Enter ')).data, message);
      }
    });

    testWidgets('phone-field/error-text: a part of a number with the shared code of an accepted country', (
      tester,
    ) async {
      await tester.pumpMono(_phone(countries: ['DE', 'CA'], defaultCountry: 'DE'));
      await tester.showKeyboard(_number);
      await write(tester, '+1 416 555');
      await leave(tester);
      expect([code(tester), text(tester)], ['CA +1', '416555']);
      expect(find.textContaining('Enter 7 or 10 digits after +1.'), findsOneWidget);
      // The first digits are only of a country that is not in the list.
      await write(tester, '+1 268 555');
      await leave(tester);
      expect([code(tester), text(tester)], ['CA +1', '+1 268 555']);
      expect(find.text(const MonoLocalizations().phoneFieldOtherCountry), findsOneWidget);
      // The first digits are of Finland, but also of the Aland Islands.
      await tester.pumpMono(_phone(key: UniqueKey(), countries: ['AX', 'DE'], defaultCountry: 'DE'));
      await tester.showKeyboard(_number);
      await write(tester, '+358 41');
      await leave(tester);
      expect([code(tester), text(tester)], ['AX +358', '41']);
      expect(find.textContaining('digits after +358.'), findsOneWidget);
    });
  });

  group('phone-field: the platform', () {
    testWidgets('phone-field/input: the phone keys, the autofill, and a paste', (tester) async {
      await tester.pumpMono(_phone());
      final entry = tester.widget<EditableText>(_number);
      expect([entry.keyboardType, entry.autocorrect], [TextInputType.phone, false]);
      expect(entry.autofillHints!.first, AutofillHints.telephoneNumberNational);
      await tester.showKeyboard(_number);
      // The autofill of a full number selects its country.
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(text: '+4930123456', selection: TextSelection.collapsed(offset: 11)),
      );
      await tester.pump();
      expect([code(tester), text(tester)], ['DE +49', '30123456'.replaceFirst('30', '30 ')]);
    });

    testWidgets('phone-field/input: iOS reads only the first hint', (tester) async {
      await tester.pumpMono(_phone());
      expect(tester.widget<EditableText>(_number).autofillHints!.first, AutofillHints.telephoneNumber);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('phone-field/input: the bar of an iPhone goes to the next text, or it closes the keyboard', (
      tester,
    ) async {
      const around = Around(keyboard: 300);
      const name = MonoTextField(label: 'Name');
      final form = TestForm();
      for (final (page, label) in [
        (const MonoPhoneField(label: 'Phone'), 'Done'),
        (
          Column(
            children: [
              const MonoPhoneField(label: 'Phone'),
              MonoButton(onPressed: () {}, child: const Text('Help')),
              name,
            ],
          ),
          'Next',
        ),
        // The text comes before the field.
        (
          const Column(
            children: [
              name,
              MonoPhoneField(label: 'Phone'),
            ],
          ),
          'Done',
        ),
        (
          const Column(
            children: [
              MonoPhoneField(label: 'Phone'),
              MonoTextField(label: 'Name', enabled: false),
            ],
          ),
          'Done',
        ),
        (
          const Column(
            children: [
              MonoPhoneField(label: 'Phone'),
              MonoTextField(label: 'Name', readOnly: true),
            ],
          ),
          'Done',
        ),
        // The text after the form is not a part of it.
        (
          Column(
            children: [
              FormScope(
                registry: form,
                child: const MonoPhoneField(label: 'Phone'),
              ),
              name,
            ],
          ),
          'Done',
        ),
        (
          FormScope(
            registry: form,
            child: const Column(
              children: [
                MonoPhoneField(label: 'Phone'),
                name,
              ],
            ),
          ),
          'Next',
        ),
        (
          const Column(
            children: [
              MonoPhoneField(label: 'Phone', textInputAction: TextInputAction.done),
              name,
            ],
          ),
          'Done',
        ),
      ]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(page, around: around);
        final entry = find.descendant(of: find.byType(MonoPhoneField), matching: find.byType(EditableText));
        await tester.showKeyboard(entry);
        await tester.pumpAndSettle();
        expect(find.text(label), findsOneWidget, reason: '$page');
        expect(find.text(label == 'Next' ? 'Done' : 'Next'), findsNothing);
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(tester.widget<EditableText>(entry).focusNode.hasFocus, isFalse);
        final other = find.descendant(of: find.byType(MonoTextField), matching: find.byType(EditableText));
        final next = other.evaluate().isEmpty ? null : tester.widget<EditableText>(other).focusNode;
        expect(next?.hasFocus ?? false, label == 'Next', reason: '$page');
        await tester.pump(const Duration(seconds: 1));
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('phone-field/input: the bar of an iPhone follows a page that adds or removes the next text', (
      tester,
    ) async {
      Widget page({required bool hasName}) => Column(
        children: [
          MonoPhoneField(label: 'Phone', help: hasName ? 'With a name' : 'With no name'),
          if (hasName) const MonoTextField(label: 'Name'),
        ],
      );
      const around = Around(keyboard: 300);
      await tester.pumpMono(page(hasName: false), around: around);
      await tester.showKeyboard(find.byType(EditableText).first);
      for (final hasName in [false, true, false, true]) {
        await tester.pumpMono(page(hasName: hasName), around: around);
        expect(find.text(hasName ? 'Next' : 'Done'), findsOneWidget);
        expect(find.text(hasName ? 'Done' : 'Next'), findsNothing);
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('phone-field/role: a text field and a button', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpMono(_phone(help: 'The courier calls this number'), around: _desktop);
      final field = tester.getSemantics(_number);
      expect(field.flagsCollection.isTextField, isTrue);
      expect(field.label, contains('Phone number'));
      expect('${field.label} ${field.hint}', contains('The courier calls this number'));
      final data = tester.getSemantics(_button).getSemanticsData();
      expect(data.flagsCollection.isExpanded.toString(), contains('False'));
      tester.semantics.tap(find.semantics.byLabel('Country of the phone number: Ghana, +233. Change the country.'));
      await tester.pumpAndSettle();
      expect(_rows, findsWidgets);
      semantics.dispose();
    });

    testWidgets('phone-field/required: a screen reader tells it, and the form examines nothing', (tester) async {
      final semantics = tester.ensureSemantics();
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _phone(isRequired: true, name: 'phone'),
        ),
      );
      final node = tester.getSemantics(_number);
      expect('${node.label} ${node.value} ${node.hint} ${node.flagsCollection.isRequired}', contains('True'));
      expect(form.check(), isTrue);
      semantics.dispose();
    });

    testWidgets('phone-field/density: 32 px and 44 px, with a text of 14 px and 16 px', (tester) async {
      for (final (density, height, size) in [(MonoDensity.pointer, 32.0, 14.0), (MonoDensity.touch, 44.0, 16.0)]) {
        await tester.pumpMono(_phone(), around: Around(density: density));
        expect(tester.getSize(find.byType(SmoothBox).first).height, height);
        expect(tester.widget<EditableText>(_number).style.fontSize, size);
      }
    });

    testWidgets('phone-field/direction: the button is at the right, and the number goes from left to right', (
      tester,
    ) async {
      await tester.pumpMono(
        _phone(initialValue: '+4930123456'),
        around: const Around(direction: TextDirection.rtl),
      );
      expect(tester.getCenter(_button).dx, greaterThan(tester.getCenter(_number).dx));
      expect(tester.widget<EditableText>(_number).textDirection, TextDirection.ltr);
      final codeText = tester.widget<Text>(find.descendant(of: _button, matching: find.byType(Text)).first);
      expect(codeText.textDirection, TextDirection.ltr);
      await tester.pumpMono(
        _phone(key: UniqueKey()),
        around: const Around(direction: TextDirection.rtl),
      );
      expect(tester.widget<Text>(find.text('23 123 4567')).textDirection, TextDirection.ltr);
    });

    testWidgets('phone-field/direction: the number in a text from right to left has its own marks', (tester) async {
      await tester.pumpMono(
        MonoWords(
          words: const _Arabic(),
          child: _phone(initialValue: '+23324'),
        ),
        around: const Around(direction: TextDirection.rtl),
      );
      await tester.showKeyboard(_number);
      await leave(tester);
      expect(find.textContaining('\u2066+233\u2069'), findsOneWidget);
    });

    testWidgets('phone-field/motion: the list grows and fades in 150 ms, or it only fades', (tester) async {
      for (final reduced in [false, true]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(_phone(), around: _desktop.copyWith(reducedMotion: reduced));
        await tester.tap(_button);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        final fade = tester.widget<FadeTransition>(
          find.ancestor(of: find.byType(RaisedBox), matching: find.byType(FadeTransition)).first,
        );
        expect(fade.opacity.value, inExclusiveRange(0, 1));
        final early = tester.getRect(find.byType(RaisedBox)).width;
        await tester.pump(const Duration(milliseconds: 140));
        final late = tester.getRect(find.byType(RaisedBox)).width;
        expect([fade.opacity.value, early], [1, reduced ? late : lessThan(late)]);
        await tester.sendKeyEvent(_escape);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 110));
        await tester.pump();
        expect(find.byType(RaisedBox), findsNothing);
      }
    });

    testWidgets('phone-field/moment: open, select, close, and error', (tester) async {
      final moments = await tester.pumpMono(_phone(), around: _desktop);
      Iterable<MonoMoment> told() => moments.map((event) => event.moment);
      await open(tester);
      await find_(tester, 'germ');
      await press(tester, _enter);
      expect(told(), [MonoMoment.open, MonoMoment.select, MonoMoment.close]);
      moments.clear();
      // The same country is no selection.
      await open(tester);
      await press(tester, _enter);
      expect(told(), [MonoMoment.open, MonoMoment.close]);
      moments.clear();
      await type(tester, '3');
      expect(told(), isEmpty);
      await leave(tester);
      expect(told(), [MonoMoment.error]);
      expect(moments.single.source, 'phone-field');
    });

    testWidgets('phone-field/no-direct-feedback: with no listener for the moments, the platform gets no haptic', (
      tester,
    ) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method.startsWith('Haptic') || call.method.startsWith('SystemSound')) calls.add(call.method);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.pumpMono(_phone(), around: _desktop);
      await open(tester);
      await tester.click(option('Greece'));
      await tester.pumpAndSettle();
      expect([code(tester), calls], ['GR +30', isEmpty]);
    });
  });

  group('phone-field: the states', () {
    testWidgets('phone-field/disabled: no list, no value, no error, and the cause', (tester) async {
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _phone(
            initialValue: '+4930123456',
            name: 'phone',
            enabled: false,
            error: 'Wrong',
            disabledReason: 'Finish the open orders first',
          ),
        ),
      );
      final mono = tester.element(_number).mono;
      expect(box(tester).color, mono.color.bg);
      expect(
        tester
            .widget<Opacity>(find.ancestor(of: find.byType(SmoothBox).first, matching: find.byType(Opacity)).first)
            .opacity,
        mono.opacity.disabled,
      );
      await tester.tap(_button, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect([_rows, form.values, form.check()], [findsNothing, isEmpty, true]);
      expect([find.text('Finish the open orders first'), find.text('Wrong')], [findsOneWidget, findsNothing]);
    });

    testWidgets('phone-field/disabled-focus: the field keeps the focus, and its list closes', (tester) async {
      final form = TestForm();
      final told = <bool>[];
      final changes = <String?>[];
      Widget page({required bool enabled}) => FormScope(
        registry: form,
        child: _phone(
          initialValue: '+4930123456',
          name: 'phone',
          enabled: enabled,
          onFocusChange: told.add,
          onChanged: changes.add,
        ),
      );
      await tester.pumpMono(page(enabled: true), around: _desktop);
      await open(tester);
      await tester.pumpMono(page(enabled: false), around: _desktop);
      expect(
        [_rows, buttonHasFocus(tester), told],
        [
          findsNothing,
          true,
          [true],
        ],
      );
      await press(tester, _enter);
      await press(tester, _down);
      expect([_rows, form.submits, form.values, changes], [findsNothing, 0, isEmpty, isEmpty]);
      await tester.pumpMono(page(enabled: true), around: _desktop);
      await tester.showKeyboard(_number);
      await tester.pumpMono(page(enabled: false), around: _desktop);
      expect(numberHasFocus(tester), isTrue);
      await press(tester, _enter);
      expect(form.submits, 0);
      await tester.pumpMono(page(enabled: true), around: _desktop);
      await tester.showKeyboard(_number);
      await type(tester, '7');
      expect(
        [changes, told],
        [
          ['+49301234567'],
          [true],
        ],
      );
    });

    testWidgets('phone-field/field-focus: the button, the number, and the list are one field', (tester) async {
      for (final around in [_desktop, const Around()]) {
        await tester.pumpMono(const SizedBox());
        final told = <String>[];
        await tester.pumpMono(
          Column(
            children: [
              _phone(onFocusChange: (focused) => told.add(focused ? 'A in' : 'A out')),
              MonoTextField(label: 'B', onFocusChange: (focused) => told.add(focused ? 'B in' : 'B out')),
            ],
          ),
          around: around,
        );
        final other = find.descendant(of: find.byType(MonoTextField), matching: find.byType(EditableText));
        await open(tester);
        await find_(tester, 'germ');
        await tester.tap(option('Germany'));
        await tester.pumpAndSettle();
        expect(
          [told, numberHasFocus(tester)],
          [
            ['A in'],
            true,
          ],
          reason: '$around',
        );
        await tester.tap(other);
        await tester.pumpAndSettle();
        expect(told, ['A in', 'A out', 'B in'], reason: '$around');
        await open(tester);
        expect(told, ['A in', 'A out', 'B in', 'B out', 'A in'], reason: '$around');
      }
    });

    testWidgets('phone-field/field-focus: a press on a different control while the list is open', (tester) async {
      final told = <String>[];
      await tester.pumpMono(
        Column(
          children: [
            MonoTextField(label: 'B', onFocusChange: (focused) => told.add(focused ? 'B in' : 'B out')),
            _phone(onFocusChange: (focused) => told.add(focused ? 'A in' : 'A out')),
          ],
        ),
        around: _desktop,
      );
      final button = find.byWidgetPredicate((widget) => widget is Pressable && widget.source == 'phone-field').first;
      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.click(find.byType(EditableText).first);
      await tester.pumpAndSettle();
      expect(
        [told, _rows],
        [
          ['A in', 'A out', 'B in'],
          findsNothing,
        ],
      );
      expect(tester.widget<EditableText>(find.byType(EditableText).first).focusNode.hasPrimaryFocus, isTrue);
    });

    testWidgets('phone-field/field-focus: Tab goes from the button to the number, and out of the list', (tester) async {
      await tester.pumpMono(
        Column(
          children: [
            _phone(),
            const MonoTextField(label: 'B'),
          ],
        ),
        around: _desktop,
      );
      await press(tester, _tab);
      expect(buttonHasFocus(tester), isTrue);
      await press(tester, _tab);
      expect(numberHasFocus(tester), isTrue);
      await open(tester);
      await press(tester, _tab);
      expect([_rows, numberHasFocus(tester)], [findsNothing, true]);
      await open(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
      await press(tester, _tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
      expect([_rows, buttonHasFocus(tester)], [findsNothing, true]);
    });

    testWidgets('phone-field/field-focus: on macOS, Tab in the search leaves the list, also from an input method', (
      tester,
    ) async {
      await tester.pumpMono(_phone(), around: _desktop);
      for (final byCommand in [false, true]) {
        for (final back in [false, true]) {
          await open(tester);
          expect(_rows, findsWidgets);
          await tester.step(back: back, byCommand: byCommand);
          expect([_rows, numberHasFocus(tester), buttonHasFocus(tester)], [findsNothing, !back, back]);
        }
      }
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));

    testWidgets('phone-field/reset: the first country and the first number come back, with no moment', (tester) async {
      final form = TestForm();
      final told = <Object?>[];
      final moments = await tester.pumpMono(
        FormScope(
          registry: form,
          child: _phone(
            initialValue: '+4930123456',
            name: 'phone',
            onCountryChanged: told.add,
            onIncompleteChanged: told.add,
          ),
        ),
        around: _desktop,
      );
      await tester.showKeyboard(_number);
      await write(tester, '+44 7400');
      await leave(tester);
      expect(code(tester), 'GB +44');
      moments.clear();
      told.clear();
      form.reset();
      await tester.pumpAndSettle();
      expect(
        [code(tester), text(tester), form.values],
        [
          'DE +49',
          '30 123456',
          {'phone': '+4930123456'},
        ],
      );
      expect(
        [told, moments, find.textContaining('digits after')],
        [
          ['DE', false],
          isEmpty,
          findsNothing,
        ],
      );
    });
  });

  testWidgets('phone-field/reset: a field with a value of the app, and a first number that is not complete', (
    tester,
  ) async {
    final form = TestForm();
    String? value;
    Widget page() => FormScope(
      registry: form,
      child: _phone(name: 'phone', value: value, defaultCountry: 'GB', onChanged: (next) => value = next),
    );
    await tester.pumpMono(page());
    await tester.showKeyboard(_number);
    await write(tester, '+33 6 12 34 56 78');
    await tester.pumpMono(page());
    expect([code(tester), value], ['FR +33', '+33612345678']);
    form.reset();
    await tester.pumpMono(page());
    await tester.pump();
    expect([code(tester), text(tester), value], ['GB +44', '', null]);
    await tester.pumpMono(
      FormScope(
        registry: form,
        child: _phone(key: UniqueKey(), initialValue: '+4930'),
      ),
    );
    await tester.showKeyboard(_number);
    await write(tester, '24 123 4567');
    form.reset();
    await tester.pump();
    expect(text(tester), '+4930');
  });

  testWidgets('phone-field: the number gets the focus at the start when the app asks for it', (tester) async {
    await tester.pumpMono(const MonoPhoneField(label: 'Phone number', autofocus: true));
    await tester.pump();
    expect([numberHasFocus(tester), tester.testTextInput.isVisible], [isTrue, isTrue]);
  });

  testWidgets('phone-field: a text of the app with no digits stays', (tester) async {
    await tester.pumpMono(_phone(initialValue: 'call the office'));
    await tester.showKeyboard(_number);
    await leave(tester);
    expect(text(tester), 'call the office');
  });

  testWidgets('phone-field: a text in composition does not change', (tester) async {
    await tester.pumpMono(_phone());
    await tester.showKeyboard(_number);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '+49',
        selection: TextSelection.collapsed(offset: 3),
        composing: TextRange(start: 0, end: 3),
      ),
    );
    await tester.pump();
    expect([code(tester), text(tester)], ['GH +233', '+49']);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(text: '+49', selection: TextSelection.collapsed(offset: 3)),
    );
    await tester.pump();
    await leave(tester);
    expect([code(tester), text(tester)], ['DE +49', '']);
  });
}

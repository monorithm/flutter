import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/text_field/text_field.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/l10n/money.dart';

import '../../common/common_tests.dart';
import 'fields.dart';

const _irish = Locale('en', 'IE');

void main() {
  fieldTests(
    FieldCase<int>(
      'text-field',
      first: 1000,
      second: 1200,
      enter: (tester, field) => tester.enterText(find.descendant(of: field, matching: find.byType(EditableText)), '12'),
      build: (props) => MonoMoneyField(
        label: props.label,
        currency: 'EUR',
        value: props.value,
        initialValue: props.initialValue,
        onChanged: (amount) => props.onChanged?.call(amount!),
        name: props.name,
        form: props.form,
        focusNode: props.focusNode,
        autofocus: props.autofocus,
        onFocusChange: props.onFocusChange,
        enabled: props.enabled,
        error: props.error,
        validator: (amount) => props.validator?.call(amount!),
      ),
    ),
  );

  final input = find.byType(MonoMoneyField);
  String text(WidgetTester tester) => tester.widget<EditableText>(find.byType(EditableText)).controller.text;

  Future<void> blur(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String value) async {
    await tester.enterText(input, value);
    await tester.pumpAndSettle();
  }

  testWidgets('text-field/money-value text-field/amount-store: an integer of the minor unit, or no value', (
    tester,
  ) async {
    final values = <int?>[];
    await tester.pumpMono(MonoMoneyField(label: 'Price', currency: 'EUR', locale: _irish, onChanged: values.add));
    for (final value in ['2', '25', '25.', '25.5', '25.50', '']) {
      await type(tester, value);
    }
    expect(values, [200, 2500, 2550, null]);
  });

  testWidgets('text-field/money-format: the text changes only at the end of the edit', (tester) async {
    int? value;
    Widget page() => StatefulBuilder(
      builder: (context, change) => MonoMoneyField(
        label: 'Price',
        currency: 'EUR',
        locale: _irish,
        value: value,
        // The app gives a different amount for each key.
        onChanged: (next) => change(() => value = next == null ? null : next + 1),
      ),
    );
    await tester.pumpMono(page());
    await type(tester, '1234,5');
    expect(text(tester), '1234,5');
    await blur(tester);
    expect(text(tester), '1,234.51');
    await type(tester, '99');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(text(tester), '99.01');
  });

  testWidgets('text-field/money-format: an amount of the app during a composition does not change the text', (
    tester,
  ) async {
    Widget page(int value) => MonoMoneyField(label: 'Price', currency: 'EUR', locale: _irish, value: value);
    await tester.pumpMono(page(100));
    await tester.tap(find.byType(EditableText));
    await tester.pump();
    compose(tester, '25', const TextRange(start: 0, end: 2));
    await tester.pump();
    await tester.pumpMono(page(700));
    expect(text(tester), '25');
    await blur(tester);
    expect(text(tester), '7.00', reason: 'After the edit, the text is the amount of the app');
  });

  testWidgets('text-field/money-limit: the text is the amount of the app, also after a disabled state', (tester) async {
    final form = TestForm();
    Widget page({required bool enabled}) => form.around(
      MonoMoneyField(
        label: 'Price',
        currency: 'EUR',
        locale: _irish,
        name: 'price',
        value: 1000,
        enabled: enabled,
        onChanged: (_) {},
      ),
    );
    await tester.pumpMono(page(enabled: true));
    await type(tester, '50');
    expect(form.values, {'price': 1000});
    expect(text(tester), '50');
    await tester.pumpMono(page(enabled: false));
    expect(text(tester), '50');
    await blur(tester);
    expect(text(tester), '10.00');
  });

  testWidgets(
    'text-field/money-value: a wrong text of the user stays with no amount, and the app can empty the field',
    (tester) async {
      int? value = 1234;
      late StateSetter change;
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return MonoMoneyField(
              label: 'Price',
              currency: 'EUR',
              locale: _irish,
              value: value,
              onChanged: (next) => setState(() => value = next),
            );
          },
        ),
      );
      await type(tester, '12.3x');
      await blur(tester);
      expect((value, text(tester)), (null, '12.3x'));
      for (final next in [500, null]) {
        change(() => value = next);
        await tester.pumpAndSettle();
        expect(text(tester), next == null ? '' : '5.00');
      }
    },
  );

  testWidgets('text-field/money-value: an amount that the app does not accept goes away at the end of the edit', (
    tester,
  ) async {
    int? value = 1000;
    await tester.pumpMono(
      StatefulBuilder(
        builder: (context, setState) => MonoMoneyField(
          label: 'Price',
          currency: 'EUR',
          locale: _irish,
          value: value,
          onChanged: (next) => setState(() => value = null),
        ),
      ),
    );
    await type(tester, '12.34');
    expect((value, text(tester)), (null, '12.34'));
    await blur(tester);
    expect(text(tester), '');
    expect(find.textContaining('25.50'), findsNothing);
  });

  testWidgets('text-field/money-currency: ISO 4217 gives the decimals, and the integer stays', (tester) async {
    for (final (currency, expected) in [('EUR', '25.50'), ('JPY', '2,550'), ('KWD', '2.550'), ('HUF', '25.50')]) {
      await tester.pumpMono(MonoMoneyField(label: 'Price', currency: currency, locale: _irish, initialValue: 2550));
      expect(text(tester), expected, reason: currency);
    }
    final values = <int?>[];
    await tester.pumpMono(
      MonoMoneyField(
        label: 'Price',
        currency: 'EUR',
        locale: const Locale('de', 'DE'),
        initialValue: 123450,
        onChanged: values.add,
      ),
    );
    expect(text(tester), startsWith('25,'), reason: 'A new locale changes only the format');
    expect(values, isEmpty);
  });

  testWidgets('text-field/money-currency: a wrong text can be an amount in the new currency', (tester) async {
    final values = <int?>[];
    Widget page(String currency) =>
        MonoMoneyField(label: 'Price', currency: currency, locale: _irish, onChanged: values.add);
    await tester.pumpMono(page('EUR'));
    await type(tester, '2.555');
    await blur(tester);
    expect(find.text('Type an amount, for example 25.50.'), findsOneWidget);
    await tester.pumpMono(page('KWD'));
    await tester.pumpAndSettle();
    expect(values.last, 2555);
    expect(find.textContaining('Type an amount'), findsNothing);
  });

  testWidgets('text-field/money-input: each digit and sign of the locale, and a clear sign of a different one', (
    tester,
  ) async {
    final values = <int?>[];
    for (final (locale, value, expected) in [
      (_irish, '25,50', 2550),
      (_irish, '\u20ac 1,234.50', 123450),
      (_irish, '1 234.50 EUR', 123450),
      (const Locale('de', 'DE'), '1.234,50 \u20ac', 123450),
      (const Locale('ar', 'EG'), '\u0662\u0665\u066b\u0665\u0660', 2550),
      (const Locale('ar', 'EG'), '25.50', 2550),
    ]) {
      values.clear();
      await tester.pumpMono(
        MonoMoneyField(
          key: ValueKey('$locale $value'),
          label: 'Price',
          currency: 'EUR',
          locale: locale,
          onChanged: values.add,
        ),
      );
      await type(tester, value);
      expect(values, [expected], reason: '$locale: $value');
    }
    values.clear();
    await tester.pumpMono(MonoMoneyField(label: 'Price', currency: 'KWD', locale: _irish, onChanged: values.add));
    await type(tester, '0,500');
    expect(values, [500]);
  });

  test('text-field/money-input: the field reads each amount that it writes', () {
    for (final locale in const [
      Locale('en', 'IN'),
      Locale('de', 'CH'),
      Locale('fr', 'FR'),
      Locale('ar', 'EG'),
      Locale('fa', 'IR'),
      Locale('ja', 'JP'),
      Locale('pt', 'PT'),
      Locale('es', 'ES'),
    ]) {
      for (final currency in ['EUR', 'JPY', 'KWD', 'CHF']) {
        for (final amount in [0, -500, 123456789, 5]) {
          final written = MonoMoney.formatMinor(amount, currency, locale: locale);
          expect(MonoMoney.parseMinor(written, currency, locale: locale), amount, reason: '$locale $currency $written');
        }
      }
    }
  });

  testWidgets(
    'text-field/money-meaning text-field/money-error text-field/money-no-round: an error, and the text stays',
    (tester) async {
      for (final (currency, locale, value, sample) in [
        ('TND', const Locale('fr', 'FR'), '25.000', '2,550'),
        ('EUR', _irish, '2.555', '25.50'),
        ('EUR', _irish, 'ten', '25.50'),
      ]) {
        final values = <int?>[];
        final moments = await tester.pumpMono(
          MonoMoneyField(
            key: ValueKey(value),
            label: 'Price',
            currency: currency,
            locale: locale,
            initialValue: 100,
            onChanged: values.add,
          ),
        );
        await type(tester, value);
        expect(find.textContaining('Type an amount'), findsNothing);
        await blur(tester);
        expect(find.text('Type an amount, for example $sample.'), findsOneWidget, reason: value);
        expect(text(tester), value);
        expect(values.last, isNull);
        expect(moments, [moment(MonoMoment.error, 'text-field')]);
      }
    },
  );

  testWidgets('text-field/money-negative: the amount of the app, and others only with the permission', (tester) async {
    final values = <int?>[];
    Widget page({required bool allows}) => MonoMoneyField(
      key: ValueKey(allows),
      label: 'Refund',
      currency: 'EUR',
      locale: _irish,
      initialValue: -500,
      allowsNegative: allows,
      onChanged: values.add,
    );
    await tester.pumpMono(page(allows: false));
    expect(text(tester), '\u22125.00');
    await type(tester, '-7');
    await blur(tester);
    expect(find.textContaining('Type an amount'), findsOneWidget);
    await tester.pumpMono(page(allows: true));
    values.clear();
    await type(tester, '-7');
    await blur(tester);
    expect(values, [-700]);
    expect(text(tester), '\u22127.00');
    expect((tester.testTextInput.setClientArgs!['inputType'] as Map)['signed'], isTrue);
  });

  testWidgets('text-field/money-negative: the user can write the amount of the app again', (tester) async {
    final values = <int?>[];
    await tester.pumpMono(
      MonoMoneyField(label: 'Refund', currency: 'EUR', locale: _irish, initialValue: -500, onChanged: values.add),
    );
    await type(tester, '');
    await type(tester, '-5');
    await blur(tester);
    expect(values, [null, -500]);
    expect(find.textContaining('Type an amount'), findsNothing);
  });

  testWidgets('text-field/money-minus: the true minus sign on the screen, and a hyphen in a copy', (tester) async {
    final copies = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copies.add((call.arguments as Map)['text'] as String);
      return call.method == 'Clipboard.hasStrings' ? {'value': true} : null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final form = TestForm();
    await tester.pumpMono(
      form.around(
        const MonoMoneyField(
          label: 'Refund',
          name: 'refund',
          currency: 'EUR',
          locale: _irish,
          initialValue: -500,
          allowsNegative: true,
        ),
      ),
    );
    expect(text(tester), '\u22125.00');
    expect(form.values, {'refund': -500});
    await tester.tap(find.byType(EditableText));
    await tester.pump();
    final state = tester.state<EditableTextState>(find.byType(EditableText));
    for (final intent in const [
      CopySelectionTextIntent.copy,
      CopySelectionTextIntent.cut(SelectionChangedCause.keyboard),
    ]) {
      state.selectAll(SelectionChangedCause.keyboard);
      await tester.pump();
      Actions.invoke(FocusManager.instance.primaryFocus!.context!, intent);
      await tester.pump();
      expect(copies.last, '-5.00');
    }
    for (final sign in ['-', '\u2212']) {
      await type(tester, '${sign}8');
      expect(form.values, {'refund': -800});
    }
  });

  testWidgets('text-field/money-form: the integer, and a reset brings the first amount back', (tester) async {
    final form = TestForm();
    await tester.pumpMono(
      form.around(
        const MonoMoneyField(label: 'Price', name: 'price', currency: 'EUR', locale: _irish, initialValue: 100),
      ),
    );
    await type(tester, 'ten');
    expect(form.values, {'price': null});
    expect(form.fields.single.check(), isFalse);
    form.fields.single.reset();
    await tester.pumpAndSettle();
    expect(form.values, {'price': 100});
    expect(text(tester), '1.00');
    expect(find.textContaining('Type an amount'), findsNothing);
  });

  testWidgets('a save gets the amount, and the new format is not a change', (tester) async {
    final saves = <int?>[];
    await tester.pumpMono(
      MonoMoneyField(label: 'Price', currency: 'EUR', locale: _irish, initialValue: 100, onSave: saves.add),
    );
    await type(tester, '25,5');
    await blur(tester);
    await tester.tap(find.byType(EditableText));
    await tester.pump();
    await blur(tester);
    expect(saves, [2550]);
    expect(text(tester), '25.50');
  });
}

import 'dart:ui' show PointerDeviceKind, Tristate;

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/field_frame.dart';
import 'package:monorithm_ui/src/base/message_line.dart';
import 'package:monorithm_ui/src/components/text_field/resize_grip.dart';
import 'package:monorithm_ui/src/components/text_field/text_field.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';
import 'fields.dart';

// n/a text-field/forced-colors: Flutter has no forced colors.
// n/a text-field/early-text: a Flutter app shows no field before its code runs.
// n/a text-field/tv: the package has no TV layout now.
// n/a text-field/tv-reduced-motion: the package has no TV layout now.
// n/a text-field/car: the package has no car display.
// n/a text-field/watch-target: the package has no watch layout.
// n/a text-field/xr-target: the package has no layout for visionOS.

const _long = 'A text that is much longer than the space, as a translation can have it';

void main() {
  final samples = <String, WidgetBuilder>{
    'plain': (_) => const MonoTextField(label: _long, optional: true, help: _long, placeholder: _long),
    'error': (_) => const MonoTextField(label: 'Email', initialValue: 'sam@example', error: _long),
    'warning': (_) => const MonoTextField(label: 'Username', initialValue: 'sam', warning: _long),
    'disabled': (_) =>
        const MonoTextField(label: 'Region', initialValue: 'North', enabled: false, disabledReason: _long),
    'prefix': (_) => const MonoTextField(label: 'Website', prefix: 'https://', placeholder: 'example.com'),
    'search': (_) =>
        const MonoTextField(label: 'Search', type: MonoTextFieldType.search, placeholder: 'Find an item', hint: '/'),
    'password': (_) =>
        const MonoTextField(label: 'Password', type: MonoTextFieldType.password, initialValue: 'secret words'),
    'money': (_) => const MonoMoneyField(label: 'Price', currency: 'EUR', initialValue: 123450),
    'multi-line': (_) =>
        const MonoTextField.multiline(label: _long, initialValue: '$_long. $_long.', limit: 200, counterFrom: 0),
  };
  sizeTests('text-field', samples);
  targetTests('text-field', samples);
  contrastTests('text-field', {...samples}..remove('disabled'));

  Finder box() => find.byType(FieldBox);
  SemanticsData field(WidgetTester tester) => find.semantics
      .byPredicate((node) => node.getSemanticsData().flagsCollection.isTextField)
      .evaluate()
      .single
      .getSemanticsData();
  BoxDecoration look(WidgetTester tester) =>
      tester.widgetList<DecoratedBox>(find.descendant(of: box(), matching: find.byType(DecoratedBox))).first.decoration
          as BoxDecoration;

  group('text-field: the label and the message', () {
    testWidgets('text-field/role text-field/name text-field/help: a text field with its label and its help', (
      tester,
    ) async {
      await tester.pumpMono(const MonoTextField(label: 'Name', help: 'As on your documents', initialValue: 'Sam'));
      var data = field(tester);
      expect(data.label, 'Name');
      expect(data.value, 'Sam');
      expect(data.hint, 'As on your documents');
      expect(data.flagsCollection.isEnabled, Tristate.isTrue);
      expect(tester.spoken(), hasLength(1), reason: 'The label and the help are not read a second time');
      await tester.pumpMono(const MonoTextField(label: 'Name', readOnly: true));
      expect(field(tester).flagsCollection.isReadOnly, isTrue);
      await tester.pumpMono(const MonoTextField(label: 'Name', enabled: false, disabledReason: 'Not now'));
      data = field(tester);
      expect(data.flagsCollection.isEnabled, Tristate.isFalse);
      expect(data.hint, 'Not now');
      await tester.pumpMono(const MonoTextField(label: 'Website', prefix: 'https://'));
      expect(field(tester).label, startsWith('Website'));
      expect(field(tester).label, contains('https://'));
    });

    testWidgets('text-field/required text-field/necessary-mark: only a screen reader tells it, with no check', (
      tester,
    ) async {
      final form = TestForm();
      await tester.pumpMono(form.around(const MonoTextField(label: 'Name', isRequired: true)));
      expect(field(tester).label, 'Name, Required');
      expect(find.text('Name'), findsOneWidget);
      expect(find.textContaining('*'), findsNothing);
      expect(form.fields.single.check(), isTrue);
      await tester.pump();
      expect(find.byType(MonoIcon), findsNothing);
    });

    testWidgets('text-field/label text-field/placeholder: the label stays above the input', (tester) async {
      await tester.pumpMono(const MonoTextField(label: 'Name', placeholder: 'Your full name'));
      final before = tester.getRect(find.text('Name'));
      expect(before.bottom, lessThan(tester.getRect(box()).top));
      expect(field(tester).label, 'Name');
      await tester.enterText(find.byType(MonoTextField), 'Sam');
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('Name')), before);
      expect(find.text('Your full name'), findsNothing);
    });

    testWidgets('text-field/optional: the word is after the label, in the regular weight and in muted', (tester) async {
      await tester.pumpMono(const MonoTextField(label: 'Instructions', optional: true));
      expect(find.bySemanticsLabel('Instructions (optional)'), findsOneWidget);
      final mark = tester.widget<Text>(find.text('(optional)')).style!;
      final mono = tester.monoAt(box());
      expect(mark.color, mono.color.fgMuted);
      expect(mark.fontWeight, mono.fontWeight.regular);
      expect(
        tester.getRect(find.text('(optional)')).left,
        greaterThan(tester.getRect(find.text('Instructions')).right),
      );
    });

    testWidgets('text-field/spacing: 6 px above and below the input', (tester) async {
      await tester.pumpMono(const MonoTextField(label: 'Name', help: 'Help'));
      final input = tester.getRect(box());
      expect(input.top - tester.getRect(find.text('Name')).bottom, 6);
      expect(tester.getRect(find.byType(MessageLine)).top - input.bottom, 6);
    });

    testWidgets('text-field/error-sign text-field/error-link: the error replaces the help', (tester) async {
      await tester.pumpMono(const MonoTextField(label: 'Email', help: 'Your address', error: 'Add the at sign'));
      expect(find.text('Your address'), findsNothing);
      final mono = tester.monoAt(box());
      expect(look(tester).border!.top.color, mono.color.danger);
      expect(tester.widget<Text>(find.text('Add the at sign')).style!.color, mono.color.dangerText);
      final icon = find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == MonoIcons.error);
      expect(tester.getRect(icon).size, const Size.square(14));
      expect(tester.getRect(icon).right, lessThan(tester.getRect(find.text('Add the at sign')).left));
      expect(field(tester).hint, 'Not valid, Add the at sign');
    });

    testWidgets('text-field/warning-sign: the warning replaces the help, and the value stays valid', (tester) async {
      final form = TestForm();
      await tester.pumpMono(
        form.around(const MonoTextField(label: 'Username', help: 'Help', warning: 'A similar name exists')),
      );
      final mono = tester.monoAt(box());
      expect(find.text('Help'), findsNothing);
      expect(look(tester).border!.top.color, mono.color.fieldLine);
      expect(tester.widget<Text>(find.text('A similar name exists')).style!.color, mono.color.warningText);
      expect(field(tester).hint, 'A similar name exists');
      expect(form.fields.single.check(), isTrue);
    });

    testWidgets('text-field/disabled: the cause replaces the help, and no change is possible', (tester) async {
      final changes = <String>[];
      await tester.pumpMono(
        MonoTextField(
          label: 'Region',
          initialValue: 'North',
          help: 'Help',
          error: 'Wrong',
          enabled: false,
          disabledReason: 'Go to your account',
          onChanged: changes.add,
        ),
      );
      final mono = tester.monoAt(box());
      expect(find.text('Go to your account'), findsOneWidget);
      expect(find.text('Wrong'), findsNothing);
      expect(look(tester).color, mono.color.bg);
      expect(
        tester.widget<Opacity>(find.descendant(of: box(), matching: find.byType(Opacity)).first).opacity,
        mono.opacity.disabled,
      );
      await tester.tap(box());
      await tester.pumpAndSettle();
      expect(tester.testTextInput.hasAnyClients, isFalse);
      expect(changes, isEmpty);
    });

    testWidgets('text-field/read-only: the full opacity, the focus, and no change', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpMono(MonoTextField(label: 'Account', initialValue: '0042', readOnly: true, focusNode: node));
      expect(tester.widget<Opacity>(find.descendant(of: box(), matching: find.byType(Opacity)).first).opacity, 1);
      await tester.tab();
      expect(node.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(tester.widget<EditableText>(find.byType(EditableText)).enableInteractiveSelection, isTrue);
    });
  });

  group('text-field: the box', () {
    testWidgets('text-field/density text-field/target text-field/no-zoom: 32 px and 14 px, or 44 px and 16 px', (
      tester,
    ) async {
      for (final (density, height, size) in [(MonoDensity.pointer, 32.0, 14.0), (MonoDensity.touch, 44.0, 16.0)]) {
        for (final sample in [
          const MonoTextField(label: 'Name', initialValue: 'Sam'),
          const MonoTextField(label: 'Search', type: MonoTextFieldType.search, hint: '/'),
          const MonoTextField(label: 'Password', type: MonoTextFieldType.password),
          const MonoTextField(label: 'Website', prefix: 'https://'),
        ]) {
          await tester.pumpMono(sample, around: Around(density: density));
          expect(tester.getSize(box()).height, height, reason: '$density ${sample.label}');
          expect(tester.widget<EditableText>(find.byType(EditableText)).style.fontSize, size);
        }
      }
    });

    fingerAndMouse('text-field/target: a press at the edge of the box and on the label moves the focus', (
      tester,
      press,
    ) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpMono(MonoTextField(label: 'Name', focusNode: node, startIcon: const MonoIcon(MonoIcons.user)));
      await press(find.byType(MonoIcon));
      expect(node.hasFocus, isTrue);
      node.unfocus();
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getRect(box()).topCenter + const Offset(0, 2));
      await tester.pumpAndSettle();
      expect(node.hasFocus, isTrue);
      node.unfocus();
      await tester.pumpAndSettle();
      await press(find.text('Name'));
      await tester.pumpAndSettle();
      expect(node.hasFocus, isTrue);
    });

    testWidgets('text-field/border: a line of 1 px in the field line color, with a contrast of 3', (tester) async {
      for (final brightness in Brightness.values) {
        await tester.pumpMono(
          const MonoTextField(label: 'Name'),
          around: Around(brightness: brightness),
        );
        final mono = tester.monoAt(box());
        final side = look(tester).border!.top;
        expect(side.width, 1);
        expect(side.color, mono.color.fieldLine);
        for (final back in [mono.color.surface, mono.color.bg]) {
          expect(contrast(Color.alphaBlend(side.color, back), back), greaterThanOrEqualTo(3), reason: '$brightness');
        }
      }
    });

    testWidgets('text-field/inset text-field/prefix: 10 px from the border and from the line', (tester) async {
      double inset(Rect part) => part.left - tester.getRect(box()).left - 1;
      await tester.pumpMono(const MonoTextField(label: 'Name'));
      expect(inset(tester.getRect(find.byType(EditableText))), 10);
      await tester.pumpMono(const MonoTextField(label: 'Name', startIcon: MonoIcon(MonoIcons.user)));
      expect(inset(tester.getRect(find.byType(MonoIcon))), 10);
      await tester.pumpMono(const MonoTextField(label: 'Website', prefix: 'https://'));
      final prefix = tester.getRect(find.text('https://'));
      expect(inset(prefix), 10);
      expect(tester.getRect(find.byType(EditableText)).left - prefix.right, 10 + 1 + 10);
    });

    testWidgets('text-field/hover: a mouse gives the muted color, and a finger does not', (tester) async {
      await tester.pumpMono(const MonoTextField(label: 'Name'));
      final mono = tester.monoAt(box());
      final finger = await tester.startGesture(tester.getCenter(box()), kind: PointerDeviceKind.touch);
      await tester.pumpAndSettle();
      expect(look(tester).border!.top.color, mono.color.fieldLine);
      await finger.cancel();
      await tester.hover(box());
      await tester.pumpAndSettle();
      expect(look(tester).border!.top.color, mono.color.fgMuted);
      expect(contrast(mono.color.fgMuted, mono.color.surface), greaterThanOrEqualTo(3));
    });

    testWidgets('text-field/focus text-field/focus-group: a ring of 3 px around the full group, for each input', (
      tester,
    ) async {
      await tester.pumpMono(const MonoTextField(label: 'Website', prefix: 'https://'));
      final mono = tester.monoAt(box());
      for (final focus in <Future<void> Function()>[
        () => tester.tap(box()),
        () => tester.click(box()),
        () => tester.tab(),
      ]) {
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await focus();
        await tester.pumpAndSettle();
        expect(look(tester).border!.top.color, mono.color.ring);
        expect(look(tester).boxShadow!.single.spreadRadius, 3);
        expect(look(tester).boxShadow!.single.color, mono.color.accentSoft);
      }
      expect(find.descendant(of: box(), matching: find.text('https://')), findsOneWidget);
    });

    testWidgets('text-field/error-focus: the border and the ring have the danger colors', (tester) async {
      await tester.pumpMono(const MonoTextField(label: 'Email', error: 'Wrong', autofocus: true));
      final mono = tester.monoAt(box());
      expect(look(tester).border!.top.color, mono.color.danger);
      expect(look(tester).boxShadow!.single.color, mono.color.dangerSoft);
    });

    testWidgets('text-field/motion text-field/reduced-motion: colors take 150 ms, and nothing moves', (tester) async {
      for (final reducedMotion in [false, true]) {
        final node = FocusNode();
        await tester.pumpMono(
          MonoTextField(label: 'Name', focusNode: node, validator: (_) => 'Wrong', help: 'Help'),
          around: Around(reducedMotion: reducedMotion),
        );
        final first = look(tester).border!.top.color;
        final place = tester.getRect(box());
        node.requestFocus();
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 70));
        final middle = look(tester).border!.top.color;
        await tester.pump(const Duration(milliseconds: 90));
        expect(look(tester).border!.top.color, tester.monoAt(box()).color.ring);
        expect(middle, isNot(first));
        expect(middle, isNot(tester.monoAt(box()).color.ring));
        await expectNoMovement(tester, box(), change: () async => node.unfocus());
        expect(tester.getRect(box()), place);
        expect(find.text('Wrong'), findsOneWidget);
        await tester.pumpMono(const SizedBox());
        node.dispose();
      }
    });
  });

  group('text-field: the types', () {
    Future<Map<String, dynamic>> keyboard(WidgetTester tester, Widget field) async {
      await tester.pumpMono(field);
      await tester.tap(box());
      await tester.pump();
      return tester.testTextInput.setClientArgs!;
    }

    testWidgets('text-field/input-type text-field/keyboards text-field/keyboards-2: the keyboard of each type', (
      tester,
    ) async {
      final expected = {
        MonoTextFieldType.text: ('TextInputType.text', 'TextInputAction.done', 'none'),
        MonoTextFieldType.email: ('TextInputType.emailAddress', 'TextInputAction.next', 'none'),
        MonoTextFieldType.phone: ('TextInputType.phone', 'TextInputAction.next', 'none'),
        MonoTextFieldType.code: ('TextInputType.number', 'TextInputAction.done', 'none'),
        MonoTextFieldType.password: ('TextInputType.visiblePassword', 'TextInputAction.go', 'none'),
        MonoTextFieldType.newPassword: ('TextInputType.visiblePassword', 'TextInputAction.go', 'none'),
        MonoTextFieldType.username: ('TextInputType.text', 'TextInputAction.next', 'none'),
        MonoTextFieldType.amount: ('TextInputType.number', 'TextInputAction.done', 'none'),
        MonoTextFieldType.search: ('TextInputType.webSearch', 'TextInputAction.search', 'none'),
        MonoTextFieldType.message: ('TextInputType.text', 'TextInputAction.send', 'sentences'),
      };
      for (final type in MonoTextFieldType.values) {
        final data = await keyboard(tester, MonoTextField(key: ValueKey(type), label: type.name, type: type));
        final (keys, action, capitals) = expected[type]!;
        expect((data['inputType'] as Map)['name'], keys, reason: '$type');
        expect(data['inputAction'], action, reason: '$type');
        expect(data['textCapitalization'], 'TextCapitalization.$capitals', reason: '$type');
      }
      final amount = await keyboard(tester, const MonoTextField(label: 'Price', type: MonoTextFieldType.amount));
      expect((amount['inputType'] as Map)['decimal'], isTrue);
    });

    testWidgets('text-field/autofill: the meaning goes to the system', (tester) async {
      final isIos = defaultTargetPlatform == TargetPlatform.iOS;
      final expected = {
        MonoTextFieldType.email: AutofillHints.email,
        MonoTextFieldType.phone: isIos ? AutofillHints.telephoneNumber : AutofillHints.telephoneNumberNational,
        MonoTextFieldType.code: AutofillHints.oneTimeCode,
        MonoTextFieldType.password: AutofillHints.password,
        MonoTextFieldType.newPassword: AutofillHints.newPassword,
        MonoTextFieldType.username: AutofillHints.username,
      };
      for (final MapEntry(key: type, value: hint) in expected.entries) {
        final data = await keyboard(tester, MonoTextField(key: ValueKey(type), label: type.name, type: type));
        expect((data['autofill'] as Map)['hints'], [hint], reason: '$type');
      }
      final own = await keyboard(
        tester,
        const MonoTextField(label: 'Town', autofillHints: [AutofillHints.addressCity]),
      );
      expect((own['autofill'] as Map)['hints'], [AutofillHints.addressCity]);
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

    testWidgets('text-field/paste text-field/voice: no type stops a paste, autofill, or dictation', (tester) async {
      for (final type in MonoTextFieldType.values) {
        await tester.pumpMono(MonoTextField(key: ValueKey(type), label: type.name, type: type));
        final text = tester.widget<EditableText>(find.byType(EditableText));
        expect(text.enableInteractiveSelection, isTrue);
        expect(text.autofillHints, isNotNull);
        // Dictation and a paste come as one new text.
        await tester.enterText(find.byType(MonoTextField), 'Bag, 2 of 3');
        expect(text.controller.text, 'Bag, 2 of 3', reason: '$type');
      }
    });

    testWidgets('text-field/digits: the digits of each locale stay', (tester) async {
      final values = <String>[];
      await tester.pumpMono(MonoTextField(label: 'Code', type: MonoTextFieldType.code, onChanged: values.add));
      await tester.enterText(find.byType(MonoTextField), '45');
      await tester.enterText(find.byType(MonoTextField), '\u0664\u0665');
      expect(values, ['45', '\u0664\u0665']);
    });

    testWidgets('text-field/amount: the symbol of the currency, at the place of the locale', (tester) async {
      for (final (locale, before) in [(const Locale('en', 'IE'), true), (const Locale('de', 'DE'), false)]) {
        await tester.pumpMono(
          MonoTextField(label: 'Price', type: MonoTextFieldType.amount, currency: 'EUR', locale: locale),
          around: const Around(locale: Locale('en', 'US')),
        );
        final symbol = tester.getCenter(find.text('\u20ac')).dx;
        expect(symbol < tester.getRect(find.byType(EditableText)).left, before);
        expect(find.text(before ? '0.00' : '0,00'), findsOneWidget);
      }
    });

    testWidgets('text-field/search: the icon is at the start, in the icon size of the density', (tester) async {
      for (final density in MonoDensity.values) {
        await tester.pumpMono(
          const MonoTextField(label: 'Search', type: MonoTextFieldType.search),
          around: Around(density: density),
        );
        final icon = tester.getRect(find.byType(MonoIcon));
        expect(icon.size, Size.square(tester.monoAt(box()).size.icon));
        expect(icon.right, lessThan(tester.getRect(find.byType(EditableText)).left));
      }
    });

    testWidgets('text-field/hint text-field/hint-look: a key of 20 px, only on a computer', (tester) async {
      const search = MonoTextField(label: 'Search', type: MonoTextFieldType.search, hint: '/');
      await tester.pumpMono(search);
      expect(find.text('/'), findsNothing);
      await tester.pumpMono(search, around: const Around(density: MonoDensity.pointer));
      final style = tester.widget<Text>(find.text('/')).style!;
      final mono = tester.monoAt(box());
      expect(style.fontSize, 11);
      expect(style.color, mono.color.fg2);
      final cap = find.ancestor(of: find.text('/'), matching: find.byType(CustomPaint)).first;
      expect(tester.getSize(cap), const Size.square(20));
      expect(tester.getRect(cap).left, greaterThan(tester.getRect(find.byType(EditableText)).right));
      expect(field(tester).label, 'Search', reason: 'The key is not a part of the name');
      expect(
        tester.renderObject(cap),
        paints
          ..clipRRect(rrect: RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 20, 20), const Radius.circular(5)))
          ..rect(color: mono.color.selected)
          ..rect(rect: const Rect.fromLTWH(0, 19, 20, 1), color: mono.color.lineStrong),
      );
      await tester.pumpMono(search, around: const Around(density: MonoDensity.pointer, textSize: 2));
      expect(tester.getSize(cap).height, greaterThan(20));
    });

    testWidgets('a password shows its characters with its button, and the text keeps the focus', (tester) async {
      final moments = await tester.pumpMono(
        const MonoTextField(label: 'Password', type: MonoTextFieldType.password, initialValue: 'secret'),
      );
      EditableText text() => tester.widget<EditableText>(find.byType(EditableText));
      expect(text().obscureText, isTrue);
      await tester.tap(find.byType(EditableText));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Show the password'));
      await tester.pumpAndSettle();
      expect(text().obscureText, isFalse);
      expect(text().focusNode.hasFocus, isTrue);
      expect(moments, [moment(MonoMoment.press, 'icon-button')]);
      await tester.tap(find.bySemanticsLabel('Hide the password'));
      await tester.pumpAndSettle();
      expect(text().obscureText, isTrue);
    });

    testWidgets('a maximum length counts characters and not code units', (tester) async {
      final values = <String>[];
      await tester.pumpMono(MonoTextField(label: 'Name', maxLength: 2, onChanged: values.add));
      const family = '\u{1f468}\u200d\u{1f469}\u200d\u{1f467}';
      await tester.enterText(find.byType(MonoTextField), '${family}ab');
      expect(values, ['${family}a']);
    });
  });

  group('text-field: more than one line', () {
    testWidgets('text-field/multi-line: 96 px or more, 8 px of padding, and it grows', (tester) async {
      await tester.pumpMono(const MonoTextField.multiline(label: 'Description'));
      expect(tester.getSize(box()).height, 96);
      expect(tester.getRect(find.byType(EditableText)).top - tester.getRect(box()).top, 8 + 1);
      expect(find.byType(ResizeGrip), findsNothing);
      await tester.enterText(find.byType(MonoTextField), List.filled(12, 'line').join('\n'));
      await tester.pumpAndSettle();
      expect(tester.getSize(box()).height, greaterThan(200));
      expect(
        tester.testTextInput.setClientArgs!['inputAction'],
        'TextInputAction.newline',
        reason: 'Enter makes a new line',
      );
    });

    testWidgets('text-field/multi-line: a mouse makes the box higher and lower with the grip', (tester) async {
      await tester.pumpMono(
        const MonoTextField.multiline(label: 'Description'),
        around: const Around(density: MonoDensity.pointer, size: Windows.desktop),
      );
      Future<void> drag(double by) async {
        final start = tester.getRect(box()).bottomRight - const Offset(5, 5);
        final mouse = await tester.startGesture(start, kind: PointerDeviceKind.mouse);
        await mouse.moveBy(Offset(0, by / 2));
        await mouse.moveBy(Offset(0, by / 2));
        await mouse.up();
        await tester.pumpAndSettle();
      }

      await drag(100);
      expect(tester.getSize(box()).height, moreOrLessEquals(196, epsilon: 2));
      await drag(-300);
      expect(tester.getSize(box()).height, 96);
    });

    testWidgets('text-field/counter: it shows only when the limit is near', (tester) async {
      await tester.pumpMono(
        const SingleChildScrollView(child: MonoTextField.multiline(label: 'Description', limit: 2000)),
        around: const Around(locale: Locale('en', 'US')),
      );
      await tester.enterText(find.byType(MonoTextField), 'a' * 1799);
      await tester.pumpAndSettle();
      expect(find.text('1,799 / 2,000'), findsNothing);
      await tester.enterText(find.byType(MonoTextField), 'a' * 1930);
      await tester.pumpAndSettle();
      final counter = tester.getRect(find.text('1,930 / 2,000'));
      expect(counter.right, tester.getRect(box()).right);
      expect(counter.top, tester.getRect(find.text('Description')).top);
      expect(field(tester).hint, contains('1,930 of 2,000 characters'));
    });

    testWidgets('text-field/counter-count: characters, after the composition, also for a text of the app', (
      tester,
    ) async {
      final text = TextEditingController();
      addTearDown(text.dispose);
      await tester.pumpMono(MonoTextField.multiline(label: 'Text', controller: text, limit: 10, counterFrom: 0));
      text.text = '\u{1f468}\u200d\u{1f469}\u200d\u{1f467}ab';
      await tester.pump();
      expect(find.text('3 / 10'), findsOneWidget);
      await tester.tap(box());
      await tester.pump();
      compose(tester, 'abcd', const TextRange(start: 2, end: 4));
      await tester.pump();
      expect(find.text('3 / 10'), findsOneWidget, reason: 'The composition did not end');
      compose(tester, 'abcd', TextRange.empty);
      await tester.pump();
      await tester.pump();
      expect(find.text('4 / 10'), findsOneWidget);
    });
  });

  group('text-field: the direction and the language', () {
    testWidgets('text-field/direction text-field/direction-end: the sides change, and digits do not', (tester) async {
      const around = Around(direction: TextDirection.rtl, density: MonoDensity.pointer);
      await tester.pumpMono(
        const MonoTextField(
          label: 'Search',
          type: MonoTextFieldType.search,
          help: 'Help',
          hint: '/',
          initialValue: 'bag',
        ),
        around: around,
      );
      final input = tester.getRect(box());
      expect(tester.getRect(find.text('Search')).right, input.right);
      expect(tester.getRect(find.text('Help')).right, moreOrLessEquals(input.right, epsilon: 1));
      expect(input.right - tester.getRect(find.byType(MonoIcon)).right, 11);
      expect(tester.getCenter(find.text('/')).dx, lessThan(input.center.dx));
      await tester.pumpMono(
        const MonoTextField(label: 'Website', prefix: 'https://'),
        around: around,
      );
      expect(tester.getCenter(find.text('https://')).dx, greaterThan(tester.getCenter(box()).dx));
      await tester.pumpMono(
        const MonoTextField.multiline(
          key: ValueKey('multi'),
          label: 'Text',
          limit: 5,
          counterFrom: 0,
          initialValue: 'ab',
        ),
        around: around,
      );
      expect(tester.getRect(find.text('2 / 5')).left, tester.getRect(box()).left);
      for (final type in [MonoTextFieldType.phone, MonoTextFieldType.code, MonoTextFieldType.amount]) {
        await tester.pumpMono(
          MonoTextField(label: 'Number', type: type, initialValue: '+30 210'),
          around: around,
        );
        final text = tester.widget<EditableText>(find.byType(EditableText));
        expect(text.textDirection, TextDirection.ltr);
        expect(text.textAlign, TextAlign.right);
      }
    });

    testWidgets('text-field/language: the value has its own language, and the label has that of the page', (
      tester,
    ) async {
      const arabic = Locale('ar', 'EG');
      await tester.pumpMono(
        const MonoTextField(label: 'Address', help: 'As on the letter', placeholder: 'Street', valueLocale: arabic),
      );
      final text = tester.widget<EditableText>(find.byType(EditableText));
      expect(text.locale, arabic);
      expect(text.textDirection, TextDirection.rtl);
      expect(tester.widget<Text>(find.text('Street')).locale, arabic);
      expect(tester.getRect(find.text('Address')).left, tester.getRect(box()).left);
      final data = field(tester);
      expect(data.locale, arabic);
      for (final part in [data.attributedLabel, data.attributedHint]) {
        final voice = part.attributes.whereType<LocaleStringAttribute>().single;
        expect(voice.locale, const Locale('en'));
        expect(voice.range, TextRange(start: 0, end: part.string.length));
      }
    });
  });

  testWidgets('text-field/foldable: a new window keeps the value and the focus', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final page = MonoTextField(label: 'Name', focusNode: node);
    await tester.pumpMono(page);
    await tester.enterText(find.byType(MonoTextField), 'Sam');
    for (final size in [Windows.tablet, Windows.landscape, Windows.narrow]) {
      await tester.pumpMono(page, around: Around(size: size));
      expect(find.text('Sam'), findsOneWidget);
      expect(node.hasFocus, isTrue);
    }
  });

  testWidgets('the label and the message stay in view above the keyboard', (tester) async {
    Widget page() => ListView(
      children: [
        const SizedBox(height: 700),
        const MonoTextField(label: 'Name', help: 'As on your documents'),
        const SizedBox(height: 900),
      ],
    );
    await tester.pumpMono(page(), alignment: null);
    await tester.tap(box());
    await tester.pump();
    await tester.pumpMono(page(), alignment: null, around: const Around(keyboard: 336));
    expect(tester.getRect(find.text('As on your documents')).bottom, lessThanOrEqualTo(844 - 336 - 16));
    expect(tester.getRect(find.text('Name')).top, greaterThanOrEqualTo(0));
  });
}

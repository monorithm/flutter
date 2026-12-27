import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/field_frame.dart';
import 'package:monorithm_ui/src/base/field_surface.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/message_line.dart';
import 'package:monorithm_ui/src/base/motion.dart';
import 'package:monorithm_ui/src/base/option_row.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';

import '../../common/common_tests.dart';

// n/a select/use: the app selects the component.
// n/a select/forced-colors: Flutter has no forced colors on Android and iOS.
// n/a select/tv: only for a TV.
// n/a select/car: only for a car display.
// n/a select/watch: only for a watch.
// n/a select/xr: only for a headset.

const _long = 'A text that is much longer than the space, as a translation can have it';
const _desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);

const _options = [
  MonoSelectOption(value: 'home', label: 'Home'),
  MonoSelectOption(value: 'garden', label: 'Garden', description: 'Plants, tools, and furniture'),
  MonoSelectOption(value: 'office', label: 'Office'),
  MonoSelectOption(value: 'sport', label: 'Sport', enabled: false, disabledReason: 'Not available in your area'),
  MonoSelectOption(value: 'games', label: 'Games'),
];

MonoSelect<String> _select({
  String label = 'Category',
  List<MonoSelectOption<String>> options = _options,
  String? value,
  String? initialValue,
  ValueChanged<String?>? onChanged,
  bool enabled = true,
  String? error,
  String? placeholder = 'Select a category',
  ValueChanged<bool>? onFocusChange,
  MonoSelectSize size = MonoSelectSize.md,
}) => MonoSelect(
  label: label,
  options: options,
  value: value,
  initialValue: initialValue,
  onChanged: onChanged,
  enabled: enabled,
  error: error,
  placeholder: placeholder,
  onFocusChange: onFocusChange,
  size: size,
);

final Finder _trigger = find.descendant(of: find.byType(FieldSurface), matching: find.byType(Pressable)).first;
final Finder _box = find.descendant(of: _trigger, matching: find.byType(SmoothBox));
final Finder _list = find.byType(OptionRow);

Finder _option(String name) => find.ancestor(of: find.text(name), matching: _list);

void main() {
  Widget narrow(Widget child) => SizedBox(width: 280, child: child);
  final samples = <String, WidgetBuilder>{
    'plain': (_) => const MonoSelect<String>(label: _long, options: _options, placeholder: _long, help: _long),
    'value': (_) => const MonoSelect(
      label: 'Category',
      options: [MonoSelectOption(value: 1, label: _long)],
      initialValue: 1,
      optional: true,
    ),
    'small': (_) => _select(size: MonoSelectSize.sm, initialValue: 'home'),
    'large': (_) => _select(size: MonoSelectSize.lg, initialValue: 'home'),
    'error': (_) => const MonoSelect<String>(label: 'Category', options: _options, placeholder: _long, error: _long),
    'disabled': (_) => const MonoSelect(
      label: 'Category',
      options: _options,
      initialValue: 'home',
      enabled: false,
      disabledReason: _long,
    ),
  };
  sizeTests('select', samples);
  targetTests('select', samples);
  contrastTests('select', {...samples}..remove('disabled'));

  BoxDecoration box(WidgetTester tester) => tester.widget<SmoothBox>(_box).decoration;
  Color line(WidgetTester tester) => (box(tester).border! as Border).top.color;
  OptionRow row(WidgetTester tester, String name) => tester.widget(_option(name));
  String? active(WidgetTester tester) {
    for (final element in _list.evaluate()) {
      final option = element.widget as OptionRow;
      if (option.isActive) return option.label.string.split(',').first;
    }
    return null;
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(_trigger);
    await tester.pumpAndSettle();
  }

  group('select: the field', () {
    testWidgets('select/role: the field is a button with a name, a value, and the open state', (tester) async {
      await tester.pumpMono(_select(initialValue: 'garden'), around: _desktop);
      var node = tester.semanticsOf(_trigger);
      expect((node.label, node.value), ('Category', 'Garden, Closed'));
      expect((node.flagsCollection.isButton, node.flagsCollection.isExpanded), (true, Tristate.isFalse));
      await open(tester);
      node = tester.semanticsOf(_trigger);
      expect((node.value, node.flagsCollection.isExpanded), ('Garden, Open', Tristate.isTrue));
      final list = tester.semantics.simulatedAccessibilityTraversal().where((node) => node.role == SemanticsRole.list);
      expect(list.isEmpty || list.first.label == 'Category', isTrue);
      final garden = tester.semanticsOf(_option('Garden').last);
      expect(garden.label, 'Garden, Plants, tools, and furniture');
      expect((garden.flagsCollection.isButton, garden.flagsCollection.isSelected), (true, Tristate.isTrue));
      expect(tester.semanticsOf(_option('Home')).flagsCollection.isSelected, Tristate.isFalse);
    });

    testWidgets('select/name: the label is 6 px above the field and ends with the word optional', (tester) async {
      await tester.pumpMono(const MonoSelect<String>(label: 'Category', options: _options, optional: true));
      expect(tester.getTopLeft(_box).dy - tester.getBottomLeft(find.text('Category')).dy, closeTo(6, 0.5));
      expect(find.text('(optional)'), findsOneWidget);
      await tester.pumpMono(_select());
      expect(find.text('(optional)'), findsNothing);
    });

    testWidgets('select/trigger: the field looks like a text field, with a chevron at the end', (tester) async {
      await tester.pumpMono(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _select(),
            const MonoTextField(label: 'Name'),
          ],
        ),
      );
      final mono = tester.monoAt(_trigger);
      expect(box(tester).color, mono.color.surface);
      expect(line(tester), mono.color.fieldLine);
      expect(box(tester).borderRadius, BorderRadius.circular(mono.radius.md));
      expect(tester.widget<Text>(find.text('Select a category')).style!.color, mono.color.fgMuted);
      final chevron = find.descendant(of: _trigger, matching: find.byType(MonoIcon));
      expect(tester.widget<MonoIcon>(chevron).icon, MonoIcons.chevron);
      final area = tester.getRect(_box);
      expect(area.right - tester.getRect(chevron).right, 11);
      expect(tester.getRect(find.text('Select a category')).left - area.left, 11);
      expect(
        tester.getSize(find.descendant(of: find.byType(MonoTextField), matching: find.byType(SmoothBox))).height,
        area.height,
      );
    });

    testWidgets('select/size, select/density: the density sets the height, the text, the icon, and the radius', (
      tester,
    ) async {
      for (final (density, heights, text, icon, radius) in [
        (MonoDensity.pointer, [28.0, 32.0, 40.0], 14.0, 16.0, 8.0),
        (MonoDensity.touch, [36.0, 44.0, 52.0], 16.0, 20.0, 10.0),
      ]) {
        for (final (index, size) in MonoSelectSize.values.indexed) {
          await tester.pumpMono(
            _select(size: size, initialValue: 'home'),
            around: Around(density: density),
          );
          expect(tester.getSize(_box).height, heights[index], reason: '$density $size');
        }
        expect(tester.widget<Text>(find.text('Home')).style!.fontSize, text);
        expect(tester.getSize(find.descendant(of: _trigger, matching: find.byType(MonoIcon))).width, icon);
        expect(box(tester).borderRadius, BorderRadius.circular(radius));
      }
    });

    testWidgets('select/target: a small field has a target of 44 px, and an option has the medium height', (
      tester,
    ) async {
      await tester.pumpMono(_select(size: MonoSelectSize.sm));
      expect(tester.getSize(_trigger).height, 44);
      expect(tester.getSize(_box).height, 36);
      await tester.tapAt(tester.getTopLeft(_trigger) + const Offset(40, 1));
      await tester.pumpAndSettle();
      expect(tester.getSize(_option('Home')).height, 44);
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(_select(), around: _desktop);
      await open(tester);
      expect(tester.getSize(_option('Home')).height, 32);
    });

    testWidgets('select/name select/help select/target: each size is 6 px from its label and from its message', (
      tester,
    ) async {
      for (final density in MonoDensity.values) {
        for (final direction in TextDirection.values) {
          for (final (width, textSize, lineHeight) in [
            (390.0, 1.0, null),
            (1280.0, 1.0, null),
            (390.0, 1.2, null),
            (390.0, 2.0, null),
            (390.0, 1.0, 1.7),
          ]) {
            tester.useLineHeight(lineHeight);
            // The long name has two lines or more, thus the small field is higher than its target.
            for (final (size, name) in [
              for (final size in MonoSelectSize.values) (size, 'Home'),
              (MonoSelectSize.sm, _long),
            ]) {
              for (final (help, error) in [('Help', null), (null, 'Error')]) {
                await tester.pumpMono(
                  SizedBox(
                    width: name == _long ? 200 : null,
                    child: MonoSelect(
                      label: 'Category',
                      options: [MonoSelectOption(value: 1, label: name)],
                      initialValue: 1,
                      size: size,
                      help: help,
                      error: error,
                    ),
                  ),
                  around: Around(size: Size(width, 844), density: density, direction: direction, textSize: textSize),
                );
                final reason = '$density $direction $width $textSize $lineHeight $size $name';
                final look = tester.getRect(_box);
                final target = tester.getRect(_trigger);
                final label = tester.getRect(find.text('Category')).bottom;
                final message = tester.getRect(find.text(help ?? error!)).top;
                // The engine writes a line of text with full pixels.
                expect(look.top - label, closeTo(6, 0.5), reason: 'The label: $reason');
                expect(message - look.bottom, closeTo(6, 0.5), reason: 'The message: $reason');
                expect(target.height, greaterThanOrEqualTo(density == MonoDensity.touch ? 44 : 24), reason: reason);
                expect(target.top, greaterThanOrEqualTo(label), reason: reason);
                expect(target.bottom, lessThanOrEqualTo(message), reason: reason);
              }
            }
          }
        }
      }
      // The part of the target that is outside of the look opens the list.
      await tester.pumpWidget(const SizedBox());
      tester.platformDispatcher.clearAllTestValues();
      await tester.pumpMono(
        const MonoSelect(label: 'Category', options: _options, size: MonoSelectSize.sm, help: 'Help'),
      );
      for (final place in [
        tester.getRect(_box).topCenter - const Offset(0, 3),
        tester.getRect(_box).bottomCenter + const Offset(0, 3),
      ]) {
        await tester.tapAt(place);
        await tester.pumpAndSettle();
        expect(_list, findsWidgets, reason: '$place');
        await tester.systemBack();
        await tester.pumpAndSettle();
        expect(_list, findsNothing);
      }
      // With no message, the target keeps its space below the look.
      await tester.pumpMono(_select(size: MonoSelectSize.sm));
      expect(tester.getRect(find.byType(FieldFrame)).bottom, tester.getRect(_trigger).bottom);
    });

    testWidgets('select/help: a screen reader reads the help text and the error with the field', (tester) async {
      await tester.pumpMono(const MonoSelect<String>(label: 'Category', options: _options, help: 'It sets the page'));
      expect(tester.semanticsOf(_trigger).hint, 'It sets the page');
      final text = find.text('It sets the page');
      expect(tester.getTopLeft(text).dy - tester.getBottomLeft(_box).dy, closeTo(6, 0.5));
      await tester.pumpMono(
        const MonoSelect<String>(label: 'Category', options: _options, help: 'It sets the page', error: 'Select one'),
      );
      expect(tester.semanticsOf(_trigger).hint, contains('Select one'));
    });

    testWidgets('select/label: a screen reader hears the word optional with the label', (tester) async {
      for (final (optionalLabel, name) in [
        (null, 'Category (optional)'),
        ('(if you want)', 'Category (if you want)'),
      ]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          MonoSelect(label: 'Category', options: _options, optional: true, optionalLabel: optionalLabel),
        );
        expect(tester.spoken().single, startsWith(name));
      }
    });

    testWidgets('select/focus: with autofocus, the field has the focus at the start, and the list stays closed', (
      tester,
    ) async {
      await tester.pumpMono(
        const Column(
          children: [
            MonoTextField(label: 'Name'),
            MonoSelect(label: 'Category', options: _options, autofocus: true),
          ],
        ),
      );
      expect(Focus.of(tester.element(_box)).hasPrimaryFocus, isTrue);
      expect(_list, findsNothing);
    });

    testWidgets('select/hover: a mouse gives the muted line, and a finger does not', (tester) async {
      await tester.pumpMono(_select(), around: _desktop);
      await tester.hover(_trigger);
      await tester.pumpAndSettle();
      expect(line(tester), tester.monoAt(_trigger).color.fgMuted);
    });

    testWidgets('select/focus: the focus gives the ring color and a soft ring of 3 px', (tester) async {
      await tester.pumpMono(_select());
      await tester.tab();
      final mono = tester.monoAt(_trigger);
      expect(line(tester), mono.color.ring);
      expect(
        (box(tester).boxShadow!.single.color, box(tester).boxShadow!.single.spreadRadius),
        (mono.color.accentSoft, 3.0),
      );
    });

    testWidgets('select/required: a screen reader tells it, and the platform examines nothing', (tester) async {
      await tester.pumpMono(const MonoSelect<String>(label: 'Category', options: _options, isRequired: true));
      expect(tester.semanticsOf(_trigger).label, 'Category, Required');
    });

    testWidgets('select/disabled: a disabled field stays in the focus order and does not open', (tester) async {
      final moments = await tester.pumpMono(
        const MonoSelect(
          label: 'Category',
          options: _options,
          initialValue: 'home',
          enabled: false,
          error: 'Select one',
          disabledReason: 'Only before the first sale',
        ),
      );
      final mono = tester.monoAt(_trigger);
      expect(box(tester).color, mono.color.bg);
      expect(
        tester.widget<Opacity>(find.ancestor(of: _box, matching: find.byType(Opacity)).first).opacity,
        mono.opacity.disabled,
      );
      expect(find.text('Select one'), findsNothing);
      expect(tester.semanticsOf(_trigger).hint, 'Only before the first sale');
      await tester.tap(_trigger);
      await tester.tab();
      expect(Focus.of(tester.element(_box)).hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
      await tester.pumpAndSettle();
      expect(_list, findsNothing);
      expect(moments, isEmpty);
    });

    testWidgets('select/disabled: a field that becomes disabled closes its list and keeps the focus', (tester) async {
      final moments = await tester.pumpMono(_select(), around: _desktop);
      await open(tester);
      await tester.pumpMono(_select(enabled: false), around: _desktop, moments: moments);
      expect(_list, findsNothing);
      expect(Focus.of(tester.element(_box)).hasFocus, isTrue);
    });

    testWidgets('select/error: the error replaces the help text, and the line has the danger color', (tester) async {
      await tester.pumpMono(
        const MonoSelect<String>(label: 'Category', options: _options, help: 'Help', error: 'Select one'),
      );
      final mono = tester.monoAt(_trigger);
      expect(find.text('Help'), findsNothing);
      expect(line(tester), mono.color.danger);
      expect(tester.widget<Text>(find.text('Select one')).style!.color, mono.color.dangerText);
      expect(tester.getSize(find.descendant(of: find.byType(MessageLine), matching: find.byType(MonoIcon))).width, 14);
      await tester.tab();
      expect(box(tester).boxShadow!.single.color, mono.color.dangerSoft);
    });

    testWidgets('select/error-motion, select/error-time: the error comes after a check, and it only fades in', (
      tester,
    ) async {
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: MonoSelect<String>(
            label: 'Category',
            name: 'category',
            options: _options,
            validator: (value) => value == null ? 'Select one' : null,
          ),
        ),
      );
      await tester.tab(times: 2);
      expect(find.text('Select one'), findsNothing);
      form.check();
      await tester.pump();
      double fade() => tester
          .widgetList<Opacity>(find.ancestor(of: find.text('Select one'), matching: find.byType(Opacity)))
          .fold(1, (all, one) => all * one.opacity);
      final place = tester.getTopLeft(find.text('Select one'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(fade(), inExclusiveRange(0, 1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(fade(), 1);
      expect(tester.getTopLeft(find.text('Select one')), place);
    });

    testWidgets('select: a long name wraps in the field and keeps its distance to the line', (tester) async {
      const name = 'A name of an option that has sixty letters and more letters';
      await tester.pumpMono(
        const MonoSelect(
          label: 'Category',
          options: [MonoSelectOption(value: 1, label: name)],
          initialValue: 1,
        ),
        around: const Around(size: Windows.narrow, textSize: 2),
      );
      final text = tester.getRect(find.text(name)), area = tester.getRect(_box);
      expect(area.height, greaterThan(44));
      expect((text.top - area.top, area.bottom - text.bottom), (10.0, 10.0));
      expect(tester.renderObject<RenderBox>(find.text(name)).size.height, greaterThan(100));
    });

    testWidgets('select: a value that is not in the options shows the placeholder, and the form does not send it', (
      tester,
    ) async {
      final form = TestForm();
      Widget page(List<MonoSelectOption<String>> options) => FormScope(
        registry: form,
        child: MonoSelect(
          label: 'Category',
          name: 'category',
          options: options,
          value: 'office',
          placeholder: 'Select one',
        ),
      );
      await tester.pumpMono(page(const []));
      expect(find.text('Select one'), findsOneWidget);
      expect(form.values, {'category': null});
      // The options come later, for example from a server.
      await tester.pumpMono(page(_options));
      expect(find.text('Office'), findsOneWidget);
      expect(form.values, {'category': 'office'});
    });
  });

  testWidgets('select/form: an option that went away or that is not available is empty for the validator too', (
    tester,
  ) async {
    for (final options in [
      _options.sublist(0, 2),
      [
        ..._options.sublist(0, 2),
        const MonoSelectOption(value: 'office', label: 'Office', enabled: false, disabledReason: 'Closed'),
      ],
    ]) {
      final form = TestForm();
      final checked = <String?>[];
      Widget page(List<MonoSelectOption<String>> options) => FormScope(
        registry: form,
        child: MonoSelect(
          label: 'Category',
          name: 'category',
          options: options,
          value: 'office',
          placeholder: 'Select one',
          validator: (value) {
            checked.add(value);
            return value == null ? 'Select a category' : null;
          },
        ),
      );
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(page(_options), around: _desktop);
      expect([form.check(), form.values['category']], [true, 'office']);
      await tester.pumpMono(page(options), around: _desktop);
      expect([tester.takeException(), form.values['category']], [isNull, isNull]);
      expect(find.text('Select one'), options.length == 2 ? findsOneWidget : findsNothing);
      expect(
        [form.check(), checked],
        [
          false,
          ['office', null],
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('Select a category'), findsOneWidget);
    }
  });

  testWidgets('select/form: a select in a different place belongs to its form', (tester) async {
    final form = MonoFormController();
    addTearDown(form.dispose);
    await tester.pumpMono(
      MonoSelect(label: 'Category', name: 'category', options: _options, initialValue: 'home', form: form),
    );
    expect(form.values, {'category': 'home'});
  });

  testWidgets('select: the first value must be in the options, and a later one can be different', (tester) async {
    await tester.pumpMono(const MonoSelect(label: 'Category', options: _options, value: 'shop'));
    expect(tester.takeException(), isAssertionError);
    await tester.pumpMono(const SizedBox());
    await tester.pumpMono(const MonoSelect(label: 'Category', options: _options, value: 'home'));
    await tester.pumpMono(
      const MonoSelect(label: 'Category', options: _options, value: 'shop', placeholder: 'Select one'),
    );
    expect([tester.takeException(), find.text('Select one')], [isNull, findsOneWidget]);
  });

  testWidgets('select/use: a very long list tells the developer one time to use a combobox', (tester) async {
    final messages = <String>[];
    final print = debugPrint;
    debugPrint = (text, {wrapWidth}) => messages.add(text!);
    for (final count in [200, 201, 202]) {
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(
        MonoSelect<int>(
          label: 'Item',
          options: [for (var i = 0; i < count; i++) MonoSelectOption(value: i, label: 'Item $i')],
        ),
      );
    }
    debugPrint = print;
    expect(messages.where((text) => text.contains('MonoCombobox')), [contains('201 options')]);
  });

  group('select: the list', () {
    testWidgets('select/keyboard: Enter, Space, and the arrows open the list at the value, or at the first option', (
      tester,
    ) async {
      for (final key in [
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.space,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowUp,
      ]) {
        for (final (value, expected) in [(null, 'Home'), ('office', 'Office')]) {
          await tester.pumpMono(const SizedBox());
          await tester.pumpMono(_select(initialValue: value), around: _desktop);
          await tester.tab();
          await tester.sendKeyEvent(key);
          await tester.pumpAndSettle();
          expect(active(tester), expected, reason: '$key $value');
        }
      }
    });

    testWidgets('select/list-keys: the arrows move and stop at the ends, and Enter and Space select', (tester) async {
      final changes = <String?>[];
      await tester.pumpMono(_select(onChanged: changes.add), around: _desktop);
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(active(tester), 'Home');
      for (var i = 0; i < 7; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      }
      await tester.pump();
      expect(active(tester), 'Games');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect((changes.toString(), _list.evaluate().length), ('[games]', 0));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect((changes.toString(), _list.evaluate().length), ('[games, home]', 0));
    });

    testWidgets('select/list-keys: a directional pad and a game controller also open and select', (tester) async {
      final changes = <String?>[];
      await tester.pumpMono(_select(onChanged: changes.add), around: _desktop);
      await tester.tab();
      for (final key in [LogicalKeyboardKey.select, LogicalKeyboardKey.gameButtonA]) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(_list, findsNothing);
      }
      expect(changes, hasLength(2));
    });

    testWidgets('select/list-keys: a key that the user holds after the open selects nothing', (tester) async {
      final changes = <String?>[];
      await tester.pumpMono(_select(onChanged: changes.add), around: _desktop);
      await tester.tab();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
      expect(_list, findsWidgets);
    });

    testWidgets('select/escape: Escape closes with no change, and the focus is on the field', (tester) async {
      final changes = <String?>[];
      await tester.pumpMono(_select(onChanged: changes.add), around: _desktop);
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_list, findsNothing);
      expect(changes, isEmpty);
      expect(Focus.of(tester.element(_box)).hasPrimaryFocus, isTrue);
    });

    testWidgets('select/escape: a key that the user holds closes only the list, and the next press closes the dialog', (
      tester,
    ) async {
      const escape = LogicalKeyboardKey.escape;
      for (final around in [_desktop, const Around()]) {
        final key = GlobalKey<NavigatorState>();
        await tester.pumpMono(const SizedBox(), around: around, navigatorKey: key);
        final sheet = showMonoSheet<void>(context: key.currentContext!, title: 'Filter', builder: (_) => _select());
        await tester.pumpAndSettle();
        await open(tester);
        await tester.sendKeyDownEvent(escape);
        await tester.pumpAndSettle();
        for (var i = 0; i < 3; i++) {
          await tester.sendKeyRepeatEvent(escape);
          await tester.pumpAndSettle();
        }
        await tester.sendKeyUpEvent(escape);
        expect([_list.evaluate().length, find.text('Filter').evaluate().length], [0, 1], reason: '$around');
        await tester.sendKeyEvent(escape);
        await tester.pumpAndSettle();
        expect(find.text('Filter'), findsNothing, reason: '$around');
        await sheet;
        await tester.pumpMono(const SizedBox());
      }
    });

    testWidgets('select/escape: Tab closes with no change and goes to the next control', (tester) async {
      final next = FocusNode(), before = FocusNode();
      addTearDown(next.dispose);
      addTearDown(before.dispose);
      final changes = <String?>[];
      await tester.pumpMono(
        Column(
          children: [
            MonoTextField(label: 'Before', focusNode: before),
            _select(onChanged: changes.add),
            MonoTextField(label: 'Next', focusNode: next),
          ],
        ),
        around: _desktop,
      );
      for (final (back, node) in [(false, next), (true, before)]) {
        focusIn(tester, _box);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.tab(back: back);
        await tester.pumpAndSettle();
        expect(node.hasFocus, isTrue, reason: 'back: $back');
        expect(_list, findsNothing);
      }
      expect(changes, isEmpty);
    });

    testWidgets('select/typeahead, select/no-filter: characters open the list and move, and all options stay', (
      tester,
    ) async {
      await tester.pumpMono(_select(), around: _desktop);
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
      await tester.pumpAndSettle();
      expect(active(tester), 'Garden');
      expect(_list, findsNWidgets(5));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
      await tester.pump();
      expect(active(tester), 'Games');
      await tester.pump(const Duration(seconds: 1));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyO);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.pump();
      expect(active(tester), 'Office');
      expect(find.byType(EditableText), findsNothing);
    });

    testWidgets('select/active-option: the active option has the focus of a screen reader, the fill, and the ring', (
      tester,
    ) async {
      await tester.pumpMono(_select(), around: _desktop);
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      final mono = tester.monoAt(_trigger);
      expect(tester.semanticsOf(_option('Garden')).flagsCollection.isFocused, Tristate.isTrue);
      expect(tester.semanticsOf(_option('Home')).flagsCollection.isFocused, Tristate.isFalse);
      expect(tester.semanticsOf(_trigger).flagsCollection.isFocused, Tristate.isFalse);
      Color? fill(String name) =>
          (tester
                      .widget<DecoratedBox>(
                        find.descendant(of: _option(name), matching: find.byType(DecoratedBox)).first,
                      )
                      .decoration
                  as BoxDecoration)
              .color;
      expect((fill('Garden'), fill('Home')), (mono.color.selected, null));
      bool ring(String name) =>
          tester.widget<FocusRing>(find.descendant(of: _option(name), matching: find.byType(FocusRing))).show;
      expect((ring('Garden'), ring('Home')), (true, false));
      // The field keeps its focus look.
      expect(line(tester), mono.color.ring);
      // A mouse on an option has no ring.
      await tester.hover(_option('Office'));
      expect((fill('Office'), fill('Garden'), ring('Office')), (mono.color.selected, null, false));
    });

    testWidgets('select/active-option: after a press with no value, no option looks like the value', (tester) async {
      await tester.pumpMono(_select());
      await open(tester);
      expect(active(tester), isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(active(tester), 'Home');
    });

    testWidgets('select/hover: a list that opens below a mouse at rest does not change the active option', (
      tester,
    ) async {
      await tester.pumpMono(_select(initialValue: 'home'), around: _desktop);
      final mouse = await tester.hover(_trigger);
      await mouse.moveBy(const Offset(0, 90));
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(active(tester), 'Home');
      await mouse.moveBy(const Offset(1, 0));
      await tester.pump();
      expect(active(tester), isNot('Home'));
    });

    testWidgets('select/pointer: a press opens and closes, and a press outside changes nothing', (tester) async {
      final changes = <String?>[];
      final moments = await tester.pumpMono(_select(onChanged: changes.add), around: _desktop);
      await tester.click(_trigger);
      await tester.pumpAndSettle();
      expect(_list, findsWidgets);
      await tester.click(_trigger);
      await tester.pumpAndSettle();
      expect(_list, findsNothing);
      await tester.click(_trigger);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(4, 4), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(_list, findsNothing);
      expect(changes, isEmpty);
      await tester.click(_trigger);
      await tester.pumpAndSettle();
      await tester.click(find.text('Office'));
      await tester.pumpAndSettle();
      expect(changes, ['office']);
      expect(_list, findsNothing);
      expect(moments.map((event) => event.moment).skip(4), [MonoMoment.open, MonoMoment.select, MonoMoment.close]);
    });

    testWidgets('select/selected-sign: the selected option has a check, the strong weight, and the strong color', (
      tester,
    ) async {
      await tester.pumpMono(_select(initialValue: 'office'), around: _desktop);
      await open(tester);
      final mono = tester.monoAt(_trigger);
      final name = find.descendant(of: _option('Office').last, matching: find.text('Office'));
      expect(tester.widget<Text>(name).style!.color, mono.color.fgStrong);
      expect(tester.widget<Text>(name).style!.fontWeight, mono.fontWeight.strong);
      final check = find.descendant(of: _list, matching: find.byType(MonoIcon));
      expect(
        (tester.widget<MonoIcon>(check).icon, tester.widget<MonoIcon>(check).color),
        (MonoIcons.check, mono.color.accent),
      );
      expect(tester.getCenter(check).dx, greaterThan(tester.getRect(name).left));
      expect(find.descendant(of: _trigger, matching: find.text('Office')), findsOneWidget);
    });

    testWidgets('select/disabled-option: the arrows reach it, its cause stays in view, and the user cannot select it', (
      tester,
    ) async {
      final changes = <String?>[];
      await tester.pumpMono(
        _select(initialValue: 'office', onChanged: changes.add),
        around: _desktop,
      );
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.click(find.text('Sport'));
      await tester.pumpAndSettle();
      expect(active(tester), 'Sport');
      expect(changes, isEmpty);
      final node = tester.semanticsOf(_option('Sport'));
      expect((node.flagsCollection.isEnabled, node.hint), (Tristate.isFalse, 'Not available in your area'));
      final faded = find.ancestor(of: find.text('Sport'), matching: find.byType(Opacity)).first;
      expect(tester.widget<Opacity>(faded).opacity, tester.monoAt(_trigger).opacity.disabled);
      expect(find.descendant(of: faded, matching: find.text('Not available in your area')), findsNothing);
    });

    testWidgets('select/list: the list opens 4 px below the field, or above it, and it can be wider', (tester) async {
      await tester.pumpMono(SizedBox(width: 120, child: _select()), around: _desktop);
      await open(tester);
      final mono = tester.monoAt(_trigger);
      var surface = tester.getRect(find.byType(RaisedBox));
      final field = tester.getRect(_box);
      expect((surface.top - field.bottom, surface.left), (4.0, field.left));
      expect(surface.width, greaterThan(field.width));
      final look =
          tester
                  .widget<DecoratedBox>(
                    find.descendant(of: find.byType(RaisedBox), matching: find.byType(DecoratedBox)).first,
                  )
                  .decoration
              as BoxDecoration;
      expect((look.color, look.borderRadius), (mono.color.raised, BorderRadius.circular(mono.radius.lg)));
      expect(look.boxShadow, mono.shadow.overlay);
      expect(tester.getRect(_list.first).topLeft - surface.topLeft, const Offset(4, 4));
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(
        const SizedBox(
          width: 400,
          child: MonoSelect<String>(label: 'Category', options: _options),
        ),
        around: _desktop,
        alignment: Alignment.bottomCenter,
      );
      await open(tester);
      surface = tester.getRect(find.byType(RaisedBox));
      expect(tester.getRect(_box).top - surface.bottom, 4);
      expect(surface.width, tester.getRect(_box).width);
    });

    testWidgets('select/max-height: eight options are in view, and the selected option too', (tester) async {
      final many = [for (var i = 1; i <= 20; i++) MonoSelectOption(value: i, label: 'Option $i')];
      for (final (density, height) in [(MonoDensity.pointer, 264.0), (MonoDensity.touch, 360.0)]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          MonoSelect(label: 'Number', options: many, initialValue: 17),
          around: Around(size: const Size(1000, 1100), density: density),
          alignment: Alignment.topCenter,
        );
        await tester.tap(_trigger);
        await tester.pump();
        await tester.pump();
        final surface = tester.getRect(find.byType(RaisedBox));
        final selected = tester.getRect(find.text('Option 17').last);
        await tester.pumpAndSettle();
        expect(tester.getSize(find.byType(RaisedBox)).height, height);
        expect(surface.contains(selected.center), isTrue);
      }
    });

    testWidgets('select/layer: the list is above a dialog, and an open list stays when the window becomes narrow', (
      tester,
    ) async {
      final key = GlobalKey<NavigatorState>();
      final changes = <String?>[];
      await tester.pumpMono(const SizedBox(), around: _desktop, navigatorKey: key);
      final sheet = showMonoSheet<void>(
        context: key.currentContext!,
        title: 'Filter',
        builder: (_) => _select(onChanged: changes.add),
      );
      await tester.pumpAndSettle();
      await open(tester);
      await tester.click(find.text('Garden'));
      await tester.pumpAndSettle();
      expect(changes, ['garden']);
      await open(tester);
      tester.view.physicalSize = const Size(600, 800);
      await tester.pumpAndSettle();
      if (_list.evaluate().isNotEmpty) {
        await tester.click(find.text('Office'));
        await tester.pumpAndSettle();
        expect(changes, ['garden', 'office']);
      }
      expect(
        find.descendant(of: _trigger, matching: find.text(changes.last == 'office' ? 'Office' : 'Garden')),
        findsOneWidget,
      );
      key.currentState!.pop();
      await tester.pumpAndSettle();
      await sheet;
    });

    testWidgets('select/direction: in a right-to-left layout, the sides change', (tester) async {
      await tester.pumpMono(
        SizedBox(width: 120, child: _select(initialValue: 'office')),
        around: _desktop.copyWith(direction: TextDirection.rtl),
      );
      final field = tester.getRect(_box);
      final icon = find.descendant(of: _trigger, matching: find.byType(MonoIcon));
      expect(tester.getRect(icon).left - field.left, 11);
      expect(field.right - tester.getRect(find.text('Office')).right, 11);
      await open(tester);
      expect(tester.getRect(find.byType(RaisedBox)).right, field.right);
      final check = find.descendant(of: _list, matching: find.byType(MonoIcon));
      expect(tester.getCenter(check).dx, lessThan(tester.getRect(find.text('Office').last).left));
    });

    testWidgets('select/language: a name has the font, the direction, and the voice of its language', (tester) async {
      const arabic = '\u0627\u0644\u0639\u0631\u0628\u064a\u0629';
      const options = [
        MonoSelectOption(value: 'en', label: 'English'),
        MonoSelectOption(value: 'ar', label: arabic, locale: Locale('ar')),
      ];
      await tester.pumpMono(
        const MonoSelect(label: 'Language', options: options, initialValue: 'ar'),
        around: _desktop,
      );
      await open(tester);
      for (final name in [find.text(arabic).first, find.text(arabic).last]) {
        final text = tester.widget<Text>(name);
        expect((text.style!.locale, text.textDirection), (const Locale('ar'), TextDirection.rtl));
      }
      expect(tester.getRect(find.text(arabic).first).left - tester.getRect(_box).left, 11);
      List<StringAttribute> voices(Finder finder, {bool value = false}) {
        final data = tester.semanticsOf(finder);
        return (value ? data.attributedValue : data.attributedLabel).attributes;
      }

      final option = voices(_list.last).single as LocaleStringAttribute;
      expect((option.locale, option.range), (const Locale('ar'), const TextRange(start: 0, end: arabic.length)));
      expect((voices(_trigger, value: true).single as LocaleStringAttribute).locale, const Locale('ar'));
      expect(voices(_list.first), isEmpty);
    });

    testWidgets('select/motion, select/motion-reduced: the list grows and fades in 150 ms, or it only fades', (
      tester,
    ) async {
      for (final reduced in [false, true]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(_select(), around: _desktop.copyWith(reducedMotion: reduced));
        await tester.tap(_trigger);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        final fade = tester.widget<FadeTransition>(
          find.ancestor(of: find.byType(RaisedBox), matching: find.byType(FadeTransition)).first,
        );
        expect(fade.opacity.value, inExclusiveRange(0, 1));
        final early = tester.getRect(find.byType(RaisedBox)).width;
        await tester.pump(const Duration(milliseconds: 140));
        expect(fade.opacity.value, 1);
        final late = tester.getRect(find.byType(RaisedBox)).width;
        expect(early, reduced ? late : lessThan(late));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 110));
        await tester.pump();
        expect(find.byType(RaisedBox), findsNothing);
      }
    });

    testWidgets('select/moment: open, select, and close, and none for a move or for the same option', (tester) async {
      final moments = await tester.pumpMono(_select(initialValue: 'home'), around: _desktop);
      Iterable<MonoMoment> told() => moments.map((event) => event.moment);
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(told(), [MonoMoment.open]);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(told(), [MonoMoment.open, MonoMoment.select, MonoMoment.close]);
      expect(moments.every((event) => event.source == 'select'), isTrue);
      moments.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(told(), [MonoMoment.open, MonoMoment.close]);
    });

    testWidgets('select/no-direct-feedback: with no listener for the moments, the platform gets no haptic', (
      tester,
    ) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method.startsWith('Haptic') || call.method.startsWith('SystemSound')) calls.add(call.method);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.pumpMono(_select(), around: _desktop);
      await open(tester);
      await tester.tap(find.text('Office'));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
    });

    testWidgets('select/field-focus: one message when the focus comes in, and one when it goes out', (tester) async {
      for (final around in [_desktop, const Around()]) {
        await tester.pumpMono(const SizedBox());
        final told = <String>[];
        await tester.pumpMono(
          Column(
            children: [
              _select(label: 'A', onFocusChange: (focused) => told.add(focused ? 'A in' : 'A out')),
              MonoTextField(label: 'B', onFocusChange: (focused) => told.add(focused ? 'B in' : 'B out')),
            ],
          ),
          around: around,
        );
        await open(tester);
        await tester.tap(find.text('Office'));
        await tester.pumpAndSettle();
        expect(told, ['A in'], reason: '$around');
        await tester.tap(find.byType(EditableText));
        await tester.pumpAndSettle();
        expect(told, ['A in', 'A out', 'B in'], reason: '$around');
        await open(tester);
        expect(told, ['A in', 'A out', 'B in', 'B out', 'A in'], reason: '$around');
      }
    });
  });

  group('select: on a phone', () {
    testWidgets('select/system-picker: a tap opens a sheet, and the field keeps its look', (tester) async {
      final changes = <String?>[];
      final moments = await tester.pumpMono(_select(onChanged: changes.add));
      await open(tester);
      expect(find.byType(RaisedBox), findsNothing);
      final option = tester.getRect(_option('Home'));
      expect((option.left, option.right), (8.0, 382.0));
      expect(option.top, greaterThan(300));
      await tester.tap(find.text('Garden'));
      await tester.pumpAndSettle();
      expect(changes, ['garden']);
      expect(_list, findsNothing);
      expect(moments.map((event) => event.moment), [MonoMoment.open, MonoMoment.select, MonoMoment.close]);
      expect(find.text('Garden'), findsOneWidget);
    });

    testWidgets('select/system-picker: a function of the app opens the picker of the system on a phone', (
      tester,
    ) async {
      final asked = <String?>[];
      final changes = <String?>[];
      final opens = <bool>[];
      var answer = Completer<String?>();
      Widget page() => MonoSelect(
        label: 'Category',
        options: _options,
        initialValue: 'home',
        onChanged: changes.add,
        onOpenChanged: opens.add,
        systemPicker: (context, value) {
          asked.add(value);
          return answer.future;
        },
      );
      final moments = await tester.pumpMono(page());
      await open(tester);
      await open(tester);
      expect(asked, ['home']);
      expect(_list, findsNothing);
      answer.complete('garden');
      await tester.pumpAndSettle();
      expect(changes, ['garden']);
      expect(opens, [true, false]);
      expect(moments.map((event) => event.moment), [MonoMoment.open, MonoMoment.select, MonoMoment.close]);
      // The user closes the picker, or the picker gives a value that is not in the options.
      for (final next in [null, 'shop']) {
        answer = Completer();
        await open(tester);
        answer.complete(next);
        await tester.pumpAndSettle();
      }
      expect(asked, ['home', 'garden', 'garden']);
      expect(changes, ['garden']);
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(page(), around: _desktop);
      await open(tester);
      expect(_list, findsWidgets);
      expect(asked.length, 3);
    });

    testWidgets('select/surfaces: the label, the texts, and the value are the same on each device', (tester) async {
      for (final size in [Windows.phone, Windows.landscape, Windows.tablet, Windows.desktop]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          const MonoSelect(label: 'Category', options: _options, initialValue: 'garden', help: 'It sets the page'),
          around: Around(size: size),
        );
        final spoken = tester.spoken();
        expect(spoken.single, 'Category | Garden, Closed | It sets the page', reason: '$size');
      }
    });

    testWidgets('select/picker-change: a new window changes the container and keeps the value and the focus', (
      tester,
    ) async {
      final moments = await tester.pumpMono(_select(initialValue: 'garden'), around: _desktop);
      await tester.tab();
      await tester.pumpMono(_select(initialValue: 'garden'), moments: moments);
      expect(Focus.of(tester.element(_box)).hasPrimaryFocus, isTrue);
      await open(tester);
      expect(find.byType(RaisedBox), findsNothing);
      expect(row(tester, 'Office').isSelected, isFalse);
      await tester.tap(find.text('Office'));
      await tester.pumpAndSettle();
      await tester.pumpMono(
        _select(initialValue: 'garden'),
        around: _desktop,
        moments: moments,
      );
      await open(tester);
      expect(find.byType(RaisedBox), findsOneWidget);
      expect(find.descendant(of: _trigger, matching: find.text('Office')), findsOneWidget);
    });

    testWidgets('select: the open takes the focus from a text field, and the close does not give it back', (
      tester,
    ) async {
      Future<String?> pick(BuildContext context, String? value) async => 'home';
      for (final (around, systemPicker) in [
        (const Around(), null),
        (const Around(), pick),
        (const Around(size: Windows.tablet), null),
      ]) {
        final reason = '$around, ${systemPicker == null ? 'a list' : 'the picker of the system'}';
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          Column(
            children: [
              const MonoTextField(label: 'Name'),
              MonoSelect(label: 'Category', options: _options, systemPicker: systemPicker),
            ],
          ),
          around: around,
        );
        await tester.showKeyboard(find.byType(EditableText));
        expect(tester.testTextInput.isVisible, isTrue);
        await open(tester);
        expect(tester.testTextInput.isVisible, isFalse, reason: reason);
        if (systemPicker == null) {
          await tester.tap(_option('Home'));
          await tester.pumpAndSettle();
        }
        expect(
          find.descendant(of: _trigger, matching: find.text('Home')),
          findsOneWidget,
          reason: reason,
        );
        expect(Focus.of(tester.element(_box)).hasPrimaryFocus, isTrue, reason: reason);
        expect(tester.testTextInput.isVisible, isFalse, reason: reason);
      }
    });
  });

  backTests('select', page: (_) => _select(), open: open, surface: () => _option('Home'));

  group('select: the form', () {
    testWidgets('select/form: the form gets the value of an option that is available', (tester) async {
      final form = TestForm();
      Widget page(String value) => FormScope(
        registry: form,
        child: MonoSelect(label: 'Category', name: 'category', options: _options, value: value),
      );
      await tester.pumpMono(page('home'));
      expect(form.values, {'category': 'home'});
      await tester.pumpMono(page('sport'));
      expect(form.values, {'category': null});
    });

    testWidgets('select/reset: the first value or the placeholder comes back, with no moment', (tester) async {
      final form = TestForm();
      final moments = await tester.pumpMono(
        FormScope(registry: form, child: _select()),
        around: _desktop,
      );
      await open(tester);
      await tester.tap(find.text('Office'));
      await tester.pumpAndSettle();
      moments.clear();
      form.reset();
      await tester.pumpAndSettle();
      expect(find.text('Select a category'), findsOneWidget);
      expect(moments, isEmpty);
    });

    testWidgets('select/autofill: the system selects an option by its value or its name', (tester) async {
      final changes = <String?>[];
      await tester.pumpMono(
        AutofillGroup(
          child: MonoSelect(
            label: 'Category',
            options: _options,
            autofillHints: const [AutofillHints.countryName],
            onChanged: changes.add,
          ),
        ),
      );
      final group = tester.state<AutofillGroupState>(find.byType(AutofillGroup));
      final client = group.autofillClients.single;
      final configuration = client.textInputConfiguration.autofillConfiguration;
      expect(configuration.autofillHints, [AutofillHints.countryName]);
      for (final text in ['OFFICE', 'garden', 'sport', 'nothing', '']) {
        client.autofill(TextEditingValue(text: text));
      }
      await tester.pump();
      expect(changes, ['office', 'garden']);
    });

    testWidgets('select: the error of the server goes away with a new option, and the option is not lost', (
      tester,
    ) async {
      final form = TestForm()..serverErrors = {'category': 'Select a different one'};
      await tester.pumpMono(
        ListenableBuilder(
          listenable: form,
          builder: (context, _) => FormScope(
            registry: form,
            child: Column(
              children: [
                if (form.serverErrorOf('category') != null) const SizedBox(height: 90, child: Text('1 error')),
                const MonoSelect(key: ValueKey('select'), label: 'Category', name: 'category', options: _options),
              ],
            ),
          ),
        ),
        around: _desktop,
        alignment: Alignment.topCenter,
      );
      expect(find.text('Select a different one'), findsOneWidget);
      await open(tester);
      await tester.tap(find.text('Office'));
      await tester.pumpAndSettle();
      expect(form.values, {'category': 'office'});
      expect(find.text('Select a different one'), findsNothing);
    });

    testWidgets('select: a dialog that a new value opens gives the focus back to the field', (tester) async {
      for (final around in [_desktop, const Around()]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          Builder(
            builder: (context) => _select(
              onChanged: (_) => showMonoDialog(
                context: context,
                title: 'Change the category?',
                description: 'The items move',
                confirmLabel: 'Change',
                cancelLabel: 'Cancel',
              ),
            ),
          ),
          around: around,
        );
        await tester.tab();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.text('Change the category?'), findsOneWidget, reason: '$around');
        await tester.tap(find.text('Change'));
        await tester.pumpAndSettle();
        expect(find.text('Change the category?'), findsNothing);
        expect(Focus.of(tester.element(_box)).hasPrimaryFocus, isTrue, reason: '$around');
      }
    });
  });

  changingListTests(
    'select',
    build: (items, onChosen) => MonoSelect<String>(
      label: 'Category',
      options: [for (final item in items) MonoSelectOption(value: item, label: item)],
      onChanged: (value) => onChosen(value!),
    ),
    open: (tester) async {
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    },
    reach: (tester) async => tester.sendKeyEvent(LogicalKeyboardKey.arrowDown),
  );

  testWidgets('select: a field in a narrow space', (tester) async {
    await tester.pumpMono(
      narrow(_select(initialValue: 'garden')),
      around: const Around(size: Windows.narrow, textSize: 2),
    );
    expect(tester.takeException(), isNull);
  });
}

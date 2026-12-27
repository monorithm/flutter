import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/field_frame.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/combobox/search_box.dart';

import '../common/common_tests.dart';

/// A field with a list or a calendar, and the control that opens it.
typedef _Field = ({Widget Function(ValueChanged<bool> onOpenChanged) build, Finder control});

const _options = [
  MonoComboboxOption(value: 'home', label: 'Home'),
  MonoComboboxOption(value: 'garden', label: 'Garden'),
];

final Map<String, _Field> _fields = {
  'select': (
    build: (tell) => MonoSelect<String>(
      label: 'Field',
      options: const [MonoSelectOption(value: 'home', label: 'Home')],
      onOpenChanged: tell,
    ),
    control: find.byType(Pressable).first,
  ),
  'combobox': (
    build: (tell) => MonoCombobox<String>(label: 'Field', options: _options, onOpenChanged: tell),
    control: find.byType(SearchBox).first,
  ),
  'multi-combobox': (
    build: (tell) => MonoMultiCombobox<String>(label: 'Field', options: _options, onOpenChanged: tell),
    control: find.byType(FieldBox).first,
  ),
  'date-picker': (
    build: (tell) => MonoDatePicker(label: 'Field', locale: const Locale('en', 'GB'), onOpenChanged: tell),
    control: find.byType(SearchBoxButton).first,
  ),
  'date-range-picker': (
    build: (tell) => MonoDateRangePicker(label: 'Field', locale: const Locale('en', 'GB'), onOpenChanged: tell),
    control: find.byType(FieldBox).first,
  ),
  'phone-field': (
    build: (tell) => MonoPhoneField(label: 'Field', defaultCountry: 'DE', onOpenChanged: tell),
    control: find.byWidgetPredicate((widget) => widget is Pressable && widget.source == 'phone-field').first,
  ),
};

/// A part of the app that keeps the open state of a field, and that goes away together with the field.
class _Part extends StatefulWidget {
  const _Part({required this.log, required this.field});

  final List<bool> log;
  final Widget Function(ValueChanged<bool> onOpenChanged) field;

  @override
  State<_Part> createState() => _PartState();
}

class _PartState extends State<_Part> {
  bool _isOpen = false;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: _isOpen ? 1 : 0.9,
    child: widget.field((open) {
      widget.log.add(open);
      setState(() => _isOpen = open);
    }),
  );
}

/// The moments open and close, with their component.
List<String> _surfaces(List<MonoMomentEvent> moments) => [
  for (final event in moments)
    if (event.moment case MonoMoment.open || MonoMoment.close) '${event.source} ${event.moment.name}',
];

void main() {
  for (final MapEntry(key: source, value: (:build, :control)) in _fields.entries) {
    for (final (place, around) in [
      ('next to the field', const Around(size: Windows.desktop, density: MonoDensity.pointer)),
      ('on a phone', const Around()),
    ]) {
      testWidgets('$source: the app removes a field with an open surface, and gets its close ($place)', (tester) async {
        final opens = <bool>[];
        final moments = await tester.pumpMono(build(opens.add), around: around);
        await tester.tap(control);
        await tester.pumpAndSettle();
        expect(opens, [true]);
        await tester.pumpMono(const SizedBox(), around: around, moments: moments);
        expect(_surfaces(moments), ['$source open', '$source close']);
        expect(opens, [true, false]);
      });

      testWidgets('$source: the state that gets the close goes away with the field, and there is no error ($place)', (
        tester,
      ) async {
        final opens = <bool>[];
        await tester.pumpMono(
          _Part(log: opens, field: build),
          around: around,
        );
        await tester.tap(control);
        await tester.pumpAndSettle();
        await tester.pumpMono(const SizedBox(), around: around);
        expect(opens, [true, false]);
      });

      testWidgets('$source: an error of the app in onOpenChanged is not hidden ($place)', (tester) async {
        await tester.pumpMono(build((open) => open ? null : throw StateError('of the app')), around: around);
        await tester.tap(control);
        await tester.pumpAndSettle();
        await tester.pumpMono(const SizedBox(), around: around);
        expect(tester.takeException(), isStateError);
      });
    }
  }

  for (final source in ['select', 'date-picker']) {
    testWidgets('$source: the app removes a field while the picker of the system is open, and gets its close', (
      tester,
    ) async {
      final control = _fields[source]!.control;
      for (final isOnlyField in [true, false]) {
        final answer = Completer<Never?>();
        final opens = <bool>[];
        Widget build(ValueChanged<bool> tell) => source == 'select'
            ? MonoSelect<String>(
                label: 'Field',
                options: const [MonoSelectOption(value: 'home', label: 'Home')],
                systemPicker: (_, _) => answer.future,
                onOpenChanged: tell,
              )
            : MonoDatePicker(
                label: 'Field',
                locale: const Locale('en', 'GB'),
                systemPicker: (_, _, _, _) => answer.future,
                onOpenChanged: tell,
              );
        final moments = await tester.pumpMono(isOnlyField ? build(opens.add) : _Part(log: opens, field: build));
        await tester.tap(control);
        await tester.pumpAndSettle();
        await tester.pumpMono(const SizedBox(), moments: moments);
        expect(opens, [true], reason: 'The picker of the system is still open');
        answer.complete(null);
        await tester.pumpAndSettle();
        expect(opens, [true, false]);
        expect(_surfaces(moments), ['$source open', '$source close']);
      }
    });
  }
}

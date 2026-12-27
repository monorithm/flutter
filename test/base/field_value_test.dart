import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';

import '../common/common_tests.dart';

class _Field extends StatefulWidget {
  const _Field({
    this.value,
    this.initialValue,
    this.onChanged,
    this.error,
    this.validator,
    this.enabled = true,
    this.name,
  });

  final String? value;
  final String? initialValue;
  final ValueChanged<String>? onChanged;
  final String? error;
  final String? Function(String value)? validator;
  final bool enabled;
  final String? name;

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> with FieldValue<String, _Field> {
  @override
  FieldConfig<String> configOf(_Field widget) => FieldConfig(
    source: 'text-field',
    label: 'Name',
    empty: '',
    value: widget.value,
    initialValue: widget.initialValue,
    onChanged: widget.onChanged,
    error: widget.error,
    validator: widget.validator,
    enabled: widget.enabled,
    name: widget.name,
  );

  @override
  FocusNode? get fieldFocusNode => null;

  @override
  Widget build(BuildContext context) => Text('$value/${shownError ?? '-'}');
}

class _Registry extends FormRegistry {
  final List<FormEntry> fields = [];
  final Map<String, String> errors = {};
  @override
  bool isQuiet = false;

  @override
  void add(FormEntry field) => fields.add(field);
  @override
  void remove(FormEntry field) => fields.remove(field);
  @override
  void changed(FormEntry field) {
    if (errors.remove(field.name) != null) notifyListeners();
  }

  @override
  String? serverErrorOf(String name) => errors[name];
  @override
  bool get isSending => false;
  @override
  void submitFrom(FormEntry field) {}
  @override
  void submit({String? action, bool validate = true}) {}

  void fail(String name, String error) {
    errors[name] = error;
    notifyListeners();
  }
}

void main() {
  _FieldState state(WidgetTester tester) => tester.state<_FieldState>(find.byType(_Field));

  testWidgets('the field keeps its own value', (tester) async {
    final changes = <String>[];
    await tester.pumpMono(_Field(initialValue: 'a', onChanged: changes.add));
    expect(find.text('a/-'), findsOneWidget);
    state(tester).change('b');
    state(tester).change('b');
    await tester.pump();
    expect(find.text('b/-'), findsOneWidget);
    expect(changes, ['b'], reason: 'One change gives one call');
  });

  testWidgets('the app controls the value, and null makes the field empty', (tester) async {
    final changes = <String>[];
    await tester.pumpMono(_Field(value: 'a', onChanged: changes.add));
    state(tester).change('b');
    await tester.pump();
    expect(changes, ['b']);
    expect(find.text('a/-'), findsOneWidget, reason: 'The app did not take the change');
    await tester.pumpMono(_Field(value: 'b', onChanged: changes.add));
    expect(find.text('b/-'), findsOneWidget);
    await tester.pumpMono(_Field(onChanged: changes.add));
    expect(find.text('/-'), findsOneWidget);
  });

  testWidgets('an error gives one moment, and a change removes the error of the check', (tester) async {
    String? validator(String value) => value.isEmpty ? 'Necessary' : null;
    final moments = await tester.pumpMono(_Field(validator: validator));
    expect(state(tester).check(), isFalse);
    await tester.pump();
    expect(find.text('/Necessary'), findsOneWidget);
    expect(state(tester).check(), isFalse);
    await tester.pump();
    expect(moments, [moment(MonoMoment.error, 'text-field')]);
    state(tester).change('a');
    await tester.pump();
    expect(find.text('a/-'), findsOneWidget);
    expect(state(tester).check(), isTrue);
  });

  testWidgets('a disabled field shows no error and is correct', (tester) async {
    await tester.pumpMono(_Field(enabled: false, error: 'Wrong', validator: (_) => 'Wrong'));
    expect(find.text('/-'), findsOneWidget);
    expect(state(tester).check(), isTrue);
  });

  testWidgets('a form knows the field, gives the error of the server, and a change removes it', (tester) async {
    final registry = _Registry();
    addTearDown(registry.dispose);
    Widget page({bool shows = true}) => FormScope(
      registry: registry,
      child: shows ? const _Field(name: 'name', initialValue: 'a') : const SizedBox(),
    );
    await tester.pumpMono(page());
    expect(registry.fields.single.name, 'name');
    registry.fail('name', 'In use');
    await tester.pump();
    expect(find.text('a/In use'), findsOneWidget);
    state(tester).change('b');
    await tester.pump();
    expect(find.text('b/-'), findsOneWidget);
    registry.fields.single.reset();
    await tester.pump();
    expect(find.text('a/-'), findsOneWidget);
    await tester.pumpMono(page(shows: false));
    expect(registry.fields, isEmpty);
  });

  testWidgets('two changes in one frame go to the app, also when the second one brings the value back', (tester) async {
    var value = 'a';
    final calls = <String>[];
    await tester.pumpMono(
      StatefulBuilder(
        builder: (context, setState) => _Field(
          value: value,
          onChanged: (next) {
            calls.add(next);
            setState(() => value = next);
          },
        ),
      ),
    );
    state(tester)
      ..change('b')
      ..change('b')
      ..change('a');
    await tester.pump();
    expect(calls, ['b', 'a']);
    expect(find.text('a/-'), findsOneWidget);
    // An app that keeps its value gets the same change again.
    await tester.pumpMono(_Field(value: 'a', onChanged: calls.add));
    state(tester).change('c');
    await tester.pump();
    state(tester).change('c');
    expect(calls, ['b', 'a', 'c', 'c']);
  });

  testWidgets('a value that the app gives in a reset is the first value from then on', (tester) async {
    String value = 'a';
    late StateSetter update;
    await tester.pumpMono(
      StatefulBuilder(
        builder: (context, setState) {
          update = setState;
          return _Field(value: value, onChanged: (next) => setState(() => value = next));
        },
      ),
    );
    state(tester)
      ..change('b')
      ..reset();
    await tester.pump();
    expect(find.text('a/-'), findsOneWidget);
    state(tester).change('c');
    await tester.pump();
    state(tester).reset();
    update(() => value = 'x');
    await tester.pump();
    expect(find.text('x/-'), findsOneWidget);
    state(tester).change('d');
    await tester.pump();
    state(tester).reset();
    await tester.pump();
    expect(find.text('x/-'), findsOneWidget);
  });

  testWidgets('each check with an error after a correction gives the moment', (tester) async {
    final moments = await tester.pumpMono(
      _Field(value: null, validator: (value) => value.isEmpty ? 'Type it' : 'Wrong'),
    );
    state(tester).check();
    state(tester).check();
    expect(moments, hasLength(1));
    state(tester).change('b');
    state(tester).check();
    expect(moments, hasLength(2));
    await tester.pump();
    expect(find.text('b/Wrong'), findsOneWidget);
  });

  testWidgets('an error of the app that comes or goes away during a press waits for the end of the press', (
    tester,
  ) async {
    Widget page(String? error) => _Field(value: 'a', error: error);
    final moments = await tester.pumpMono(page(null));
    final finger = await tester.startGesture(const Offset(100, 100));
    await tester.pumpMono(page('First'), moments: moments);
    await tester.pumpMono(page('Not correct'), moments: moments);
    expect(find.text('a/-'), findsOneWidget);
    expect(moments, isEmpty);
    await finger.up();
    await tester.pump();
    expect(find.text('a/Not correct'), findsOneWidget);
    expect(moments.single.moment, MonoMoment.error);

    final second = await tester.startGesture(const Offset(100, 100));
    await tester.pumpMono(page(null), moments: moments);
    expect(find.text('a/Not correct'), findsOneWidget);
    await second.up();
    await tester.pump();
    expect(find.text('a/-'), findsOneWidget);
    expect(moments, hasLength(1));

    // The field goes away in the press.
    final third = await tester.startGesture(const Offset(100, 100));
    await tester.pumpMono(page('Late'), moments: moments);
    await tester.pumpMono(const SizedBox(), moments: moments);
    await third.up();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('work after a press waits for the pointer up', (tester) async {
    PressWatch.hold();
    addTearDown(PressWatch.release);
    await tester.pumpMono(const SizedBox());
    final log = <String>[];
    afterPress(() => log.add('at once'));
    final finger = await tester.startGesture(const Offset(100, 100));
    afterPress(() => log.add('later'));
    expect(log, ['at once']);
    await finger.up();
    await tester.pump();
    expect(log, ['at once', 'later']);
  });

  testWidgets('a change during a press removes the error of the check at the end of the press', (tester) async {
    await tester.pumpMono(_Field(validator: (value) => value.length < 2 ? 'Too short' : null));
    final state = tester.state<_FieldState>(find.byType(_Field));
    expect(state.check(), isFalse);
    final finger = await tester.startGesture(const Offset(100, 100));
    state.change('ab');
    await tester.pump();
    expect(state.shownError, 'Too short');
    await finger.up();
    await tester.pump();
    expect(state.shownError, isNull);
  });

  testWidgets('while the form examines its fields, a field emits no moment', (tester) async {
    final form = _Registry()..isQuiet = true;
    addTearDown(form.dispose);
    final moments = await tester.pumpMono(
      FormScope(
        registry: form,
        child: _Field(validator: (value) => 'Not correct'),
      ),
    );
    expect(form.fields.single.check(), isFalse);
    await tester.pump();
    expect(moments, isEmpty);
  });
}

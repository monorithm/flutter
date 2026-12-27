import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/components/form/form.dart';
import 'package:monorithm_ui/src/components/form/form_summary.dart';
import 'package:monorithm_ui/src/components/text_field/text_field.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';

import 'mono_tester.dart';

/// What a test gives to a field.
final class FieldProps<T extends Object> {
  /// Makes the properties.
  const FieldProps({
    this.value,
    this.initialValue,
    this.onChanged,
    this.name,
    this.form,
    this.enabled = true,
    this.error,
    this.validator,
    this.label = 'Field',
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
  });

  /// Not null: the app controls the value.
  final T? value;

  /// The first value of a field that keeps its own value.
  final T? initialValue;

  /// Gets each change.
  final ValueChanged<T>? onChanged;

  /// The name in a form.
  final String? name;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// False disables the field.
  final bool enabled;

  /// The error of the app.
  final String? error;

  /// The check of the field.
  final String? Function(T value)? validator;

  /// The label.
  final String label;

  /// The focus node of the app.
  final FocusNode? focusNode;

  /// True takes the focus at the start.
  final bool autofocus;

  /// Gets each change of the focus.
  final ValueChanged<bool>? onFocusChange;
}

/// A field for [fieldTests] and for the page with all fields.
final class FieldCase<T extends Object> {
  /// Describes a field.
  const FieldCase(
    this.id, {
    required this.build,
    required this.first,
    required this.second,
    required this.enter,
    this.other,
    this.formValue,
    this.hasError = true,
    this.hasValidator = true,
    this.around = const Around(),
  });

  /// The id of the contract.
  final String id;

  /// Builds the field with all properties of the test.
  final Widget Function(FieldProps<T> props) build;

  /// A value.
  final T first;

  /// A different value. [enter] changes [first] to it.
  final T second;

  /// Changes the value from [first] to [second] with the first press or the first key that a user can do. The finder is the
  /// field. A field that opens a surface also closes it here.
  final Future<void> Function(WidgetTester tester, Finder field) enter;

  /// Changes the value with a second type of input, for example a key when [enter] uses a finger.
  final Future<void> Function(WidgetTester tester, Finder field)? other;

  /// The value that a form gets for a value. Null: the value itself.
  final Object? Function(T value)? formValue;

  /// False for a field that shows no error.
  final bool hasError;

  /// False for a field that a user cannot fill incorrectly, for example a switch.
  final bool hasValidator;

  /// The device of the tests.
  final Around around;

  /// The value of [value] in a form.
  Object? inForm(T value) => formValue == null ? value : formValue!(value);

  /// Calls [body] with the type of the value.
  R typed<R>(R Function<V extends Object>(FieldCase<V> field) body) => body<T>(this);
}

/// The tests that each field has: the value of the field and of the app, the first change that corrects an error, one
/// change with one call, the disabled state, the reset of a form, and the end of the field with no error.
void fieldTests<T extends Object>(FieldCase<T> field) {
  final id = field.id;
  const key = ValueKey('field');
  final finder = find.byKey(key);
  FieldValue<dynamic, StatefulWidget> state(WidgetTester tester) => findField(tester, finder);

  final ways = {'first input': field.enter, if (field.other != null) 'second input': field.other!};

  for (final MapEntry(key: way, value: enter) in ways.entries) {
    testWidgets('$id field: a field that keeps its own value calls onChanged one time ($way)', (tester) async {
      final changes = <T>[];
      await tester.pumpMono(
        KeyedSubtree(
          key: key,
          child: field.build(FieldProps(initialValue: field.first, onChanged: changes.add)),
        ),
        around: field.around,
      );
      expect(state(tester).value, field.first);
      await enter(tester, finder);
      await tester.pumpAndSettle();
      expect(changes.last, field.second);
      expect(changes.toSet().length, changes.length, reason: 'No change comes two times: $changes');
      expect(state(tester).value, field.second);
    });

    if (!field.hasError) continue;
    testWidgets('$id field: the first input corrects an error of the app ($way)', (tester) async {
      T value = field.first;
      String? error = 'Not correct';
      final moments = await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) => KeyedSubtree(
            key: key,
            child: field.build(
              FieldProps(
                value: value,
                error: error,
                onChanged: (next) => setState(() {
                  value = next;
                  error = null;
                }),
              ),
            ),
          ),
        ),
        around: field.around,
      );
      expect(state(tester).shownError, 'Not correct');
      expect(find.textContaining('Not correct'), findsWidgets);
      moments.clear();
      await enter(tester, finder);
      await tester.pumpAndSettle();
      expect(value, field.second);
      expect(error, isNull);
      expect(state(tester).shownError, isNull);
      expect(find.textContaining('Not correct'), findsNothing);
      expect(moments.where((event) => event.moment == MonoMoment.error), isEmpty);
    });
  }

  testWidgets('$id field: the app keeps the old value', (tester) async {
    final changes = <T>[];
    await tester.pumpMono(
      KeyedSubtree(
        key: key,
        child: field.build(FieldProps(value: field.first, onChanged: changes.add)),
      ),
      around: field.around,
    );
    await field.enter(tester, finder);
    await tester.pumpAndSettle();
    expect(changes, isNotEmpty);
    expect(state(tester).value, field.first);
  });

  testWidgets('$id field: a value of the app shows with no call of onChanged', (tester) async {
    final changes = <T>[];
    Future<void> show(T value, {String? error}) => tester.pumpMono(
      KeyedSubtree(
        key: key,
        child: field.build(FieldProps(value: value, error: error, onChanged: changes.add)),
      ),
      around: field.around,
    );
    await show(field.first);
    await show(field.second);
    expect(state(tester).value, field.second);
    await show(field.first, error: 'Late error');
    expect(state(tester).value, field.first);
    if (field.hasError) expect(find.textContaining('Late error'), findsWidgets);
    await show(field.first);
    expect(find.textContaining('Late error'), findsNothing);
    expect(changes, isEmpty);
  });

  testWidgets('$id field: a change of the value of the app to null gives an empty field', (tester) async {
    final changes = <T>[];
    Future<String> show(T? value) async {
      await tester.pumpMono(
        KeyedSubtree(
          key: key,
          child: field.build(FieldProps(value: value, onChanged: changes.add)),
        ),
        around: field.around,
      );
      final texts = tester.widgetList<EditableText>(find.byType(EditableText)).map((text) => text.controller.text);
      return '${state(tester).value} $texts';
    }

    final empty = await show(null);
    expect(await show(field.second), isNot(empty));
    expect(await show(null), empty);
    expect(changes, isEmpty);
  });

  testWidgets('$id field: a disabled field has no change, no error, and no place in the values of a form', (
    tester,
  ) async {
    final changes = <T>[];
    final form = TestForm();
    await tester.pumpMono(
      FormScope(
        registry: form,
        child: KeyedSubtree(
          key: key,
          child: field.build(
            FieldProps(
              name: 'field',
              initialValue: field.first,
              enabled: false,
              error: 'Not correct',
              validator: (_) => 'Never',
              onChanged: changes.add,
            ),
          ),
        ),
      ),
      around: field.around,
    );
    expect(find.textContaining('Not correct'), findsNothing);
    expect(form.check(), isTrue);
    expect(form.values, isEmpty);
    await tester.tap(finder, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(changes, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('$id field: a form reads the value, shows an error, and resets the field', (tester) async {
    final form = TestForm();
    await tester.pumpMono(
      FormScope(
        registry: form,
        child: KeyedSubtree(
          key: key,
          child: field.build(
            FieldProps(
              name: 'field',
              initialValue: field.first,
              validator: (value) => value == field.first ? 'Select a different value' : null,
            ),
          ),
        ),
      ),
      around: field.around,
    );
    expect(form.values, {'field': field.inForm(field.first)});
    if (field.hasError && field.hasValidator) {
      expect(form.check(), isFalse);
      await tester.pumpAndSettle();
      expect(find.textContaining('Select a different value'), findsWidgets);
    }
    form.fields.single.takeFocus();
    await tester.pumpAndSettle();
    expect(isInField(finder), isTrue, reason: 'The form moves the focus into the field with the error');

    await field.enter(tester, finder);
    await tester.pumpAndSettle();
    expect(form.values, {'field': field.inForm(field.second)});
    expect(find.textContaining('Select a different value'), findsNothing);
    expect(form.check(), isTrue);

    form.serverErrors = {'field': 'Not free'};
    await tester.pumpAndSettle();
    if (field.hasError) expect(find.textContaining('Not free'), findsWidgets);
    form.serverErrors = {};
    form.reset();
    await tester.pumpAndSettle();
    expect(form.values, {'field': field.inForm(field.first)});
    expect(find.textContaining('Not free'), findsNothing);
    expect(state(tester).shownError, isNull);
    // A second read after the reset, and a change after it.
    await field.enter(tester, finder);
    await tester.pumpAndSettle();
    expect(form.values, {'field': field.inForm(field.second)});

    await tester.pumpMono(const SizedBox(), around: field.around);
    expect(form.fields, isEmpty);
  });

  testWidgets('$id field: a field with no value goes into a form, and its value there is correct from the start', (
    tester,
  ) async {
    final form = TestForm();
    await tester.pumpMono(
      FormScope(
        registry: form,
        child: KeyedSubtree(
          key: key,
          child: field.build(const FieldProps(name: 'field')),
        ),
      ),
      around: field.around,
    );
    expect(form.fields, isNotEmpty);
    for (final entry in form.fields) {
      expect(form.entryValues[entry], entry.formValue);
    }
  });

  if (_noForm.contains(id)) return;
  testWidgets('$id field: the focus goes into the field with the node of the app, and each change comes one time', (
    tester,
  ) async {
    final node = FocusNode(), other = FocusNode();
    addTearDown(node.dispose);
    addTearDown(other.dispose);
    final changes = <bool>[];
    await tester.pumpMono(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          KeyedSubtree(
            key: key,
            child: field.build(FieldProps(initialValue: field.first, focusNode: node, onFocusChange: changes.add)),
          ),
          Focus(focusNode: other, child: const SizedBox(height: 10)),
        ],
      ),
      around: field.around,
    );
    expect(changes, isEmpty);
    for (var i = 0; i < 2; i++) {
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(isInField(finder), isTrue);
      expect(changes, [true]);
      other.requestFocus();
      await tester.pumpAndSettle();
      expect(changes, [true, false]);
      changes.clear();
    }
  });

  testWidgets('$id field: with autofocus, the field has the focus at the start', (tester) async {
    final changes = <bool>[];
    await tester.pumpMono(
      KeyedSubtree(
        key: key,
        child: field.build(FieldProps(initialValue: field.first, autofocus: true, onFocusChange: changes.add)),
      ),
      around: field.around,
    );
    expect(isInField(finder), isTrue);
    expect(changes, [true]);
  });

  testWidgets('$id field form/outside: a field in a different place belongs to its form', (tester) async {
    final form = MonoFormController();
    addTearDown(form.dispose);
    Widget page({bool hasField = true}) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasField)
          KeyedSubtree(
            key: key,
            child: field.build(FieldProps(name: 'field', initialValue: field.first, form: form)),
          ),
        MonoForm(
          controller: form,
          scrolls: false,
          onSubmit: (_) => const {'field': 'Not free'},
          children: const [MonoTextField(label: 'Note', name: 'note')],
        ),
      ],
    );
    final error = find.textContaining('Not free', findRichText: true);
    await tester.pumpMono(page(), around: field.around);
    expect(form.values, {'field': field.inForm(field.first), 'note': ''});

    form.submit();
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(FormSummary), matching: error), findsOneWidget);

    await field.enter(tester, finder);
    await tester.pumpAndSettle();
    expect(form.values, {'field': field.inForm(field.second), 'note': ''});
    expect(error, findsNothing);

    form.reset();
    await tester.pumpAndSettle();
    expect(form.values, {'field': field.inForm(field.first), 'note': ''});

    await tester.pumpMono(page(hasField: false), around: field.around);
    expect(form.values, {'note': ''});
  });
}

/// The fields that do not have the properties `form` and `autofocus` yet. Remove a field from this list together with its new
/// properties.
const _noForm = {'date-picker', 'date-range-picker'};

/// The state of the field in [finder].
FieldValue<dynamic, StatefulWidget> findField(WidgetTester tester, Finder finder) {
  FieldValue<dynamic, StatefulWidget>? found;
  void visit(Element element) {
    if (found != null) return;
    if (element is StatefulElement && element.state is FieldValue) {
      found = element.state as FieldValue<dynamic, StatefulWidget>;
      return;
    }
    element.visitChildren(visit);
  }

  visit(tester.element(finder));
  return found ?? (throw StateError('The widget has no state with the mixin FieldValue'));
}

/// True when the focus is in [finder] or in a surface that it opened.
bool isInField(Finder finder) {
  final focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) return false;
  final field = finder.evaluate().single;
  var inside = focused == field;
  focused.visitAncestorElements((element) {
    inside = inside || element == field;
    return !inside;
  });
  return inside;
}

/// The simplest form for a test of a field. It calls no server.
final class TestForm extends FormRegistry {
  /// The fields in the sequence of their entry.
  final List<FormEntry> fields = [];

  /// The number of the submits.
  int submits = 0;

  Map<String, String> _serverErrors = {};

  /// The errors of the server for each name.
  set serverErrors(Map<String, String> value) {
    _serverErrors = value;
    notifyListeners();
  }

  /// The values of the fields that are not disabled.
  Map<String, Object?> get values => {
    for (final field in fields)
      if (field.isEnabled && field.name != null) field.name!: field.formValue,
  };

  /// Examines all fields. True when each one is correct.
  bool check() => fields.map((field) => field.check()).toList().every((correct) => correct);

  /// Gives each field its first value.
  void reset() {
    for (final field in fields.toList()) {
      field.reset();
    }
  }

  /// The value of each field at its entry. The real form also reads it at once.
  final Map<FormEntry, Object?> entryValues = {};

  @override
  void add(FormEntry field) {
    fields.add(field);
    entryValues[field] = field.formValue;
  }

  @override
  void remove(FormEntry field) => fields.remove(field);

  @override
  void changed(FormEntry field) {
    if (_serverErrors.containsKey(field.name)) serverErrors = {..._serverErrors}..remove(field.name);
  }

  @override
  String? serverErrorOf(String name) => _serverErrors[name];

  @override
  bool get isSending => false;

  @override
  void submitFrom(FormEntry field) => submit();

  @override
  void submit({String? action, bool validate = true}) => submits++;
}

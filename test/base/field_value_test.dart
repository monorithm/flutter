import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';

import '../common/common_tests.dart';

class _Field extends StatefulWidget {
  const _Field({
    super.key,
    this.value,
    this.initialValue,
    this.onChanged,
    this.error,
    this.validator,
    this.enabled = true,
    this.name,
    this.form,
  });

  final String? value;
  final String? initialValue;
  final ValueChanged<String>? onChanged;
  final String? error;
  final String? Function(String value)? validator;
  final bool enabled;
  final String? name;
  final FormRegistry? form;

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
    form: widget.form,
  );

  @override
  final FocusNode fieldFocusNode = FocusNode();

  /// The app sent the text of the field, as in a composer.
  void send() => forgetChange();

  @override
  void dispose() {
    fieldFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(focusNode: fieldFocusNode, child: Text('$value/${shownError ?? '-'}'));
}

class _Registry extends FormRegistry {
  final List<FormEntry> fields = [];
  final Map<String, String> errors = {};

  /// Each change that a field told, with the value that it had at that time.
  final List<String> log = [];
  @override
  bool isQuiet = false;

  @override
  void add(FormEntry field) => fields.add(field);
  @override
  void remove(FormEntry field) => fields.remove(field);
  @override
  void willChange(FormEntry field) => log.add('from ${field.formValue}');
  @override
  void changed(FormEntry field) {
    log.add('to ${field.formValue}');
    if (errors.remove(field.name) != null) notifyListeners();
  }

  @override
  void forgetChange(FormEntry field) => log.add('no change');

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

  testWidgets('a form gets each change of the user with the value from before it, and no change of the app', (
    tester,
  ) async {
    final registry = _Registry();
    addTearDown(registry.dispose);
    Widget page(String? value) => FormScope(
      registry: registry,
      child: _Field(name: 'name', value: value),
    );
    await tester.pumpMono(page('a'));
    state(tester).change('b');
    expect(registry.log, ['from a', 'to b']);
    await tester.pumpMono(page('b'));
    await tester.pumpMono(page('B'));
    expect(registry.log, hasLength(2));
    state(tester)
      ..change('B')
      ..change('c')
      ..send();
    expect(registry.log.skip(2), ['from B', 'to c', 'no change']);
  });

  testWidgets('a field that is not below its form also shows the error of the server', (tester) async {
    final registry = _Registry();
    addTearDown(registry.dispose);
    final moments = await tester.pumpMono(_Field(name: 'name', initialValue: 'a', form: registry));
    registry.fail('name', 'In use');
    await tester.pump();
    expect(find.text('a/In use'), findsOneWidget);
    expect(moments, [moment(MonoMoment.error, 'text-field')]);
    state(tester).change('b');
    await tester.pump();
    expect(find.text('b/-'), findsOneWidget);
    // A different form, and then the end of the field.
    await tester.pumpMono(const _Field(name: 'name'));
    registry.fail('name', 'In use');
    await tester.pump();
    expect(find.text('b/-'), findsOneWidget);
    await tester.pumpMono(_Field(name: 'name', form: registry));
    expect(find.text('b/In use'), findsOneWidget);
    await tester.pumpMono(const SizedBox());
    registry.fail('name', 'Not correct');
    expect(tester.takeException(), isNull);
    expect(registry.fields, isEmpty);
  });

  testWidgets('FormScope.isAround: a part of a larger field is not in the form', (tester) async {
    final registry = _Registry();
    addTearDown(registry.dispose);
    final log = <bool>[];
    final place = Builder(
      builder: (context) {
        log.add(FormScope.isAround(context));
        return const SizedBox();
      },
    );
    await tester.pumpMono(
      Column(
        children: [
          place,
          FormScope(
            registry: registry,
            child: Column(
              children: [
                place,
                FormScope.none(child: place),
              ],
            ),
          ),
        ],
      ),
    );
    expect(log, [false, true, false]);
  });

  group('a lazy list keeps the row of a field', () {
    late _Registry registry;
    setUp(() => registry = _Registry());
    tearDown(() => registry.dispose());

    /// A list of the page with a form as its first row, or with only the field. The form has its own list.
    Future<ScrollPosition> page(WidgetTester tester, _Field field, {bool inForm = false}) async {
      Widget list({required Widget first, Key? key}) => ListView.builder(
        key: key,
        itemCount: 60,
        itemBuilder: (context, i) => i == 0 ? first : const SizedBox(height: 100),
      );
      await tester.pumpMono(
        list(
          key: const ValueKey('page'),
          first: inForm
              ? NotificationListener<FormKeepAlive>(
                  onNotification: (_) => true,
                  child: FormScope(
                    registry: registry,
                    child: SizedBox(
                      height: 200,
                      child: list(key: const ValueKey('form'), first: field),
                    ),
                  ),
                )
              : field,
        ),
        alignment: null,
        around: const Around(size: Size(390, 400)),
      );
      ScrollPosition of(String name) => tester
          .state<ScrollableState>(
            find.descendant(of: find.byKey(ValueKey(name)), matching: find.byType(Scrollable)).first,
          )
          .position;
      return of(inForm ? 'form' : 'page');
    }

    /// True when the field is still there after a scroll.
    Future<bool> stays(WidgetTester tester, ScrollPosition list) async {
      list.jumpTo(3000);
      await tester.pump();
      await tester.pump();
      final result = find.byType(_Field, skipOffstage: false).evaluate().isNotEmpty;
      list.jumpTo(0);
      await tester.pump();
      return result;
    }

    testWidgets('while it has something to lose', (tester) async {
      var list = await page(tester, const _Field(initialValue: 'a'));
      expect(await stays(tester, list), isFalse, reason: 'There is no change');
      state(tester).change('b');
      expect(await stays(tester, list), isTrue, reason: 'The user changed the value');
      expect(find.text('b/-'), findsOneWidget);
      state(tester).send();
      expect(await stays(tester, list), isFalse, reason: 'The app sent the text');
      state(tester).change('b');
      state(tester).reset();
      expect(await stays(tester, list), isFalse, reason: 'After a reset');

      state(tester).fieldFocusNode.requestFocus();
      await tester.pump();
      expect(await stays(tester, list), isTrue, reason: 'The focus is in the field');
      expect(state(tester).fieldFocusNode.hasFocus, isTrue);
      state(tester).fieldFocusNode.unfocus();
      await tester.pump();
      expect(await stays(tester, list), isFalse, reason: 'The focus went out');

      list = await page(tester, _Field(validator: (_) => 'Necessary'));
      state(tester).check();
      expect(await stays(tester, list), isTrue, reason: 'It shows an error');
      expect(find.text('a/Necessary'), findsOneWidget);

      list = await page(tester, const _Field(value: 'a'));
      state(tester).change('b');
      expect(await stays(tester, list), isFalse, reason: 'The app has the value');
      expect(tester.takeException(), isNull);
    });

    testWidgets('always in a list of its form, but the page can let the form go', (tester) async {
      final list = await page(tester, const _Field(name: 'name'), inForm: true);
      expect(await stays(tester, list), isTrue);
      expect(registry.fields, hasLength(1));
      final outer = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      expect(await stays(tester, outer), isFalse, reason: 'There is no change in the form');
      expect(registry.fields, hasLength(1), reason: 'It is a new field');
      state(tester).change('b');
      expect(await stays(tester, outer), isTrue);
      expect(find.text('b/-'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('also when the field moves to a different list', (tester) async {
      final key = GlobalKey();
      final field = _Field(key: key, initialValue: 'a');
      var list = await page(tester, field, inForm: true);
      state(tester).change('b');
      list = await page(tester, field);
      expect(await stays(tester, list), isTrue);
      expect(find.text('b/-'), findsOneWidget);
      state(tester).reset();
      expect(await stays(tester, list), isFalse);
      expect(tester.takeException(), isNull);
    });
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

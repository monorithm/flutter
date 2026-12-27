import 'dart:async';

import 'package:flutter/widgets.dart';

import '../feedback/feedback.g.dart';
import '../feedback/moments.dart';

/// What a form knows about one of its fields.
abstract interface class FormEntry {
  /// The name of the value in the data of the form. Null: the form does not send the value.
  String? get name;

  /// The label, for the summary of the errors.
  String get label;

  /// False for a disabled field. The form does not send its value and does not examine it.
  bool get isEnabled;

  /// The value that the form sends.
  Object? get formValue;

  /// The error that shows now.
  String? get shownError;

  /// The place of the field in the tree. The form gets the sequence of its fields from the places.
  BuildContext get context;

  /// Examines the value, and shows the error if there is one. True: the value is correct.
  bool check();

  /// Brings the first value back, with no moment. A value that the app gave in its own reset stays.
  void reset();

  /// Moves the focus to the field.
  void takeFocus();
}

/// A second value of a field with its own name, for example the last day of a range. The field shows one error for its values.
abstract interface class FormPart implements FormEntry {
  /// The field that shows the value and its error.
  FormEntry get owner;
}

/// The part of a form that its fields use. The component `MonoForm` makes it.
abstract class FormRegistry extends ChangeNotifier {
  /// Adds a field. The field calls it at its start.
  void add(FormEntry field);

  /// Removes a field. The field calls it at its end.
  void remove(FormEntry field);

  /// Tells that the user changes the value of [field] now. The field still has the value from before the change.
  void willChange(FormEntry field) {}

  /// Tells that the user changed the value of [field]. An error of the server for this field goes away. A change by the app
  /// does not remove it, thus the field does not call this for one.
  void changed(FormEntry field);

  /// Tells that the value of [field] is no change of the user, for example the empty text of a composer after its own send.
  void forgetChange(FormEntry field) {}

  /// The error of the server for the field [name], or null.
  String? serverErrorOf(String name);

  /// True while the form sends its data.
  bool get isSending;

  /// True while the form examines all its fields. Then only the form emits a moment for the errors.
  bool get isQuiet => false;

  /// True while the form sends its data with no check, for example a draft. A field then shows no new error.
  bool get skipsCheck => false;

  /// Sends the form after Enter in a text field.
  void submitFrom(FormEntry field);

  /// Sends the form from a button. [action] goes with the data. With [validate] false, the form does not examine its
  /// fields, for example to save a draft.
  void submit({String? action, bool validate = true});
}

/// Gives the registry of a form to the fields below it.
class FormScope extends InheritedNotifier<FormRegistry> {
  /// Gives [registry] to [child].
  const FormScope({super.key, required FormRegistry registry, required super.child}) : super(notifier: registry);

  /// Hides the form from [child]. The parts of a larger field are not fields of the form: the larger field is.
  const FormScope.none({super.key, required super.child}) : super(notifier: null);

  /// The registry of the nearest form, or null.
  static FormRegistry? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FormScope>()?.notifier;

  /// The registry of the nearest form, or null. A change of the form does not build the widget of [context] again.
  static FormRegistry? read(BuildContext context) => context.getInheritedWidgetOfExactType<FormScope>()?.notifier;

  /// True below a form. A part that builds its content only when the user opens it has this content from the start in a form,
  /// thus the form knows its fields. A change of the form does not build the widget of [context] again.
  static bool isAround(BuildContext context) => read(context) != null;
}

/// True while the form of the field around [context] examines all its fields. Then only the summary of the form speaks.
///
/// A field can be at a different place of the page than its form, and a part of a larger field has the form of the larger field.
bool isFormQuiet(BuildContext context) {
  FormRegistry? form;
  context.visitAncestorElements((element) {
    if (element case StatefulElement(state: final FieldValue<dynamic, StatefulWidget> field)) form = field.form;
    return form == null;
  });
  return (form ?? FormScope.read(context))?.isQuiet ?? false;
}

/// Asks the lazy lists of a form to keep the row of a field. The form stops it, thus a list of the page around the form can
/// let the form go while the user changed nothing in it.
class FormKeepAlive extends KeepAliveNotification {
  /// Asks for the row until [handle] ends.
  const FormKeepAlive(super.handle);
}

/// The properties that each field has. The state of a field makes it from its widget.
@immutable
final class FieldConfig<T> {
  /// Makes the properties.
  const FieldConfig({
    required this.source,
    required this.label,
    required this.empty,
    this.value,
    this.initialValue,
    this.onChanged,
    this.name,
    this.enabled = true,
    this.readOnly = false,
    this.error,
    this.validator,
    this.isUnchecked = false,
    this.form,
  });

  /// The id of the contract, for example `checkbox`.
  final String source;

  /// The label.
  final String label;

  /// The value of a field with no value.
  final T empty;

  /// The value of the app. Null: the field keeps its own value. When the app changes a value to null, the field becomes
  /// empty.
  final T? value;

  /// The value at the start and after a reset.
  final T? initialValue;

  /// Called one time for each change.
  final ValueChanged<T>? onChanged;

  /// The name in the data of the form.
  final String? name;

  /// False disables the field.
  final bool enabled;

  /// True: the user can read the value and not change it. The field then emits no moment.
  final bool readOnly;

  /// The error of the app.
  final String? error;

  /// Examines the value when the form sends its data. A text is the error.
  final String? Function(T value)? validator;

  /// True: a screen reader tells that the field is necessary, but the app gave no check for it. See [FieldValue.tellUnchecked].
  final bool isUnchecked;

  /// The form of a field that is not below its form.
  final FormRegistry? form;
}

/// The value of a field, its errors, and its place in a form.
///
/// The value comes from the app, or the field keeps it. One change gives one call of `onChanged`. The state implements
/// [configOf] and calls [change] when the user changes the value.
///
/// A lazy list keeps the row of a field that has something to lose, see [mustStay].
mixin FieldValue<T, W extends StatefulWidget> on State<W> implements FormEntry {
  late T _own;
  late T _first;

  /// The value that the app gave in the last reset. It is the first value from then on.
  (T,)? _resetTo;

  /// The value of the reset that is in progress.
  (T,)? _resetting;

  /// The value that the app got in this frame. A widget that the app controls has it only after the next build.
  (T,)? _given;
  String? _checkError;
  String? _appError;
  bool _errorWaits = false;
  FormRegistry? _form;

  /// The form of a field that is not below it. No [FormScope] tells this field about a change.
  FormRegistry? _outside;
  bool _hadError = false;

  /// True after a change of the user, until a reset.
  bool _isTouched = false;
  bool _hasFocus = false;

  /// Keeps the row of the field in the lazy lists: everywhere, or only in the lists of its form.
  ({KeepAliveHandle handle, bool everywhere})? _stay;

  /// The properties of [widget].
  FieldConfig<T> configOf(W widget);

  /// The focus node that gets the focus from the form.
  FocusNode? get fieldFocusNode;

  FieldConfig<T> get _config => configOf(widget);

  /// The value now. After a change, it is the new value until the next frame, also when the app controls the value.
  T get value => _given != null ? _given!.$1 : _config.value ?? _own;

  @override
  String? get name => _config.name;

  @override
  String get label => _config.label;

  @override
  bool get isEnabled => _config.enabled;

  @override
  Object? get formValue => value;

  @override
  String? get shownError {
    if (!isEnabled) return null;
    final name = this.name;
    return visibleError(_appError) ?? _checkError ?? (name == null ? null : _form?.serverErrorOf(name));
  }

  /// The error of the app that the field shows. A field can hide it, for example when the user corrects the value and the
  /// app examines the new value later.
  @protected
  String? visibleError(String? error) => error;

  /// False: the field already gave the moment for the error that shows.
  @protected
  bool get tellsError => !_config.readOnly;

  /// The form of the field.
  FormRegistry? get form => _form;

  @override
  void initState() {
    super.initState();
    PressWatch.hold();
    _FocusWatch.hold();
    final config = _config;
    _appError = config.error;
    _first = config.initialValue ?? config.value ?? config.empty;
    _own = config.value ?? _first;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _join();
    followForm();
  }

  @override
  void didUpdateWidget(W oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = configOf(oldWidget);
    final config = _config;
    _given = null;
    if (old.initialValue != config.initialValue) _resetTo = null;
    if (old.value != config.value) {
      _own = config.value ?? config.empty;
      _checkError = null;
      if (_resetting case (final start,) when _own != start) _resetTo = (_own,);
    }
    _join();
    _followError();
    tellError();
  }

  /// An error of the app that comes or goes away during a press shows after the press. The app often examines a field when
  /// the focus goes away, thus at the start of a press. A control below the field then stays at the pointer.
  void _followError() {
    if (_errorWaits) return;
    final error = _config.error;
    if (error == _appError) return;
    if (!PressWatch.isDown) {
      _appError = error;
      return;
    }
    _errorWaits = true;
    afterPress(() {
      _errorWaits = false;
      if (!mounted || _config.error == _appError) return;
      setState(() => _appError = _config.error);
      tellError();
    });
  }

  @override
  void activate() {
    super.activate();
    updateStay();
  }

  @override
  void deactivate() {
    // The field can go to a different list.
    _stay?.handle.dispose();
    _stay = null;
    super.deactivate();
  }

  @override
  void dispose() {
    PressWatch.release();
    _FocusWatch.release(this);
    _outside?.removeListener(_onForm);
    _form?.remove(this);
    super.dispose();
  }

  void _join() {
    final outside = _config.form;
    if (outside != _outside) {
      _outside?.removeListener(_onForm);
      _outside = outside?..addListener(_onForm);
    }
    final form = outside ?? FormScope.maybeOf(context);
    if (form == _form) return;
    _form?.remove(this);
    _form = form?..add(this);
  }

  void _onForm() => setState(followForm);

  /// Called when the form of the field changes, for example after its server gave an error. A field with its own [shownError]
  /// looks for this error here.
  @protected
  void followForm() => tellError();

  /// True while a lazy list must not remove the field when the user scrolls away from it: the user changed a value that only
  /// the field has, an error shows, or the focus is in the field.
  @protected
  bool get mustStay => (_isTouched && _config.value == null) || _hasFocus || shownError != null;

  /// Asks the lazy lists again after a change of [mustStay]. A form keeps each of its fields in its own lists, else its data
  /// is different after a scroll.
  @protected
  void updateStay() {
    final everywhere = mustStay
        ? true
        : _form != null
        ? false
        : null;
    if (everywhere == _stay?.everywhere) return;
    final old = _stay;
    _stay = everywhere == null ? null : (handle: KeepAliveHandle(), everywhere: everywhere);
    if (_stay case (:final handle, :final everywhere)) {
      (everywhere ? KeepAliveNotification(handle) : FormKeepAlive(handle)).dispatch(context);
    }
    // At the end, thus a list has one of the two at all times.
    old?.handle.dispose();
  }

  /// Emits the moment of an error one time, when the error shows. A new text of the same error gives nothing. A field with
  /// its own [shownError] calls it after each change of the error.
  @protected
  void tellError() {
    final isQuiet = _form?.isQuiet ?? false;
    if (shownError == null) {
      _hadError = false;
    } else if (!_hadError && (isQuiet || Visibility.of(context))) {
      // In a closed tab or section, the moment waits. The field gets this call again when the user opens it.
      _hadError = true;
      if (tellsError && !isQuiet) emitMoment(context, MonoMoment.error, source: _config.source);
    }
    updateStay();
  }

  /// The value after a reset. A field can bring it into its limits of now.
  @protected
  T get firstValue => _resetTo != null ? _resetTo!.$1 : _config.initialValue ?? _first;

  /// Changes the value and tells the app. The error of the last check goes away, but not during a press.
  void change(T next) {
    if (!isEnabled || next == value) return;
    _form?.willChange(this);
    _isTouched = true;
    _given = (next,);
    // Before the next build, thus a value that the app does not take never shows.
    WidgetsBinding.instance.scheduleFrameCallback((_) => _given = null);
    final error = _checkError;
    setState(() {
      _own = next;
      if (!PressWatch.isDown) _checkError = null;
    });
    // For example a slider: its place stays during the press.
    if (error != null && _checkError != null) {
      afterPress(() {
        if (mounted && _checkError == error) showError(null);
      });
    }
    tellError();
    _config.onChanged?.call(next);
    _form?.changed(this);
  }

  /// The error of the last check, also when the error of the app hides it.
  @protected
  String? get checkError => _checkError;

  /// Shows an error that the field finds by itself, for example a date that is not complete. Null removes it.
  void showError(String? error) {
    if (_checkError == error) return;
    setState(() => _checkError = error);
    tellError();
  }

  /// Takes a value that the app wrote at a different place, for example in its controller. The app knows it, thus there is
  /// no call of `onChanged`.
  @protected
  void takeValue(T next) {
    if (next == value) return;
    setState(() {
      _own = next;
      _checkError = null;
    });
    tellError();
  }

  /// Tells that the value of now is no change of the user, for example after a composer sent its text.
  @protected
  void forgetChange() {
    _isTouched = false;
    _form?.forgetChange(this);
    updateStay();
  }

  /// Corrects the value of a field with no value of the app, for example after a new limit. It operates also during the
  /// build: the app gets the value after the frame.
  @protected
  void correctValue(T next) {
    if (_config.value != null || next == value) return;
    _given = null;
    _own = next;
    _checkError = null;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted) return;
        _config.onChanged?.call(next);
      })
      ..ensureVisualUpdate();
  }

  /// The error of a value, from the validator of the app. A field can add its own check.
  String? errorOf(T value) => _config.validator?.call(value);

  bool _toldUnchecked = false;

  /// Tells the developer one time that nobody examines this necessary field. The form calls it in a debug build, when a user
  /// sends the field with no value.
  void tellUnchecked() {
    if (_toldUnchecked || !_config.isUnchecked) return;
    _toldUnchecked = true;
    var component = '${widget.runtimeType}';
    context.visitAncestorElements((element) {
      if (component.startsWith('Mono')) return false;
      component = '${element.widget.runtimeType}';
      return true;
    });
    debugPrint(
      '$component ${name == null ? 'with the label "$label"' : 'with the name "$name"'}: the user sent the form with no value for '
      'this field. isRequired adds no check, it only tells a screen reader that the field is necessary. To stop the form, give '
      "the field a validator, for example MonoValidators.notEmpty('Enter a value').",
    );
  }

  @override
  bool check() {
    if (!isEnabled) return true;
    final error = errorOf(value);
    showError(error);
    return error == null && visibleError(_config.error) == null;
  }

  @override
  void reset() {
    final start = firstValue;
    final changed = start != value;
    _given = null;
    _isTouched = false;
    _resetting = (start,);
    WidgetsBinding.instance.addPostFrameCallback((_) => _resetting = null);
    setState(() {
      _own = start;
      _checkError = null;
    });
    if (changed) _config.onChanged?.call(start);
    _hadError = shownError != null;
    updateStay();
  }

  @override
  void takeFocus() => fieldFocusNode?.requestFocus();
}

/// The field that has the focus. A field that gets the focus calls [comes] before its own message. Thus the message that the
/// focus went out of a field comes before the message of the next field.
abstract final class FieldFocus {
  static VoidCallback? _last;

  /// Tells that a field gets the focus. [follow] compares the focus of the field with its last message, and it can be called
  /// more than one time.
  static void comes(VoidCallback follow) {
    final last = _last;
    _last = follow;
    if (last != follow) last?.call();
  }

  /// Forgets a field that goes away.
  static void forget(VoidCallback follow) {
    if (_last == follow) _last = null;
  }
}

/// Tells the fields around the control with the focus that they have it, for [FieldValue.mustStay].
abstract final class _FocusWatch {
  static List<FieldValue> _fields = const [];
  static int _holds = 0;

  static void hold() {
    if (_holds++ == 0) FocusManager.instance.addListener(_onFocus);
  }

  static void release(FieldValue field) {
    _fields = [..._fields.where((it) => it != field)];
    if (--_holds == 0) FocusManager.instance.removeListener(_onFocus);
  }

  static void _onFocus() {
    final before = _fields;
    _fields = [];
    final place = FocusManager.instance.primaryFocus?.context;
    if (place != null && place.mounted) {
      place.visitAncestorElements((element) {
        if (element case StatefulElement(state: final FieldValue field)) _fields.add(field);
        return true;
      });
    }
    for (final field in {...before, ..._fields}) {
      field
        .._hasFocus = _fields.contains(field)
        ..updateStay();
    }
  }
}

/// Runs [work] after the press that is in progress, or at once when there is no press.
///
/// A field loses the focus at the start of a press. If an error shows at that time, it can move the pressed control away
/// from the pointer. The field holds [PressWatch] while it is in the tree.
void afterPress(VoidCallback work) => PressWatch.isDown ? PressWatch._waiting.add(work) : work();

/// Tells if a pointer is down, for [afterPress].
final class PressWatch {
  PressWatch._();

  static final Set<int> _down = {};
  static final List<VoidCallback> _waiting = [];
  static int _holds = 0;

  /// True while a pointer is down.
  static bool get isDown => _down.isNotEmpty;

  /// Starts to listen. Call it in initState, and call [release] in dispose.
  static void hold() {
    if (_holds++ == 0) WidgetsBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
  }

  /// Ends one [hold].
  static void release() {
    if (--_holds > 0) return;
    WidgetsBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    _down.clear();
    _waiting.clear();
  }

  static void _onPointer(PointerEvent event) {
    if (event is PointerDownEvent) _down.add(event.pointer);
    if (event is! PointerUpEvent && event is! PointerCancelEvent) return;
    _down.remove(event.pointer);
    if (_down.isNotEmpty) return;
    // The press of the control comes in the same event, after the global routes.
    scheduleMicrotask(() {
      if (_down.isNotEmpty) return;
      final work = [..._waiting];
      _waiting.clear();
      for (final run in work) {
        run();
      }
    });
  }
}

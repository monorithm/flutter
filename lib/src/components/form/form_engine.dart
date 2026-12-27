import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/field_value.dart';
import '../../base/in_view.dart';
import '../../base/reveal.dart';
import '../../base/roving.dart';
import '../../feedback/feedback.g.dart';
import '../../theme/mono_theme.dart';
import 'form.dart';

/// One error in the summary of a form.
@immutable
final class FormProblem {
  /// Makes an error of [field], or an error with no field.
  const FormProblem({this.field, this.name, this.label = '', required this.text});

  /// The field. Null for an error of the full form.
  final FormEntry? field;

  /// The name of the field.
  final String? name;

  /// The label of the field.
  final String label;

  /// The text that the field shows.
  final String text;

  @override
  bool operator ==(Object other) =>
      other is FormProblem && other.field == field && other.name == name && other.label == label && other.text == text;

  @override
  int get hashCode => Object.hash(field, name, label, text);
}

/// The part of a form in the tree: the app gives its functions there.
abstract interface class FormHost {
  /// The properties of the form.
  MonoForm get widget;

  /// The place of the form.
  BuildContext get context;

  /// False after the form went away.
  bool get mounted;

  /// The text for a send that failed.
  String get failedText;

  /// Emits a moment of the form.
  void emit(MonoMoment moment);

  /// Moves the focus to the summary, and brings its title into view.
  void goToSummary();
}

/// The fields of a form, their errors, and the send.
class FormEngine extends FormRegistry {
  FormHost? _host;
  final List<FormEntry> _fields = [];

  /// The errors of the check of the app, by name. The empty name is the error of the full form.
  Map<String, String> _checks = const {};

  /// The errors of the server, by name. Only a change of the user removes one.
  Map<String, String> _server = const {};

  List<FormProblem> _problems = const [];
  bool _isBusy = false;
  bool _isSending = false;
  bool _isQuiet = false;
  bool _isWatching = false;

  /// The action of the last send. The check of the app can depend on it.
  String? _action;

  /// The values of the last check of the app.
  Map<String, Object?> _seen = const {};

  /// The values that the user did not change, or that the form sent.
  final Map<FormEntry, Object?> _kept = {};

  /// The fields that the user changed.
  final Set<FormEntry> _touched = {};
  bool _isChanged = false;

  /// The values of the last send.
  Map<String, Object?> _sent = const {};

  /// The number of the resets. A check that waits does nothing after a reset.
  int _resets = 0;

  /// The field with the focus, or the field that opened the surface with the focus.
  FormEntry? _focused;

  /// The errors in the summary.
  List<FormProblem> get problems => _problems;

  @override
  bool get isSending => _isSending;

  @override
  bool get isQuiet => _isQuiet;

  /// Connects the form.
  void attach(FormHost host) {
    assert(_host == null, 'A MonoFormController can control only one form.');
    _host = host;
    FocusManager.instance.addListener(_onFocus);
  }

  /// Ends the connection of [host].
  void detach(FormHost host) {
    if (_host != host) return;
    _host = null;
    _isBusy = _isSending = _isQuiet = false;
    FocusManager.instance.removeListener(_onFocus);
  }

  FormHost? get _live => (_host?.mounted ?? false) ? _host : null;

  // The fields.

  @override
  void add(FormEntry field) {
    _fields.add(field);
    _kept[field] = field.formValue;
  }

  @override
  void remove(FormEntry field) {
    _fields.remove(field);
    _kept.remove(field);
    if (_focused == field) _focused = null;
    if (_touched.remove(field) && _isChanged) _afterFrame(_lookForChange);
  }

  /// True while the user has a change that the form did not send.
  bool get isChanged => _isChanged;

  bool get _hasChange =>
      _touched.any((field) => field.name != null && field.isEnabled && !_isSame(field.formValue, _kept[field]));

  void _lookForChange() {
    if (_live == null || _hasChange == _isChanged) return;
    _isChanged = !_isChanged;
    notifyListeners();
  }

  static bool _isSame(Object? a, Object? b) => switch ((a, b)) {
    (final List<Object?> a, final List<Object?> b) => listEquals(a, b),
    (final Set<Object?> a, final Set<Object?> b) => setEquals(a, b),
    (final Map<Object?, Object?> a, final Map<Object?, Object?> b) => mapEquals(a, b),
    _ => a == b,
  };

  @override
  void changed(FormEntry field) {
    _touched.add(field);
    _lookForChange();
    if (!_server.containsKey(field.name)) return;
    afterPress(() {
      if (_server.containsKey(field.name)) _setErrors(server: {..._server}..remove(field.name));
    });
  }

  @override
  String? serverErrorOf(String name) => _server[name] ?? _checks[name];

  /// The values of the fields that have a name and are not disabled.
  Map<String, Object?> get values {
    final values = <String, Object?>{};
    for (final field in _fields) {
      final name = field.name;
      if (name == null || !field.isEnabled) continue;
      assert(!values.containsKey(name), 'Two fields of the form have the name "$name".');
      values[name] = field.formValue;
    }
    return values;
  }

  /// The fields that the user can change, in the sequence of the page.
  List<FormEntry> get _inOrder {
    final fields = _fields.where((field) => field.isEnabled && field.context.mounted).toList();
    if (fields.isEmpty) return fields;
    return inReadingOrder(fields, (field) {
      final box = field.context.findRenderObject();
      return box is RenderBox && box.hasSize && box.attached ? box.localToGlobal(Offset.zero) & box.size : Rect.zero;
    }, direction: Directionality.of(fields.first.context));
  }

  FormEntry? _named(String name) =>
      _fields.where((field) => field.name == name && field.isEnabled).firstOrNull ??
      _fields.where((field) => field.name == name).firstOrNull;

  /// Moves the focus to the first field.
  void focusFirst() => _inOrder.firstOrNull?.takeFocus();

  /// Moves the focus to [field] and brings the field into view. A closed part around it opens first.
  void goTo(FormEntry field) {
    void go({bool isOpening = false}) {
      if (!field.context.mounted) return;
      field.takeFocus();
      // The focus arrives in a microtask.
      scheduleMicrotask(() {
        if (!field.context.mounted) return;
        unawaited(bringIntoView(field.context, alignment: 0.5, animate: false));
        _showControl(field);
        if (isOpening) _follow(field);
      });
    }

    Reveal.openAround(field.context) ? _afterFrame(() => go(isOpening: true)) : go();
  }

  /// In a field that is higher than the window, the control with the focus is in view.
  static bool _showControl(FormEntry field) {
    final control = primaryFocus?.context;
    if (control == null || !_isIn(field, control)) return false;
    unawaited(bringIntoView(control, animate: false));
    return true;
  }

  /// The place of the field changes while the part around it opens.
  void _follow(FormEntry field, [Duration? end]) => WidgetsBinding.instance.addPostFrameCallback((time) {
    final host = _live;
    if (host == null || !field.context.mounted) return;
    unawaited(bringIntoView(field.context, animate: false));
    final until = end ?? time + host.context.mono.duration.base * 2;
    if (_showControl(field) && time < until) _follow(field, until);
  });

  // The send.

  @override
  void submitFrom(FormEntry field) => submit();

  @override
  void submit({String? action, bool validate = true}) {
    if (_isBusy || _live == null) return;
    _isBusy = _isQuiet = true;
    // The changes of the app in the same event are on the page after the frame.
    _afterFrame(() => validate ? _examine(action) : _send(_dataFor(action)));
  }

  MonoFormData _dataFor(String? action) {
    _action = action;
    return MonoFormData(values, action: action);
  }

  void _examine(String? action) {
    final host = _live;
    if (host == null) return;
    final data = _dataFor(action);
    final failed = {'': host.failedText};
    var checks = _check(data) ?? failed;
    _setErrors(checks: checks, server: const {});
    try {
      for (final field in _fields.toList()) {
        if (field.isEnabled) field.check();
      }
    } catch (error, stack) {
      _report(error, stack);
      _setErrors(checks: checks = failed);
    }
    // The fields show the errors of the app after the next frame.
    _afterFrame(() {
      final problems = _find();
      problems.isEmpty ? _send(data) : _refuse(problems);
    });
  }

  /// The errors of the check of the app. Null when the check fails.
  Map<String, String>? _check(MonoFormData data) {
    _seen = data.values;
    try {
      return _withText(_host?.widget.validator?.call(data));
    } catch (error, stack) {
      _report(error, stack);
      return null;
    }
  }

  void _send(MonoFormData data) {
    final host = _live;
    if (host == null) return;
    _setProblems(const []);
    _sent = data.values;
    final FutureOr<MonoFormErrors?> answer;
    try {
      answer = host.widget.onSubmit(data);
    } catch (error, stack) {
      return _fail(error, stack);
    }
    if (answer is! Future<MonoFormErrors?>) return _end(answer);
    _isQuiet = false;
    _isSending = true;
    notifyListeners();
    unawaited(answer.then(_end, onError: _fail));
  }

  void _fail(Object error, StackTrace stack) {
    _report(error, stack);
    _end({'': _live?.failedText});
  }

  void _end(MonoFormErrors? answer) {
    final host = _live;
    if (host == null) return;
    final errors = _withText(answer);
    if (errors.isNotEmpty) {
      _isQuiet = true;
      _setErrors(server: errors);
      return _afterFrame(() => _refuse(_find()));
    }
    _isBusy = _isSending = _isQuiet = false;
    final isStopped = identical(answer, MonoForm.stopped);
    if (!isStopped) {
      // The user can change a value while the form sends.
      for (final field in _fields) {
        _kept[field] = _sent.containsKey(field.name) ? _sent[field.name] : field.formValue;
      }
      _isChanged = _hasChange;
    }
    notifyListeners();
    if (isStopped) return;
    // The system can offer to keep a password.
    TextInput.finishAutofillContext();
    host.emit(MonoMoment.success);
  }

  /// The send stops, and the summary shows the errors.
  void _refuse(List<FormProblem> problems) {
    final host = _live;
    if (host == null) return;
    _isBusy = _isSending = false;
    _setProblems(problems);
    host.emit(MonoMoment.error);
    _afterFrame(() {
      _live?.goToSummary();
      _isQuiet = false;
    });
  }

  /// Gives each field its first value and removes each error.
  void reset() {
    final host = _live;
    if (host == null || host.widget.onReset?.call() == false) return;
    _resets++;
    _isQuiet = true;
    _setErrors(checks: const {}, server: const {});
    for (final field in _fields.toList()) {
      field.reset();
    }
    _setProblems(const []);
    _touched.clear();
    _lookForChange();
    _afterFrame(() {
      _isQuiet = _isBusy && !_isSending;
      // A field that the app controls has its first value after the build.
      for (final field in _fields) {
        _kept[field] = field.formValue;
      }
    });
  }

  // The errors.

  static Map<String, String> _withText(MonoFormErrors? errors) => {
    for (final MapEntry(:key, :value) in (errors ?? const {}).entries)
      if (value != null && value.isNotEmpty) key: value,
  };

  void _setErrors({Map<String, String>? checks, Map<String, String>? server}) {
    if (mapEquals(checks ?? _checks, _checks) && mapEquals(server ?? _server, _server)) return;
    _checks = checks ?? _checks;
    _server = server ?? _server;
    _watch();
    notifyListeners();
  }

  void _setProblems(List<FormProblem> problems) {
    if (listEquals(problems, _problems)) return;
    _problems = problems;
    _watch();
    notifyListeners();
  }

  FormProblem? _problemOf(FormEntry field) {
    if (!field.isEnabled || !_fields.contains(field)) return null;
    final name = field.name;
    final text = field.shownError ?? (name == null ? null : serverErrorOf(name));
    return text == null ? null : FormProblem(field: field, name: name, label: field.label, text: text);
  }

  /// Each error in the sequence of the fields, then the errors with no field.
  List<FormProblem> _find() => [
    for (final field in _inOrder) ?_problemOf(field),
    for (final MapEntry(key: name, value: text) in {..._checks, ..._server}.entries)
      if (switch (_named(name)) {
        null => true,
        // The user cannot correct a disabled field, thus only an error of the server counts.
        final field => !field.isEnabled && _server.containsKey(name),
      })
        FormProblem(name: name, text: text),
  ];

  /// After each frame, the errors that are correct now go away. The page can change for many causes, for example a value of
  /// the app or a field that goes away.
  void _watch() {
    if (_isWatching || (_problems.isEmpty && _checks.isEmpty)) return;
    _isWatching = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isWatching = false;
      if (_live == null) return;
      if (!_isBusy) afterPress(_review);
      _watch();
    });
  }

  /// Removes the errors that are correct now. A field that the app replaced is the field with the same name.
  void _review() {
    if (_isBusy || _live == null) return;
    final values = this.values;
    if (_checks.isNotEmpty && !mapEquals(values, _seen)) {
      final now = _check(MonoFormData(values, action: _action));
      if (now != null) {
        _setErrors(checks: {..._checks}..removeWhere((name, _) => name.isNotEmpty && !now.containsKey(name)));
      }
    }
    _setProblems([
      for (final problem in _problems)
        if (problem.field case final field?)
          ?_problemOf(_fields.contains(field) ? field : _named(problem.name ?? '') ?? field)
        else if (serverErrorOf(problem.name!) != null)
          problem,
    ]);
  }

  // The focus.

  static bool _isIn(FormEntry field, BuildContext place) {
    if (!place.mounted || !field.context.mounted) return false;
    if (place == field.context) return true;
    var isIn = false;
    place.visitAncestorElements((element) => !(isIn = element == field.context));
    return isIn;
  }

  void _onFocus() {
    final node = FocusManager.instance.primaryFocus;
    final place = node?.context;
    final now = place == null ? null : _fields.where((field) => _isIn(field, place)).firstOrNull;
    final last = _focused;
    if (now == last) return;
    // A list or a calendar that the field opened, for example a sheet: the user did not leave the field.
    if (now == null && last != null && node != null && _isApart(node, last)) return;
    _focused = now;
    if (last == null) return;
    final resets = _resets;
    afterPress(() => _afterFrame(() => _leave(last, resets)));
  }

  static bool _isApart(FocusNode node, FormEntry field) {
    if (!field.context.mounted) return false;
    final mine = FocusScope.of(field.context, createDependency: false);
    final other = node is FocusScopeNode ? node : node.nearestScope;
    return other != null && other != mine && !other.ancestors.contains(mine) && !mine.ancestors.contains(other);
  }

  /// The error of one field shows after the user moves the focus out of it, and no other error.
  void _leave(FormEntry field, int resets) {
    if (_live == null || _isBusy || resets != _resets || _focused == field) return;
    if (!_fields.contains(field) || !field.isEnabled) return;
    final name = field.name;
    if (name != null && _host!.widget.validator != null) {
      final text = _check(MonoFormData(values, action: _action))?[name];
      _setErrors(checks: text == null ? ({..._checks}..remove(name)) : {..._checks, name: text});
    }
    field.check();
  }

  static void _report(Object error, StackTrace stack) =>
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'monorithm_ui'));

  static void _afterFrame(VoidCallback work) => WidgetsBinding.instance
    ..addPostFrameCallback((_) => work())
    ..ensureVisualUpdate();
}

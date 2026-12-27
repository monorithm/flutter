import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/field_value.dart';
import '../../base/in_view.dart';
import '../../base/reveal.dart';
import '../../base/tree_order.dart';
import '../../feedback/feedback.g.dart';
import '../../theme/mono_theme.dart';
import 'form.dart';
import 'form_validators.dart';

/// One error in the summary of a form.
@immutable
final class FormProblem {
  /// Makes an error of [field], or an error with no field.
  const FormProblem({this.field, this.name, this.label = '', required this.text});

  /// The field. Null for an error of the full form.
  final FormEntry? field;

  /// The name of the field or of the error. Null with no [field]: the text of a send that failed.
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

/// One send of the form, from the press to the answer of the app.
class _Send {
  _Send(this.action, {required this.checks});

  final String? action;

  /// False: the form does not examine its fields, for example for a draft.
  final bool checks;

  /// The values for the app. Null until the form reads its fields.
  Map<FormEntry, Object?>? values;

  /// The fields that the user changed after the form read them.
  final Set<FormEntry> changed = {};

  /// True after the app got the data.
  bool isGiven = false;

  /// True while the app needs time for its answer.
  bool isWaiting = false;

  /// True after a reset. The errors of the answer are then for values that the form does not have any more.
  bool isDropped = false;

  /// True when the user changed the value of [field], thus an error for the value of this send is not correct any more.
  bool isOld(FormEntry field) => changed.contains(field) && !_isSame(field.formValue, values?[field]);
}

/// Compares two values of a field. Two lists with the same items are the same value.
bool _isSame(Object? a, Object? b) => switch ((a, b)) {
  (final List<Object?> a, final List<Object?> b) => listEquals(a, b),
  (final Set<Object?> a, final Set<Object?> b) => setEquals(a, b),
  (final Map<Object?, Object?> a, final Map<Object?, Object?> b) => mapEquals(a, b),
  _ => a == b,
};

/// The fields of a form, their errors, and the send.
class FormEngine extends FormRegistry {
  FormHost? _host;
  bool _isDisposed = false;
  final List<FormEntry> _fields = [];

  /// The errors of the check of the app, by name. The empty name is the error of the full form.
  Map<String, String> _checks = const {};

  /// The errors of the server, by name. Only a change of the user removes one.
  Map<String, String> _server = const {};

  /// The text after a send or a check that failed. It stays until the next send.
  String? _failure;

  List<FormProblem> _problems = const [];

  /// The send that is in progress.
  _Send? _now;
  bool _isQuiet = false;
  bool _isWatching = false;
  bool _reviewWaits = false;

  /// The action of the last send. The check of the app can depend on it.
  String? _action;

  /// The values of the last check of the app.
  Map<String, Object?> _seen = const {};

  /// The fields that the user changed, with the value from before the first change. Thus a value that the app gave before is no
  /// change of the user. A value that the app gives after it does not end the change: it is often the answer to the user, for
  /// example the same text in capital letters.
  final Map<FormEntry, Object?> _kept = {};

  /// The same values for the fields that went away, by name. The next field with the name gets its value, for example after the
  /// app put the field into a different layout. A send and a reset empty it.
  final Map<String, Object?> _left = {};
  bool _isChanged = false;

  /// The number of the sends and of the resets. The check of a field that the user left does nothing after one of them.
  int _round = 0;

  /// The field with the focus, or the field that opened the surface with the focus.
  FormEntry? _focused;

  /// The errors in the summary.
  List<FormProblem> get problems => _problems;

  @override
  bool get isSending => _now?.isWaiting ?? false;

  @override
  bool get isQuiet => _isQuiet;

  @override
  bool get skipsCheck => _now != null && !_now!.checks;

  /// Connects the form.
  void attach(FormHost host) {
    final old = _host;
    _host = host;
    if (old == null) return FocusManager.instance.addListener(_onFocus);
    // The next form can take the controller in the frame in which the old form goes away.
    _clear();
    assert(() {
      _afterFrame(() {
        assert(!old.mounted, 'A MonoFormController can control only one form.');
      });
      return true;
    }());
  }

  /// Ends the connection of [host].
  void detach(FormHost host) {
    if (_host != host) return;
    _host = null;
    FocusManager.instance.removeListener(_onFocus);
    _clear();
  }

  /// Forgets the send and the errors. The answer of a send that still runs then does nothing, also in the next form of the
  /// controller.
  void _clear() {
    final wasActive = _now != null || _problems.isNotEmpty || _checks.isNotEmpty || _server.isNotEmpty;
    _now = null;
    _isQuiet = false;
    _checks = _server = const {};
    _failure = _action = null;
    _problems = const [];
    _round++;
    // The next form of the controller has no change.
    _kept.clear();
    _left.clear();
    // The tree changes now, and the fields of the form go away with it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _lookForChange();
      if (wasActive) _tell();
    });
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  void _tell() {
    if (!_isDisposed) notifyListeners();
  }

  FormHost? get _live => (_host?.mounted ?? false) ? _host : null;

  // The fields.

  @override
  void add(FormEntry field) {
    _fields.add(field);
    if (_left.isNotEmpty) _afterFrame(_lookForChange);
  }

  @override
  void remove(FormEntry field) {
    _fields.remove(field);
    if (_focused == field) _focused = null;
    if (!_kept.containsKey(field)) return;
    final first = _kept.remove(field);
    if (field.name case final name?) _left[name] = first;
    _afterFrame(_lookForChange);
  }

  /// Gives the first value of a field that went away to the field with the same name.
  void _passOn() {
    if (_left.isEmpty) return;
    var isNew = false;
    for (final field in _fields) {
      if (!_left.containsKey(field.name)) continue;
      _kept[field] = _left[field.name];
      isNew = true;
    }
    if (!isNew) return;
    for (final field in _kept.keys) {
      _left.remove(field.name);
    }
    _watch();
  }

  /// True while the user has a change that the form did not send.
  bool get isChanged => _isChanged;

  bool get _hasChange =>
      _kept.entries.any((it) => it.key.name != null && it.key.isEnabled && !_isSame(it.key.formValue, it.value));

  void _lookForChange() {
    _passOn();
    if (_hasChange == _isChanged) return;
    _isChanged = !_isChanged;
    _tell();
  }

  @override
  void willChange(FormEntry field) {
    _passOn();
    if (!_kept.containsKey(field)) _kept[field] = field.formValue;
    if (_now?.values != null) _now!.changed.add(field);
  }

  @override
  void changed(FormEntry field) {
    _lookForChange();
    _watch();
    if (!_server.containsKey(field.name)) return;
    afterPress(() {
      if (_server.containsKey(field.name)) _setErrors(server: {..._server}..remove(field.name));
    });
  }

  @override
  void forgetChange(FormEntry field) {
    _kept.remove(field);
    _left.remove(field.name);
    _lookForChange();
  }

  @override
  String? serverErrorOf(String name) => _server[name] ?? _checks[name];

  /// The fields of now. While an animation puts one field in the place of another one with the same name, for example in an
  /// `AnimatedSwitcher`, only the new field counts.
  List<FormEntry> get _current {
    final names = <String, List<FormEntry>>{};
    for (final field in _fields) {
      if (field.name case final name?) (names[name] ??= []).add(field);
    }
    bool leaves(FormEntry field) =>
        names[field.name]?.any((other) => other != field && _leavesFor(field, other)) ?? false;
    return [
      for (final field in _fields)
        if (!leaves(field)) field,
    ];
  }

  /// True while a transition takes [field] away, and not [other].
  static bool _leavesFor(FormEntry field, FormEntry other) {
    final mine = _around(field), others = _around(other);
    if (mine == null || others == null) return mine == null;
    return mine.takeWhile((element) => !others.contains(element)).any((element) {
      final motion = switch (element.widget) {
        FadeTransition(:final opacity) => opacity,
        AnimatedWidget(:final Animation<Object?> listenable) => listenable,
        _ => null,
      };
      return motion?.status == AnimationStatus.reverse;
    });
  }

  /// The elements around [field], from the inner one to the root. Null when the build of now removes the field: a page can read
  /// the values during this build.
  static Set<Element>? _around(FormEntry field) {
    if (!field.context.mounted) return null;
    final around = <Element>{};
    try {
      field.context.visitAncestorElements(around.add);
    } on FlutterError {
      // Only a debug build gives this error.
      return null;
    }
    return around.contains(WidgetsBinding.instance.rootElement) ? around : null;
  }

  /// The field of each name that the form sends. The last one of two fields with the same name counts.
  Map<String, FormEntry> get _sent => {
    for (final field in _current)
      if (field.name case final name? when field.isEnabled) name: field,
  };

  /// Only a send examines the names: a page can read [values] in the middle of a build, when the tree has the old field and
  /// also the new one.
  bool _hasDifferentNames() {
    final names = <String>{};
    for (final field in _current) {
      final name = field.name;
      assert(name == null || !field.isEnabled || names.add(name), 'Two fields of the form have the name "$name".');
    }
    return true;
  }

  /// The values of the fields that have a name and are not disabled.
  Map<String, Object?> get values => _sent.map((name, field) => MapEntry(name, field.formValue));

  /// The fields that the user can change, in the sequence of the page.
  List<FormEntry> get _inOrder =>
      inTreeOrder(_current.where((field) => field.isEnabled && field.context.mounted), (field) => field.context);

  FormEntry? _fieldOf(String name) {
    final fields = _current.where((field) => field.name == name);
    return fields.where((field) => field.isEnabled).firstOrNull ?? fields.firstOrNull;
  }

  /// Moves the focus to the first field that shows.
  void focusFirst() => _inOrder.where((field) => !_isClosed(field.context)).firstOrNull?.takeFocus();

  /// True in a part of the page that cannot have the focus, for example in a closed section.
  static bool _isClosed(BuildContext place) {
    var isClosed = false;
    place.visitAncestorElements(
      (element) => !(isClosed = switch (element.widget) {
        ExcludeFocus(:final excluding) => excluding,
        _ => false,
      }),
    );
    return isClosed;
  }

  /// Moves the focus to [field] and brings the field into view. A closed part around it opens first.
  void goTo(FormEntry field) {
    void go({bool isOpening = false}) {
      if (!field.context.mounted) return;
      field.takeFocus();
      // The focus arrives in a microtask.
      scheduleMicrotask(() {
        if (!field.context.mounted) return;
        _bring(field.context, alignment: 0.5);
        _showControl(field);
        if (isOpening) return _follow(field);
        // A row of a lazy list has its correct place only after the scroll.
        _afterFrame(() {
          if (field.context.mounted && !_showControl(field)) _bring(field.context);
        });
      });
    }

    Reveal.openAround(field.context) ? _afterFrame(() => go(isOpening: true)) : go();
  }

  /// Brings a place into view with no motion.
  static void _bring(BuildContext place, {double? alignment}) =>
      unawaited(bringIntoView(place, alignment: alignment, animate: false));

  /// In a field that is higher than the window, the control with the focus is in view.
  static bool _showControl(FormEntry field) {
    final control = primaryFocus?.context;
    if (control == null || !_isIn(field, control)) return false;
    _bring(control);
    return true;
  }

  /// The place of the field changes while the part around it opens.
  void _follow(FormEntry field, [Duration? end]) => WidgetsBinding.instance.addPostFrameCallback((time) {
    final host = _live;
    if (host == null || !field.context.mounted) return;
    _bring(field.context);
    final until = end ?? time + host.context.mono.duration.base * 2;
    if (_showControl(field) && time < until) _follow(field, until);
  });

  // The send.

  @override
  void submitFrom(FormEntry field) => submit();

  @override
  void submit({String? action, bool validate = true}) {
    if (_now != null || _live == null) return;
    final send = _now = _Send(action, checks: validate);
    _isQuiet = true;
    _round++;
    // The changes of the app in the same event are on the page after the frame.
    _afterFrameOf(send, () {
      final data = _read(send);
      if (data != null) validate ? _examine(send, data) : _give(send, data);
    });
  }

  /// Runs [work] after the frame, if [send] is still in progress then.
  void _afterFrameOf(_Send send, VoidCallback work) => _afterFrame(() {
    if (_now == send && _live != null) work();
  });

  /// The data for the app. Null when the form cannot read it: the developer gets the error, and the user can send again.
  MonoFormData? _read(_Send send) {
    try {
      assert(_hasDifferentNames());
      final fields = _sent;
      final values = send.values = {for (final field in fields.values) field: field.formValue};
      _action = send.action;
      return MonoFormData(fields.map((name, field) => MapEntry(name, values[field])), action: send.action);
    } catch (error, stack) {
      _report(error, stack);
      _finish();
      return null;
    }
  }

  void _examine(_Send send, MonoFormData data) {
    final checks = _check(data);
    _failure = checks == null ? _live!.failedText : null;
    _setErrors(checks: checks ?? const {}, server: const {});
    try {
      for (final field in _current) {
        if (field.isEnabled) field.check();
      }
    } catch (error, stack) {
      _report(error, stack);
      _failure = _live!.failedText;
    }
    // The fields show the errors of the app after the next frame.
    _afterFrameOf(send, () {
      assert(_tellUnchecked() && _tellUnknown());
      final problems = _find();
      problems.isEmpty ? _give(send, data) : _refuse(problems);
    });
  }

  /// Tells the developer about each necessary field with no value and with no check.
  bool _tellUnchecked() {
    for (final field in _current.whereType<FieldValue>()) {
      if (field.isEnabled && field.shownError == null && isEmptyValue(field.formValue)) field.tellUnchecked();
    }
    return true;
  }

  bool _toldUnknown = false;

  /// Tells the developer one time about a field of Flutter that the form does not know.
  bool _tellUnknown() {
    void visit(Element element) {
      if (_toldUnknown || element.widget is MonoFormField || element.widget is Form) return;
      if (element.widget is! FormField) return element.visitChildren(visit);
      _toldUnknown = true;
      debugPrint(
        'A ${element.widget.runtimeType} is in a MonoForm, but the form does not know it: it does not call the validator and does '
        'not send the value. Put it into a MonoFormField.raw.',
      );
    }

    // An app can examine these fields with its own Form.
    final place = _live!.context;
    if (place.findAncestorWidgetOfExactType<Form>() == null) place.visitChildElements(visit);
    return true;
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

  void _give(_Send send, MonoFormData data) {
    _failure = null;
    _setProblems(const []);
    send.isGiven = true;
    final FutureOr<MonoFormErrors?> answer;
    try {
      answer = _live!.widget.onSubmit(data);
    } catch (error, stack) {
      return _fail(send, error, stack);
    }
    if (answer is! Future<MonoFormErrors?>) return _end(send, answer);
    if (_now == send) {
      send.isWaiting = true;
      _isQuiet = false;
      _tell();
    }
    unawaited(
      answer.then(
        (answer) => _end(send, answer),
        onError: (Object error, StackTrace stack) => _fail(send, error, stack),
      ),
    );
  }

  void _fail(_Send send, Object error, StackTrace stack) {
    _report(error, stack);
    _end(send, null, hasFailed: true);
  }

  void _end(_Send send, MonoFormErrors? answer, {bool hasFailed = false}) {
    // The form went away. The controller can already have a different form.
    if (_now != send || _live == null) return;
    final errors = _withText(answer);
    if (errors.isEmpty && !hasFailed) return _complete(send, isStopped: identical(answer, MonoForm.stopped));
    if (send.isDropped) return _finish();
    // The user can correct a value while the form sends. An error for the old value then does not show.
    errors.removeWhere(
      (name, _) => switch (_fieldOf(name)) {
        null => false,
        final field => send.isOld(field),
      },
    );
    _isQuiet = true;
    _failure = hasFailed ? _live!.failedText : null;
    _setErrors(server: errors);
    _afterFrameOf(send, () {
      if (send.isDropped) return _finish();
      _refuse(errors.isEmpty && !hasFailed ? const [] : _find());
    });
  }

  void _complete(_Send send, {required bool isStopped}) {
    if (!isStopped && !send.isDropped) {
      // The app has the values of now, or the ones from before a change during the send. It does not have a disabled field.
      _passOn();
      final left = {..._left};
      _left.clear();
      for (final MapEntry(key: sent, :value) in send.values!.entries) {
        // The field can be away now, or a different field with the same name can have its place.
        final name = sent.name;
        final field = _fields.contains(sent) || name == null ? sent : _fieldOf(name);
        final isNew = send.changed.contains(sent) || send.changed.contains(field);
        if (_kept.containsKey(field)) {
          isNew ? _kept[field!] = value : _kept.remove(field);
        } else if (isNew && left.containsKey(name)) {
          _left[name!] = value;
        }
      }
    }
    _isChanged = _hasChange;
    _finish();
    if (isStopped) return;
    // The system can offer to keep a password.
    TextInput.finishAutofillContext();
    _live?.emit(MonoMoment.success);
  }

  /// The send stops, and the summary shows [problems]. With none, the user can send again, and only the moment tells that the
  /// send did not complete.
  void _refuse(List<FormProblem> problems) {
    _setProblems(problems);
    _now = null;
    _tell();
    _live?.emit(MonoMoment.error);
    _afterFrame(() {
      if (problems.isNotEmpty) _live?.goToSummary();
      _endQuiet();
    });
  }

  void _finish() {
    _now = null;
    _endQuiet();
    _tell();
  }

  void _endQuiet() => _isQuiet = _now != null && !_now!.isWaiting;

  /// Gives each field its first value and removes each error. While the app sends, a second send still waits for the answer,
  /// but the errors of this answer do not show.
  void reset() {
    final host = _live;
    if (host == null || host.widget.onReset?.call() == false) return;
    _round++;
    _isQuiet = true;
    if (_now case final send?) send.isGiven ? send.isDropped = true : _now = null;
    _failure = _action = null;
    _setErrors(checks: const {}, server: const {});
    for (final field in _fields.toList()) {
      field.reset();
    }
    _setProblems(const []);
    _kept.clear();
    _left.clear();
    _lookForChange();
    _afterFrame(_endQuiet);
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
    _tell();
  }

  void _setProblems(List<FormProblem> problems) {
    if (listEquals(problems, _problems)) return;
    _problems = problems;
    _watch();
    _tell();
  }

  FormProblem? _problemOf(FormEntry field) {
    if (!field.isEnabled || !_fields.contains(field)) return null;
    final name = field.name;
    final text = field.shownError ?? (name == null ? null : serverErrorOf(name));
    return text == null ? null : FormProblem(field: field, name: name, label: field.label, text: text);
  }

  /// Each error in the sequence of the fields, then the errors with no field.
  List<FormProblem> _find() {
    // A range with a first day and a last day shows one error for the two.
    bool isShown(FormEntry field) => field is FormPart && _problemOf(field.owner) != null;
    return [
      for (final field in _inOrder)
        if (!isShown(field)) ?_problemOf(field),
      for (final MapEntry(key: name, value: text) in {..._checks, ..._server}.entries)
        if (switch (_fieldOf(name)) {
          null => true,
          // The user cannot correct a disabled field, thus only an error of the server counts.
          final field => !field.isEnabled && _server.containsKey(name),
        })
          FormProblem(name: name, text: text),
      if (_failure case final text?) FormProblem(text: text),
    ];
  }

  /// After each frame, the errors that are correct now go away, and the form looks if the user still has a change. The page can
  /// change for many causes, for example a value of the app or a field that goes away.
  void _watch() {
    if (_isWatching || (_problems.isEmpty && _checks.isEmpty && _kept.isEmpty)) return;
    _isWatching = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isWatching = false;
      if (_isDisposed) return;
      _lookForChange();
      if (!PressWatch.isDown) {
        _review();
      } else if (!_reviewWaits) {
        _reviewWaits = true;
        afterPress(_review);
      }
      _watch();
    });
  }

  /// Removes the errors that are correct now. A field that the app replaced is the field with the same name.
  void _review() {
    _reviewWaits = false;
    if (_now != null || _live == null || (_problems.isEmpty && _checks.isEmpty)) return;
    if (_checks.isNotEmpty && !_isSeen(values)) _examineAgain();
    _setProblems([
      for (final problem in _problems)
        if (problem.field case final field?)
          ?_problemOf(_fields.contains(field) ? field : _fieldOf(problem.name ?? '') ?? field)
        else if (problem.name == null ? _failure != null : serverErrorOf(problem.name!) != null)
          problem,
    ]);
  }

  bool _isSeen(Map<String, Object?> values) =>
      values.length == _seen.length &&
      values.entries.every((it) => _seen.containsKey(it.key) && _isSame(it.value, _seen[it.key]));

  /// Calls the check of the app for the values of now. An error can only go away, but an error of [names] can also come.
  void _examineAgain({Set<String> names = const {}}) {
    final now = _check(MonoFormData(values, action: _action));
    if (now == null) return;
    _setErrors(
      checks: {
        for (final MapEntry(:key, :value) in _checks.entries)
          if (!names.contains(key) && now.containsKey(key)) key: value,
        for (final name in names) name: ?now[name],
      },
    );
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
    if (last == null || skipsCheck) return;
    final round = _round;
    afterPress(() => _afterFrame(() => _leave(last, round)));
  }

  static bool _isApart(FocusNode node, FormEntry field) {
    if (!field.context.mounted) return false;
    final mine = FocusScope.of(field.context, createDependency: false);
    final other = node is FocusScopeNode ? node : node.nearestScope;
    return other != null && other != mine && !other.ancestors.contains(mine) && !mine.ancestors.contains(other);
  }

  /// The error of one field shows after the user moves the focus out of it, and no other error.
  void _leave(FormEntry field, int round) {
    if (_live == null || _now != null || round != _round || _focused == field) return;
    if (!_current.contains(field) || !field.isEnabled) return;
    if (_host!.widget.validator != null) {
      final names = {
        ?field.name,
        for (final other in _current)
          if (other is FormPart && other.owner == field) ?other.name,
      };
      if (names.isNotEmpty) _examineAgain(names: names);
    }
    field.check();
  }

  static void _report(Object error, StackTrace stack) =>
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'monorithm_ui'));

  static void _afterFrame(VoidCallback work) => WidgetsBinding.instance
    ..addPostFrameCallback((_) => work())
    ..ensureVisualUpdate();
}

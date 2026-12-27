import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/field_frame.dart';
import '../../base/field_value.dart';
import '../../base/in_view.dart';
import '../../base/kept_focus.dart';
import '../../base/keyboard_bar.dart';
import '../../base/spoken.dart';
import '../../base/tells_when_shown.dart';
import '../../base/text_entry.dart';
import '../../base/text_style.dart';
import '../../base/whole_number.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../icons/mono_icon.dart';
import '../form/form_controller.dart';
import '../../l10n/direction.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../l10n/scripts.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'entry_format.dart';
import 'resize_grip.dart';
import 'save_state.dart';

/// The logic and the look of each field with a text. The text field, the money field, and the other fields of the package
/// with a text use it.
class EntryField<T> extends StatefulWidget {
  /// Makes the field. [format] is the rule between the text and the value.
  const EntryField({
    super.key,
    this.source = 'text-field',
    required this.label,
    required this.format,
    required this.empty,
    this.value,
    this.initialValue,
    this.onChanged,
    this.controller,
    this.focusNode,
    this.onFocusChange,
    this.autofocus = false,
    this.optional = false,
    this.optionalLabel,
    this.help,
    this.error,
    this.warning,
    this.disabledReason,
    this.enabled = true,
    this.readOnly = false,
    this.isRequired = false,
    this.name,
    this.form,
    this.validator,
    this.isUnchecked,
    this.warningValidator,
    this.onSave,
    this.onSubmitted,
    this.placeholder,
    this.valueLocale,
    this.staysAtStart = false,
    this.numbersLocale,
    this.isLeftToRight = false,
    this.isTabular = false,
    this.wraps = false,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autocorrect = true,
    this.autofillHints,
    this.inputFormatters,
    this.obscureText = false,
    this.focusSource,
    this.leading,
    this.sample,
    this.boxBuilder,
    this.insets,
    this.start,
    this.prefix,
    this.suffix,
    this.hint,
    this.end,
    this.isMultiline = false,
    this.minLines,
    this.maxLines,
    this.limit,
    this.counterFrom,
  });

  /// The id of the contract, for the moments.
  final String source;

  /// The label.
  final String label;

  /// The rule between the text and the value.
  final EntryFormat<T> format;

  /// The value of a field with no value.
  final T empty;

  /// The value of the app.
  final T? value;

  /// The value at the start and after a reset.
  final T? initialValue;

  /// Called one time for each change of the value by the user.
  final ValueChanged<T>? onChanged;

  /// The text of the app.
  final TextEditingController? controller;

  /// The focus of the text.
  final FocusNode? focusNode;

  /// Called when the text gets or loses the focus.
  final ValueChanged<bool>? onFocusChange;

  /// True takes the focus at the start.
  final bool autofocus;

  /// The mark for a field that is not necessary.
  final bool optional;

  /// A different text of the mark.
  final String? optionalLabel;

  /// The help text.
  final String? help;

  /// The error of the app.
  final String? error;

  /// The warning of the app.
  final String? warning;

  /// The cause of the disabled state.
  final String? disabledReason;

  /// False disables the field.
  final bool enabled;

  /// True: the user can select the text and not change it.
  final bool readOnly;

  /// True: a screen reader tells that the field is necessary.
  final bool isRequired;

  /// The name in the data of a form.
  final String? name;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// Examines the value at the end of the edit. A text is the error.
  final String? Function(T value)? validator;

  /// True: the app gave no check for this necessary field. Null: [validator] tells it.
  final bool? isUnchecked;

  /// Examines a correct value at the same time as [validator]. A text is the warning.
  final String? Function(T value)? warningValidator;

  /// Saves the value at the end of the edit.
  final FutureOr<void> Function(T value)? onSave;

  /// Called for Enter and for the action key of the keyboard.
  final ValueChanged<T>? onSubmitted;

  /// A sample of the value.
  final String? placeholder;

  /// The language of the value.
  final Locale? valueLocale;

  /// True: the value is at the start side of the layout, also in a language with a different direction.
  final bool staysAtStart;

  /// The locale of the counter.
  final Locale? numbersLocale;

  /// True: the value goes from left to right in each layout, for example a phone number.
  final bool isLeftToRight;

  /// True: each digit has the same width.
  final bool isTabular;

  /// True: a value that is wider than the field goes on the next line, and a word that is wider becomes smaller. The value has one
  /// line for the user. Use it for a short value that is a different value when it is cut, for example a date.
  final bool wraps;

  /// The keyboard.
  final TextInputType? keyboardType;

  /// The action key.
  final TextInputAction? textInputAction;

  /// The capital letters.
  final TextCapitalization textCapitalization;

  /// True: the keyboard corrects the text.
  final bool autocorrect;

  /// The meaning of the value for the system.
  final Iterable<String>? autofillHints;

  /// The changes of the text during the input.
  final List<TextInputFormatter>? inputFormatters;

  /// True hides the characters.
  final bool obscureText;

  /// The focus of a field that has more than one control, for example a button and the text. Null: the focus of the text.
  final ValueListenable<bool>? focusSource;

  /// A control at the start edge of the box, for example the button of the country. A line is between it and the text. It has its
  /// own line above the text (`isAbove`) when [sample] or the placeholder does not fit next to it.
  final Widget Function(BuildContext context, {required bool isAbove})? leading;

  /// A sample of the value, for the space next to [leading].
  final String? sample;

  /// Puts the box in a different widget, for example in one that opens a list next to it.
  final Widget Function(BuildContext context, Widget box)? boxBuilder;

  /// The space at the start side, between the parts, and at the end side of the box, in the border. The default is of a text field.
  final ({double start, double gap, double end})? insets;

  /// The part at the start, for example an icon.
  final Widget? start;

  /// The text before the value.
  final String? prefix;

  /// The text after the value.
  final String? suffix;

  /// The key that moves the focus to the field.
  final String? hint;

  /// The part at the end, for example a button.
  final Widget? end;

  /// True: the text has more than one line.
  final bool isMultiline;

  /// The minimum number of lines.
  final int? minLines;

  /// The maximum number of lines.
  final int? maxLines;

  /// The limit of the characters, for the counter.
  final int? limit;

  /// The count that the counter shows from.
  final int? counterFrom;

  @override
  State<EntryField<T>> createState() => EntryFieldState<T>();
}

/// A message below the field.
@immutable
class _Message {
  const _Message(this.text, {required this.isError, required this.byApp});

  final String text;
  final bool isError;
  final bool byApp;

  @override
  bool operator ==(Object other) =>
      other is _Message && other.text == text && other.isError == isError && other.byApp == byApp;

  @override
  int get hashCode => Object.hash(text, isError, byApp);
}

/// Tells the text of the user before the text field has it. Thus the field knows if the user or the app wrote a text.
class _UserText extends TextInputFormatter {
  _UserText(this.onText);

  final ValueChanged<String> onText;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    onText(newValue.text);
    return newValue;
  }
}

/// The state of an [EntryField].
class EntryFieldState<T> extends State<EntryField<T>>
    with FieldValue<T, EntryField<T>>, WidgetsBindingObserver, KeptInView, TellsWhenShown {
  final GlobalKey<TextEntryState> _entry = GlobalKey<TextEntryState>();
  TextEditingController? _ownController;
  FocusNode? _ownNode;
  late final SaveState<T> _saves;
  late final _UserText _watch = _UserText((text) => _userText = text);

  /// The text at the start of a controller of the app. A reset brings it back.
  T? _controllerStart;

  /// The last text that the field knows, and a text of the user that did not come in [_onText] yet.
  late String _text;
  String? _userText;

  /// The value of the last text of the user, until the app gives a different one.
  (T,)? _typed;

  /// The last value that the field compared with its text.
  late T _last;

  /// The last value that the app gave: the user can always write it again. The keyboard keeps the value of the start of the
  /// edit.
  late T _from;
  late T _keyboardFrom;

  /// The value of the text of the user. Null: the text shows the value of the app.
  (T,)? _draft;

  /// The user writes the text now: no answer of the app changes it. It ends when the focus goes away or at Enter.
  bool _isTyping = false;

  /// The user changed the text after the last check. Thus a new error of the app waits.
  bool _isEdited = false;

  /// The focus went out of the field, and the app did not answer yet.
  bool _isLeaving = false;

  /// The focus went out with a press, and the press did not end yet. No message changes in this time.
  bool _waitsForPress = false;

  bool _isFocused = false;
  bool _isHovered = false;
  bool _isComposing = false;

  /// The text before the composition, for the counter.
  String? _counted;

  /// The result of the last check, and the message on the screen.
  _Message? _checked;
  _Message? _shown;
  String? _serverError;

  double? _height;

  /// The control at the start edge has its own line.
  bool _isLeadAbove = false;

  /// The width of the sample and the placeholder, and what it comes from.
  ({Object source, double width})? _sampleWidth;

  /// The setting of the app for its focus node, while a disabled field takes no focus.
  bool? _canFocus;

  TextEditingController get _controller => widget.controller ?? _ownController!;
  FocusNode get _node => widget.focusNode ?? _ownNode!;

  @override
  FocusNode get fieldFocusNode => _node;

  @override
  FieldConfig<T> configOf(EntryField<T> widget) => FieldConfig(
    source: widget.source,
    label: widget.label,
    empty: widget.empty,
    value: widget.value,
    initialValue: widget.initialValue ?? _controllerStart,
    onChanged: widget.onChanged,
    name: widget.name,
    form: engineOf(widget.form),
    enabled: widget.enabled,
    readOnly: widget.readOnly,
    error: widget.error,
    validator: widget.validator,
    isUnchecked: widget.isUnchecked ?? (widget.isRequired && widget.validator == null),
  );

  @override
  Object? get formValue => widget.format.formValue(value);

  /// The value that a reset brings back. The rule of the text can ask for it.
  @override
  T get firstValue => super.firstValue;

  /// The error on the screen. An error of the app can wait until the end of the edit.
  @override
  String? get shownError => isEnabled && (_shown?.isError ?? false) ? _shown!.text : null;

  String? get _shownWarning => isEnabled && _shown?.isError == false ? _shown!.text : null;

  @override
  void initState() {
    WidgetsBinding.instance.addObserver(this);
    if (widget.controller case final controller?) _controllerStart = widget.format.read(controller.text, widget.empty);
    super.initState();
    _text = widget.format.write(value);
    if (widget.controller == null) {
      _ownController = TextEditingController(text: _text);
    } else {
      _text = widget.controller!.text;
    }
    if (widget.focusNode == null) _ownNode = FocusNode(debugLabel: widget.label);
    _controller.addListener(_onController);
    _node.addListener(_onFocus);
    widget.focusSource?.addListener(_onFocus);
    _saves = SaveState(value);
    _last = _from = _keyboardFrom = value;
    _setFocusable();
  }

  @override
  void followForm() {
    super.followForm();
    final server = _serverErrorNow;
    if (_isStarted && server == _serverError) return;
    // At the start, the message of the app shows at once.
    _isStarted = true;
    _serverError = server;
    _show(_messageNow, add: !_isEdited);
  }

  bool _isStarted = false;

  String? get _serverErrorNow => name == null ? null : form?.serverErrorOf(name!);

  @override
  void didUpdateWidget(EntryField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final isNewText = oldWidget.controller != widget.controller && _changeController(oldWidget.controller);
    if (oldWidget.focusNode != widget.focusNode) _changeNode(oldWidget.focusNode);
    if (oldWidget.focusSource != widget.focusSource) {
      oldWidget.focusSource?.removeListener(_onFocus);
      widget.focusSource?.addListener(_onFocus);
    }
    if (oldWidget.enabled != widget.enabled) _setFocusable();
    if (oldWidget.format != widget.format) _changeFormat(oldWidget.format);
    if (!isNewText) _followApp();
    if (oldWidget.error != widget.error || oldWidget.warning != widget.warning || oldWidget.enabled != widget.enabled) {
      _show(_messageNow, add: !_isEdited);
    }
  }

  @override
  void dispose() {
    _saveAtRemoval();
    _controller.removeListener(_onController);
    _node.removeListener(_onFocus);
    _restoreFocusable(_node);
    widget.focusSource?.removeListener(_onFocus);
    FieldFocus.forget(_onFocus);
    _ownController?.dispose();
    _ownNode?.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Uses a different controller. True: the field takes its text after this frame.
  bool _changeController(TextEditingController? old) {
    (old ?? _ownController)!.removeListener(_onController);
    if (widget.controller == null) {
      _ownController = TextEditingController(text: _text);
    } else {
      // The old controller of the field can still have listeners below this widget.
      final own = _ownController;
      _ownController = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => own?.dispose());
    }
    _controller.addListener(_onController);
    _userText = null;
    if (widget.controller != null) _controllerStart = widget.format.read(_controller.text, widget.empty);
    if (_controller.text == _text) return false;
    _text = _controller.text;
    _isTyping = false;
    _afterFrame(_takeText);
    return true;
  }

  void _changeNode(FocusNode? old) {
    final before = (old ?? _ownNode)!..removeListener(_onFocus);
    _restoreFocusable(before);
    if (widget.focusNode == null) {
      _ownNode = FocusNode(debugLabel: widget.label);
    } else {
      final own = _ownNode;
      _ownNode = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => own?.dispose());
    }
    _node.addListener(_onFocus);
    _setFocusable();
    // The focus does not go to the new node by itself, thus the edit ends. The app can give the focus to the new node in this
    // frame: the focus system moves it after the frame, and before this work.
    _afterFrame(
      () => scheduleMicrotask(() {
        if (mounted) _onFocus();
      }),
    );
  }

  /// A disabled field does not get the focus, but a field that becomes disabled during the edit keeps it. Thus the user can
  /// continue at the same place when the app enables it again.
  void _setFocusable() {
    if (widget.enabled || _node.hasFocus || _isFocused) return _restoreFocusable(_node);
    _canFocus ??= _node.canRequestFocus;
    _node.canRequestFocus = false;
  }

  /// Gives [node] the setting of the app again.
  void _restoreFocusable(FocusNode node) {
    if (_canFocus case final setting?) node.canRequestFocus = setting;
    _canFocus = null;
  }

  // The text and the value.

  /// True: the text is not a value by [rule], and it stays because the user must correct it. A disabled field shows no error,
  /// thus it shows the value of the app.
  bool _keepsText(EntryFormat<T> rule) {
    final draft = _draft;
    if (value != widget.empty && !(draft != null && isEnabled && rule.keepsWrongText)) return false;
    return rule.isWrong(_text, draft == null ? value : draft.$1);
  }

  /// Writes the value of the app, but not in the place of a wrong text. With [always], it replaces each text.
  void _writeValue({bool always = false}) {
    if (!always && _keepsText(widget.format)) return;
    _draft = null;
    _write(widget.format.write(value));
  }

  /// The app gave [now].
  void _takeFrom(T now) {
    // With no value, only a wrong text can stay, and not a value that the app did not take.
    _draft = now == widget.empty ? (widget.format.read(_text, now),) : null;
    _from = now;
    if (!_isTyping) _keyboardFrom = now;
  }

  /// Writes a text of the field itself.
  void _write(String text) {
    if (_controller.text == text) return;
    _text = text;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: math.min(math.max(0, _controller.selection.end), text.length)),
    );
  }

  /// A new currency or a new locale changes the format of the amount, and not the value.
  void _changeFormat(EntryFormat<T> old) {
    if (!_keepsText(old)) {
      if (value == widget.empty) return;
      _isTyping = false;
      _draft = null;
      return _write(widget.format.write(value));
    }
    // A text that was not an amount can be one in the new currency.
    if (!widget.format.readsAgain(old)) return;
    final now = widget.format.read(_text, _from);
    _draft = (now,);
    if (now == value) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _typed = (now,);
      change(now);
      _recheck();
    });
  }

  /// Reads the text again after a change of the rule, for example a different country. The text stays, or [text] replaces it.
  void readAgain([String? text]) {
    if (text != null) _write(text);
    final now = widget.format.read(_text, _from);
    _draft = (now,);
    if (now != value) {
      _typed = (now,);
      isEnabled ? change(now) : correctValue(now);
      _afterFrame(_followApp);
    }
    setState(_recheck);
  }

  /// Writes the value of the app again in this build, also while the user types. The app gave a different text, for example a part
  /// of a number, and the value can be the same: no value.
  void rewrite() {
    _isTyping = false;
    _draft = null;
    _hasNewText = true;
  }

  bool _hasNewText = false;

  /// Examines the value again after a change of a rule. It can only remove a message.
  void examineAgain() => setState(_recheck);

  /// Takes a value that the user selected in a different place, for example in a calendar. It ends the edit.
  void choose(T next) {
    if (!isEnabled) return;
    _isTyping = false;
    _draft = null;
    _typed = (next,);
    _saves.change();
    change(next);
    _write(widget.format.write(next));
    // The app gives its answer in this frame.
    _afterFrame(() {
      _followApp();
      setState(_recheck);
    });
  }

  /// Compares the field with the value of the app: the app can refuse or change the value of a key, also later.
  void _followApp() {
    final now = value;
    final typed = _typed;
    final isOther = (typed == null ? _last : typed.$1) != now;
    // The app can refuse the value of the text and keep its value. Only a different value takes the place of the text, also no
    // value.
    final isNew = isOther && now != _last;
    if (isOther) {
      _saves.give(now, isEditing: _isFocused || _isLeaving);
      _typed = null;
      if (isNew) _takeFrom(now);
    }
    final text = _text;
    if (widget.format.isText) {
      _write(widget.format.write(now));
    } else if (!_isTyping) {
      _writeValue(always: _hasNewText || isNew);
    }
    if (isOther || _hasNewText || _text != text) _recheck();
    _hasNewText = false;
    _last = now;
  }

  void _onController() {
    final TextEditingValue(:text, :composing) = _controller.value;
    final wasComposing = _isComposing;
    _isComposing = composing.isValid && !composing.isCollapsed;
    if (_isComposing && !wasComposing) _counted = _text;
    if (!_isComposing && wasComposing) {
      _counted = null;
      if (text == _text) _afterFrame(() => setState(_recheck));
    }
    // The text of the user comes in _onText directly after this call.
    if (text == _text || text == _userText) return;
    // The app wrote in its controller.
    _userText = null;
    _text = text;
    _isTyping = false;
    _takeText();
  }

  void _takeText() {
    final now = widget.format.read(_text, value);
    _saves.give(now, isEditing: _isFocused || _isLeaving);
    _typed = null;
    takeValue(now);
    _takeFrom(value);
    _last = value;
    setState(_recheck);
  }

  /// The user changed the text.
  void _onText(String typed) {
    final now = _controller.value;
    final edited = widget.format.edit(_text, now);
    final text = _text = edited.text;
    if (edited != now) _controller.value = edited;
    // The next change of the text can be of the app, also with the same text.
    _userText = null;
    _isTyping = true;
    final next = widget.format.read(text, _from);
    _draft = (next,);
    _typed = (next,);
    _saves.change();
    if (_isFocused) _isEdited = true;
    next == value ? setState(() {}) : change(next);
    // The app gives its answer in this frame.
    _afterFrame(() {
      _followApp();
      setState(_isFocused ? _recheck : _endFill);
    });
  }

  /// The system can fill a field that does not have the focus, for example the password together with the name. That is a
  /// complete edit. A new error waits for the user, as at a key.
  void _endFill() {
    if (!_isTyping) return _recheck();
    _endEdit();
    _save();
    if (_shown == null) _checked = null;
    _recheck();
  }

  void _afterFrame(VoidCallback work) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) work();
      })
      ..ensureVisualUpdate();
  }

  // The messages.

  _Message? get _messageNow {
    if (!isEnabled) return null;
    if (widget.error ?? _serverErrorNow case final text?) return _Message(text, isError: true, byApp: true);
    if (_checked case final checked? when checked.isError) return checked;
    if (widget.warning case final text?) return _Message(text, isError: false, byApp: true);
    return _checked;
  }

  _Message? _examine() {
    if (_keepsText(widget.format)) {
      return _Message(widget.format.wrongText(context), isError: true, byApp: false);
    }
    if (errorOf(value) case final text?) return _Message(text, isError: true, byApp: false);
    if (widget.warningValidator?.call(value) case final text?) return _Message(text, isError: false, byApp: false);
    return null;
  }

  /// Shows a message. With [add] false, a message can only stay or go away: a new message waits.
  void _show(_Message? next, {required bool add}) {
    if (_waitsForPress) return;
    final before = _shown;
    if (add) {
      _shown = next;
    } else if (before != null && !_hasSource(before)) {
      _shown = null;
    }
    if (_shown == before) return;
    tellError();
    final isNewWarning = _shownWarning != null && before?.isError != false;
    if (!isNewWarning || widget.readOnly) return;
    whenShown(() {
      if (_shownWarning != null) emitMoment(context, MonoMoment.warning, source: widget.source);
    });
  }

  /// A message stays while its source, the app or the check of the field, has a message of the same type.
  bool _hasSource(_Message message) {
    if (!message.byApp) return _checked?.isError == message.isError;
    return (message.isError ? widget.error ?? _serverErrorNow : widget.warning) != null;
  }

  /// The message goes away when the value becomes correct. No new message shows at a key.
  ///
  /// The keyboard of a phone has a composition for each word. Thus a correct word removes the message at once there.
  void _recheck() {
    if ((_shown ?? _checked) == null || (_isComposing && !_isPhone)) return;
    _checked = _examine();
    if (isEnabled) _show(_messageNow, add: false);
  }

  /// Ends the edit: the check of the value, then the format of the value.
  void _endEdit() {
    if (isEnabled) _checked = _examine();
    _isEdited = false;
    _isTyping = false;
    if (isEnabled) _write(widget.format.leave(_text));
    _writeValue();
    _keyboardFrom = _from;
  }

  @override
  bool check() {
    if (!isEnabled) return true;
    setState(() {
      _endEdit();
      _show(_messageNow, add: true);
    });
    return !(_checked?.isError ?? false) && widget.error == null;
  }

  @override
  void reset() {
    _checked = null;
    _shown = null;
    _isEdited = false;
    _isTyping = false;
    _typed = null;
    _controller.clearComposing();
    widget.format.reset();
    super.reset();
    _takeFrom(value);
    _write(widget.format.write(value));
    _saves.reset(value);
    _last = value;
  }

  // The focus, the keyboard, and the save.

  void _onFocus() {
    final source = widget.focusSource;
    final isFocused = source?.value ?? _node.hasFocus;
    // The ring shows where the focus is.
    if (isFocused == _isFocused) return source == null ? null : setState(() {});
    // The source gives its messages in the correct sequence.
    if (isFocused && source == null) FieldFocus.comes(_onFocus);
    setState(() => _isFocused = isFocused);
    if (_isFocused) {
      bringFocusIntoView();
    } else {
      _leave();
    }
    widget.onFocusChange?.call(_isFocused);
  }

  void _leave() {
    _isLeaving = true;
    _afterFrame(() => _isLeaving = false);
    if (!isEnabled) {
      setState(_endEdit);
      // The focus system calls its listeners now, and it does not permit a change of a node.
      return scheduleMicrotask(() {
        if (mounted) _setFocusable();
      });
    }
    setState(_endEdit);
    _save();
    // The message can move the pressed control, thus it waits. The save does not wait: the press can remove the field.
    _waitsForPress = PressWatch.isDown;
    afterPress(() {
      _waitsForPress = false;
      if (!mounted || !isEnabled || _isFocused) return;
      // The press can be on an action that sends the form with no check.
      setState(() => _show(_messageNow, add: !(form?.skipsCheck ?? false)));
    });
  }

  Future<void> _save() async {
    final onSave = widget.onSave;
    if (onSave == null || !isEnabled || widget.readOnly || (_checked?.isError ?? false)) return;
    final save = _saves.start(value);
    if (save != null) await _give(save, onSave);
  }

  /// The app removes the field during the edit, for example with a button that does not take the focus on a phone. The change of
  /// the user goes out after the frame, because the app can build in its function.
  void _saveAtRemoval() {
    final onSave = widget.onSave;
    if (onSave == null || !isEnabled || widget.readOnly || !(_isFocused || _isTyping)) return;
    if (_keepsText(widget.format) || errorOf(value) != null) return;
    final save = _saves.start(value);
    if (save != null) WidgetsBinding.instance.addPostFrameCallback((_) => _give(save, onSave));
  }

  Future<void> _give(PendingSave<T> save, FutureOr<void> Function(T value) onSave) async {
    try {
      await onSave(save.value);
    } catch (error, stack) {
      _saves.end(save, isSaved: false);
      // An exception is the answer "not saved". An error is a defect in the code of the app.
      if (error is Error) {
        FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'monorithm_ui'));
      }
      return;
    }
    _saves.end(save, isSaved: true);
    if (mounted) emitMoment(context, MonoMoment.success, source: widget.source);
  }

  static bool get _isPhone => switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.fuchsia => true,
    _ => false,
  };

  /// True while the Enter key of a hardware keyboard is down. The platform tells the key before it tells the action.
  static bool get _isEnterDown {
    final keys = HardwareKeyboard.instance.logicalKeysPressed;
    return keys.contains(LogicalKeyboardKey.enter) || keys.contains(LogicalKeyboardKey.numpadEnter);
  }

  /// Enter, or the action key of the on-screen keyboard. [isNext] is true for the key Next of the bar above a keyboard with no
  /// such key.
  void _onAction({bool isNext = false}) {
    // Enter confirms the text of an input method editor. The keyboard of a phone has a composition for each word, thus its
    // action key ends the word and acts.
    if (_isComposing && !_isPhone) return;
    _controller.clearComposing();
    // A disabled field and a read-only field get no action from the keyboard of a phone, but Enter can come from a computer.
    if (!isEnabled) return;
    if (!widget.readOnly) {
      check();
      _save();
    }
    widget.onSubmitted?.call(value);
    final action = isNext ? TextInputAction.next : widget.textInputAction ?? TextInputAction.done;
    // Also on a tablet, Enter of a hardware keyboard sends the form.
    if (!_isPhone || (form != null && _isEnterDown)) return form?.submitFrom(this);
    switch (action) {
      case TextInputAction.next || TextInputAction.previous:
        final next = action == TextInputAction.next ? _next : _entryAt(-1);
        next == null ? _node.unfocus() : next.requestFocus();
      case TextInputAction.send:
        // The user continues in the same field.
        form?.submitFrom(this);
      case TextInputAction.go || TextInputAction.search:
        _node.unfocus();
        form?.submitFrom(this);
      case _:
        _node.unfocus();
    }
  }

  /// The field that Next goes to, or null. With no action of the app, a phone number goes to the next text of its form, or of
  /// its page when it is not in a form. Each other number is then the end of the edit.
  FocusNode? get _next => switch (widget.textInputAction) {
    TextInputAction.next => _entryAt(1),
    null when widget.keyboardType?.index == TextInputType.phone.index => _entryAt(1, inForm: true),
    _ => null,
  };

  /// True: the bar above the keyboard shows Next, and else Done. The other fields can go away during a build, thus the field
  /// looks for the next one after the frame.
  bool _hasNext = false;

  void _findNext() {
    final hasNext = _isFocused && _next != null;
    if (hasNext != _hasNext) setState(() => _hasNext = hasNext);
  }

  /// The field with a text that is [step] places after this one. A button between the two fields does not open a keyboard. With
  /// [inForm], the text is in the form of this field, if this field has a form.
  FocusNode? _entryAt(int step, {bool inForm = false}) {
    final scope = _node.enclosingScope;
    if (scope == null) return null;
    final form = inForm ? this.form : null;
    final entries = readingOrder(
      scope.traversalDescendants.where((node) {
        final entry = node.context?.findAncestorStateOfType<TextEntryState>();
        // Also a button in the frame of a text is below its entry, for example the country of a phone number.
        return node == _node ||
            (entry != null &&
                node == entry.widget.focusNode &&
                entry.widget.enabled &&
                !entry.widget.readOnly &&
                (form == null || entry.context.getInheritedWidgetOfExactType<FormScope>()?.notifier == form));
      }),
    );
    final place = entries.indexOf(_node) + step;
    return place < 0 ? null : entries.elementAtOrNull(place);
  }

  @override
  void keepInView() {
    if (!_isFocused) return;
    // The on-screen keyboard opens: the label and the message stay in view with the text.
    _afterFrame(() => bringIntoView(context, animate: false));
  }

  void _press() {
    if (!isEnabled) return;
    _entry.currentState?.requestKeyboard();
  }

  // The look.

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final words = MonoLocalizations.of(context);
    final error = shownError;
    final counter = _counter(context);
    final help = !isEnabled ? widget.disabledReason ?? widget.help : _shownWarning ?? widget.help;
    final spoken = spokenField(
      context,
      label: widget.label,
      optional: widget.optional,
      optionalLabel: widget.optionalLabel,
      parts: [widget.prefix, widget.suffix],
      isRequired: widget.isRequired,
      enabled: isEnabled,
      error: error,
      help: help,
    );
    final hint = joinSpoken(context, [
      spoken.hint,
      if (counter != null) words.textFieldCounterName(counter.count, counter.limit),
    ]);
    Widget entry = SpokenEntry(
      label: spoken.label,
      hint: hint,
      enabled: isEnabled,
      isRequired: widget.isRequired,
      isInvalid: error != null,
      valueLocale: widget.valueLocale,
      onTap: _press,
      onFocus: _node.requestFocus,
      child: _textPart(context),
    );
    if (_hasNoActionKey) {
      // The app can add or enable the next field while this one has the focus.
      if (_isFocused && defaultTargetPlatform == TargetPlatform.iOS) _afterFrame(_findNext);
      entry = KeyboardBar(
        focusNode: _node,
        onNext: _hasNext ? () => _onAction(isNext: true) : null,
        onDone: _onAction,
        child: entry,
      );
    }
    if (widget.boxBuilder case final builder?) entry = builder(context, entry);
    return FieldFrame(
      label: widget.label,
      optional: widget.optional,
      optionalLabel: widget.optionalLabel,
      labelEnd: counter == null
          ? null
          : DirectedText(
              words.textFieldCounter(counter.count, counter.limit),
              style: textStyleOf(context, MonoTextSize.small, color: mono.color.fgMuted, tabular: true),
            ),
      help: widget.help,
      warning: _shownWarning,
      error: error,
      disabledReason: widget.disabledReason,
      enabled: isEnabled,
      onLabelPressed: _press,
      child: entry,
    );
  }

  TextInputType? get _keyboardType => widget.format.keyboardFor(_keyboardFrom) ?? widget.keyboardType;

  /// The number keyboards of an iPhone have no action key.
  bool get _hasNoActionKey {
    final type = _keyboardType;
    return type != null &&
        (type.index == TextInputType.phone.index || (type.index == TextInputType.number.index && type.signed != true));
  }

  ({String count, String limit})? _counter(BuildContext context) {
    final limit = widget.limit;
    if (limit == null) return null;
    // During a composition, the counter keeps the count of the text before it.
    final count = (_counted ?? _text).characters.length;
    if (count < (widget.counterFrom ?? (limit * 0.9).ceil())) return null;
    final formats = MonoFormats.of(context, locale: widget.numbersLocale);
    return (count: formats.number(count), limit: formats.number(limit));
  }

  Widget _textPart(BuildContext context) {
    final mono = context.mono;
    final geometry = TextFieldGeometry(mono);
    var style = textStyleOf(
      context,
      MonoTextSize.body,
      locale: widget.valueLocale,
      tabular: widget.isTabular || widget.isLeftToRight,
    );
    if (widget.isMultiline) {
      final size = style.fontSize!;
      style = style.copyWith(height: math.max(style.height!, geometry.multiLineLineHeight / size));
    }
    final affix = textStyleOf(context, MonoTextSize.body, color: mono.color.fgMuted);
    final hint = mono.density == MonoDensity.pointer ? widget.hint : null;
    final locale = widget.valueLocale;
    final leading = widget.leading;
    final lead = leading == null
        ? null
        : FieldLead(
            textWidth: _widthOfSample(context, style),
            onAbove: (isAbove) => setState(() => _isLeadAbove = isAbove),
            child: leading(context, isAbove: _isLeadAbove),
          );
    Widget text = TextEntry(
      key: _entry,
      controller: _controller,
      focusNode: _node,
      enabled: isEnabled,
      readOnly: widget.readOnly,
      autofocus: widget.autofocus,
      obscureText: widget.obscureText,
      placeholder: widget.placeholder,
      style: style,
      minLines: widget.minLines,
      maxLines: widget.isMultiline
          ? _maxLinesFor(context, style)
          // A screen reader and the web get a text with more lines for null.
          : widget.wraps && MediaQuery.textScalerOf(context).scale(1) > 1
          ? null
          : 1,
      keyboardType: _keyboardType,
      textInputAction: widget.textInputAction,
      textCapitalization: widget.textCapitalization,
      autocorrect: widget.autocorrect,
      enableSuggestions: widget.autocorrect,
      autofillHints: widget.autofillHints,
      inputFormatters: [
        if (widget.wraps) FilteringTextInputFormatter.singleLineFormatter,
        ...?widget.inputFormatters,
        _watch,
      ],
      textDirection: widget.isLeftToRight ? TextDirection.ltr : null,
      locale: locale,
      onChanged: _onText,
      onEditingComplete: widget.isMultiline ? null : _onAction,
      copyText: widget.format.copyText,
      frame: (context, entry) => _box(
        context,
        widget.wraps ? WholeNumber(caretSpace: TextEntry.caretSpace, child: entry) : entry,
        affix: affix,
        hint: hint,
        lead: lead,
      ),
    );
    if (locale != null && !widget.staysAtStart) {
      text = Directionality(textDirection: localeDirection(locale), child: text);
    }
    return MouseRegion(
      cursor: isEnabled ? SystemMouseCursors.text : SystemMouseCursors.forbidden,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: text,
    );
  }

  /// The maximum number of lines. A field that the user made higher shows more lines.
  int? _maxLinesFor(BuildContext context, TextStyle style) {
    final (maximum, height) = (widget.maxLines, _height);
    if (maximum == null || height == null) return maximum;
    // Flutter rounds the height of a line, thus the field measures it.
    final painter = TextPainter(
      text: TextSpan(text: ' ', style: shownStyleOf(context, style)),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    );
    final line = painter.preferredLineHeight;
    painter.dispose();
    final geometry = TextFieldGeometry(context.mono);
    final free = height - 2 * (geometry.multiLinePaddingBlock + geometry.inputBorder);
    return math.max(maximum, (free / line).floor());
  }

  /// The width that the sample and the placeholder need in [style], with the caret.
  double _widthOfSample(BuildContext context, TextStyle style) {
    final shown = shownStyleOf(context, style);
    final scaler = MediaQuery.textScalerOf(context);
    final texts = {?widget.sample, ?widget.placeholder};
    final source = (shown, scaler, texts.join('\n'));
    if (_sampleWidth case final known? when known.source == source) return known.width;
    var width = 0.0;
    for (final text in texts) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: shown),
        textDirection: widget.isLeftToRight ? TextDirection.ltr : directionOf(text),
        textScaler: scaler,
        locale: Localizations.maybeLocaleOf(context),
        maxLines: 1,
      )..layout();
      width = math.max(width, painter.width);
      painter.dispose();
    }
    _sampleWidth = (source: source, width: width + TextEntry.caretSpace);
    return _sampleWidth!.width;
  }

  Widget _box(
    BuildContext context,
    Widget entry, {
    required TextStyle affix,
    required String? hint,
    required FieldLead? lead,
  }) {
    final mono = this.context.mono;
    final geometry = TextFieldGeometry(mono);
    final multiline = widget.isMultiline;
    final hasAffix = widget.prefix != null || widget.suffix != null;
    // With a prefix or a control at the start edge, the border is around the parts and not in the padding.
    final border = hasAffix || lead != null ? 0.0 : geometry.inputBorder;
    final inset = geometry.inputPaddingInline + border;
    final insets = widget.insets;
    final box = Directionality(
      textDirection: Directionality.of(this.context),
      child: FieldBox(
        focused: widget.focusSource == null ? _isFocused : _node.hasFocus,
        hovered: _isHovered,
        invalid: shownError != null,
        enabled: isEnabled,
        minHeight: multiline ? math.max(geometry.multiLineMinHeight, _height ?? 0) : null,
        alignment: multiline ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        padding: multiline
            ? EdgeInsets.symmetric(horizontal: inset, vertical: geometry.multiLinePaddingBlock + geometry.inputBorder)
            : EdgeInsetsDirectional.only(
                start: insets == null ? inset : insets.start + border,
                // The icon of a button has the same inset as the text. The target around it is larger.
                end: insets != null
                    ? insets.end + border
                    : widget.end != null
                    ? math.max(0, inset - (mono.size.targetMin - mono.size.icon) / 2)
                    : hint != null
                    ? geometry.addOnGap
                    : inset,
              ),
        gap: insets?.gap,
        lead: lead,
        start: widget.start == null
            ? null
            : ExcludeSemantics(
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: mono.color.fgMuted),
                  child: IconSize(size: mono.size.icon, child: widget.start!),
                ),
              ),
        prefix: _affix(widget.prefix, affix),
        suffix: _affix(widget.suffix, affix),
        end: widget.end ?? (hint == null ? null : _KeyCap(hint)),
        // A large text does not touch the border.
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: multiline ? 0 : mono.space.x1),
          child: Directionality(textDirection: Directionality.of(context), child: entry),
        ),
      ),
    );
    if (!multiline || mono.density == MonoDensity.touch || !isEnabled) return box;
    return ResizeGrip(onResize: (height) => setState(() => _height = height), child: box);
  }

  Widget? _affix(String? text, TextStyle style) =>
      text == null ? null : ExcludeSemantics(child: DirectedText(text, style: style));
}

/// The key that moves the focus to the field, in the look of a key. It is larger than a `KeySign`, which has the sizes of a
/// menu.
class _KeyCap extends StatelessWidget {
  const _KeyCap(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = TextFieldGeometry(mono);
    final style = textStyleOf(context, MonoTextSize.micro, color: mono.color.fg2, code: true);
    return ExcludeSemantics(
      child: CustomPaint(
        painter: _KeyCapPainter(
          fill: mono.color.selected,
          line: mono.color.lineStrong,
          radius: geometry.hintRadius,
          width: geometry.hintLine,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: geometry.hintHeight, minHeight: geometry.hintHeight),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: geometry.hintPaddingInline),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: DirectedText(text, style: style.copyWith(fontSize: geometry.hintText, height: 1)),
            ),
          ),
        ),
      ),
    );
  }
}

class _KeyCapPainter extends CustomPainter {
  const _KeyCapPainter({required this.fill, required this.line, required this.radius, required this.width});

  final Color fill, line;
  final double radius, width;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    canvas
      ..clipRRect(box)
      ..drawRect(Offset.zero & size, Paint()..color = fill)
      ..drawRect(Rect.fromLTWH(0, size.height - width, size.width, width), Paint()..color = line);
  }

  @override
  bool shouldRepaint(_KeyCapPainter old) =>
      old.fill != fill || old.line != line || old.radius != radius || old.width != width;
}

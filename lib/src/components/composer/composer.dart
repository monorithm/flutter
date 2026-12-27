import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/field_value.dart';
import '../../base/fit_row.dart';
import '../../base/focus_ring.dart';
import '../../base/message_line.dart';
import '../../base/motion.dart';
import '../../base/press_scale.dart';
import '../../base/pressable.dart';
import '../../base/spinner.dart';
import '../../base/spoken.dart';
import '../../base/text_entry.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import '../button/button_look.dart';
import '../form/form_controller.dart';

/// Different texts of one [MonoComposer], for example "Send the comment". Null gives the text of the package.
@immutable
final class MonoComposerMessages {
  /// Makes the texts.
  const MonoComposerMessages({
    this.send,
    this.empty,
    this.sending,
    this.sent,
    this.failed,
    this.counter,
    this.overLimit,
  });

  /// The name of the button.
  final String? send;

  /// The cause why the button is not active while there is no text.
  final String? empty;

  /// The activity.
  final String? sending;

  /// Tells a screen reader that the text is out.
  final String? sent;

  /// The message when the text did not go out, with the next step.
  final String? failed;

  /// The counter for a screen reader.
  final String Function(String count, String limit)? counter;

  /// Tells how many characters are over the limit. The number is a text for the reader and a number for the plural form.
  final String Function(String over, int amount)? overLimit;
}

/// Takes a comment or a message and sends it: a field that grows with its text, and the button Send.
///
/// ```dart
/// MonoComposer(
///   label: 'Add a comment',
///   messages: const MonoComposerMessages(send: 'Send the comment'),
///   onSend: (text) => comments.add(text),
/// )
/// ```
///
/// Put it directly below or next to a title that tells what the user writes, because the label shows only in the empty
/// field. For each other value, use a text field.
///
/// The field grows up when the parent holds the bottom edge of the composer, for example the footer of a sheet. Give the
/// composer of each conversation its own key or its own [controller]: a text that goes out then stays in its conversation.
class MonoComposer extends StatefulWidget {
  /// Makes a composer for [label].
  const MonoComposer({
    super.key,
    required this.label,
    this.placeholder,
    this.controller,
    this.initialValue,
    this.onChanged,
    required this.onSend,
    this.error,
    this.maxLines = 5,
    this.limit,
    this.locale,
    this.messages = const MonoComposerMessages(),
    this.enabled = true,
    this.disabledReason,
    this.name,
    this.form,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
    this.onKeyEvent,
  }) : assert(controller == null || initialValue == null, 'Give a controller or a first text'),
       assert(maxLines >= 1, 'The field shows one line or more'),
       assert(limit == null || limit > 0, 'The limit is 1 character or more');

  /// What the user writes, for example "Add a comment". It is the name of the field, and it shows in the empty field.
  final String label;

  /// A different hint for the empty field, for example "Write to the shop".
  final String? placeholder;

  /// The text, when the app reads it or changes it.
  final TextEditingController? controller;

  /// The first text. A reset of the form brings it back.
  final String? initialValue;

  /// Called for each change of the user, and when the composer empties the field after the send.
  final ValueChanged<String>? onChanged;

  /// Gets the text with no spaces and no empty lines at its start and at its end.
  ///
  /// With no future, the field is empty at once. While a future runs, the text stays in the field, and Send shows the
  /// activity. After an exception, the text stays, and a message tells it. To tell the cause, also set [error].
  ///
  /// The app can also empty its [controller] at the start of the send, for example to show the comment in its list at once.
  /// Then the user can write and send the next text during the wait. A message tells each text that does not go out, but the
  /// text comes back only into an empty field. Thus the app keeps each text until its answer, and shows a text that did not
  /// go out with an action such as "Try again".
  final FutureOr<void> Function(String text) onSend;

  /// An error of the app, for example the cause why it refuses the text. It stays until the app removes it.
  final String? error;

  /// The number of lines that the field shows before its text scrolls.
  final int maxLines;

  /// The limit of the characters that the reader sees. A counter shows near the limit. The composer does not cut a longer
  /// text, but the user cannot send it.
  final int? limit;

  /// The locale of the numbers of the counter.
  final Locale? locale;

  /// Different texts.
  final MonoComposerMessages messages;

  /// False: the user cannot write or send.
  final bool enabled;

  /// The cause of the disabled state. It shows above the field, for example "Sign in to write a comment".
  final String? disabledReason;

  /// The name of the text in the data of a form. Enter and Send do not send the form.
  final String? name;

  /// The form of a composer that is not below its form.
  final MonoFormController? form;

  /// The focus of the text.
  final FocusNode? focusNode;

  /// True takes the focus at the start.
  final bool autofocus;

  /// Called when the text gets the focus and when it loses it.
  final ValueChanged<bool>? onFocusChange;

  /// Gets each key before the composer. After [KeyEventResult.handled], Enter does not send, for example while a list of
  /// names is open.
  final FocusOnKeyEventCallback? onKeyEvent;

  @override
  State<MonoComposer> createState() => _MonoComposerState();
}

/// A text on its way to the app.
class _Task {
  _Task(this.text, this.controller);

  final String text;

  /// The field of the text. The result goes only to it, also when the app gives the composer the controller of a different
  /// conversation during the wait.
  final TextEditingController controller;

  /// True until the field gets a different text, for example when the app empties it at the start. After it, the same words are
  /// a new text of the user.
  bool isInField = true;
}

class _MonoComposerState extends State<MonoComposer> with FieldValue<String, MonoComposer> {
  static const String _source = 'composer';

  final GlobalKey<TextEntryState> _entryKey = GlobalKey<TextEntryState>();
  TextEditingController? _ownController;
  FocusNode? _ownNode;
  final FocusNode _area = FocusNode(debugLabel: 'composer', canRequestFocus: false, skipTraversal: true);

  TextEditingController get _controller => widget.controller ?? _ownController!;
  FocusNode get _node => widget.focusNode ?? _ownNode!;

  late String _text;
  late final String _first;
  bool _isFocused = false;

  /// The text of the last change by the user, until the controller tells it.
  String? _typed;

  /// The texts that go out now. A reset drops them.
  final Set<_Task> _tasks = {};

  /// The fields with a text that did not go out.
  final Set<TextEditingController> _failures = {};

  /// True while the composer itself writes in the field.
  bool _isWriting = false;

  /// The error that gave its moment.
  bool _showedProblem = false;

  bool _isComposing = false;

  /// The text before a composition: the counter does not change during it. On Android, each word is a composition, thus the
  /// counter counts it.
  String? _counted;
  bool _toldOver = false;

  /// True when the last pointer in the composer is a finger or a pen.
  bool _byTouch = switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.fuchsia => true,
    _ => false,
  };

  @override
  FocusNode get fieldFocusNode => _node;

  @override
  FieldConfig<String> configOf(MonoComposer widget) => FieldConfig(
    source: _source,
    label: widget.label,
    empty: '',
    initialValue: widget.initialValue,
    onChanged: widget.onChanged,
    name: widget.name,
    enabled: widget.enabled,
    error: widget.error,
    form: engineOf(widget.form),
  );

  // The composer emits the moments itself, also for a text that did not go out.
  @override
  bool get tellsError => false;

  @override
  String get firstValue => widget.initialValue ?? _first;

  /// The text of the field goes out now.
  bool get _isSending => _tasks.any((task) => task.isInField && task.controller == _controller);

  /// The text of the last send or a text from before it did not go out.
  bool get _failed => _failures.contains(_controller);

  String get _clean => _text.trim();

  /// The error of the app wins over the message of a failure.
  String? get _problem {
    if (!widget.enabled) return null;
    return shownError ?? (_failed ? widget.messages.failed ?? MonoLocalizations.of(context).composerFailed : null);
  }

  /// The error of the app or of the form. It does not show while the text goes out again. A text that did not go out does not
  /// stop the form.
  @override
  String? get shownError => _isSending ? null : super.shownError;

  /// Also a text that goes out, and one that did not go out, stay in a lazy list.
  @override
  bool get mustStay => super.mustStay || _tasks.isNotEmpty || _failures.isNotEmpty;

  int get _count => (_counted ?? _text).characters.length;

  int get _over => _overOf(_count);

  int _overOf(int count) => widget.limit == null || !widget.enabled ? 0 : math.max(0, count - widget.limit!);

  MonoFormats get _formats => MonoFormats.of(context, locale: widget.locale);

  String _overText(int over) {
    final write = widget.messages.overLimit ?? MonoLocalizations.of(context).composerOverLimit;
    return write(_formats.number(over), over);
  }

  @override
  void initState() {
    super.initState();
    _text = widget.controller?.text ?? widget.initialValue ?? '';
    _first = _text;
    if (widget.controller == null) _ownController = TextEditingController(text: _text);
    if (widget.focusNode == null) _ownNode = FocusNode(debugLabel: widget.label);
    if (widget.controller != null) takeValue(_text);
    _controller.addListener(_onController);
    _node.addListener(_onFocus);
    _setFocusable();
  }

  @override
  void followForm() {
    super.followForm();
    _tellProblem();
  }

  @override
  void didUpdateWidget(MonoComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) _changeController(oldWidget.controller);
    if (oldWidget.focusNode != widget.focusNode) _changeNode(oldWidget.focusNode);
    if (widget.error != null) _failures.remove(_controller);
    if (oldWidget.enabled != widget.enabled) {
      _setFocusable();
      final reason = widget.disabledReason;
      if (!widget.enabled && reason != null) announce(context, reason);
    }
    _tellProblem();
  }

  void _changeController(TextEditingController? old) {
    (old ?? _ownController)!.removeListener(_onController);
    final own = _ownController;
    _ownController = widget.controller == null ? TextEditingController(text: _text) : null;
    if (own != null) {
      _tasks.removeWhere((task) => task.controller == own);
      _failures.remove(own);
      WidgetsBinding.instance.addPostFrameCallback((_) => own.dispose());
    }
    _controller.addListener(_onController);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onController();
    });
  }

  void _changeNode(FocusNode? old) {
    (old ?? _ownNode)!.removeListener(_onFocus);
    final own = _ownNode;
    _ownNode = widget.focusNode == null ? FocusNode(debugLabel: widget.label) : null;
    if (own != null) WidgetsBinding.instance.addPostFrameCallback((_) => own.dispose());
    _node.addListener(_onFocus);
    _setFocusable();
  }

  @override
  void dispose() {
    _controller.removeListener(_onController);
    _node.removeListener(_onFocus);
    _ownController?.dispose();
    _ownNode?.dispose();
    _area.dispose();
    super.dispose();
  }

  // The text.

  /// A disabled composer does not get the focus, but it keeps the focus that it has.
  void _setFocusable() => _node.canRequestFocus = widget.enabled || _node.hasFocus;

  void _onFocus() {
    if (_node.hasFocus == _isFocused) return;
    setState(() => _isFocused = _node.hasFocus);
    if (!_isFocused) _setFocusable();
    widget.onFocusChange?.call(_isFocused);
  }

  /// During the send, the user cannot change the text. The field stays editable, else a phone closes its keyboard.
  TextEditingValue _onType(TextEditingValue old, TextEditingValue now) {
    if (_isSending && now.text != old.text) return old;
    _typed = now.text;
    return now;
  }

  void _onController() {
    final TextEditingValue(:text, :composing) = _controller.value;
    _isComposing = composing.isValid && !composing.isCollapsed;
    final counted = _isComposing && defaultTargetPlatform != TargetPlatform.android ? _counted ?? _text : null;
    if (counted != _counted) setState(() => _counted = counted);
    if (text != _text) {
      setState(() {
        _text = text;
        for (final task in _tasks) {
          if (task.controller == _controller && task.text != text) task.isInField = false;
        }
        // The user or the app removed the text. After a send, the message can be about a different text.
        if (_clean.isEmpty && !_isWriting) _failures.remove(_controller);
      });
      text == _typed ? change(text) : takeValue(text);
    }
    _typed = null;
    _tellOver();
    _tellProblem();
  }

  /// Tells one time that the text is too long.
  void _tellOver() {
    final over = _over;
    if (over > 0 && !_toldOver) announce(context, _overText(over));
    _toldOver = over > 0;
  }

  /// Emits the moment of an error one time, when the error shows.
  void _tellProblem() {
    final isQuiet = form?.isQuiet ?? false;
    if (_problem == null) {
      _showedProblem = false;
    } else if (!_showedProblem && (isQuiet || Visibility.of(context))) {
      // In a closed tab or section, the moment waits.
      _showedProblem = true;
      if (!isQuiet) emitMoment(context, MonoMoment.error, source: _source);
    }
    updateStay();
  }

  @override
  void reset() {
    _tasks.removeWhere((task) => task.controller == _controller);
    _failures.remove(_controller);
    super.reset();
    _write(_controller, firstValue);
    _tellProblem();
  }

  /// Writes a text of the composer itself.
  void _write(TextEditingController controller, String text) {
    if (controller.text == text || !_isAlive(controller)) return;
    _isWriting = true;
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _isWriting = false;
  }

  /// False for the controller of a conversation that the app closed. Only a debug build knows it, and only there a disposed
  /// controller gives an error.
  static bool _isAlive(TextEditingController controller) {
    try {
      return ChangeNotifier.debugAssertNotDisposed(controller);
    } on FlutterError {
      return false;
    }
  }

  // The send.

  void _send() {
    // The counter can wait for the end of a composition, but the full text goes out.
    final over = _overOf(_text.characters.length);
    if (over > 0) announce(context, _overText(over));
    final clean = _clean;
    if (!widget.enabled || _isSending || clean.isEmpty || over > 0) return;
    emitMoment(context, MonoMoment.send, source: _source);
    // The user can write the next text at once.
    if (_area.hasFocus) _node.requestFocus();
    final task = _Task(_controller.text, _controller);
    setState(() {
      _tasks.add(task);
      _failures.remove(_controller);
    });
    _tellProblem();
    FutureOr<void> answer;
    try {
      answer = widget.onSend(clean);
    } catch (error, stack) {
      return _fail(task, error, stack);
    }
    if (answer is! Future<void>) return _finish(task, isSent: true);
    unawaited(
      answer.then(
        (_) => _finish(task, isSent: true),
        onError: (Object error, StackTrace stack) => _fail(task, error, stack),
      ),
    );
  }

  void _fail(_Task task, Object error, StackTrace stack) {
    // An exception is the answer "not sent". An error is a defect in the code of the app.
    if (error is Error) {
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'monorithm_ui'));
    }
    if (!mounted) return;
    // The old message goes away for one frame, thus a screen reader reads the same words again.
    if (_failures.contains(task.controller)) {
      setState(() => _failures.remove(task.controller));
      _tellProblem();
    }
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _finish(task, isSent: false))
      ..ensureVisualUpdate();
  }

  void _finish(_Task task, {required bool isSent}) {
    if (!mounted || !_tasks.remove(task)) return;
    final _Task(:text, :controller) = task;
    final isShown = controller == _controller;
    setState(() {
      if (!isSent && widget.error == null) _failures.add(controller);
    });
    // A different text of the user or of the app stays.
    final next = switch (controller.text) {
      final now when isSent && task.isInField && now == text => '',
      final now when !isSent && now.trim().isEmpty => text,
      _ => null,
    };
    if (next != null && next != controller.text) {
      // The text of the user comes back, thus it is a change of the user.
      final isOfUser = !isSent && isShown && isEnabled;
      if (isOfUser) _typed = next;
      _write(controller, next);
      if (isShown && !isOfUser) widget.onChanged?.call(next);
    }
    if (isSent && isShown) {
      if (_text.isEmpty) forgetChange();
      announce(context, widget.messages.sent ?? MonoLocalizations.of(context).composerSent);
    }
    _tellProblem();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final result = widget.onKeyEvent?.call(node, event) ?? KeyEventResult.ignored;
    if (result != KeyEventResult.ignored || event is KeyUpEvent || !_node.hasPrimaryFocus) return result;
    final key = event.logicalKey;
    if (key != LogicalKeyboardKey.enter && key != LogicalKeyboardKey.numpadEnter) return result;
    final keys = HardwareKeyboard.instance;
    if (keys.isShiftPressed || keys.isAltPressed) return result;
    final isCommand = keys.isControlPressed || keys.isMetaPressed;
    // Enter confirms the text of an input method editor. On Android, each word is such a text.
    if (_isComposing && !(isCommand && defaultTargetPlatform == TargetPlatform.android)) return result;
    if (!isCommand && _byTouch) return result;
    if (event is KeyDownEvent) _send();
    return KeyEventResult.handled;
  }

  // The look.

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = ComposerGeometry(mono);
    final words = MonoLocalizations.of(context);
    final texts = widget.messages;
    final limit = widget.limit;
    final count = _count;
    final showsCounter = limit != null && widget.enabled && count >= (limit * 0.9).ceil();
    final over = _over;
    final problem = _problem;
    final reason = widget.enabled ? null : widget.disabledReason;
    final counter = showsCounter ? (_formats.number(count), _formats.number(limit)) : null;
    final spoken = spokenField(
      context,
      label: widget.label,
      enabled: widget.enabled,
      error: problem,
      disabledReason: reason,
    );
    final hint = joinSpoken(context, [
      spoken.hint,
      if (counter case (final count, final limit)) (texts.counter ?? words.composerCounter)(count, limit),
    ]);
    final message = problem != null || reason != null
        ? Padding(
            padding: EdgeInsets.only(bottom: geometry.messageGap),
            child: MessageLine(error: problem, disabledReason: reason, enabled: widget.enabled),
          )
        : null;
    final number = counter == null
        ? null
        : Padding(
            padding: EdgeInsets.only(bottom: geometry.messageGap),
            child: ExcludeSemantics(
              child: Text(
                words.textFieldCounter(counter.$1, counter.$2),
                style: textStyleOf(
                  context,
                  MonoTextSize.small,
                  color: over > 0 ? mono.color.dangerText : mono.color.fgMuted,
                  tabular: true,
                ),
              ),
            ),
          );
    return Listener(
      onPointerDown: (event) => _byTouch = switch (event.kind) {
        PointerDeviceKind.mouse || PointerDeviceKind.trackpad => false,
        _ => true,
      },
      child: Focus(
        focusNode: _area,
        includeSemantics: false,
        onKeyEvent: _onKey,
        child: TextFieldTapRegion(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (message != null || number != null)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: geometry.fieldPaddingInline),
                  child: message == null
                      ? Align(alignment: AlignmentDirectional.centerEnd, child: number)
                      : FitRow(
                          gap: mono.space.x3,
                          minTextWidth: mono.space.x8 * 6,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          endAlignment: AlignmentDirectional.centerEnd,
                          text: message,
                          end: number,
                        ),
                ),
              Row(
                key: const ValueKey('row'),
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: mono.space.x2,
                children: [
                  Expanded(
                    child: Semantics(
                      container: true,
                      enabled: widget.enabled,
                      label: spoken.label,
                      hint: hint,
                      onTap: widget.enabled ? () => _entryKey.currentState?.requestKeyboard() : null,
                      onFocus: widget.enabled ? _node.requestFocus : null,
                      validationResult: problem != null || over > 0
                          ? SemanticsValidationResult.invalid
                          : SemanticsValidationResult.none,
                      child: _entry(context, isInvalid: problem != null || over > 0),
                    ),
                  ),
                  _Send(
                    label: texts.send ?? words.composerSend,
                    activity: _isSending ? texts.sending ?? words.composerSending : null,
                    reason: !widget.enabled
                        ? reason
                        : over > 0
                        ? _overText(over)
                        : _clean.isEmpty
                        ? texts.empty ?? words.composerEmpty
                        : null,
                    onPressed: widget.enabled && _clean.isNotEmpty && over == 0 ? _send : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _entry(BuildContext context, {required bool isInvalid}) {
    final mono = context.mono;
    final geometry = ComposerGeometry(mono);
    final style = textStyleOf(context, MonoTextSize.body, color: mono.color.fg);
    final line = MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    final block = math.max(geometry.fieldPaddingBlockMin, (mono.size.controlMd - line) / 2);
    // In a low window, the field takes 40 % of the height in view.
    final view = MediaQuery.sizeOf(context).height - MediaQuery.viewInsetsOf(context).bottom;
    final height = math.max(line, math.min(widget.maxLines * line, view * 0.4 - 2 * block));
    final isEmpty = _text.isEmpty;
    final edge = isInvalid
        ? mono.color.danger
        : mono.moreContrast
        ? mono.color.fieldLine
        : null;
    final radius = BorderRadius.circular(geometry.fieldRadius);
    return Opacity(
      opacity: widget.enabled ? 1 : mono.opacity.disabled,
      child: TextEntry(
        key: _entryKey,
        controller: _controller,
        focusNode: _node,
        enabled: widget.enabled,
        autofocus: widget.autofocus,
        style: style,
        minLines: 1,
        maxLines: null,
        keyboardType: TextInputType.multiline,
        textInputAction: TextInputAction.newline,
        textCapitalization: TextCapitalization.sentences,
        inputFormatters: [TextInputFormatter.withFunction(_onType)],
        frame: (context, entry) => DecoratedBox(
          decoration: BoxDecoration(
            color: mono.color.selected,
            borderRadius: radius,
            boxShadow: [if (_isFocused) BoxShadow(color: mono.color.ring, spreadRadius: mono.focus.ringWidth)],
          ),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: radius,
              border: edge == null ? null : Border.all(color: edge, width: geometry.errorEdge),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: mono.size.controlMd),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: geometry.fieldPaddingInline, vertical: block),
                child: Stack(
                  children: [
                    // The hint gives the empty field its height, thus it is never cut.
                    if (isEmpty)
                      ExcludeSemantics(
                        child: Text(widget.placeholder ?? widget.label, style: style.copyWith(color: mono.color.fg2)),
                      ),
                    ConstrainedBox(
                      key: const ValueKey('entry'),
                      constraints: BoxConstraints(maxHeight: height),
                      child: entry,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The button Send. It never takes the focus at a press, thus the keyboard of a phone stays open.
class _Send extends StatefulWidget {
  const _Send({required this.label, required this.activity, required this.reason, required this.onPressed});

  final String label;

  /// The text of the activity while the text goes out.
  final String? activity;

  /// The cause why the button is not active.
  final String? reason;

  final VoidCallback? onPressed;

  @override
  State<_Send> createState() => _SendState();
}

class _SendState extends State<_Send> {
  /// The spinner shows after its delay. Until then, the icon stays.
  bool _showsSpinner = false;

  @override
  void didUpdateWidget(_Send oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activity == null) _showsSpinner = false;
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final _Send(:activity, :reason, :onPressed) = widget;
    final side = mono.size.controlMd;
    return Pressable(
      source: 'composer',
      // The composer emits the moment of the send.
      moment: null,
      focusOnPress: false,
      onPressed: activity == null ? onPressed : null,
      busy: activity != null,
      label: widget.label,
      value: activity,
      hint: activity == null ? reason : null,
      tip: activity ?? reason ?? widget.label,
      builder: (context, state) {
        final look = ButtonLook.of(mono, MonoButtonVariant.primary, state);
        return PressScale(
          pressed: state.pressed,
          scale: mono.scale.pressIcon,
          child: SmoothOpacity(
            opacity: onPressed != null || activity != null ? 1 : mono.opacity.disabled,
            child: FocusRing(
              show: state.ring,
              radius: side / 2,
              child: SmoothBox(
                decoration: BoxDecoration(color: look.fill, borderRadius: BorderRadius.circular(side / 2)),
                child: SizedBox.square(
                  dimension: side,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (!_showsSpinner) MonoIcon(MonoIcons.send, size: mono.size.icon, color: look.label),
                      if (activity != null)
                        Spinner(color: look.label, onShown: () => setState(() => _showsSpinner = true)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

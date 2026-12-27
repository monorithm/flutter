import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/semantics.dart' show SemanticsValidationResult;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/field_value.dart';
import '../../base/finger_menu.dart';
import '../../base/in_view.dart';
import '../../base/keyboard_bar.dart';
import '../../base/message_line.dart';
import '../../base/motion.dart';
import '../../base/spoken.dart';
import '../../base/text_selection.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../form/form_controller.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'code_boxes.dart';
import 'code_row.dart';

/// Gets a one-time code in a row of boxes, with one digit in each box.
///
/// The phone can fill the code from a message, and a paste fills all boxes. The code goes to [onComplete] after the last
/// digit. The result of [onComplete] is true for a correct code, false for a code that is not correct, and null for no
/// result, for example when there is no connection. For a code that is not correct, also give [error].
///
/// Put the action Change number near it, thus a user with a wrong number has a way back.
///
/// ```dart
/// MonoCodeEntry(
///   help: 'We sent the code to your email address',
///   error: error,
///   onComplete: (code) async {
///     final isCorrect = await api.check(code);
///     setState(() => error = isCorrect ? null : 'Type the code again, or get a new code');
///     return isCorrect;
///   },
/// )
/// ```
class MonoCodeEntry extends StatefulWidget {
  /// Makes a code entry with [length] boxes.
  const MonoCodeEntry({
    super.key,
    this.label,
    this.length = 6,
    this.value,
    this.initialValue,
    this.onChanged,
    this.onComplete,
    this.help,
    this.timer,
    this.error,
    this.validator,
    this.enabled = true,
    this.disabledReason,
    this.isRequired = false,
    this.name,
    this.form,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
  }) : assert(length > 1, 'A code has two digits or more');

  /// The name of the group. The default is the text One-time code in the language of the app.
  final String? label;

  /// The number of the boxes.
  final int length;

  /// The digits from the app. Null: the field keeps its own digits. A change from digits to null empties the boxes. A space is
  /// an empty box before a digit.
  final String? value;

  /// The digits at the start and after a reset of the form.
  final String? initialValue;

  /// Called for each change of the digits. The digits are always Latin digits.
  final ValueChanged<String>? onChanged;

  /// Examines the full code. The component calls it one time for each code, and it does not call it again before the
  /// result. The digits can change during that time: the new code then goes to the app after a result that is not true.
  ///
  /// The function must return the result: true, false, or null for no result. After false and after null, the entry shows the
  /// [error] that the app has at that time.
  ///
  /// ```dart
  /// onComplete: (code) async {
  ///   return api.check(code);
  /// },
  /// ```
  final FutureOr<bool?> Function(String code)? onComplete;

  /// One line below the boxes, for example where the code went.
  final String? help;

  /// The time until the user can get a new code, for example "Send a new code in 0:42".
  final String? timer;

  /// Tells how to correct the code. A text of one line is best.
  ///
  /// It goes away when the user changes a digit. It comes back after the next result of [onComplete] that is not true, or
  /// when its text changes. Set it to null at the start of each check. If you do not, the error of an old check can come back.
  ///
  /// With no [onComplete], for example when the app examines the code at a button, the code entry cannot know that the same
  /// text is a new error. Then set it to null in [onChanged]. In a `MonoForm`, `onSubmit` can return the error, and it shows
  /// each time.
  final String? error;

  /// Examines the code when the form sends its data. The code is empty while a box is empty. A text is the error.
  final String? Function(String code)? validator;

  /// False: the boxes accept no digit. The box with the focus keeps it, and the on-screen keyboard stays open.
  final bool enabled;

  /// Tells why the user cannot type a code.
  final String? disabledReason;

  /// True: a screen reader tells that the code is necessary. It adds no check. Use it together with a [validator], for example
  /// `MonoValidators.notEmpty`.
  final bool isRequired;

  /// The name of the code in the data of the form. For a code that is not complete, the form gets an empty text.
  final String? name;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// The focus of the group.
  final FocusNode? focusNode;

  /// True takes the focus at the start.
  final bool autofocus;

  /// Tells when the focus goes into the group and out of it.
  final ValueChanged<bool>? onFocusChange;

  @override
  State<MonoCodeEntry> createState() => _MonoCodeEntryState();
}

/// Gives each write of the system to the code entry, also a write that changes nothing.
class _BoxesController extends TextEditingController {
  _BoxesController(this._onEdit);

  final TextEditingValue Function(TextEditingValue next) _onEdit;

  @override
  set value(TextEditingValue next) => super.value = _onEdit(next);

  /// Writes a text of the code entry itself.
  void show(TextEditingValue value) => super.value = value;
}

class _MonoCodeEntryState extends State<MonoCodeEntry> with WidgetsBindingObserver, FieldValue<String, MonoCodeEntry> {
  static const String _source = 'code-entry';

  final GlobalKey<EditableTextState> _editable = GlobalKey();
  late final _BoxesController _controller = _BoxesController(_onEdit);
  FocusNode? _ownNode;
  late CodeBoxes _boxes;
  bool _isFocused = false;

  /// The box of a press. The focus comes later, and it then does not go to the first empty box.
  bool _isPressed = false;
  int? _hovered;

  /// The code that the app examines now.
  String? _examined;

  /// The digits after the last change of the user, and not those of the app.
  String _typed = '';

  /// The user changed the digits after the app gave its error.
  bool _isCorrected = false;

  /// The app gives the error of an old code in the frame of its result.
  bool _isOldResult = false;

  /// The moment for the refused code came with the result.
  bool _isRefused = false;

  /// The last text that the system gave.
  TextEditingValue? _system;

  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'MonoCodeEntry'));

  @override
  FieldConfig<String> configOf(MonoCodeEntry widget) => FieldConfig(
    source: _source,
    label: widget.label ?? '',
    empty: '',
    value: widget.value,
    initialValue: widget.initialValue,
    onChanged: widget.onChanged,
    name: widget.name,
    form: engineOf(widget.form),
    enabled: widget.enabled,
    error: widget.error,
    validator: (value) => widget.validator?.call(_codeOf(value)),
    isUnchecked: widget.isRequired && widget.validator == null,
  );

  @override
  FocusNode get fieldFocusNode => _node;

  @override
  String get label => widget.label ?? MonoLocalizations.of(context).codeEntryLabel;

  @override
  Object? get formValue => _codeOf(value);

  String _codeOf(String value) => CodeBoxes.of(value, widget.length).code;

  @override
  String? visibleError(String? error) => _isCorrected || _examined != null ? null : error;

  @override
  bool get tellsError => !_isRefused;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _boxes = CodeBoxes.of(value, widget.length);
    _controller.show(_boxes.text);
    _node.addListener(_onFocus);
    _setFocusable();
  }

  @override
  void didUpdateWidget(MonoCodeEntry oldWidget) {
    // A new error is about the digits of now, but not when the user changed them during the check.
    if (oldWidget.error != widget.error && !_isOldResult && (_examined == null || _examined == _typed)) {
      _isCorrected = false;
    }
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownNode)?.removeListener(_onFocus);
      _node.addListener(_onFocus);
      _isFocused = _node.hasFocus;
    }
    _setFocusable();
    _follow();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _node.removeListener(_onFocus);
    FieldFocus.forget(_onFocus);
    _ownNode?.dispose();
    _controller.dispose();
    super.dispose();
  }

  // A disabled code entry keeps the focus that it has: the user continues at the same box after the check of the app.
  void _setFocusable() => _node.canRequestFocus = widget.enabled || _node.hasFocus;

  // The digits.

  /// Shows the digits of the app, when they are different from the digits that the user typed.
  void _follow() {
    final digits = CodeBoxes.digitsOf(value, widget.length);
    if (!listEquals(digits, _boxes.digits)) _show(CodeBoxes(digits, CodeBoxes.firstEmpty(digits)));
  }

  void _show(CodeBoxes boxes) {
    _boxes = boxes;
    _system = null;
    _controller.show(boxes.text);
  }

  void _moveTo(int position) => setState(() => _show(_boxes.at(position)));

  TextEditingValue _onEdit(TextEditingValue next) {
    // Flutter writes the text of the boxes again after each change.
    if (next == _boxes.text) return next;
    final boxes = isEnabled ? _boxes.edit(next, last: _system) : null;
    if (boxes != null) _enter(boxes);
    _system = next;
    return _boxes.text;
  }

  /// Applies an input of the user. A full code goes to the app, and a paste of the same code goes again.
  void _enter(CodeBoxes boxes) {
    final changed = !listEquals(boxes.digits, _boxes.digits);
    setState(() => _boxes = CodeBoxes(boxes.digits, boxes.position));
    _typed = boxes.value;
    if (changed) {
      _isCorrected = true;
      _isRefused = false;
      change(boxes.value);
      // The app can keep the digits from before.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(_follow);
      });
    }
    if (boxes.code.isNotEmpty && (changed || boxes.isCode)) _give(boxes.code);
  }

  /// Gives the code to the app, and waits for the result.
  Future<void> _give(String code) async {
    final onComplete = widget.onComplete;
    if (onComplete == null || _examined != null || !isEnabled) return;
    setState(() {
      _examined = code;
      _isCorrected = true;
      _isRefused = false;
    });
    bool? isCorrect;
    try {
      isCorrect = await onComplete(code);
    } on Object catch (exception, stack) {
      // No result: the user can send the code again.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: exception,
          stack: stack,
          library: 'monorithm_ui',
          context: ErrorDescription('while the app examined a one-time code'),
        ),
      );
    }
    // The app enables the code entry with its result, thus in the next frame.
    if (mounted && !isEnabled) await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final isOld = _typed != code;
    setState(() {
      _examined = null;
      // With no result, the error of the app tells the cause, for example no connection.
      if (isCorrect != true && !isOld) _isCorrected = false;
    });
    if (isEnabled && isCorrect != null && (isCorrect || !isOld)) {
      _isRefused = !isCorrect;
      emitMoment(context, isCorrect ? MonoMoment.success : MonoMoment.error, source: _source);
    }
    tellError();
    if (isCorrect == true || !isOld) return;
    _isOldResult = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _isOldResult = false);
    final next = CodeBoxes.of(_typed, widget.length).code;
    if (next.isNotEmpty) await _give(next);
  }

  @override
  void reset() {
    _typed = '';
    _isCorrected = true;
    _isRefused = false;
    super.reset();
    setState(_follow);
  }

  // The focus.

  void _onFocus() {
    if (_node.hasFocus == _isFocused) return;
    if (_node.hasFocus) FieldFocus.comes(_onFocus);
    final isPressed = _isPressed;
    _isPressed = false;
    setState(() {
      _isFocused = _node.hasFocus;
      if (_isFocused && !isPressed) _show(_boxes.at(CodeBoxes.firstEmpty(_boxes.digits)));
    });
    _isFocused ? _bringIntoView() : _setFocusable();
    widget.onFocusChange?.call(_isFocused);
  }

  void _bringIntoView({bool animate = true}) => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) bringIntoView(context, animate: animate);
  });

  @override
  void didChangeMetrics() {
    if (_isFocused) _bringIntoView(animate: false);
  }

  void _press([int? position]) {
    if (!isEnabled) return;
    _moveTo(position ?? CodeBoxes.firstEmpty(_boxes.digits));
    _isPressed = !_node.hasFocus;
    _editable.currentState?.requestKeyboard();
  }

  /// False after a right click.
  bool _isFinger = false;

  /// The menu with Paste.
  void _openMenu(int position, {required bool isFinger}) {
    if (!isEnabled) return;
    _isFinger = isFinger;
    _press(position);
    // The menu is near the box, thus the box must have its new place.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _editable.currentState
        ?..hideToolbar()
        ..toggleToolbar();
    });
  }

  Widget _menu(BuildContext context, EditableTextState state) {
    if (SystemContextMenu.isSupportedByField(state)) {
      return SystemContextMenu.editableText(editableTextState: state, items: const [IOSSystemContextMenuItemPaste()]);
    }
    final items = state.contextMenuButtonItems.where((item) => item.type == ContextMenuButtonType.paste).toList();
    return items.isEmpty ? const SizedBox.shrink() : TextMenu(anchors: state.contextMenuAnchors, items: items);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => -1,
      LogicalKeyboardKey.arrowRight => 1,
      _ => 0,
    };
    final keyboard = HardwareKeyboard.instance;
    final hasModifier = keyboard.isAltPressed || keyboard.isControlPressed || keyboard.isMetaPressed;
    if (step == 0 || hasModifier || !isEnabled) return KeyEventResult.ignored;
    if (event is! KeyUpEvent) _moveTo(_boxes.position + step);
    return KeyEventResult.handled;
  }

  static bool get _isPhone => switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.fuchsia => true,
    _ => false,
  };

  void _onAction() {
    if (_isPhone) return _node.unfocus();
    if (isEnabled) form?.submitFrom(this);
  }

  // The look.

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = CodeEntryGeometry(mono);
    final error = shownError;
    final message = error ?? (!isEnabled ? widget.disabledReason ?? widget.help : widget.help);
    final muted = textStyleOf(context, MonoTextSize.small, color: mono.color.fgMuted);
    final spoken = spokenField(
      context,
      label: label,
      isRequired: widget.isRequired,
      help: error == null ? message : null,
    );
    return TextFieldTapRegion(
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: spoken.label,
        hint: spoken.hint,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: geometry.labelGap,
          children: [
            ExcludeSemantics(
              child: GestureDetector(
                onTap: isEnabled ? _press : null,
                child: DirectedText(
                  label,
                  style: textStyleOf(
                    context,
                    MonoTextSize.small,
                    color: mono.color.fg2,
                    weight: mono.fontWeight.strong,
                  ),
                ),
              ),
            ),
            KeyboardBar(focusNode: _node, onDone: _node.unfocus, child: _row(context, error)),
            _MessageSpace(
              textSize: MediaQuery.textScalerOf(context).scale(muted.fontSize!),
              lineHeight: muted.height!,
              child: message == null ? null : _message(context, message, muted, isError: error != null),
            ),
            if (widget.timer case final timer?)
              DirectedText(
                timer,
                style: textStyleOf(context, MonoTextSize.small, color: mono.color.fgMuted, tabular: true),
              ),
          ],
        ),
      ),
    );
  }

  Widget _message(BuildContext context, String text, TextStyle style, {required bool isError}) {
    if (!isError) return ExcludeSemantics(child: DirectedText(text, style: style));
    return FadeInOnce(
      active: !reducedMotionOf(context),
      child: Semantics(
        container: true,
        liveRegion: true,
        label: text,
        excludeSemantics: true,
        child: DirectedText(text, style: style.copyWith(color: context.mono.color.dangerText)),
      ),
    );
  }

  /// With reduced motion, the border and the ring change at once.
  Duration _time(BuildContext context) => reducedMotionOf(context) ? Duration.zero : context.mono.duration.fast;

  Widget _row(BuildContext context, String? error) {
    final mono = context.mono;
    final geometry = CodeEntryGeometry(mono);
    final digits = CodeBoxes.digitsOf(value, widget.length);
    final style = textStyleOf(context, MonoTextSize.title2, tabular: true, weight: mono.fontWeight.strong);
    return Directionality(
      // Digits go from left to right in each script.
      textDirection: TextDirection.ltr,
      child: Opacity(
        opacity: isEnabled ? 1 : mono.opacity.disabled,
        child: SelectionContainer.disabled(
          child: CodeRow(
            position: _boxes.position,
            boxWidth: geometry.boxWidth,
            minBoxWidth: mono.size.targetMin,
            gap: geometry.boxGap,
            minGap: mono.space.x1,
            entry: IgnorePointer(
              child: ExcludeSemantics(child: Center(child: _entry(context, style))),
            ),
            boxes: [for (final (index, digit) in digits.indexed) _box(context, index, digit, style, error: error)],
          ),
        ),
      ),
    );
  }

  Widget _box(BuildContext context, int index, String digit, TextStyle style, {required String? error}) {
    final mono = context.mono;
    final geometry = CodeEntryGeometry(mono);
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context);
    final isInvalid = error != null;
    final hasFocus = _isFocused && index == _boxes.position;
    final border = isInvalid
        ? mono.color.danger
        : hasFocus && isEnabled
        ? mono.color.ring
        : _hovered == index && isEnabled
        ? mono.color.fgMuted
        : mono.color.fieldLine;
    final spoken = spokenField(
      context,
      label: words.codeEntryDigit(formats.number(index + 1), formats.number(widget.length)),
      enabled: isEnabled,
      error: error,
    );
    return Semantics(
      container: true,
      excludeSemantics: true,
      textField: true,
      enabled: isEnabled,
      focusable: isEnabled,
      focused: hasFocus,
      label: spoken.label,
      hint: spoken.hint,
      value: digit,
      isRequired: widget.isRequired ? true : null,
      validationResult: isInvalid ? SemanticsValidationResult.invalid : SemanticsValidationResult.none,
      onTap: isEnabled ? () => _press(index) : null,
      onFocus: isEnabled ? () => _press(index) : null,
      onSetText: isEnabled ? (text) => _setText(index, text) : null,
      child: MouseRegion(
        cursor: isEnabled ? SystemMouseCursors.text : SystemMouseCursors.forbidden,
        onEnter: (_) => setState(() => _hovered = index),
        onExit: (_) => setState(() => _hovered = _hovered == index ? null : _hovered),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _press(index),
          onLongPress: () => _openMenu(index, isFinger: true),
          onSecondaryTap: () => _openMenu(index, isFinger: false),
          child: SmoothBox(
            duration: _time(context),
            decoration: BoxDecoration(
              color: mono.color.surface,
              borderRadius: BorderRadius.circular(mono.radius.md),
              border: Border.all(color: border, width: geometry.boxBorder),
              boxShadow: [
                if (hasFocus && isEnabled)
                  BoxShadow(
                    color: isInvalid ? mono.color.dangerSoft : mono.color.accentSoft,
                    spreadRadius: mono.focus.fieldRingWidth,
                  ),
              ],
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: geometry.boxHeight),
              child: Center(
                // An empty box has the height of a digit, and a large digit does not touch the border.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(digit.isEmpty ? ' ' : digit, style: style, maxLines: 1),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A text from assistive technology, for example Voice Control.
  void _setText(int index, String text) {
    _moveTo(index);
    final TextEditingValue(text: before, :selection) = _boxes.text;
    _controller.value = TextEditingValue(text: selection.textBefore(before) + text + selection.textAfter(before));
  }

  /// The one text of the system: the keyboard, the paste, and the autofill change it. The boxes show its digits.
  Widget _entry(BuildContext context, TextStyle style) {
    final color = context.mono.color;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: _onKey,
      child: FingerMenuText(
        key: _editable,
        isFinger: () => _isFinger,
        controller: _controller,
        focusNode: _node,
        autofocus: widget.autofocus && widget.enabled,
        // Not an opacity of 0: the menu follows a text that the page paints.
        style: style.copyWith(color: color.fg.withValues(alpha: 0)),
        cursorColor: color.accent,
        backgroundCursorColor: color.fgMuted,
        showCursor: false,
        keyboardType: TextInputType.number,
        keyboardAppearance: context.mono.brightness,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.oneTimeCode],
        autocorrect: false,
        enableSuggestions: false,
        enableIMEPersonalizedLearning: false,
        smartDashesType: SmartDashesType.disabled,
        smartQuotesType: SmartQuotesType.disabled,
        selectionControls: EntrySelectionControls.instance,
        menu: _menu,
        onEditingComplete: _onAction,
        rendererIgnoresPointer: true,
      ),
    );
  }
}

/// Keeps the height of the message, thus an error that comes or goes away moves nothing below it.
///
/// It has space for an error of a usual length. On a narrow screen and with a large text, this is two or more lines. After a
/// longer message, it keeps the space of that one.
class _MessageSpace extends SingleChildRenderObjectWidget {
  const _MessageSpace({required this.textSize, required this.lineHeight, super.child});

  final double textSize, lineHeight;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMessageSpace(textSize, lineHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderMessageSpace renderObject) =>
      renderObject.take(textSize, lineHeight);
}

class _RenderMessageSpace extends RenderProxyBox {
  _RenderMessageSpace(this._textSize, this._lineHeight);

  /// An error of approximately 40 characters has this number of text sizes as its width.
  static const double _usual = 20;

  /// The largest text of iOS needs three lines on the narrowest phone. A place with almost no width, for example at the start of
  /// a movement, does not get more space than this number of lines.
  static const int _maxLines = 4;

  double _textSize, _lineHeight;
  double _held = 0, _width = 0;

  void take(double textSize, double lineHeight) {
    if (textSize == _textSize && lineHeight == _lineHeight) return;
    _textSize = textSize;
    _lineHeight = lineHeight;
    _held = 0;
    markNeedsLayout();
  }

  double _heightIn(double width, double own) {
    final lines = (_usual * _textSize / width).clamp(1, _maxLines).ceil();
    return [lines * _textSize * _lineHeight, own, if (width == _width) _held].reduce(math.max);
  }

  @override
  void performLayout() {
    final own = (child?..layout(constraints.loosen(), parentUsesSize: true))?.size ?? Size.zero;
    _held = _heightIn(constraints.maxWidth, own.height);
    _width = constraints.maxWidth;
    size = constraints.constrain(Size(own.width, _held));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final own = child?.getDryLayout(constraints.loosen()) ?? Size.zero;
    return constraints.constrain(Size(own.width, _heightIn(constraints.maxWidth, own.height)));
  }

  @override
  double computeMinIntrinsicHeight(double width) => computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _heightIn(width, super.computeMaxIntrinsicHeight(width));
}

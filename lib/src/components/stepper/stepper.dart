import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/semantics.dart' show SemanticsValidationResult;
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/field_value.dart';
import '../../base/fit_row.dart';
import '../../base/focus_ring.dart';
import '../../base/message_line.dart';
import '../../base/motion.dart';
import '../../base/press_scale.dart';
import '../../base/pressable.dart';
import '../../base/spoken.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../icons/icon_data.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../form/form_controller.dart';
import '../../l10n/direction.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// Changes a number by a few steps, for example 1 to 9.
///
/// For a large number, use a field with a text. For a value on a scale, use a `MonoSlider`.
///
/// The label is at the start side of the control. When there is too little space for the two, or with a large text, the label
/// is above the control. A stepper takes the full width. In a `Row` with no `Expanded` around it, it takes only the width of
/// its label and its control.
///
/// ```dart
/// MonoStepper(label: 'Guests', min: 1, max: 4, value: guests, onChanged: (next) => setState(() => guests = next))
/// ```
class MonoStepper<T extends num> extends StatefulWidget {
  /// Makes a stepper from [min] to [max].
  const MonoStepper({
    super.key,
    required this.label,
    this.value,
    this.initialValue,
    this.onChanged,
    this.min,
    this.max,
    this.step,
    this.format,
    this.locale,
    this.decreaseLabel,
    this.increaseLabel,
    this.help,
    this.error,
    this.validator,
    this.enabled = true,
    this.disabledReason,
    this.name,
    this.form,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
  }) : assert(step == null || step > 0, 'A step is more than 0');

  /// The label at the start side.
  final String label;

  /// The number from the app. Null: the stepper keeps its own number. A change from a number to null gives [min], or 0. A
  /// number out of the limits stays until the next press.
  final T? value;

  /// The number at the start and after a reset of the form. The default is the minimum.
  final T? initialValue;

  /// Called for each change: a press, a new limit, and a reset of the form.
  final ValueChanged<T>? onChanged;

  /// The minimum. The default is 0.
  final T? min;

  /// The maximum. Null: no maximum. A maximum below [min] wins, for example 0 when there is no item in stock.
  final T? max;

  /// The change of one press, more than 0. The default is 1.
  final T? step;

  /// Writes the number, for example "2 nights". Keep this text short: the buttons are at its two sides. The default is the
  /// number in the format of the locale.
  final String Function(T value)? format;

  /// The locale of the number, when it is not the locale of the app.
  final Locale? locale;

  /// The name of the button that decreases the number. The default is "Decrease" and the label.
  final String? decreaseLabel;

  /// The name of the button that increases the number. The default is "Increase" and the label.
  final String? increaseLabel;

  /// The help text.
  final String? help;

  /// The error. A form with an error does not send its data.
  final String? error;

  /// Examines the number when the form sends its data. A text is the error.
  final String? Function(T value)? validator;

  /// False disables the stepper.
  final bool enabled;

  /// The cause of the disabled state. It replaces the help text.
  final String? disabledReason;

  /// The name of the number in the data of the form.
  final String? name;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// The focus of the stepper. A request gives the focus to the first button that operates.
  final FocusNode? focusNode;

  /// True gives the focus to the first button that operates at the start.
  final bool autofocus;

  /// Tells when the focus goes into the stepper and out of it.
  final ValueChanged<bool>? onFocusChange;

  T get _min => min ?? _typed(0);
  T get _step => step ?? _typed(1);

  T _limit(num number) {
    final num high = math.max(_min, number);
    return _typed(max == null ? high : math.min(max!, high));
  }

  /// The number one step after [from], in the limits.
  T _next(T from, int direction) {
    final num sum = from + _step * direction;
    return _limit(sum is int ? sum : _exact(sum, from));
  }

  /// A sum of decimal numbers has a small error, for example 0.1 + 0.2. The result has no more decimals than [from] and the
  /// step.
  double _exact(num sum, T from) {
    final decimals = math.max(_decimalsOf(from), _decimalsOf(_step));
    final short = double.parse(sum.toStringAsFixed(math.min(decimals, 12)));
    // A third has no last decimal, thus it stays as it is.
    final isNear = (short - sum).abs() <= 1e-15 * math.max(from.abs(), _step.abs());
    return decimals <= 12 || isNear ? short : sum.toDouble();
  }

  static int _decimalsOf(num number) {
    final [digits, ...power] = '$number'.split('e');
    final point = digits.indexOf('.');
    final decimals = point < 0 ? 0 : digits.length - point - 1;
    return math.max(0, decimals - (power.isEmpty ? 0 : int.parse(power.first)));
  }

  static T _typed<T extends num>(num number) =>
      (number is T ? number : (<T>[] is List<double> ? number.toDouble() : number.toInt())) as T;

  @override
  State<MonoStepper<T>> createState() => _MonoStepperState<T>();
}

class _MonoStepperState<T extends num> extends State<MonoStepper<T>> with FieldValue<T, MonoStepper<T>> {
  static const String _source = 'stepper';

  final FocusNode _decrease = FocusNode(debugLabel: 'MonoStepper decrease');
  final FocusNode _increase = FocusNode(debugLabel: 'MonoStepper increase');
  FocusNode? _ownNode;
  bool _hasFocus = false;

  @override
  FieldConfig<T> configOf(MonoStepper<T> widget) => FieldConfig(
    source: _source,
    label: widget.label,
    empty: widget._limit(widget._min),
    value: widget.value,
    initialValue: widget.initialValue,
    onChanged: widget.onChanged,
    name: widget.name,
    form: engineOf(widget.form),
    enabled: widget.enabled,
    error: widget.error,
    validator: widget.validator,
  );

  bool get _isAtMin => value <= widget._min;
  bool get _isAtMax => widget.max != null && value >= widget.max!;

  /// The first button that operates.
  @override
  FocusNode get fieldFocusNode => _isAtMin && !_isAtMax ? _increase : _decrease;

  /// The first number in the limits of now.
  @override
  T get firstValue => widget._limit(super.firstValue);

  @override
  void didUpdateWidget(MonoStepper<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget._min != widget._min || oldWidget.max != widget.max) correctValue(widget._limit(value));
  }

  @override
  void dispose() {
    _decrease.dispose();
    _increase.dispose();
    _ownNode?.dispose();
    super.dispose();
  }

  void _onFocusChange(bool hasFocus) {
    // The app gave the focus to the stepper, and not to a button.
    if (hasFocus && !_decrease.hasFocus && !_increase.hasFocus) takeFocus();
    // Flutter also calls it when the focus moves in the stepper.
    if (hasFocus == _hasFocus) return;
    _hasFocus = hasFocus;
    widget.onFocusChange?.call(hasFocus);
  }

  void _press(int direction) {
    if (!isEnabled || (direction > 0 ? _isAtMax : _isAtMin)) return;
    final next = widget._next(value, direction);
    if (next == value) return;
    emitMoment(context, MonoMoment.select, source: _source);
    change(next);
  }

  @override
  void reset() {
    super.reset();
    final back = firstValue;
    // A different field of the form can bring the limit back in the same reset, for example a size with more items.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || value != back) return;
      final next = firstValue;
      if (next == back) return;
      // The app that keeps the number gets it as for each change.
      if (widget.value != null) return widget.onChanged?.call(next);
      setState(() => correctValue(next));
    });
  }

  String _write(BuildContext context, T number) =>
      widget.format?.call(number) ?? MonoFormats.of(context, locale: widget.locale).number(number, maxDecimals: 12);

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = StepperGeometry(mono);
    final error = shownError;
    final spoken = spokenField(
      context,
      label: widget.label,
      enabled: isEnabled,
      error: error,
      help: widget.help,
      disabledReason: widget.disabledReason,
    );
    final label = ExcludeSemantics(
      child: DirectedText(
        widget.label,
        style: textStyleOf(context, MonoTextSize.small, color: mono.color.fg2, weight: mono.fontWeight.strong),
      ),
    );
    final control = _control(context, hasError: error != null);
    final hasMessage = error != null || widget.help != null || (!isEnabled && widget.disabledReason != null);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: spoken.label,
      hint: spoken.hint,
      validationResult: error == null ? SemanticsValidationResult.none : SemanticsValidationResult.invalid,
      child: Focus(
        focusNode: widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'stepper')),
        autofocus: widget.autofocus,
        skipTraversal: true,
        includeSemantics: false,
        onFocusChange: _onFocusChange,
        child: _OwnWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: geometry.helpGap,
            children: [
              FitRow(
                gap: geometry.labelGap,
                runGap: geometry.helpGap,
                endBelow: isLargeText(context),
                text: label,
                end: control,
              ),
              if (hasMessage)
                _NoWidth(
                  child: MessageLine(
                    error: error,
                    help: widget.help,
                    disabledReason: widget.disabledReason,
                    enabled: isEnabled,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _control(BuildContext context, {required bool hasError}) {
    final mono = context.mono;
    final words = MonoLocalizations.of(context);
    return SmoothOpacity(
      opacity: isEnabled ? 1 : mono.opacity.disabled,
      child: SelectionContainer.disabled(
        // The line is above the fills of the buttons.
        child: SmoothBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(mono.radius.md),
            border: Border.all(
              color: hasError ? mono.color.danger : mono.color.line,
              width: StepperGeometry(mono).controlBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _button(
                context,
                widget.decreaseLabel ?? words.stepperDecrease(widget.label),
                MonoIcons.minus,
                node: _decrease,
                isAtLimit: _isAtMin,
                direction: -1,
              ),
              Flexible(child: _number(context)),
              _button(
                context,
                widget.increaseLabel ?? words.stepperIncrease(widget.label),
                MonoIcons.plus,
                node: _increase,
                isAtLimit: _isAtMax,
                direction: 1,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _number(BuildContext context) {
    final mono = context.mono;
    final style = textStyleOf(
      context,
      MonoTextSize.body,
      color: mono.color.fgStrong,
      weight: mono.fontWeight.strong,
      tabular: true,
      locale: widget.locale,
    );
    final text = _write(context, value);
    // The text starts after the focus ring of the button.
    final inset = mono.focus.ringOffset + mono.focus.ringWidth;
    return Semantics(
      container: true,
      liveRegion: true,
      label: text,
      excludeSemantics: true,
      onIncrease: isEnabled && !_isAtMax ? () => _press(1) : null,
      onDecrease: isEnabled && !_isAtMin ? () => _press(-1) : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: math.max(StepperGeometry(mono).valueMinWidth, _widest(context, style))),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          child: Text(
            text,
            style: style,
            textAlign: TextAlign.center,
            // A number with no letter goes from left to right in each layout.
            textDirection: directionOf(text, TextDirection.ltr),
          ),
        ),
      ),
    );
  }

  /// The space of the widest number near a limit, for example "14 nights". Thus the buttons do not move at a step.
  double _widest(BuildContext context, TextStyle style) {
    final max = widget.max;
    final numbers = {
      widget._min,
      widget._next(widget._min, 1),
      if (max != null) ...[widget._next(max, -1), max],
    };
    var width = 0.0;
    // The app cannot write a limit such as `double.infinity`.
    for (final number in numbers.where((number) => number.isFinite)) {
      final text = _write(context, number);
      final painter = TextPainter(
        text: TextSpan(text: text, style: shownStyleOf(context, style)),
        textDirection: directionOf(text, TextDirection.ltr),
        textScaler: MediaQuery.textScalerOf(context),
        locale: widget.locale ?? Localizations.maybeLocaleOf(context),
      )..layout();
      width = math.max(width, painter.width);
      painter.dispose();
    }
    final mono = context.mono;
    return width.ceilToDouble() + 2 * (mono.focus.ringOffset + mono.focus.ringWidth);
  }

  Widget _button(
    BuildContext context,
    String name,
    MonoIconData icon, {
    required FocusNode node,
    required bool isAtLimit,
    required int direction,
  }) {
    final mono = context.mono;
    final border = StepperGeometry(mono).controlBorder;
    return Pressable(
      source: _source,
      label: name,
      tip: name,
      focusNode: node,
      // The number can stay the same, thus the stepper gives the moment itself.
      moment: null,
      onPressed: isEnabled && !isAtLimit ? () => _press(direction) : null,
      builder: (context, state) => PressScale(
        pressed: state.pressed,
        scale: mono.scale.pressIcon,
        child: FocusRing(
          show: state.ring,
          radius: mono.radius.md,
          child: SmoothOpacity(
            opacity: isEnabled && isAtLimit ? mono.opacity.disabled : 1,
            child: SizedBox.square(
              dimension: mono.size.controlMd,
              child: Padding(
                // The fill stays inside the line.
                padding: EdgeInsets.all(border),
                child: SmoothBox(
                  decoration: BoxDecoration(
                    color: state.pressed
                        ? mono.color.pressed
                        : state.hovered && state.enabled
                        ? mono.color.selected
                        : mono.color.selected.withValues(alpha: 0),
                    borderRadius: BorderRadius.circular(mono.radius.md - border),
                  ),
                  child: Center(
                    child: MonoIcon(icon, size: mono.size.icon, color: mono.color.fg),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// In a parent with no limit of the width, for example a `Row`, the child has its natural width.
class _OwnWidth extends SingleChildRenderObjectWidget {
  const _OwnWidth({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderOwnWidth();
}

class _RenderOwnWidth extends RenderProxyBox {
  BoxConstraints _limit(BoxConstraints constraints) => constraints.hasBoundedWidth
      ? constraints
      : constraints.copyWith(maxWidth: math.max(constraints.minWidth, getMaxIntrinsicWidth(double.infinity)));

  @override
  void performLayout() => size = (child!..layout(_limit(constraints), parentUsesSize: true)).size;

  @override
  Size computeDryLayout(BoxConstraints constraints) => super.computeDryLayout(_limit(constraints));

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) =>
      super.computeDryBaseline(_limit(constraints), baseline);
}

/// The natural width of the child does not count, thus a long message wraps below the control.
class _NoWidth extends SingleChildRenderObjectWidget {
  const _NoWidth({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderNoWidth();
}

class _RenderNoWidth extends RenderProxyBox {
  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => 0;
}

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/choice_row.dart';
import '../../base/directed_text.dart';
import '../../base/drag.dart';
import '../../base/field_value.dart';
import '../../base/fit_row.dart';
import '../../base/focus_ring.dart';
import '../../base/last_input.dart';
import '../../base/message_line.dart';
import '../../base/motion.dart';
import '../../base/spoken.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../l10n/direction.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../form/form_controller.dart';

/// The two values of a [MonoSliderRange]. The start is never larger than the end.
typedef MonoSliderValues = ({double start, double end});

/// A slider sets one value between a minimum and a maximum. For a range of two values, use a [MonoSliderRange].
///
/// The value is from 0 to 1, for example for a volume with `format: MonoFormats.of(context).percent`. Give [max] for a different
/// range:
///
/// ```dart
/// MonoSlider(
///   label: 'Maximum price',
///   initialValue: 240,
///   max: 500,
///   step: 10,
///   format: (value) => MonoFormats.of(context).money(value, 'EUR', decimals: 0),
///   onChanged: (value) => setState(() => maximum = value),
/// )
/// ```
class MonoSlider extends _Slider<double> {
  /// Makes a slider with one thumb.
  const MonoSlider({
    super.key,
    required super.label,
    super.value,
    super.initialValue,
    super.onChanged,
    super.onChangeEnd,
    super.min,
    super.max,
    super.step,
    super.largeStep,
    super.stepped,
    super.format,
    super.showLimits,
    super.minText,
    super.maxText,
    super.help,
    super.error,
    super.disabledReason,
    super.enabled,
    super.name,
    super.form,
    super.focusNode,
    super.autofocus,
    super.onFocusChange,
  });

  @override
  List<double> _split(double value) => [value];

  @override
  double _join(List<double> values) => values.single;

  @override
  double get _empty => min;

  @override
  Object _formValue(List<double> values) => values.single;

  @override
  List<String>? _names(MonoLocalizations words) => null;
}

/// A slider with two thumbs, for a range of two values between a minimum and a maximum.
///
/// ```dart
/// MonoSliderRange(
///   label: 'Price',
///   initialValue: (start: 100, end: 400),
///   max: 500,
///   step: 10,
///   onChanged: (value) => setState(() => range = value),
/// )
/// ```
class MonoSliderRange extends _Slider<MonoSliderValues> {
  /// Makes a slider with two thumbs.
  const MonoSliderRange({
    super.key,
    required super.label,
    this.startLabel,
    this.endLabel,
    super.value,
    super.initialValue,
    super.onChanged,
    super.onChangeEnd,
    super.min,
    super.max,
    super.step,
    super.largeStep,
    super.stepped,
    super.format,
    super.showLimits,
    super.minText,
    super.maxText,
    super.help,
    super.error,
    super.disabledReason,
    super.enabled,
    super.name,
    super.form,
    super.focusNode,
    super.autofocus,
    super.onFocusChange,
  });

  /// The name of the start thumb for a screen reader, after the label. The default is the word for minimum.
  final String? startLabel;

  /// The name of the end thumb for a screen reader, after the label. The default is the word for maximum.
  final String? endLabel;

  @override
  List<double> _split(MonoSliderValues value) => [value.start, value.end];

  @override
  MonoSliderValues _join(List<double> values) => (start: values.first, end: values.last);

  @override
  MonoSliderValues get _empty => (start: min, end: max);

  @override
  Object _formValue(List<double> values) => values;

  @override
  List<String> _names(MonoLocalizations words) => [
    words.sliderThumb(label, startLabel ?? words.sliderMinimum),
    words.sliderThumb(label, endLabel ?? words.sliderMaximum),
  ];
}

/// The parts that the two sliders have. [T] is the type of the value.
abstract class _Slider<T extends Object> extends StatefulWidget {
  const _Slider({
    super.key,
    required this.label,
    this.value,
    this.initialValue,
    this.onChanged,
    this.onChangeEnd,
    this.min = 0,
    double? max,
    this.step,
    this.largeStep,
    this.stepped = false,
    this.format,
    this.showLimits = false,
    this.minText,
    this.maxText,
    this.help,
    this.error,
    this.disabledReason,
    this.enabled = true,
    this.name,
    this.form,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
  }) : max = max ?? 1,
       _givesMax = max != null,
       assert(label != '', 'The label is not empty: it is the name of the control for a screen reader'),
       assert(step == null || step > 0, 'A step is more than 0'),
       assert(min <= (max ?? 1), 'The minimum is not more than the maximum');

  /// The name of the value, above the track, for example "Maximum price".
  final String label;

  /// The value of the app. Null: the slider keeps its own value. A change from a value to null gives the minimum, or the full
  /// range of a slider with two thumbs.
  final T? value;

  /// The value at the start and after a reset of the form. The default is the minimum, or the full range.
  final T? initialValue;

  /// Called at each change, also during a drag and at a reset of the form.
  final ValueChanged<T>? onChanged;

  /// Called at the end of a change: when the pointer goes up, and at each key.
  final ValueChanged<T>? onChangeEnd;

  /// The minimum.
  final double min;

  /// The maximum. The default is 1, as in the slider of Flutter. It can be between two steps.
  ///
  /// A value can be larger than the maximum that the app gives, for example when the stock becomes smaller. It then shows at the
  /// maximum. With no maximum, a value above 1 is an error of the app.
  final double max;

  /// True when the app gave the maximum.
  final bool _givesMax;

  /// The distance between two values. The default is 1. It is 0.01 when the distance from the minimum to the maximum is 1 or less,
  /// for example from 0 to 1 or from 0.5 to 1.2. But two whole numbers with a maximum above 1, for example 1 and 2, have the step 1.
  ///
  /// For a quantity that can have the maximum 1, give `step: 1`.
  final double? step;

  /// The step of Page Up, Page Down, and Shift with an arrow key. The default is one tenth of the distance from the
  /// minimum to the maximum, and two steps or more.
  final double? largeStep;

  /// True for a few steps that the user can feel, for example 1 to 5. The thumb then moves from step to step with a spring,
  /// and each step has a haptic.
  final bool stepped;

  /// The text of a value, on the screen and for a screen reader, for example with a currency. The default is the number in
  /// the format of the language.
  final String Function(double value)? format;

  /// True shows the minimum and the maximum below the track.
  final bool showLimits;

  /// A text in the place of the minimum, for example "Small". It also shows the limits.
  final String? minText;

  /// A text in the place of the maximum, for example "Large". It also shows the limits.
  final String? maxText;

  /// The help text below the slider.
  final String? help;

  /// The error. It replaces the help text until the app removes it.
  final String? error;

  /// The cause of the disabled state. It replaces the help text while the slider is disabled.
  final String? disabledReason;

  /// False disables the slider. It stays in the focus order.
  final bool enabled;

  /// The name of the value in the data of the form. A range sends its two values, first the start value.
  final String? name;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// The focus node of the app, for the thumb or for the start thumb. When the two thumbs of a range change places in a
  /// drag, the node stays with its thumb.
  final FocusNode? focusNode;

  /// True takes the focus at the start.
  final bool autofocus;

  /// Tells when the focus goes into the slider and out of it, not when it goes from one thumb to the other.
  final ValueChanged<bool>? onFocusChange;

  List<double> _split(T value);

  T _join(List<double> values);

  T get _empty;

  Object _formValue(List<double> values);

  /// The names of the two thumbs, or null for one thumb.
  List<String>? _names(MonoLocalizations words);

  @override
  State<_Slider<T>> createState() => _SliderState<T>();
}

/// The cause of the last change. It selects the motion of the thumb.
enum _Cause { press, key, drag }

class _SliderState<T extends Object> extends State<_Slider<T>> with FieldValue<T, _Slider<T>> {
  final List<FocusNode> _ownNodes = [];
  final GlobalKey _band = GlobalKey();

  // Each thumb has a number that stays the same when the thumbs change places: thus its focus, its node for a screen
  // reader, and its motion go with it. The list has the thumb at the start side first.
  List<int> _order = [0, 1];

  // The thumb that the user moved last is above the other one.
  int _top = 0;

  _Cause _cause = _Cause.press;
  List<double>? _byUser;

  // The values after a change, before the next build. Two events of one finger can come in one frame.
  List<double>? _latest;

  OneFingerDrag? _finger;
  Offset _downAt = Offset.zero;
  int? _dragged;
  double _grab = 0;
  double _other = 0;
  bool _changed = false;

  @override
  FocusNode get fieldFocusNode => _nodeOf(_order.first);

  FocusNode _nodeOf(int thumb) {
    if (thumb == 0 && widget.focusNode != null) return widget.focusNode!;
    while (_ownNodes.length <= thumb) {
      _ownNodes.add(FocusNode(debugLabel: 'slider'));
    }
    return _ownNodes[thumb];
  }

  @override
  FieldConfig<T> configOf(_Slider<T> widget) => FieldConfig(
    source: 'slider',
    label: widget.label,
    empty: widget._empty,
    value: widget.value,
    initialValue: widget.initialValue,
    onChanged: widget.onChanged,
    name: widget.name,
    form: engineOf(widget.form),
    enabled: widget.enabled,
    error: widget.error,
  );

  @override
  Object? get formValue => widget._formValue(_values);

  @override
  void dispose() {
    for (final node in _ownNodes) {
      node.dispose();
    }
    super.dispose();
  }

  // The values.

  double get _step {
    final _Slider(:min, :max, :step) = widget;
    if (step != null) return step;
    final isShort = max - min <= 1 + 1e-9;
    // A quantity from 1 to the stock has whole numbers, also when the stock is 2.
    final isCount = max > 1 && min == min.roundToDouble() && max == max.roundToDouble();
    return isShort && !isCount ? 0.01 : 1;
  }

  /// False for an app that gives a value from 0 to 100 and no maximum. A value above the maximum of the app is at the maximum:
  /// the limits can change while the app runs.
  bool get _hasMax =>
      widget._givesMax ||
      [?widget.value, ?widget.initialValue].every((value) => widget._split(value).every((part) => part < 1 + 1e-6));

  double _limit(double value) => math.min(math.max(value, widget.min), widget.max);

  /// The values that show: in the limits, with the start value first.
  List<double> get _values => _latest ?? ([for (final value in widget._split(value)) _limit(value)]..sort());

  double _valueOf(int thumb) => _values[_values.length == 1 ? 0 : _order.indexOf(thumb)];

  double _placeOf(double value) => widget.max > widget.min ? (value - widget.min) / (widget.max - widget.min) : 0;

  /// The number of decimals of the minimum and of the step, for example 1 for 0.1.
  int get _decimals => math.max(_decimalsOf(widget.min), _decimalsOf(_step));

  static int _decimalsOf(double value) {
    final [digits, ...power] = value.toString().split('e');
    final decimals = digits.endsWith('.0') || !digits.contains('.') ? 0 : digits.length - digits.indexOf('.') - 1;
    return (decimals - (power.isEmpty ? 0 : int.parse(power.single))).clamp(0, 20);
  }

  /// 0.1 + 0.2 is 0.3, and -0.3 + 3 * 0.1 is 0.
  double _exact(double value) => double.parse(value.toStringAsFixed(_decimals)) + 0;

  double _count(double value) => double.parse(((value - widget.min) / _step).toStringAsFixed(9));

  /// The nearest step. The maximum is also a step.
  double _nearest(double value) {
    final to = _limit(value);
    final before = _exact(widget.min + _count(to).floor() * _step);
    final after = math.min(_exact(before + _step), widget.max);
    return to - before < after - to ? before : after;
  }

  /// One step from [value]. From a value between two steps, it is the next full step.
  double _nextStep(double value, {required bool up}) {
    final count = _count(value);
    return _limit(_exact(widget.min + (up ? count.floor() + 1 : count.ceil() - 1) * _step));
  }

  double _nextLargeStep(double value, {required bool up}) {
    final distance = widget.largeStep ?? math.max(2, ((widget.max - widget.min) / 10 / _step).round()) * _step;
    final to = _nearest(value + (up ? distance : -distance));
    return to == value ? _nextStep(value, up: up) : to;
  }

  /// The keys and a screen reader stop a thumb at the other thumb.
  double _stopAtOther(int thumb, double to) {
    final values = _values;
    if (values.length == 1) return to;
    return _order.first == thumb ? math.min(to, values.last) : math.max(to, values.first);
  }

  /// Moves [thumb] to the value [to], and tells the app. True: the value changed.
  bool _move(int thumb, double to, _Cause cause, {double? other}) {
    final now = _values;
    var next = [to];
    if (now.length == 2) {
      final isEnd = _order.last == thumb;
      final fixed = other ?? (isEnd ? now.first : now.last);
      final goesToEnd = to == fixed ? isEnd : to > fixed;
      next = goesToEnd ? [fixed, to] : [to, fixed];
      _order = goesToEnd ? [1 - thumb, thumb] : [thumb, 1 - thumb];
    }
    _top = thumb;
    if (listEquals(next, now)) return false;
    if (widget.stepped) emitMoment(context, MonoMoment.snap, source: 'slider');
    setState(() {
      _cause = cause;
      _byUser = next;
    });
    // The form reads the old values at the start of the change.
    change(widget._join(next));
    _latest = next;
    return true;
  }

  void _end() => widget.onChangeEnd?.call(widget._join(_values));

  // The pointer. The value changes only when the gesture is won, thus a scroll of the page that starts here changes nothing.

  double get _half => SliderGeometry(context.mono).thumbSize / 2;

  double get _length => (_band.currentContext!.findRenderObject()! as RenderBox).size.width;

  /// The distance of [local] from the start edge.
  double _along(Offset local) => Directionality.of(context) == TextDirection.rtl ? _length - local.dx : local.dx;

  double _centerOf(int thumb) => _half + _placeOf(_valueOf(thumb)) * (_length - 2 * _half);

  double _valueAt(double along) {
    final place = (along - _half) / math.max(1, _length - 2 * _half);
    return _nearest(widget.min + place.clamp(0, 1) * (widget.max - widget.min));
  }

  /// The thumb for a press at [along]: the nearest one. When the two are at the same place, the side of the press decides.
  int _thumbAt(double along) {
    if (_values.length == 1) return 0;
    final [start, end] = [for (final thumb in _order) _centerOf(thumb)];
    final isStart = start == end ? along < start : (along - start).abs() <= (along - end).abs();
    return isStart ? _order.first : _order.last;
  }

  bool _isOn(int thumb, double along) => (along - _centerOf(thumb)).abs() <= _half;

  /// After a press with a mouse, the keys operate at this thumb. A finger does not move the focus, thus the on-screen keyboard
  /// of a text field stays open.
  void _takeFocus(int thumb, PointerDeviceKind? kind) {
    if ((kind ?? PointerDeviceKind.touch) != PointerDeviceKind.touch) _nodeOf(thumb).requestFocus();
  }

  void _onPress(TapUpDetails details) {
    if (!isEnabled) return;
    final along = _along(_downAt);
    final thumb = _thumbAt(along);
    // Before the change: the app can disable the slider in it.
    _takeFocus(thumb, details.kind);
    if (_isOn(thumb, along)) {
      setState(() => _top = thumb);
    } else if (_move(thumb, _valueAt(along), _Cause.press)) {
      _end();
    }
  }

  void _onDragStart(DragStartDetails details) {
    if (!isEnabled) return;
    final down = _along(_downAt);
    final thumb = _thumbAt(down);
    setState(() {
      _dragged = _top = thumb;
      _changed = false;
      // The thumb keeps its distance from the finger: its center does not jump to the finger.
      _grab = _isOn(thumb, down) ? down - _centerOf(thumb) : 0;
      if (_values.length == 2) _other = _order.last == thumb ? _values.first : _values.last;
    });
    _takeFocus(thumb, details.kind);
    emitMoment(context, MonoMoment.dragStart, source: 'slider');
    // Also the movement before the start of the drag counts, else the thumb stays behind a fast finger.
    _follow(_along(details.localPosition));
  }

  void _follow(double along) {
    final thumb = _dragged;
    if (thumb == null || !isEnabled) return;
    if (_move(thumb, _valueAt(along - _grab), _Cause.drag, other: _other)) _changed = true;
  }

  void _onDragEnd(DragEndDetails details) {
    if (_dragged == null) return;
    setState(() {
      _dragged = null;
      _cause = _Cause.press;
    });
    if (_changed) _end();
  }

  Map<Type, GestureRecognizerFactory> get _gestures => {
    // It is before the drag, else it also takes the first finger.
    LaterFingersRecognizer: GestureRecognizerFactoryWithHandlers<LaterFingersRecognizer>(
      () => LaterFingersRecognizer(() => _finger?.isBusy ?? false),
      (_) {},
    ),
    SidewaysDragRecognizer: GestureRecognizerFactoryWithHandlers<SidewaysDragRecognizer>(
      () => SidewaysDragRecognizer(debugOwner: this),
      (drag) {
        _finger = drag;
        drag
          ..onDown = ((details) => _downAt = details.localPosition)
          ..onStart = _onDragStart
          ..onUpdate = ((details) => _follow(_along(details.localPosition)))
          ..onEnd = _onDragEnd;
      },
    ),
    TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
      () => TapGestureRecognizer(debugOwner: this),
      (tap) => tap.onTapUp = _onPress,
    ),
  };

  // The keyboard and a screen reader.

  KeyEventResult _onKey(int thumb, KeyEvent event) {
    if (enterSendsForm(event, field: this, form: form) == KeyEventResult.handled) return KeyEventResult.handled;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isAltPressed || keyboard.isMetaPressed) return KeyEventResult.ignored;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final from = _valueOf(thumb);
    double arrow({required bool up}) =>
        keyboard.isShiftPressed ? _nextLargeStep(from, up: up) : _nextStep(from, up: up);
    final to = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => arrow(up: true),
      LogicalKeyboardKey.arrowDown => arrow(up: false),
      LogicalKeyboardKey.arrowRight => arrow(up: !isRtl),
      LogicalKeyboardKey.arrowLeft => arrow(up: isRtl),
      LogicalKeyboardKey.pageUp => _nextLargeStep(from, up: true),
      LogicalKeyboardKey.pageDown => _nextLargeStep(from, up: false),
      LogicalKeyboardKey.home => widget.min,
      LogicalKeyboardKey.end => widget.max,
      _ => null,
    };
    if (to == null) return KeyEventResult.ignored;
    // At a limit and in a disabled slider, the key also stays here. Else it moves the focus or scrolls the page.
    if (event is! KeyUpEvent && isEnabled && _move(thumb, _stopAtOther(thumb, to), _Cause.key)) _end();
    return KeyEventResult.handled;
  }

  void _adjust(int thumb, {required bool up}) {
    final to = _stopAtOther(thumb, _nextStep(_valueOf(thumb), up: up));
    if (_move(thumb, to, _Cause.key)) _end();
  }

  // The look.

  String _text(double value) {
    if (widget.format case final format?) return format(value);
    final decimals = _decimals;
    // A step such as 1 / 3 has no last decimal.
    return MonoFormats.of(context).number(value, maxDecimals: decimals > 3 && decimals < 10 ? decimals : null);
  }

  Widget _thumb(
    int thumb, {
    required String label,
    String? hint,
    SemanticsSortKey? sortKey,
    required _ThumbBuilder builder,
  }) {
    final value = _valueOf(thumb);
    String after({required bool up}) => _text(_stopAtOther(thumb, _nextStep(value, up: up)));
    return _Thumb(
      key: ValueKey(thumb),
      node: _nodeOf(thumb),
      autofocus: widget.autofocus && thumb == 0,
      onKey: (event) => _onKey(thumb, event),
      semantics: SemanticsProperties(
        slider: true,
        enabled: isEnabled,
        label: label,
        hint: hint,
        value: _text(value),
        minValue: _text(widget.min),
        maxValue: _text(widget.max),
        increasedValue: isEnabled ? after(up: true) : null,
        decreasedValue: isEnabled ? after(up: false) : null,
        onIncrease: isEnabled ? () => _adjust(thumb, up: true) : null,
        onDecrease: isEnabled ? () => _adjust(thumb, up: false) : null,
        validationResult: shownError == null ? SemanticsValidationResult.none : SemanticsValidationResult.invalid,
        sortKey: sortKey,
      ),
      builder: builder,
    );
  }

  @override
  Widget build(BuildContext context) {
    assert(_hasMax, 'value is more than max. Give max, for example max: 100');
    _latest = null;
    final mono = context.mono;
    final geometry = SliderGeometry(mono);
    final values = _values;
    final names = widget._names(MonoLocalizations.of(context));
    final error = shownError;
    final spoken = spokenField(
      context,
      label: widget.label,
      enabled: isEnabled,
      error: error,
      help: widget.help,
      disabledReason: widget.disabledReason,
    );
    final height = math.max(mono.size.targetMin, geometry.bandHeight);
    // The target is higher than the band of the design. The gaps give the space, thus the texts stay in their places.
    final gap = SizedBox(height: math.max(0, geometry.fieldGap - (height - geometry.bandHeight) / 2));
    final hasLimits = widget.showLimits || widget.minText != null || widget.maxText != null;
    final hasMessage = error != null || widget.help != null || (!isEnabled && widget.disabledReason != null);

    Widget dim(Widget child) => Opacity(opacity: isEnabled ? 1 : mono.opacity.disabled, child: child);
    final row = ExcludeSemantics(
      child: FitRow(
        gap: geometry.rowGap,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        text: DirectedText(
          widget.label,
          style: textStyleOf(context, MonoTextSize.small, weight: mono.fontWeight.strong, color: mono.color.fg2),
        ),
        end: dim(
          Text(
            // Each value keeps the sequence of its characters, and the start value is at the start side.
            [for (final value in values) isolate(_text(value))].join(' \u2013 '),
            style: textStyleOf(
              context,
              MonoTextSize.small,
              weight: mono.fontWeight.strong,
              color: mono.color.fgStrong,
              tabular: true,
            ),
          ),
        ),
      ),
    );

    // A change by the app moves as a press.
    final cause = _cause == _Cause.key && !listEquals(_byUser, values) ? _Cause.press : _cause;
    Widget place(int thumb, Widget Function(double place) builder) => SpringValue(
      key: ValueKey(thumb),
      value: _placeOf(_valueOf(thumb)),
      spring: cause == _Cause.key ? mono.spring.quick : mono.spring.control,
      // The motion ends at less than one pixel from its target, also on a wide track.
      precision: 0.0005,
      animate: cause != _Cause.drag || widget.stepped,
      builder: (context, place, _) => builder(place),
    );
    Widget track(List<double> places, List<Widget> thumbs) {
      final isRange = places.length == 2;
      Widget at(int thumb) => Align(
        key: ValueKey(thumb),
        alignment: AlignmentDirectional(2 * places[thumb] - 1, 0),
        child: isRange
            ? SizedBox(
                width: geometry.thumbSize,
                // The node for a screen reader is larger than the circle.
                child: OverflowBox(minWidth: mono.size.targetMin, maxWidth: mono.size.targetMin, child: thumbs[thumb]),
              )
            : thumbs[thumb],
      );
      return CustomPaint(
        painter: _TrackPainter(
          track: mono.color.pressed,
          fill: mono.color.accent,
          height: geometry.trackHeight,
          inset: geometry.thumbSize / 2,
          start: isRange ? math.min(places[0], places[1]) : null,
          end: isRange ? math.max(places[0], places[1]) : places.single,
          direction: Directionality.of(context),
        ),
        child: Stack(fit: StackFit.expand, children: [if (isRange) at(1 - _top), at(isRange ? _top : 0)]),
      );
    }

    Widget band(List<Widget> thumbs) => dim(
      MouseRegion(
        cursor: isEnabled ? SystemMouseCursors.click : SystemMouseCursors.forbidden,
        child: RawGestureDetector(
          key: _band,
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          gestures: isEnabled || _dragged != null ? _gestures : const {},
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: thumbs.length == 1
                ? place(0, (place) => track([place], thumbs))
                : place(0, (first) => place(1, (second) => track([first, second], thumbs))),
          ),
        ),
      ),
    );
    Widget column(List<Widget> children) =>
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children);

    final below = [
      if (hasLimits || hasMessage) gap,
      if (hasLimits)
        dim(
          Semantics(
            container: true,
            child: _Limits(start: widget.minText ?? _text(widget.min), end: widget.maxText ?? _text(widget.max)),
          ),
        ),
      if (hasLimits && hasMessage) SizedBox(height: geometry.helpGap),
      if (hasMessage)
        MessageLine(error: error, help: widget.help, disabledReason: widget.disabledReason, enabled: isEnabled),
    ];
    final Widget content;
    if (names == null) {
      content = column([
        // The label also belongs to the node of the thumb. Thus a finger on the label finds the slider.
        _thumb(
          0,
          label: spoken.label,
          hint: spoken.hint,
          builder: (ring) => column([
            row,
            gap,
            band([_Knob(ring: ring)]),
          ]),
        ),
        ...below,
      ]);
    } else {
      content = Semantics(
        container: true,
        explicitChildNodes: true,
        label: widget.label,
        child: column([
          row,
          gap,
          FocusTraversalGroup(
            policy: OrderedTraversalPolicy(),
            child: band([
              for (final thumb in [0, 1])
                FocusTraversalOrder(
                  order: NumericFocusOrder(_order.indexOf(thumb).toDouble()),
                  child: _thumb(
                    thumb,
                    label: names[_order.indexOf(thumb)],
                    hint: spoken.hint,
                    sortKey: OrdinalSortKey(_order.indexOf(thumb).toDouble()),
                    builder: (ring) => Center(child: _Knob(ring: ring)),
                  ),
                ),
            ]),
          ),
          ...below,
        ]),
      );
    }
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: widget.onFocusChange,
      child: content,
    );
  }
}

typedef _ThumbBuilder = Widget Function(bool ring);

/// The focus and the semantics of one thumb.
class _Thumb extends StatefulWidget {
  const _Thumb({
    super.key,
    required this.node,
    required this.autofocus,
    required this.onKey,
    required this.semantics,
    required this.builder,
  });

  final FocusNode node;
  final bool autofocus;
  final KeyEventResult Function(KeyEvent event) onKey;
  final SemanticsProperties semantics;
  final _ThumbBuilder builder;

  @override
  State<_Thumb> createState() => _ThumbState();
}

class _ThumbState extends State<_Thumb> with FocusRingState<_Thumb> {
  @override
  Widget build(BuildContext context) => Semantics.fromProperties(
    container: true,
    properties: widget.semantics,
    child: Semantics(
      focusable: true,
      focused: isFocused,
      // The same rule as the Focus widget of Flutter: iOS sends this action also for the focus of VoiceOver.
      onFocus: defaultTargetPlatform == TargetPlatform.iOS ? null : widget.node.requestFocus,
      child: Focus(
        focusNode: widget.node,
        autofocus: widget.autofocus,
        includeSemantics: false,
        onFocusChange: focusChanged,
        onKeyEvent: (_, event) => widget.onKey(event),
        child: widget.builder(showsRing),
      ),
    ),
  );
}

/// The white circle.
class _Knob extends StatelessWidget {
  const _Knob({required this.ring});

  final bool ring;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final size = SliderGeometry(mono).thumbSize;
    return FocusRing(
      show: ring,
      radius: size / 2,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: mono.color.switchKnobOn,
          shape: BoxShape.circle,
          boxShadow: [
            ...mono.shadow.thumb,
            // The line is around the circle, not in it.
            BoxShadow(color: mono.color.fieldLine, spreadRadius: 1),
          ],
        ),
        child: SizedBox.square(dimension: size),
      ),
    );
  }
}

class _Limits extends StatelessWidget {
  const _Limits({required this.start, required this.end});

  final String start;
  final String end;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final style = textStyleOf(context, MonoTextSize.caption, color: mono.color.fgMuted, tabular: true);
    final layout = Directionality.of(context);
    Widget text(String text, TextAlign align) => Expanded(
      child: Text(
        text,
        style: style,
        // A text with no letter, for example 100 %, keeps its sequence.
        textDirection: directionOf(text, TextDirection.ltr),
        textAlign: sideOf(align, layout),
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: SliderGeometry(mono).rowGap,
      children: [text(start, TextAlign.start), text(end, TextAlign.end)],
    );
  }
}

/// The track and its fill. The thumb stays in the track at the two ends, thus the fill ends at the center of the thumb.
class _TrackPainter extends CustomPainter {
  const _TrackPainter({
    required this.track,
    required this.fill,
    required this.height,
    required this.inset,
    required this.start,
    required this.end,
    required this.direction,
  });

  final Color track;
  final Color fill;
  final double height;

  /// The distance of the center of the thumb from the end of the track, at the minimum and at the maximum.
  final double inset;

  /// The place of the start thumb from 0 to 1. Null: the fill starts at the edge.
  final double? start;
  final double end;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    double along(double place) => inset + place * (size.width - 2 * inset);
    final top = (size.height - height) / 2;
    final from = start == null ? 0.0 : along(start!);
    final to = along(end);
    final isRtl = direction == TextDirection.rtl;
    final shape = RRect.fromLTRBR(0, top, size.width, top + height, Radius.circular(height / 2));
    canvas
      ..drawRRect(shape, Paint()..color = track)
      ..save()
      ..clipRRect(shape)
      ..drawRect(
        Rect.fromLTRB(isRtl ? size.width - to : from, top, isRtl ? size.width - from : to, top + height),
        Paint()..color = fill,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_TrackPainter oldDelegate) =>
      oldDelegate.track != track ||
      oldDelegate.fill != fill ||
      oldDelegate.height != height ||
      oldDelegate.inset != inset ||
      oldDelegate.start != start ||
      oldDelegate.end != end ||
      oldDelegate.direction != direction;
}

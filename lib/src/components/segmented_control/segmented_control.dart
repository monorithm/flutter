import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/directed_text.dart';
import '../../base/field_value.dart';
import '../../base/focus_ring.dart';
import '../../base/held_size.dart';
import '../../base/last_input.dart';
import '../../base/message_line.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/roving.dart';
import '../../base/spoken.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../icons/mono_icon.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../form/form_controller.dart';
import 'segment_layout.dart';

/// The height of a segmented control.
enum MonoSegmentedControlSize {
  /// Medium, for a page and a toolbar.
  md,

  /// Large, for a TV and for the main choice of a page.
  lg,
}

/// One option of a [MonoSegmentedControl].
@immutable
final class MonoSegment<T extends Object> {
  /// Makes an option with a label, an icon, or the two.
  const MonoSegment({
    required this.value,
    required this.label,
    this.icon,
    this.iconOnly = false,
    this.enabled = true,
    this.disabledReason,
  }) : assert(!iconOnly || icon != null, 'A segment with only an icon has an icon');

  /// The value of the option.
  final T value;

  /// The name of the option, for example "30d". It is also the name for a screen reader.
  final String label;

  /// An icon at the start side of the label. A screen reader does not read it.
  final Widget? icon;

  /// True shows only the icon. The label is then in a tooltip.
  final bool iconOnly;

  /// False: the user cannot select the option.
  final bool enabled;

  /// The cause of the disabled state, for a screen reader. Also show it on the screen near the control.
  final String? disabledReason;
}

/// Selects one value from two to five options, for example a period or a view.
///
/// For filters that the user can select together, use chips. On a phone, the control fills the width of its container.
///
/// ```dart
/// MonoSegmentedControl<String>(
///   label: 'Period',
///   segments: const [
///     MonoSegment(value: '7d', label: '7d'),
///     MonoSegment(value: '30d', label: '30d'),
///   ],
///   value: period,
///   onChanged: (value) => setState(() => period = value),
/// )
/// ```
///
/// When the value changes a view below the control, put a `MonoCrossFade` around this view. The new view then fades in, and
/// nothing slides:
///
/// ```dart
/// MonoCrossFade(id: period, child: SalesView(period))
/// ```
class MonoSegmentedControl<T extends Object> extends StatefulWidget {
  /// Makes a control for one value.
  const MonoSegmentedControl({
    super.key,
    required this.label,
    required this.segments,
    this.value,
    this.initialValue,
    this.onChanged,
    this.name,
    this.form,
    this.size = MonoSegmentedControlSize.md,
    this.block,
    this.error,
    this.enabled = true,
    this.disabledReason,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
  });

  /// The name of the group for a screen reader, for example "Period". It does not show, because the segments usually tell it. If
  /// the user must see the name, put a text above the control:
  ///
  /// ```dart
  /// ExcludeSemantics(child: MonoText('Theme', size: MonoTextSize.small, strong: true)),
  /// ```
  final String label;

  /// The two to five options.
  final List<MonoSegment<T>> segments;

  /// The selected value. Null: the control keeps its own value. A change from a value to null selects the first option that is
  /// not disabled.
  ///
  /// Thus null cannot be the value of an option. For an option such as System or All, use a value of your own, for example an
  /// enumeration:
  ///
  /// ```dart
  /// enum AppTheme {
  ///   system('System', null),
  ///   light('Light', Brightness.light),
  ///   dark('Dark', Brightness.dark);
  ///
  ///   const AppTheme(this.label, this.brightness);
  ///
  ///   final String label;
  ///
  ///   /// The value for `MonoApp.brightness`. Null: the theme of the device.
  ///   final Brightness? brightness;
  /// }
  ///
  /// Widget buildControl(AppTheme theme, ValueChanged<AppTheme> onChanged) => MonoSegmentedControl<AppTheme>(
  ///   label: 'Theme',
  ///   segments: [for (final theme in AppTheme.values) MonoSegment(value: theme, label: theme.label)],
  ///   value: theme,
  ///   onChanged: onChanged,
  /// );
  /// ```
  final T? value;

  /// The selected value at the start and after a reset. The default is the first option that is not disabled.
  final T? initialValue;

  /// Tells the new value.
  final ValueChanged<T>? onChanged;

  /// The name in the data of the form.
  final String? name;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// The height.
  final MonoSegmentedControlSize size;

  /// True fills the width of the container, and false takes the width of the labels. Null fills the width in a window that is
  /// less than 768 px wide.
  final bool? block;

  /// The error below the control, until the app removes it.
  final String? error;

  /// False disables the full control.
  final bool enabled;

  /// The cause of the disabled state of the full control, for a screen reader.
  final String? disabledReason;

  /// The focus of the control. A request gives the focus to the selected segment.
  final FocusNode? focusNode;

  /// True gives the focus to the selected segment at the start.
  final bool autofocus;

  /// Tells that the focus comes into the control or goes out of it.
  final ValueChanged<bool>? onFocusChange;

  @override
  State<MonoSegmentedControl<T>> createState() => _MonoSegmentedControlState<T>();
}

class _MonoSegmentedControlState<T extends Object> extends State<MonoSegmentedControl<T>>
    with FieldValue<T, MonoSegmentedControl<T>> {
  final Map<T, FocusNode> _nodes = {};
  FocusNode? _ownNode;
  FocusNode get _group =>
      widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'segmented control', skipTraversal: true));
  bool _byKey = false;
  bool _focused = false;

  @override
  FieldConfig<T> configOf(MonoSegmentedControl<T> widget) => FieldConfig(
    source: 'segmented-control',
    label: widget.label,
    empty:
        (widget.segments.where((segment) => segment.enabled).firstOrNull ?? widget.segments.firstOrNull)?.value ??
        _start,
    value: widget.value,
    initialValue: widget.initialValue,
    onChanged: widget.onChanged,
    name: widget.name,
    form: engineOf(widget.form),
    enabled: widget.enabled,
    error: widget.error,
  );

  @override
  FocusNode get fieldFocusNode => _group;

  /// A value for an empty list of segments, until the build tells the error.
  late final T _start;

  bool _isThere(T value) => widget.segments.any((segment) => segment.value == value);

  /// The value after a reset can be that of a segment that went away.
  @override
  T get firstValue {
    final first = super.firstValue;
    return _isThere(first) ? first : configOf(widget).empty;
  }

  /// Tells the developer about segments and values that do not fit. It is always true.
  bool _check({T? initialValue}) {
    final segments = widget.segments;
    assert(segments.length >= 2 && segments.length <= 5, 'A segmented control has two to five segments');
    assert(
      {for (final segment in segments) segment.value}.length == segments.length,
      'Two segments of a MonoSegmentedControl have the same value',
    );
    for (final value in [widget.value, initialValue].nonNulls) {
      assert(_isThere(value), 'The value $value is not in the segments of the MonoSegmentedControl');
    }
    return true;
  }

  @override
  void initState() {
    assert(_check(initialValue: widget.initialValue));
    _start = widget.segments.first.value;
    super.initState();
  }

  @override
  void didUpdateWidget(MonoSegmentedControl<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The app took the selected segment away, and the control keeps its own value.
    if (!_isThere(value)) correctValue(configOf(widget).empty);
    final values = {for (final segment in widget.segments) segment.value};
    for (final gone in _nodes.keys.where((value) => !values.contains(value)).toList()) {
      final node = _nodes.remove(gone)!;
      // The segment is still in the tree now, and it uses the node until the end of the frame.
      WidgetsBinding.instance.addPostFrameCallback((_) => node.dispose());
    }
  }

  @override
  void dispose() {
    for (final node in _nodes.values) {
      node.dispose();
    }
    _ownNode?.dispose();
    super.dispose();
  }

  /// The focus of the group goes to the segment that is the Tab stop.
  void _forwardFocus() {
    if (!_group.hasPrimaryFocus) return;
    final open = widget.segments.where((segment) => segment.enabled);
    final target = open.where((segment) => segment.value == value).firstOrNull ?? open.firstOrNull;
    _nodes[target?.value]?.requestFocus();
  }

  void _select(T next, {required bool byKey}) {
    if (next == value) return;
    setState(() => _byKey = byKey);
    emitMoment(context, MonoMoment.select, source: 'segmented-control');
    change(next);
  }

  @override
  Widget build(BuildContext context) {
    // An error in didUpdateWidget would break the tree, thus the build tells it.
    assert(_check());
    final segments = widget.segments;
    final mono = context.mono;
    final geometry = SegmentedControlGeometry(mono);
    final index = segments.indexWhere((segment) => segment.value == value);
    final block = widget.block ?? MonoWindow.of(context).layout == MonoLayout.phone;
    final track = IntrinsicWidth(
      child: IntrinsicHeight(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: switch (widget.size) {
              MonoSegmentedControlSize.md => mono.size.controlMd,
              MonoSegmentedControlSize.lg => mono.size.controlLg,
            },
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: mono.color.segmentTrack,
              borderRadius: BorderRadius.circular(geometry.trackRadius),
            ),
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                if (index >= 0)
                  Positioned.fill(
                    child: SegmentPill(
                      index: index,
                      count: segments.length,
                      spring: _byKey ? mono.spring.quick : mono.spring.control,
                      enabled: widget.enabled,
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: geometry.trackInset),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: geometry.segmentGap,
                    children: [
                      for (final segment in segments)
                        Expanded(key: ValueKey(segment.value), child: _segment(context, segment)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final error = shownError;
    final spoken = spokenField(context, label: widget.label, enabled: widget.enabled, error: error);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.radioGroup,
      label: spoken.label,
      hint: spoken.hint,
      validationResult: error == null ? SemanticsValidationResult.none : SemanticsValidationResult.invalid,
      child: Focus(
        focusNode: _group,
        autofocus: widget.autofocus,
        skipTraversal: true,
        includeSemantics: false,
        onFocusChange: (focused) {
          _forwardFocus();
          // Flutter also calls it when the focus moves from the group to a segment.
          if (_focused == focused) return;
          _focused = focused;
          widget.onFocusChange?.call(focused);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: TextFieldGeometry(mono).labelGap,
          children: [
            RovingGroup(homeAndEnd: false, child: block ? FillWidth(child: track) : track),
            if (error != null) MessageLine(error: error),
          ],
        ),
      ),
    );
  }

  Widget _segment(BuildContext context, MonoSegment<T> segment) {
    final enabled = widget.enabled && segment.enabled;
    final selected = segment.value == value;
    final reason = enabled ? null : segment.disabledReason ?? widget.disabledReason;
    return RovingItem(
      focusNode: _nodes[segment.value] ??= FocusNode(debugLabel: 'segment'),
      enabled: enabled,
      selected: selected,
      onReached: () => _select(segment.value, byKey: true),
      builder: (context, node, tabStop) => Pressable(
        source: 'segmented-control',
        role: PressRole.none,
        moment: null,
        inGroup: true,
        checked: selected,
        label: segment.label,
        hint: reason,
        tip: segment.iconOnly ? reason ?? segment.label : null,
        target: false,
        focusNode: node,
        skipTraversal: !tabStop,
        onPressed: enabled ? () => _select(segment.value, byKey: LastInput.isKey) : null,
        builder: (context, state) => _SegmentLook(segment: segment, selected: selected, state: state),
      ),
    );
  }
}

class _SegmentLook extends StatelessWidget {
  const _SegmentLook({required this.segment, required this.selected, required this.state});

  final MonoSegment<Object> segment;
  final bool selected;
  final PressState state;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = SegmentedControlGeometry(mono);
    final strong = textStyleOf(context, MonoTextSize.body, weight: mono.fontWeight.strong);
    final normal = textStyleOf(context, MonoTextSize.body);
    Widget label(TextStyle style) => DirectedText(segment.label, align: TextAlign.center, style: style);
    return SmoothOpacity(
      opacity: state.enabled ? 1 : mono.opacity.disabled,
      child: FocusRing(
        show: state.ring,
        radius: mono.radius.sm,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: mono.size.targetMin),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: geometry.segmentPaddingInline, vertical: mono.space.x1),
            child: Center(
              child: Smooth<Color>(
                value: selected
                    ? mono.color.fgStrong
                    : state.hovered
                    ? mono.color.fg
                    : mono.color.fgMuted,
                lerp: Color.lerp,
                duration: mono.duration.base,
                builder: (context, color, _) => DefaultTextStyle.merge(
                  style: TextStyle(color: color),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: geometry.iconGap,
                    children: [
                      if (segment.icon case final icon?) IconSize(size: mono.size.icon, child: icon),
                      if (!segment.iconOnly)
                        Flexible(
                          child: HeldSize(
                            others: [label(selected ? normal : strong)],
                            child: label((selected ? strong : normal).copyWith(color: color)),
                          ),
                        ),
                    ],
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

import 'package:flutter/widgets.dart';

import '../../base/choice_group.dart';
import '../../base/choice_row.dart';
import '../../base/dashed_border.dart';
import '../../base/field_value.dart';
import '../../base/focus_ring.dart';
import '../../base/held_size.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/roving.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../l10n/direction.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../form/form_controller.dart';

/// One option of a [MonoOptionGroup].
@immutable
final class MonoOptionGroupOption<T extends Object> {
  /// Makes an option with the text [label].
  const MonoOptionGroupOption({required this.value, required this.label, this.enabled = true, this.disabledReason})
    : assert(label != '', 'The label of an option is not empty: it is its name for a screen reader');

  /// The value of the group while this option is selected.
  final T value;

  /// The text, for example "Medium".
  final String label;

  /// False for an option that is not available. It stays in its place with a dashed border and a line through its text.
  final bool enabled;

  /// The cause for a screen reader, for example "Not in stock". Also tell it in the help text of the group.
  final String? disabledReason;
}

/// An option group selects one value from two to eight short options, each in a box, for example a size.
///
/// For options with a description or a price, use the cards of a `MonoRadioGroup`. For a view or a period, use a
/// `MonoSegmentedControl`.
///
/// ```dart
/// MonoOptionGroup(
///   label: 'Size',
///   help: 'Large is not in stock.',
///   initialValue: 's',
///   onChanged: (value) => size = value,
///   options: const [
///     MonoOptionGroupOption(value: 's', label: 'Small'),
///     MonoOptionGroupOption(value: 'l', label: 'Large', enabled: false, disabledReason: 'Not in stock'),
///   ],
/// )
/// ```
class MonoOptionGroup<T extends Object> extends StatefulWidget {
  /// Makes a group with the name [label].
  const MonoOptionGroup({
    super.key,
    required this.label,
    this.labelHidden = false,
    required this.options,
    this.help,
    this.error,
    this.disabledReason,
    this.optional = false,
    this.optionalLabel,
    this.isRequired = false,
    this.value,
    this.initialValue,
    this.onChanged,
    this.enabled = true,
    this.validator,
    this.name,
    this.form,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
  }) : assert(label != '', 'The label is not empty: it is the name of the group for a screen reader');

  /// The name of the group, for example "Size".
  final String label;

  /// True: the title of the page or of the sheet shows the name of the group. [label] stays the name for a screen reader. The
  /// word optional is also hidden, thus put it into that title.
  final bool labelHidden;

  /// The options, each one with a different value.
  final List<MonoOptionGroupOption<T>> options;

  /// The help text below the options, for example the cause of an option that is not available.
  final String? help;

  /// The error. It replaces the help text until the app removes it.
  final String? error;

  /// The cause of the disabled state of the full group. It replaces the help text.
  final String? disabledReason;

  /// True for a group that is not necessary: its name ends with the word optional.
  final bool optional;

  /// A different word for [optional].
  final String? optionalLabel;

  /// True for a group in which the user must select an option. Only a screen reader tells it, and it adds no check. Use it
  /// together with a [validator], for example `MonoValidators.notEmpty`.
  final bool isRequired;

  /// The value of the selected option from the app. Null: the group keeps its own selection. When the app changes a value
  /// to null, no option is selected.
  final T? value;

  /// The value at the start and after a reset of the form. Null: no selection.
  final T? initialValue;

  /// Called at the change of the selection. A reset of the form to no selection gives null.
  final ValueChanged<T?>? onChanged;

  /// False disables the full group.
  final bool enabled;

  /// Examines the value when the form sends its data. A text is the error.
  final String? Function(T? value)? validator;

  /// The name of the value in the data of the form. The form does not send an option that is not available.
  final String? name;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// The focus of the group. `requestFocus()` goes to the selected option, else to the first one.
  final FocusNode? focusNode;

  /// True gives the focus to the selected option at the start, else to the first one.
  final bool autofocus;

  /// Tells when the focus goes into the group and out of it.
  final ValueChanged<bool>? onFocusChange;

  @override
  State<MonoOptionGroup<T>> createState() => _MonoOptionGroupState<T>();
}

class _MonoOptionGroupState<T extends Object> extends State<MonoOptionGroup<T>>
    with FieldValue<T?, MonoOptionGroup<T>> {
  FocusNode? _ownNode;

  @override
  FocusNode get fieldFocusNode => widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'option-group'));

  @override
  FieldConfig<T?> configOf(MonoOptionGroup<T> widget) => FieldConfig(
    source: 'option-group',
    label: widget.label,
    empty: null,
    value: widget.value,
    initialValue: widget.initialValue,
    onChanged: widget.onChanged,
    name: widget.name,
    form: engineOf(widget.form),
    enabled: widget.enabled,
    error: widget.error,
    validator: widget.validator,
    isUnchecked: widget.isRequired && widget.validator == null,
  );

  @override
  Object? get formValue => _available(value);

  // The check gets the same value as the form.
  @override
  String? errorOf(T? value) => super.errorOf(_available(value));

  T? _available(T? value) => widget.options.any((option) => option.value == value && option.enabled) ? value : null;

  @override
  void takeFocus() => ChoiceGroup.focusTabStop(fieldFocusNode);

  @override
  void dispose() {
    _ownNode?.dispose();
    super.dispose();
  }

  void _select(MonoOptionGroupOption<T> option) {
    if (!isEnabled || !option.enabled || option.value == value) return;
    emitMoment(context, MonoMoment.select, source: 'option-group');
    change(option.value);
  }

  @override
  Widget build(BuildContext context) {
    final MonoOptionGroup(:options, :enabled) = widget;
    final mono = context.mono;
    final geometry = OptionGroupGeometry(mono);
    final error = shownError;
    return ChoiceGroup(
      label: widget.label,
      labelHidden: widget.labelHidden,
      optional: widget.optional,
      optionalLabel: widget.optionalLabel,
      isRequired: widget.isRequired,
      help: widget.help,
      error: error,
      disabledReason: widget.disabledReason,
      enabled: enabled,
      labelGap: geometry.labelGap,
      messageGap: geometry.labelGap,
      focusNode: fieldFocusNode,
      autofocus: widget.autofocus,
      onFocusChange: widget.onFocusChange,
      child: Opacity(
        opacity: enabled ? 1 : mono.opacity.disabled,
        child: Wrap(
          spacing: geometry.optionsGap,
          runSpacing: geometry.optionsGap,
          children: [
            for (final option in options)
              _Option(
                key: ValueKey(option.value),
                option: option,
                isSelected: option.value == value,
                isEnabled: enabled && option.enabled,
                hasError: error != null,
                onSelected: () => _select(option),
                onKeyEvent: (_, event) => enterSendsForm(event, field: this, form: form),
              ),
          ],
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    super.key,
    required this.option,
    required this.isSelected,
    required this.isEnabled,
    required this.hasError,
    required this.onSelected,
    required this.onKeyEvent,
  });

  final MonoOptionGroupOption<Object> option;
  final bool isSelected;
  final bool isEnabled;
  final bool hasError;
  final VoidCallback onSelected;
  final FocusOnKeyEventCallback onKeyEvent;

  @override
  Widget build(BuildContext context) => RovingItem(
    // A selected option that is not available is also the Tab stop.
    enabled: isEnabled || isSelected,
    selected: isSelected,
    onReached: onSelected,
    builder: (context, node, tabStop) => Pressable(
      source: 'option-group',
      enabled: isEnabled,
      onPressed: onSelected,
      moment: null,
      focusNode: node,
      skipTraversal: !tabStop,
      onKeyEvent: onKeyEvent,
      target: false,
      role: PressRole.none,
      label: option.label,
      hint: option.enabled ? null : option.disabledReason,
      checked: isSelected,
      inGroup: true,
      builder: _box,
    ),
  );

  Widget _box(BuildContext context, PressState state) {
    final mono = context.mono;
    final geometry = OptionGroupGeometry(mono);
    final corners = BorderRadius.circular(mono.radius.md);
    final isAvailable = option.enabled;
    final line = hasError && isAvailable
        ? mono.color.danger
        : isSelected
        ? mono.color.accent
        : state.hovered
        ? mono.color.lineStrong
        : mono.color.line;
    Widget text(FontWeight weight) => Text(
      option.label,
      // A text with no letter, for example 5+, keeps its sequence.
      textDirection: directionOf(option.label, TextDirection.ltr),
      textAlign: TextAlign.center,
      style: textStyleOf(
        context,
        MonoTextSize.body,
        weight: weight,
        color: !isAvailable
            ? mono.color.fgMuted
            : isSelected
            ? mono.color.fgStrong
            : mono.color.fg,
      ).copyWith(decoration: isAvailable ? null : TextDecoration.lineThrough),
    );
    final weights = mono.fontWeight;
    Widget box = SmoothBox(
      decoration: BoxDecoration(
        color: isSelected ? mono.color.accentSoft : mono.color.accentSoft.withValues(alpha: 0),
        borderRadius: corners,
        border: Border.all(color: isAvailable ? line : line.withValues(alpha: 0), width: geometry.optionBorder),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: mono.size.controlMd, minWidth: mono.size.targetMin),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: geometry.optionPaddingInline + geometry.optionBorder,
            vertical: mono.space.x05 + geometry.optionBorder,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            // The stronger weight does not change the size of the box.
            child: HeldSize(
              others: [text(isSelected ? weights.regular : weights.strong)],
              child: text(isSelected ? weights.strong : weights.regular),
            ),
          ),
        ),
      ),
    );
    if (!isAvailable) {
      box = Smooth<Color>(
        value: line,
        lerp: Color.lerp,
        builder: (context, color, child) => CustomPaint(
          foregroundPainter: DashedBorderPainter(color: color, width: geometry.optionBorder, radius: mono.radius.md),
          child: child,
        ),
        child: box,
      );
    }
    return FocusRing(show: state.ring, corners: corners, child: box);
  }
}

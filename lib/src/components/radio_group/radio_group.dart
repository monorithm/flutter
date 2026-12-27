import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/choice_group.dart';
import '../../base/choice_row.dart';
import '../../base/directed_text.dart';
import '../../base/field_value.dart';
import '../../base/focus_ring.dart';
import '../../base/last_input.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/roving.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../form/form_controller.dart';

/// The look of a [MonoRadioGroup].
enum MonoRadioGroupVariant {
  /// A list of rows.
  list,

  /// Option cards, for choices with a price or a time, for example a delivery method or a plan.
  cards,
}

/// One option of a [MonoRadioGroup].
@immutable
final class MonoRadioGroupOption<T extends Object> {
  /// Makes an option with the name [label].
  const MonoRadioGroupOption({
    required this.value,
    required this.label,
    this.locale,
    this.description,
    this.detail,
    this.enabled = true,
    this.disabledReason,
  }) : assert(label != '', 'The label of an option is not empty: it is its name for a screen reader');

  /// The value of the group while this option is selected.
  final T value;

  /// The name.
  final String label;

  /// The language of [label], if it is not the language of the app. The name then has the voice, the font, and the direction
  /// of its language.
  final Locale? locale;

  /// The help text below the name.
  final String? description;

  /// A value at the end side of a card, for example a price. Only the variant [MonoRadioGroupVariant.cards] shows it.
  final String? detail;

  /// False: the user cannot select the option.
  final bool enabled;

  /// The cause of the disabled state, for example "Not available in your area". It replaces the description.
  final String? disabledReason;
}

/// A radio group selects one option from a list.
///
/// For independent options, use a `MonoCheckbox` for each one. For some short options, for example a size, use a
/// `MonoOptionGroup`.
///
/// ```dart
/// MonoRadioGroup(
///   label: 'Visibility',
///   initialValue: 'team',
///   onChanged: (value) => visibility = value,
///   options: const [
///     MonoRadioGroupOption(value: 'all', label: 'All people'),
///     MonoRadioGroupOption(value: 'team', label: 'My team'),
///   ],
/// )
/// ```
class MonoRadioGroup<T extends Object> extends StatefulWidget {
  /// Makes a group with the name [label].
  const MonoRadioGroup({
    super.key,
    required this.label,
    this.labelHidden = false,
    required this.options,
    this.variant = MonoRadioGroupVariant.list,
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

  /// The name of the group, for example "Delivery method".
  final String label;

  /// True: the title of the page or of the sheet shows the name of the group. [label] stays the name for a screen reader. The
  /// word optional is also hidden, thus put it into that title.
  final bool labelHidden;

  /// The options, each one with a different value.
  final List<MonoRadioGroupOption<T>> options;

  /// The look.
  final MonoRadioGroupVariant variant;

  /// The help text below the options.
  final String? help;

  /// The error: how to correct the selection. It replaces the help text until the app removes it.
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

  /// The name of the value in the data of the form.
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
  State<MonoRadioGroup<T>> createState() => _MonoRadioGroupState<T>();
}

class _MonoRadioGroupState<T extends Object> extends State<MonoRadioGroup<T>> with FieldValue<T?, MonoRadioGroup<T>> {
  FocusNode? _ownNode;

  @override
  FocusNode get fieldFocusNode => widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'radio-group'));

  @override
  FieldConfig<T?> configOf(MonoRadioGroup<T> widget) => FieldConfig(
    source: 'radio-group',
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

  void _select(MonoRadioGroupOption<T> option) {
    if (!isEnabled || !option.enabled || option.value == value) return;
    emitMoment(context, MonoMoment.select, source: 'radio-group');
    change(option.value);
  }

  @override
  Widget build(BuildContext context) {
    final MonoRadioGroup(:label, :options, :variant, :help, :disabledReason, :enabled) = widget;
    final geometry = RadioGroupGeometry(context.mono);
    final isCards = variant == MonoRadioGroupVariant.cards;
    final error = shownError;
    return ChoiceGroup(
      label: label,
      labelHidden: widget.labelHidden,
      optional: widget.optional,
      optionalLabel: widget.optionalLabel,
      isRequired: widget.isRequired,
      help: help,
      error: error,
      disabledReason: disabledReason,
      enabled: enabled,
      labelGap: geometry.labelGap,
      messageGap: isCards ? geometry.cardsGap : geometry.helpGap,
      focusNode: fieldFocusNode,
      autofocus: widget.autofocus,
      onFocusChange: widget.onFocusChange,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: isCards ? geometry.cardsGap : 0,
        children: [
          for (final option in options)
            _Option(
              key: ValueKey(option.value),
              option: option,
              isCard: isCards,
              isSelected: option.value == value,
              isEnabled: enabled && option.enabled,
              hasError: error != null && option.enabled,
              onSelected: () => _select(option),
              onKeyEvent: (_, event) => enterSendsForm(event, field: this, form: form),
            ),
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    super.key,
    required this.option,
    required this.isCard,
    required this.isSelected,
    required this.isEnabled,
    required this.hasError,
    required this.onSelected,
    required this.onKeyEvent,
  });

  final MonoRadioGroupOption<Object> option;
  final bool isCard;
  final bool isSelected;
  final bool isEnabled;
  final bool hasError;
  final VoidCallback onSelected;
  final FocusOnKeyEventCallback onKeyEvent;

  @override
  Widget build(BuildContext context) {
    final MonoRadioGroupOption(:label, :description, :disabledReason) = option;
    final detail = isCard ? option.detail : null;
    return RovingItem(
      // A selected option that is not available is also the Tab stop.
      enabled: isEnabled || isSelected,
      selected: isSelected,
      onReached: onSelected,
      builder: (context, node, tabStop) => Pressable(
        source: 'radio-group',
        enabled: isEnabled,
        onPressed: onSelected,
        moment: null,
        focusNode: node,
        skipTraversal: !tabStop,
        onKeyEvent: onKeyEvent,
        target: false,
        role: PressRole.none,
        label: label,
        labelLocale: option.locale,
        value: detail,
        hint: option.enabled ? description : disabledReason ?? description,
        checked: isSelected,
        inGroup: true,
        builder: (context, state) => isCard ? _card(context, state, detail) : _row(context, state),
      ),
    );
  }

  Widget _row(BuildContext context, PressState state) {
    final mono = context.mono;
    // An option with only a label is as high as the target. An option with a description has the same space above and below its
    // texts, thus it does not touch the next one. A larger text and higher lines also keep this space, thus the line has the
    // usual text size and the usual height.
    final style = textStyleOf(context, MonoTextSize.body);
    final space = math.max<double>(0, (mono.size.targetMin - style.fontSize! * style.height!) / 2);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: space),
      child: _content(
        context,
        gap: RadioGroupGeometry(mono).optionGap,
        minHeight: mono.size.targetMin - 2 * space,
        mark: _Ring(isSelected: isSelected, invalid: hasError, enabled: isEnabled, ring: state.ring),
      ),
    );
  }

  Widget _card(BuildContext context, PressState state, String? detail) {
    final mono = context.mono;
    final geometry = RadioGroupGeometry(mono);
    final corners = BorderRadius.circular(mono.radius.lg);
    return FocusRing(
      show: state.ring,
      corners: corners,
      child: SmoothBox(
        decoration: BoxDecoration(
          // The tint is on the surface, thus each text keeps its contrast.
          color: isSelected ? Color.alphaBlend(mono.color.accentSoft, mono.color.surface) : mono.color.surface,
          borderRadius: corners,
          border: Border.all(
            color: hasError && isEnabled
                ? mono.color.danger
                : isSelected
                ? mono.color.accent
                : state.hovered
                ? mono.color.lineStrong
                : mono.color.line,
            width: geometry.ringBorder,
          ),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: mono.size.targetMin),
          child: Padding(
            padding: EdgeInsets.symmetric(
              vertical: geometry.cardPaddingBlock + geometry.ringBorder,
              horizontal: geometry.cardPaddingInline + geometry.ringBorder,
            ),
            child: _content(
              context,
              gap: geometry.cardGap,
              minHeight: 0,
              labelWeight: mono.fontWeight.strong,
              // The error is on the border of the card.
              mark: _Ring(isSelected: isSelected, invalid: false, enabled: isEnabled, ring: false),
              end: detail == null
                  ? null
                  : DirectedText(
                      detail,
                      style: textStyleOf(context, MonoTextSize.small, color: mono.color.fgStrong, tabular: true),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context, {
    required double gap,
    required Widget mark,
    double? minHeight,
    FontWeight? labelWeight,
    Widget? end,
  }) => ChoiceRow(
    mark: mark,
    gap: gap,
    minHeight: minHeight,
    labelWeight: labelWeight,
    label: option.label,
    labelLocale: option.locale,
    // The cause of the full group is below the group.
    description: option.enabled ? option.description : option.disabledReason ?? option.description,
    enabled: isEnabled,
    end: end,
  );
}

/// The ring of an option with its dot.
class _Ring extends StatelessWidget {
  const _Ring({required this.isSelected, required this.invalid, required this.enabled, required this.ring});

  final bool isSelected;
  final bool invalid;
  final bool enabled;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = RadioGroupGeometry(mono);
    final corners = BorderRadius.circular(geometry.ringSize / 2);
    return FocusRing(
      show: ring,
      corners: corners,
      child: Opacity(
        opacity: enabled ? 1 : mono.opacity.disabled,
        child: SmoothBox(
          decoration: BoxDecoration(
            color: mono.color.surface,
            borderRadius: corners,
            border: Border.all(
              color: invalid && enabled
                  ? mono.color.danger
                  : isSelected
                  ? mono.color.accent
                  : mono.color.fieldLine,
              width: geometry.ringBorder,
            ),
          ),
          child: SizedBox.square(
            dimension: geometry.ringSize,
            child: SpringValue(
              value: isSelected ? 1 : 0,
              spring: LastInput.isKey ? mono.spring.quick : mono.spring.control,
              builder: (context, scale, dot) => Transform.scale(scale: scale.clamp(0, double.infinity), child: dot),
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(color: mono.color.accent, shape: BoxShape.circle),
                  child: SizedBox.square(dimension: geometry.dotSize),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

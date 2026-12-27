import 'package:flutter/widgets.dart';

import '../../base/check_mark.dart';
import '../../base/choice_row.dart';
import '../../base/field_value.dart';
import '../../base/pressable.dart';
import '../../base/spoken.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../form/form_controller.dart';

/// A checkbox selects one independent option, or an option whose change waits for a Save button.
///
/// For one option from a list, use a `MonoRadioGroup`. For a change that applies immediately, use a `MonoSwitch`. The full
/// row is the target, and it takes the width of its parent.
///
/// ```dart
/// MonoCheckbox(label: 'Send me a copy', name: 'copy', onChanged: (value) => copy = value)
/// ```
///
/// A parent of more options has [mixed], and the count in [help]. Its options come below it, with [nested]:
///
/// ```dart
/// MonoCheckbox(
///   label: 'All files',
///   help: '${selected.length} of ${files.length} selected',
///   value: selected.length == files.length,
///   mixed: selected.isNotEmpty && selected.length < files.length,
///   onChanged: (all) => setState(() => selected = all ? {...files} : {}),
/// ),
/// for (final file in files)
///   MonoCheckbox(nested: true, label: file, value: selected.contains(file), onChanged: (yes) => select(file, yes)),
/// ```
class MonoCheckbox extends StatefulWidget {
  /// Makes a checkbox with the name [label].
  const MonoCheckbox({
    super.key,
    required this.label,
    this.help,
    this.error,
    this.disabledReason,
    this.value,
    this.initialValue = false,
    this.mixed,
    this.nested = false,
    this.onChanged,
    this.enabled = true,
    this.isRequired = false,
    this.validator,
    this.name,
    this.form,
    this.formValue,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
  }) : assert(label != '', 'The label is not empty: it is the name of the control for a screen reader'),
       assert(mixed == null || value != null, 'A parent of more options has a value from the app');

  /// The name of the option.
  final String label;

  /// The help text below the label. For a parent of more options, it is the count, for example "2 of 3 selected".
  final String? help;

  /// The error: how to correct the choice. It replaces the help text until the app removes it.
  final String? error;

  /// The cause of the disabled state. It replaces the help text while the checkbox is disabled.
  final String? disabledReason;

  /// The state from the app. Null: the checkbox keeps its own state. A change from true to null turns it off.
  final bool? value;

  /// The state at the start and after a reset of the form, for a checkbox that keeps its own state.
  final bool initialValue;

  /// Only for a parent of more options: true when some of them are on and not all. The parent then shows a dash, and a press
  /// turns it on. While all or none are on, it is false, and [value] has the state.
  ///
  /// A parent follows its options: it must have a [value], and a reset of the form does not change it.
  final bool? mixed;

  /// True for an option of a parent checkbox. It starts at the label of the parent.
  final bool nested;

  /// Called at the change of the state, with the new state. A reset of the form also calls it.
  final ValueChanged<bool>? onChanged;

  /// False disables the checkbox. It stays in the focus order.
  final bool enabled;

  /// True for a checkbox that the user must select. Only a screen reader tells it, and it adds no check. Use it together with a
  /// [validator], for example `MonoValidators.notEmpty`.
  final bool isRequired;

  /// Examines the state when the form sends its data. A text is the error.
  final String? Function(bool value)? validator;

  /// The name of the value in the data of the form.
  final String? name;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// The value that the form gets while the checkbox is on, for example "daily". While it is off, the form then gets null. With no
  /// [formValue], the form gets true or false.
  final Object? formValue;

  /// The focus node of the app.
  final FocusNode? focusNode;

  /// True takes the focus at the start.
  final bool autofocus;

  /// Tells a change of the focus.
  final ValueChanged<bool>? onFocusChange;

  @override
  State<MonoCheckbox> createState() => _MonoCheckboxState();
}

class _MonoCheckboxState extends State<MonoCheckbox> with FieldValue<bool, MonoCheckbox> {
  FocusNode? _ownNode;

  @override
  FocusNode get fieldFocusNode => widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'checkbox'));

  @override
  FieldConfig<bool> configOf(MonoCheckbox widget) => FieldConfig(
    source: 'checkbox',
    label: widget.label,
    empty: false,
    // Some options are on, thus the parent itself is not on.
    value: widget.mixed ?? false ? false : widget.value,
    initialValue: widget.value == null ? widget.initialValue : null,
    onChanged: widget.onChanged,
    name: widget.name,
    form: engineOf(widget.form),
    enabled: widget.enabled,
    error: widget.error,
    validator: widget.validator,
    isUnchecked: widget.isRequired && widget.validator == null,
  );

  @override
  Object? get formValue => switch (widget.formValue) {
    null => value,
    final own => value ? own : null,
  };

  @override
  void reset() {
    if (widget.mixed == null) super.reset();
  }

  @override
  void dispose() {
    _ownNode?.dispose();
    super.dispose();
  }

  // A second press can come before the next build. Thus the moment has the state of now, not of the last build.
  void _toggle() {
    final next = !value;
    emitMoment(context, MonoMoment.toggle, source: 'checkbox', variant: next ? 'on' : 'off');
    change(next);
  }

  @override
  Widget build(BuildContext context) {
    final MonoCheckbox(:label, :help, :disabledReason, :enabled) = widget;
    final mixed = widget.mixed ?? false;
    final geometry = CheckboxGeometry(context.mono);
    final error = shownError;
    final isOn = value;
    final spoken = spokenField(
      context,
      label: label,
      isRequired: widget.isRequired,
      enabled: enabled,
      error: error,
      help: help,
      disabledReason: disabledReason,
    );
    return Pressable(
      source: 'checkbox',
      enabled: enabled,
      onPressed: _toggle,
      moment: null,
      focusNode: fieldFocusNode,
      autofocus: widget.autofocus,
      onFocusChange: widget.onFocusChange,
      onKeyEvent: (_, event) => enterSendsForm(event, field: this, form: form),
      target: false,
      role: PressRole.none,
      label: spoken.label,
      // iOS reads a mixed checkbox as off, thus the state is also in words.
      hint: joinSpoken(context, [if (mixed) MonoLocalizations.of(context).checkboxMixed, spoken.hint]),
      checked: isOn,
      mixed: mixed,
      builder: (context, state) => Padding(
        padding: EdgeInsetsDirectional.only(start: widget.nested ? geometry.boxSize + geometry.rowGap : 0),
        child: ChoiceRow(
          mark: CheckMark(value: mixed ? null : isOn, invalid: error != null, enabled: enabled, ring: state.ring),
          gap: geometry.rowGap,
          label: label,
          description: help,
          error: error,
          disabledReason: disabledReason,
          enabled: enabled,
        ),
      ),
    );
  }
}

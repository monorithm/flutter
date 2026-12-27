import 'package:flutter/widgets.dart';

import '../../base/field_frame.dart';
import '../../base/field_group.dart';
import '../../base/field_value.dart';
import '../../base/spoken.dart';
import '../../base/tree_order.dart';
import '../../theme/mono_theme.dart';
import 'form_controller.dart';

/// What a [MonoFormField] gives to its builder.
@immutable
final class MonoFormFieldState<T extends Object> {
  const MonoFormFieldState._({
    required this.value,
    required this.error,
    required this.focusNode,
    required this.didChange,
  });

  /// The value to show, or null.
  final T? value;

  /// The text of the error, or null. The field shows it below the control, thus use it only for the look, for example for a
  /// red border. A control in a [MonoFormField.raw] shows the text too.
  final String? error;

  /// The focus of the control. The form gives the focus to it when the user goes to the error. If no control has this node, the
  /// focus goes to the first control in the field.
  final FocusNode focusNode;

  /// Changes the value. Call it for each change of the user. A list or a map must be a new one, not the old one with a change.
  final ValueChanged<T?> didChange;
}

/// A field that the app draws, or a field of a different package, for a `MonoForm`.
///
/// The form examines it, sends its value, goes to it from the summary of the errors, and resets it, the same as for each other
/// field. The label shows above the control, and the error or the help text below it:
///
/// ```dart
/// MonoFormField<int>(
///   label: 'Rating',
///   name: 'rating',
///   isRequired: true,
///   validator: MonoValidators.notEmpty('Select the number of stars'),
///   builder: (context, field) => Row(
///     children: [
///       for (var star = 1; star <= 5; star++)
///         MonoIconButton(
///           label: '$star of 5',
///           icon: MonoIcon(MonoIcons.star, color: star <= (field.value ?? 0) ? context.mono.color.accent : null),
///           pressed: star == field.value,
///           onPressed: () => field.didChange(star),
///         ),
///     ],
///   ),
/// )
/// ```
///
/// For a control that shows its label and its error by itself, for example a `TextFormField`, use [MonoFormField.raw].
class MonoFormField<T extends Object> extends StatefulWidget {
  /// Puts [label] above the control of [builder], and the message below it.
  const MonoFormField({
    super.key,
    required this.label,
    this.help,
    this.error,
    this.disabledReason,
    this.optional = false,
    this.optionalLabel,
    this.isRequired = false,
    this.value,
    this.initialValue,
    this.onChanged,
    this.validator,
    this.formValue,
    this.enabled = true,
    this.name,
    this.form,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
    required this.builder,
  }) : _isRaw = false,
       assert(label != '', 'The label is not empty: a screen reader and the summary of the errors use it');

  /// Shows only the control of [builder]. It has its own label, and it shows [MonoFormFieldState.error] and its disabled state by
  /// itself:
  ///
  /// ```dart
  /// MonoFormField<String>.raw(
  ///   label: 'Nickname',
  ///   name: 'nickname',
  ///   validator: MonoValidators.notEmpty('Enter a nickname'),
  ///   builder: (context, field) => TextFormField(
  ///     initialValue: field.value,
  ///     focusNode: field.focusNode,
  ///     decoration: InputDecoration(labelText: 'Nickname', errorText: field.error),
  ///     onChanged: field.didChange,
  ///     onFieldSubmitted: (_) => MonoForm.of(context).submit(),
  ///   ),
  /// )
  /// ```
  ///
  /// A validator of the `TextFormField` itself does nothing in a `MonoForm`.
  const MonoFormField.raw({
    super.key,
    required this.label,
    this.error,
    this.value,
    this.initialValue,
    this.onChanged,
    this.validator,
    this.formValue,
    this.enabled = true,
    this.name,
    this.form,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
    required this.builder,
  }) : _isRaw = true,
       help = null,
       disabledReason = null,
       optional = false,
       optionalLabel = null,
       isRequired = false,
       assert(label != '', 'The label is not empty: the summary of the errors uses it');

  final bool _isRaw;

  /// The label. The summary of the errors shows it too.
  final String label;

  /// The help text below the control.
  final String? help;

  /// The error of the app. It replaces the help text until the app removes it.
  final String? error;

  /// The cause of the disabled state. It replaces the help text.
  final String? disabledReason;

  /// True for a field that is not necessary: its label ends with the word optional.
  final bool optional;

  /// A different word for [optional].
  final String? optionalLabel;

  /// True: a screen reader tells that the field is necessary. It adds no check. Use it together with a [validator], for example
  /// `MonoValidators.notEmpty`.
  final bool isRequired;

  /// The value of the app. Null: the field keeps its own value. When the app changes a value to null, the field becomes empty.
  final T? value;

  /// The value at the start and after a reset of the form.
  final T? initialValue;

  /// Called one time for each change.
  final ValueChanged<T?>? onChanged;

  /// Examines the value when the form sends its data. A text is the error.
  final String? Function(T? value)? validator;

  /// Gives the value for the data of the form, for example the text of a color. Null: the form sends the value itself.
  final Object? Function(T? value)? formValue;

  /// False disables the field: the control gets no press and no focus, and it is less visible. A control in a [MonoFormField.raw]
  /// shows this state by itself. The form does not examine the field and does not send its value.
  final bool enabled;

  /// The name of the value in the data of the form.
  final String? name;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// The focus of the field. `requestFocus()` goes to the control.
  final FocusNode? focusNode;

  /// True gives the focus to the control at the start.
  final bool autofocus;

  /// Tells when the focus goes into the field and out of it.
  final ValueChanged<bool>? onFocusChange;

  /// Builds the control for the value of now. After a reset of the form, the control is a new one: a control that keeps its own
  /// value then also starts with the first value.
  final Widget Function(BuildContext context, MonoFormFieldState<T> field) builder;

  @override
  State<MonoFormField<T>> createState() => _FieldState<T>();
}

class _FieldState<T extends Object> extends State<MonoFormField<T>> with FieldValue<T?, MonoFormField<T>> {
  final FocusNode _control = FocusNode(debugLabel: 'control of a form field');
  FocusNode? _ownNode;
  int _resets = 0;

  /// The control that had the focus when the field became disabled.
  FocusNode? _left;

  /// The node around the control.
  @override
  FocusNode get fieldFocusNode => widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'form field'));

  @override
  FieldConfig<T?> configOf(MonoFormField<T> widget) => FieldConfig(
    source: 'form',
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
  Object? get formValue => widget.formValue == null ? value : widget.formValue!(value);

  @override
  void didUpdateWidget(MonoFormField<T> old) {
    super.didUpdateWidget(old);
    if (widget.enabled == old.enabled || !fieldFocusNode.hasFocus) return;
    if (widget.enabled) {
      _giveFocus(_left);
    } else {
      // A disabled control cannot have the focus. The field keeps it, thus the user continues at the same place.
      _left = primaryFocus;
      fieldFocusNode.requestFocus();
    }
  }

  @override
  void dispose() {
    _ownNode?.dispose();
    _control.dispose();
    super.dispose();
  }

  @override
  void takeFocus() => _focus(_control);

  /// Gives the focus to [node], if a control of the field has it, else to the first control.
  void _focus(FocusNode? node) {
    final around = fieldFocusNode;
    final control = around.descendants.contains(node)
        ? node
        : inTreeOrder(around.traversalDescendants, (node) => node.context!).firstOrNull;
    // With no control for the focus, the field has it. Tab then continues from the correct place.
    (control ?? around).requestFocus();
  }

  /// Gives the focus of the field to a control, after the frame that builds the control.
  void _giveFocus(FocusNode? node) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted && fieldFocusNode.hasPrimaryFocus) _focus(node);
      })
      ..ensureVisualUpdate();
  }

  @override
  void reset() {
    // The control is a new one after the reset, and it gets the focus again.
    if (fieldFocusNode.hasFocus) fieldFocusNode.requestFocus();
    super.reset();
    setState(() => _resets++);
  }

  /// The app gave the focus to the field, thus it goes to the control.
  void _onFocus(bool _) {
    if (fieldFocusNode.hasPrimaryFocus) _giveFocus(_control);
  }

  @override
  Widget build(BuildContext context) {
    final error = shownError;
    final field = MonoFormFieldState<T>._(value: value, error: error, focusNode: _control, didChange: change);
    final control = ExcludeFocus(
      excluding: !widget.enabled,
      child: IgnorePointer(
        ignoring: !widget.enabled,
        child: Align(
          // A small control keeps its size.
          alignment: AlignmentDirectional.topStart,
          heightFactor: 1,
          child: Builder(key: ValueKey(_resets), builder: (context) => widget.builder(context, field)),
        ),
      ),
    );
    return FieldPart(
      onFocusChange: (hasFocus) => widget.onFocusChange?.call(hasFocus),
      child: Focus(
        focusNode: fieldFocusNode,
        autofocus: widget.autofocus,
        skipTraversal: true,
        includeSemantics: false,
        onFocusChange: _onFocus,
        child: widget._isRaw ? control : _framed(context, error, control),
      ),
    );
  }

  Widget _framed(BuildContext context, String? error, Widget control) {
    final MonoFormField(:label, :help, :disabledReason, :optional, :optionalLabel, :isRequired, :enabled) = widget;
    final spoken = spokenField(
      context,
      label: label,
      optional: optional,
      optionalLabel: optionalLabel,
      isRequired: isRequired,
      enabled: enabled,
      error: error,
      help: help,
      disabledReason: disabledReason,
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      enabled: enabled ? null : false,
      label: spoken.label,
      hint: spoken.hint,
      child: FieldFrame(
        label: label,
        optional: optional,
        optionalLabel: optionalLabel,
        help: help,
        error: error,
        disabledReason: disabledReason,
        enabled: enabled,
        onLabelPressed: takeFocus,
        child: Opacity(opacity: enabled ? 1 : context.mono.opacity.disabled, child: control),
      ),
    );
  }
}

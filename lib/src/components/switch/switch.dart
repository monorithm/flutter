import 'package:flutter/widgets.dart';

import '../../base/choice_row.dart';
import '../../base/field_value.dart';
import '../../base/focus_ring.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/spoken.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../form/form_controller.dart';

/// A switch turns one item on or off, and the change applies immediately.
///
/// If a change must wait for a Save button, use a `MonoCheckbox`. The full row is the target, and it takes the width of its
/// parent.
///
/// ```dart
/// MonoSwitch(label: 'Alerts', value: hasAlerts, onChanged: (value) => setState(() => hasAlerts = value))
/// ```
class MonoSwitch extends StatefulWidget {
  /// Makes a switch with the name [label].
  const MonoSwitch({
    super.key,
    required this.label,
    this.help,
    this.error,
    this.disabledReason,
    this.value,
    this.initialValue = false,
    this.onChanged,
    this.enabled = true,
    this.name,
    this.form,
    this.formValue,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
  }) : assert(label != '', 'The label is not empty: it is the name of the control for a screen reader');

  /// The item that is on, not an action: "Alerts", not "Disable alerts".
  final String label;

  /// The help text below the label.
  final String? help;

  /// The error, for example the cause when the change did not apply. It replaces the help text until the app removes it.
  final String? error;

  /// The cause of the disabled state. It replaces the help text while the switch is disabled.
  final String? disabledReason;

  /// The state from the app. Null: the switch keeps its own state. A change from true to null turns it off.
  final bool? value;

  /// The state at the start and after a reset of the form, for a switch that keeps its own state.
  final bool initialValue;

  /// Called at the change of the state, with the new state. A reset of the form also calls it.
  final ValueChanged<bool>? onChanged;

  /// False disables the switch. It stays in the focus order.
  final bool enabled;

  /// The name of the value in the data of the form.
  final String? name;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// The value that the form gets while the switch is on, for example "daily". While it is off, the form then gets null. With no
  /// [formValue], the form gets true or false.
  final Object? formValue;

  /// The focus node of the app.
  final FocusNode? focusNode;

  /// True takes the focus at the start.
  final bool autofocus;

  /// Tells a change of the focus.
  final ValueChanged<bool>? onFocusChange;

  @override
  State<MonoSwitch> createState() => _MonoSwitchState();
}

class _MonoSwitchState extends State<MonoSwitch> with FieldValue<bool, MonoSwitch> {
  FocusNode? _ownNode;

  @override
  FocusNode get fieldFocusNode => widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'switch'));

  @override
  FieldConfig<bool> configOf(MonoSwitch widget) => FieldConfig(
    source: 'switch',
    label: widget.label,
    empty: false,
    value: widget.value,
    initialValue: widget.value == null ? widget.initialValue : null,
    onChanged: widget.onChanged,
    name: widget.name,
    form: engineOf(widget.form),
    enabled: widget.enabled,
    error: widget.error,
  );

  @override
  Object? get formValue => switch (widget.formValue) {
    null => value,
    final own => value ? own : null,
  };

  @override
  void dispose() {
    _ownNode?.dispose();
    super.dispose();
  }

  // A second press can come before the next build. Thus the moment has the state of now, not of the last build.
  void _toggle() {
    final next = !value;
    emitMoment(context, MonoMoment.toggle, source: 'switch', variant: next ? 'on' : 'off');
    change(next);
  }

  @override
  Widget build(BuildContext context) {
    final MonoSwitch(:label, :help, :disabledReason, :enabled) = widget;
    final error = shownError;
    final isOn = value;
    final spoken = spokenField(
      context,
      label: label,
      enabled: enabled,
      error: error,
      help: help,
      disabledReason: disabledReason,
    );
    return Pressable(
      source: 'switch',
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
      hint: spoken.hint,
      // The system reads the state in its own words. A text in value would come two times on Android.
      toggled: isOn,
      builder: (context, state) => ChoiceRow(
        mark: _Track(isOn: isOn, invalid: error != null, enabled: enabled, ring: state.ring),
        markAtEnd: true,
        gap: context.mono.space.x3,
        label: label,
        description: help,
        error: error,
        disabledReason: disabledReason,
        enabled: enabled,
      ),
    );
  }
}

/// The track with its knob.
class _Track extends StatelessWidget {
  const _Track({required this.isOn, required this.invalid, required this.enabled, required this.ring});

  final bool isOn;
  final bool invalid;
  final bool enabled;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = SwitchGeometry(mono);
    final corners = BorderRadius.circular(geometry.trackHeight / 2);
    return FocusRing(
      show: ring,
      corners: corners,
      child: Opacity(
        opacity: enabled ? 1 : mono.opacity.disabled,
        child: SmoothBox(
          decoration: BoxDecoration(
            color: isOn ? mono.color.accent : mono.color.pressed,
            borderRadius: corners,
            border: Border.all(
              color: invalid
                  ? mono.color.danger
                  : isOn
                  ? mono.color.accent
                  : mono.color.lineStrong,
            ),
          ),
          child: SizedBox(
            width: geometry.trackWidth,
            height: geometry.trackHeight,
            child: SpringValue(
              value: isOn ? 1 : 0,
              spring: mono.spring.control,
              builder: (context, place, knob) => Padding(
                padding: EdgeInsetsDirectional.only(
                  start: geometry.knobInset + geometry.knobTravel * place,
                  top: geometry.knobInset,
                ),
                child: knob,
              ),
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: SmoothBox(
                  decoration: BoxDecoration(
                    color: isOn ? mono.color.switchKnobOn : mono.color.switchKnobOff,
                    shape: BoxShape.circle,
                    boxShadow: mono.shadow.knob,
                  ),
                  child: SizedBox.square(dimension: geometry.knobSize),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

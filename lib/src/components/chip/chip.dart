import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/focus_after.dart';
import '../../base/kept_focus.dart';
import '../../base/spoken.dart';
import '../../feedback/feedback.g.dart';
import '../../icons/icons.g.dart';
import '../../l10n/direction.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../button/button.dart';
import 'chip_button.dart';
import 'chip_input.dart';
import 'chip_set.dart';

enum _Kind { filter, menu, input }

/// A small control for a filter, or a value that the user can remove.
///
/// - [MonoChip.new] turns one filter on or off. The user can turn on more than one. For one value from two to five, use a
///   `MonoSegmentedControl`.
/// - [MonoChip.menu] opens a menu of values for one filter.
/// - [MonoChip.input] is a value of a field, for example a tag, with a button that removes it.
///
/// Put the chips of a set in a [MonoChipGroup].
///
/// ```dart
/// MonoChip(label: 'On sale', pressed: onSale, onChanged: (value) => setState(() => onSale = value))
/// ```
class MonoChip extends StatefulWidget {
  /// Makes a filter that is on or off.
  const MonoChip({
    super.key,
    required this.label,
    this.count,
    this.pressed,
    this.initialPressed = false,
    this.onChanged,
    this.enabled = true,
    this.disabledReason,
    this.focusNode,
    this.autofocus = false,
  }) : _kind = _Kind.filter,
       value = null,
       expanded = false,
       onPressed = null,
       onRemove = null,
       removeLabel = null;

  /// Makes a chip that opens a menu. A null [onPressed] disables it.
  const MonoChip.menu({
    super.key,
    required this.label,
    this.value,
    this.expanded = false,
    required this.onPressed,
    this.disabledReason,
    this.focusNode,
    this.autofocus = false,
  }) : _kind = _Kind.menu,
       count = null,
       pressed = null,
       initialPressed = false,
       onChanged = null,
       enabled = onPressed != null,
       onRemove = null,
       removeLabel = null;

  /// Makes a value that the user can remove.
  const MonoChip.input({
    super.key,
    required this.label,
    required VoidCallback this.onRemove,
    this.removeLabel,
    this.enabled = true,
    this.disabledReason,
    this.focusNode,
    this.autofocus = false,
  }) : _kind = _Kind.input,
       count = null,
       pressed = null,
       initialPressed = false,
       onChanged = null,
       value = null,
       expanded = false,
       onPressed = null;

  final _Kind _kind;

  /// The name of the filter, for example "On sale", or the value of an input chip.
  final String label;

  /// The number of results of a filter. It is after the label, in the format of the language.
  final int? count;

  /// True for a filter that is on. Null: the chip keeps its own state.
  final bool? pressed;

  /// The state at the start, when the chip keeps its own state.
  final bool initialPressed;

  /// Tells the new state of a filter.
  final ValueChanged<bool>? onChanged;

  /// The value of a menu chip that applies, for example "Medium". The chip then shows "Size: Medium" and is on.
  final String? value;

  /// True while the menu of a menu chip is open.
  final bool expanded;

  /// Opens the menu of a menu chip.
  final VoidCallback? onPressed;

  /// Removes the value of an input chip.
  final VoidCallback? onRemove;

  /// The full name of the button that removes the value. The default is the word Remove and the label.
  final String? removeLabel;

  /// False disables the chip. Its state does not change.
  final bool enabled;

  /// The cause of the disabled state, for a screen reader.
  final String? disabledReason;

  /// The focus of the chip. For an input chip, it is the focus of the button that removes the value.
  final FocusNode? focusNode;

  /// True takes the focus at the start.
  final bool autofocus;

  @override
  State<MonoChip> createState() => _MonoChipState();
}

class _MonoChipState extends State<MonoChip> {
  late bool _own = widget.initialPressed;
  int? _clears;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final clears = ChipSet.maybeOf(context)?.clears;
    // The state of a disabled chip does not change.
    if (_clears != null && clears != null && clears != _clears && widget.enabled) _own = false;
    _clears = clears;
  }

  // A place that stretches the chip, for example a column of a page, does not make the chip or its target wider.
  @override
  Widget build(BuildContext context) =>
      Align(alignment: AlignmentDirectional.centerStart, widthFactor: 1, heightFactor: 1, child: _chip(context));

  Widget _chip(BuildContext context) {
    final inSet = ChipSet.maybeOf(context) != null;
    final words = MonoLocalizations.of(context);
    final reason = widget.enabled ? null : widget.disabledReason;
    switch (widget._kind) {
      case _Kind.input:
        return ChipInput(
          label: widget.label,
          removeLabel: widget.removeLabel ?? words.chipRemove(widget.label),
          onRemove: widget.enabled ? widget.onRemove : null,
          reason: reason,
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
        );
      case _Kind.filter:
        final isOn = widget.pressed ?? _own;
        final count = widget.count == null ? null : MonoFormats.of(context).number(widget.count!);
        return FocusAfter(
          accepts: inSet ? (_) => false : null,
          child: ChipButton(
            text: widget.label,
            name: joinSpoken(context, [widget.label, count]) ?? widget.label,
            count: count,
            isOn: isOn,
            startIcon: isOn ? MonoIcons.check : null,
            state: isOn ? words.commonOn : words.commonOff,
            reason: reason,
            moment: MonoMoment.select,
            momentVariant: isOn ? 'off' : 'on',
            onPressed: widget.enabled
                ? () {
                    if (widget.pressed == null) setState(() => _own = !isOn);
                    widget.onChanged?.call(!isOn);
                  }
                : null,
            focusNode: widget.focusNode,
            autofocus: widget.autofocus,
          ),
        );
      case _Kind.menu:
        final value = widget.value ?? '';
        final isOn = value.isNotEmpty;
        return FocusAfter(
          accepts: inSet ? (_) => false : null,
          child: ChipButton(
            text: isOn ? words.chipLabelValue(isolate(widget.label), isolate(value)) : widget.label,
            name: isOn ? words.chipLabelValue(widget.label, value) : widget.label,
            isOn: isOn,
            expanded: widget.expanded,
            endIcon: MonoIcons.chevron,
            state: spokenOpen(context, open: widget.expanded),
            reason: reason,
            onPressed: widget.onPressed,
            focusNode: widget.focusNode,
            autofocus: widget.autofocus,
          ),
        );
    }
  }
}

/// A set of chips with a name, for example the filters of a list. The chips go to more lines when the width is too small.
///
/// With a [clearLabel], the set has an action at its end that turns all its filters off.
class MonoChipGroup extends StatefulWidget {
  /// Makes a set.
  const MonoChipGroup({super.key, required this.label, this.clearLabel, this.onClear, required this.children})
    : assert(onClear == null || clearLabel != null, 'The action that clears the set has a label');

  /// The name of the set for a screen reader, for example "Filters".
  final String label;

  /// The label of the action that turns the filters off, for example "Clear filters". Null shows no action.
  final String? clearLabel;

  /// Called after a press on the action. A filter that keeps its own state goes off by itself. Set each other filter to off,
  /// and each menu chip to no value. A disabled chip keeps its state.
  final VoidCallback? onClear;

  /// The chips.
  final List<Widget> children;

  @override
  State<MonoChipGroup> createState() => _MonoChipGroupState();
}

class _MonoChipGroupState extends State<MonoChipGroup> {
  int _clears = 0;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = ChipGeometry(mono);
    // An input chip already has the space for its target above and below its look.
    final inTarget = math.max(0, mono.size.targetMin - geometry.inputHeight);
    return FocusAfter(
      child: FocusHome(
        label: widget.label,
        child: ChipSet(
          clears: _clears,
          child: ChipLines(
            gap: geometry.setGap,
            inputGap: math.max(0, geometry.setGap - inTarget),
            children: [
              ...widget.children,
              if (widget.clearLabel case final label?)
                FocusAfter(
                  accepts: (_) => false,
                  child: MonoButton(
                    variant: MonoButtonVariant.link,
                    size: MonoButtonSize.sm,
                    onPressed: () {
                      setState(() => _clears++);
                      widget.onClear?.call();
                    },
                    child: Text(label),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../l10n/text_match.dart';

/// Takes the autofill of the system for a field with options and with no text input, for example a select.
///
/// The field and a text field must be in the same [AutofillGroup]: the system starts an autofill only from a text field.
class OptionAutofill extends StatefulWidget {
  /// Tells the system the data of [child].
  const OptionAutofill({
    super.key,
    required this.hints,
    required this.text,
    this.enabled = true,
    required this.onAutofill,
    required this.child,
  });

  /// The data of the field, see [AutofillHints]. Empty: the field takes no autofill.
  final Iterable<String> hints;

  /// The name of the selected option.
  final String text;

  /// False: the field takes no autofill.
  final bool enabled;

  /// Gets the text of the system.
  final ValueChanged<String> onAutofill;

  /// The field.
  final Widget child;

  @override
  State<OptionAutofill> createState() => _OptionAutofillState();
}

class _OptionAutofillState extends State<OptionAutofill> implements AutofillClient {
  AutofillGroupState? _group;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _join();
  }

  @override
  void didUpdateWidget(OptionAutofill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hints.isEmpty != widget.hints.isEmpty) _join();
  }

  @override
  void dispose() {
    _group?.unregister(autofillId);
    super.dispose();
  }

  void _join() {
    final group = widget.hints.isEmpty ? null : AutofillGroup.maybeOf(context);
    if (group == _group) return;
    _group?.unregister(autofillId);
    _group = group?..register(this);
  }

  @override
  String get autofillId => 'OptionAutofill-$hashCode';

  @override
  TextInputConfiguration get textInputConfiguration => TextInputConfiguration(
    autofillConfiguration: widget.enabled
        ? AutofillConfiguration(
            uniqueIdentifier: autofillId,
            autofillHints: widget.hints.toList(),
            currentEditingValue: TextEditingValue(text: widget.text),
          )
        : AutofillConfiguration.disabled,
  );

  @override
  void autofill(TextEditingValue newEditingValue) => widget.onAutofill(newEditingValue.text);

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The option for a text of the autofill: the one with the same value, else the one with the same name. Give only the options
/// that the user can select.
O? optionForAutofill<O>(
  Iterable<O> options,
  String text, {
  required Object Function(O option) valueOf,
  required Iterable<String> Function(O option) namesOf,
}) {
  final asked = foldText(text.trim());
  if (asked.isEmpty) return null;
  return options.where((option) => foldText(textOfValue(valueOf(option))) == asked).firstOrNull ??
      options.where((option) => namesOf(option).any((name) => foldText(name) == asked)).firstOrNull;
}

/// The text of a value that has no name: the name of an enum value, else the value as a text.
String textOfValue(Object value) => value is Enum ? value.name : '$value';

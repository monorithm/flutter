import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../l10n/localizations.dart';

// A phone does not read each state that Semantics has: iOS does not read expanded, and no phone reads isRequired or
// validationResult. Thus the package also gives these states in words.

/// Joins the texts that a screen reader reads one after the other. A null or an empty text goes away.
String? joinSpoken(BuildContext context, Iterable<String?> texts) {
  final words = MonoLocalizations.of(context);
  final parts = texts.nonNulls.where((text) => text.isNotEmpty);
  return parts.isEmpty ? null : parts.reduce(words.commonJoin);
}

/// The name and the description of a field for a screen reader.
///
/// The name is the label with the word optional, then [parts], for example the currency, then the word for necessary. The
/// description is the word for not valid and the
/// error, else the cause of the disabled state, else the help text.
({String label, String? hint}) spokenField(
  BuildContext context, {
  required String label,
  bool optional = false,
  String? optionalLabel,
  Iterable<String?> parts = const [],
  bool isRequired = false,
  bool enabled = true,
  String? error,
  String? help,
  String? disabledReason,
}) {
  final words = MonoLocalizations.of(context);
  final name = optional ? '$label ${optionalLabel ?? words.commonOptional}' : label;
  final invalid = enabled && error != null;
  return (
    // A label from a server can be empty at the start.
    label: joinSpoken(context, [name, ...parts, if (isRequired) words.commonRequired]) ?? '',
    hint: invalid
        ? joinSpoken(context, [words.commonInvalid, error])
        : !enabled && disabledReason != null
        ? disabledReason
        : help,
  );
}

/// Open or closed in words, for the value of a control that opens a part of the screen.
String spokenOpen(BuildContext context, {required bool open}) {
  final words = MonoLocalizations.of(context);
  return open ? words.commonOpen : words.commonClosed;
}

/// [text] for a screen reader. The first place of [part] has the voice of [locale], for example the name of an option in its
/// own language.
///
/// `Semantics(localeForSubtree:)` on the name makes its own node, and the option around it then has no name.
AttributedString voiced(String text, {String? part, Locale? locale}) {
  final start = part == null || part.isEmpty || locale == null ? -1 : text.indexOf(part);
  return AttributedString(
    text,
    attributes: [
      if (start >= 0)
        LocaleStringAttribute(
          range: TextRange(start: start, end: start + part!.length),
          locale: locale!,
        ),
    ],
  );
}

/// The semantics of a button whose texts have their own language. They replace the semantics of [child].
class SpokenButton extends StatelessWidget {
  /// Describes [child].
  const SpokenButton({
    super.key,
    required this.label,
    this.value,
    this.hint,
    this.selected,
    this.expanded,
    this.focused,
    required this.onPressed,
    this.onFocus,
    this.hasParts = false,
    required this.child,
  });

  /// The name (see [voiced]).
  final AttributedString label;

  /// The value (see [voiced]).
  final AttributedString? value;

  /// The description.
  final String? hint;

  /// The state of an option.
  final bool? selected;

  /// The state of a control that opens a surface.
  final bool? expanded;

  /// The focus. Null: the button cannot have it.
  final bool? focused;

  /// The action. Null disables the button.
  final VoidCallback? onPressed;

  /// Called when an assistive technology moves the focus to the button.
  final VoidCallback? onFocus;

  /// True: [child] has other controls with their own semantics, for example a button that removes the value. Its texts have
  /// none.
  final bool hasParts;

  /// The look and the press.
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    excludeSemantics: !hasParts,
    explicitChildNodes: hasParts,
    button: true,
    enabled: onPressed != null,
    attributedLabel: label,
    attributedValue: value,
    hint: hint,
    selected: selected,
    expanded: expanded,
    focusable: focused != null,
    focused: focused,
    onTap: onPressed,
    // The same rule as the Focus widget of Flutter: iOS sends this action also for the focus of VoiceOver.
    onFocus: defaultTargetPlatform == TargetPlatform.iOS ? null : onFocus,
    child: child,
  );
}

/// The semantics of a field with a text. The text field in [child] gives the value.
class SpokenEntry extends StatelessWidget {
  /// Describes [child].
  const SpokenEntry({
    super.key,
    required this.label,
    this.hint,
    required this.enabled,
    this.isRequired = false,
    this.isInvalid = false,
    this.expanded,
    this.valueLocale,
    this.onTap,
    this.onFocus,
    required this.child,
  });

  /// The name.
  final String label;

  /// The description.
  final String? hint;

  /// False for a disabled field.
  final bool enabled;

  /// True for a necessary field.
  final bool isRequired;

  /// True for a field with an error.
  final bool isInvalid;

  /// The state of a field that opens a list.
  final bool? expanded;

  /// The language of the value. The label and the description keep the language of the page.
  final Locale? valueLocale;

  /// The action of a press.
  final VoidCallback? onTap;

  /// Moves the focus to the text.
  final VoidCallback? onFocus;

  /// The text field.
  final Widget child;

  AttributedString _inPageLanguage(BuildContext context, String text) =>
      voiced(text, part: text, locale: valueLocale == null ? null : Localizations.localeOf(context));

  @override
  Widget build(BuildContext context) => Semantics(
    // The language needs its own node: on the node of the label, it takes the label from the text field.
    container: valueLocale != null,
    localeForSubtree: valueLocale,
    child: Semantics(
      container: true,
      enabled: enabled,
      attributedLabel: _inPageLanguage(context, label),
      attributedHint: hint == null ? null : _inPageLanguage(context, hint!),
      isRequired: isRequired ? true : null,
      validationResult: isInvalid ? SemanticsValidationResult.invalid : SemanticsValidationResult.none,
      expanded: expanded,
      onTap: enabled ? onTap : null,
      onFocus: enabled ? onFocus : null,
      child: child,
    ),
  );
}

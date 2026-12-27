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
/// The name is the label, with the word for necessary. The description is the word for not valid and the error, else the
/// cause of the disabled state, else the help text.
({String label, String? hint}) spokenField(
  BuildContext context, {
  required String label,
  bool isRequired = false,
  bool enabled = true,
  String? error,
  String? help,
  String? disabledReason,
}) {
  final words = MonoLocalizations.of(context);
  final invalid = enabled && error != null;
  return (
    label: joinSpoken(context, [label, if (isRequired) words.commonRequired])!,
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

  /// The look and the press.
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    excludeSemantics: true,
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

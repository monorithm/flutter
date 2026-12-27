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

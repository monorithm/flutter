import 'package:flutter/widgets.dart';

import '../l10n/formats.dart';

/// A number with a maximum: 7, or 99+ for more than 99. It goes from left to right in each language.
///
/// The name for a screen reader has the full number: use `MonoFormats.of(context).number`.
String countText(BuildContext context, int count, {int max = 99}) {
  final formats = MonoFormats.of(context);
  return count > max ? _ltr('${formats.number(max)}+') : formats.number(count);
}

/// The plus sign stays at the right of the number, also in a layout from right to left.
String _ltr(String text) => '\u2066$text\u2069';

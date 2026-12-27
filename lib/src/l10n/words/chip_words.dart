import 'common_words.dart';

/// The words of the chip. The state of a filter is [commonOn] or [commonOff].
mixin ChipWords on CommonWords {
  /// The name of the button that removes an input chip.
  /// The same as [commonRemoveName].
  String chipRemove(String name) => commonRemoveName(name);

  /// The text of a menu chip with a value, for example "Size: Medium".
  /// English: `$label: $value`.
  String chipLabelValue(String label, String value) => '$label: $value';
}

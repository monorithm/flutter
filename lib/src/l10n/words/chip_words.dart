import 'common_words.dart';

/// The words of the chip. The state of a filter is [commonOn] or [commonOff].
mixin ChipWords on CommonWords {
  /// The name of the button that removes an input chip.
  String chipRemove(String name) => commonRemoveName(name);
}

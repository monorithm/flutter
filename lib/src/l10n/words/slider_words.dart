import 'common_words.dart';

/// The words of the slider.
mixin SliderWords on CommonWords {
  /// The start thumb of a range.
  /// English: `Minimum`.
  String get sliderMinimum => 'Minimum';

  /// The end thumb of a range.
  /// English: `Maximum`.
  String get sliderMaximum => 'Maximum';

  /// The name of a thumb of a range. The default gives "Price Minimum".
  String sliderThumb(String label, String thumb) => '$label $thumb';
}

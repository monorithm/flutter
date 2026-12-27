import 'common_words.dart';

/// The words of the slider.
mixin SliderWords on CommonWords {
  /// The start thumb of a range.
  String get sliderMinimum => 'Minimum';

  /// The end thumb of a range.
  String get sliderMaximum => 'Maximum';

  /// The name of a thumb of a range. The default gives "Price Minimum".
  String sliderThumb(String label, String thumb) => '$label $thumb';
}

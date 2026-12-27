// The look of the chart at its place in the tree: the tokens, the sizes, and the styles of its texts.
import 'package:flutter/widgets.dart';

import '../../base/text_style.dart';
import '../../l10n/direction.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// The values of the theme and of the user that the drawing needs. TextPainter does not read the text size and the other text
/// options of the user, thus this class gives them.
@immutable
class ChartLook {
  const ChartLook._({
    required this.mono,
    required this.direction,
    required this.scaler,
    required this.factor,
    required this.locale,
    required this.axis,
    required this.goal,
    required this.last,
    required this.name,
    required this.legend,
  });

  /// The look at [context].
  factory ChartLook.of(BuildContext context) {
    final mono = context.mono;
    TextStyle style(MonoTextSize size, Color color, {bool strong = false, bool tabular = false}) => shownStyleOf(
      context,
      textStyleOf(context, size, color: color, weight: strong ? mono.fontWeight.strong : null, tabular: tabular),
    );
    return ChartLook._(
      mono: mono,
      direction: Directionality.of(context),
      scaler: MediaQuery.textScalerOf(context),
      factor: textFactorOf(context),
      locale: Localizations.maybeLocaleOf(context),
      axis: style(MonoTextSize.micro, mono.color.fgMuted, tabular: true),
      goal: style(MonoTextSize.micro, mono.color.fg, tabular: true),
      last: style(MonoTextSize.micro, mono.color.fg, strong: true, tabular: true),
      name: style(MonoTextSize.caption, mono.color.fg, strong: true),
      legend: style(MonoTextSize.caption, mono.color.fg2),
    );
  }

  /// The tokens.
  final MonoTokens mono;

  /// The direction of the layout.
  final TextDirection direction;

  /// The text size of the user.
  final TextScaler scaler;

  /// The text size of the user as a factor.
  final double factor;

  /// The language.
  final Locale? locale;

  /// The labels of the axes.
  final TextStyle axis;

  /// The text of the goal.
  final TextStyle goal;

  /// The text of the last actual value.
  final TextStyle last;

  /// The name at the end of a line.
  final TextStyle name;

  /// A name in the legend.
  final TextStyle legend;

  /// The sizes of the chart.
  ChartGeometry get geometry => ChartGeometry(mono);

  /// True in a right-to-left layout.
  bool get isRtl => direction == TextDirection.rtl;

  /// The height of one line of the axes. The style already has the text spacing of the user, thus `lineHeightOf` is not
  /// necessary.
  double get axisLine => scaler.scale(axis.fontSize!) * axis.height!;

  /// The color of a series: the five colors in the order of the data, then the color of Other.
  Color series(int slot) => [
    mono.color.chartC1,
    mono.color.chartC2,
    mono.color.chartC3,
    mono.color.chartC4,
    mono.color.chartC5,
    mono.color.chartCOther,
  ][slot];

  /// The measured text [data]. Its box is as wide as its longest line. The owner disposes it.
  ///
  /// [isValue] is a number: with no letter, it reads from left to right in each layout. Thus its sign is before it.
  TextPainter text(
    String data,
    TextStyle style, {
    double maxWidth = double.infinity,
    int? maxLines,
    bool center = false,
    bool isValue = false,
  }) {
    final own = directionOf(data, isValue ? TextDirection.ltr : direction);
    // ignore-rule: the styles of the look have the options of the user
    return TextPainter(
      text: TextSpan(text: data, style: style),
      textDirection: own,
      textAlign: center
          ? TextAlign.center
          : own == direction
          ? TextAlign.start
          : TextAlign.end,
      textScaler: scaler,
      locale: locale,
      maxLines: maxLines,
      ellipsis: maxLines == null ? null : '\u2026',
      textWidthBasis: TextWidthBasis.longestLine,
    )..layout(maxWidth: maxWidth < 0 ? 0 : maxWidth);
  }

  @override
  bool operator ==(Object other) =>
      other is ChartLook &&
      other.mono == mono &&
      other.direction == direction &&
      other.scaler == scaler &&
      other.locale == locale &&
      other.axis == axis &&
      other.last == last;

  @override
  int get hashCode => Object.hash(mono, direction, scaler, locale, axis, last);
}

/// A measured text at its place.
typedef PlacedText = ({TextPainter text, Rect rect});

/// Makes the mirror image of a place for a right-to-left layout. The text of a label stays as it is.
extension type Mirror._(double? width) {
  /// The mirror of a box of [width].
  Mirror(ChartLook look, double width) : this._(look.isRtl ? width : null);

  /// The place along the axis.
  double x(double x) => width == null ? x : width! - x;

  /// The point.
  Offset point(Offset at) => Offset(x(at.dx), at.dy);

  /// The box.
  Rect rect(Rect box) =>
      width == null ? box : Rect.fromLTRB(width! - box.right, box.top, width! - box.left, box.bottom);

  /// Draws a text at its place.
  void draw(Canvas canvas, PlacedText label) => label.text.paint(canvas, rect(label.rect).topLeft);
}

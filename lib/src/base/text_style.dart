import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../l10n/scripts.dart';
import '../theme/mono_theme.dart';
import '../tokens/tokens.g.dart';

/// The text style [size] for the density and for the script of the language.
///
/// [Text] applies the text size and the other options of the user. RichText and TextPainter do not: see [shownStyleOf].
///
/// - [weight] is only `fontWeight.regular`, `strong`, or `bold`.
/// - [tabular] gives each digit the same width, for a number that changes or that is in a column.
/// - [italic] is an emphasis. In a script with no italic, the emphasis has the weight `strong` and stays upright.
/// - [locale] is the language of the text, when it is not the language of the page.
TextStyle textStyleOf(
  BuildContext context,
  MonoTextSize size, {
  Color? color,
  FontWeight? weight,
  bool tabular = false,
  bool code = false,
  bool italic = false,
  Locale? locale,
}) {
  final mono = context.mono;
  final metrics = mono.metrics(size);
  final script = scriptOf(locale ?? Localizations.maybeLocaleOf(context) ?? const Locale('en'));
  final slants = italic && script.italic;
  var strength = weight ?? mono.fontWeight.regular;
  if (italic && !script.italic && strength.value < mono.fontWeight.strong.value) strength = mono.fontWeight.strong;
  return TextStyle(
    inherit: false,
    color: color ?? mono.color.fg,
    fontFamily: code ? mono.fontFamily.code : mono.fontFamily.text,
    fontFamilyFallback: [if (script.font != mono.fontFamily.text) script.font],
    fontSize: metrics.fontSize,
    height: scaledLineHeight(metrics.lineHeight, script) / metrics.fontSize,
    letterSpacing: script.letterSpacing && !code ? metrics.letterSpacing * metrics.fontSize : 0,
    fontWeight: strength,
    fontStyle: slants ? FontStyle.italic : FontStyle.normal,
    fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
    leadingDistribution: TextLeadingDistribution.even,
    textBaseline: TextBaseline.alphabetic,
    decoration: TextDecoration.none,
    locale: locale,
  );
}

/// The style of a part of a rich text. [Text] gives the option for bold text of the user only to its own style, and not to a
/// part that has its own weight.
TextStyle partStyleOf(BuildContext context, TextStyle style) =>
    MediaQuery.boldTextOf(context) ? style.copyWith(fontWeight: FontWeight.bold) : style;

/// [style] with the line height, the letter space, and the word space that the user selected in the browser or in the system.
/// [Text] applies them. RichText and TextPainter do not.
TextStyle spacedStyleOf(BuildContext context, TextStyle style) => style.copyWith(
  height: MediaQuery.maybeLineHeightScaleFactorOverrideOf(context),
  letterSpacing: MediaQuery.maybeLetterSpacingOverrideOf(context),
  wordSpacing: MediaQuery.maybeWordSpacingOverrideOf(context),
);

/// [style] as [Text] shows it with all options of the user, for a TextPainter that measures a text for a layout.
TextStyle shownStyleOf(BuildContext context, TextStyle style) => spacedStyleOf(context, partStyleOf(context, style));

/// The height of one line of [style] with the text size and the text spacing of the user, for example to put an icon at
/// the center of the first line.
///
/// - [textScaler] is the scaler of the text, when it is not the text size of the user.
double lineHeightOf(BuildContext context, TextStyle style, {TextScaler? textScaler}) {
  final shown = spacedStyleOf(context, style);
  return (textScaler ?? MediaQuery.textScalerOf(context)).scale(shown.fontSize!) * shown.height!;
}

/// The text size of the user as a factor of the body text, for example 1.6 for 160 %.
double textFactorOf(BuildContext context) {
  final body = context.mono.fontSize.body;
  return (MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling).scale(body) / body;
}

/// The space that a text needs in addition to its measured width.
///
/// Flutter measures a text with a mark of the direction at its end too narrow when the letter spacing is negative, for example
/// a date, an amount, or the value of a chip. In a box of exactly this width, the last word goes to a second line. Thus a part
/// that measures a text and then limits its width adds this space to the limit.
const double textSlack = 1;

/// True from a text size of 160 %. Then a layout with two columns has one column.
bool isLargeText(BuildContext context) => textFactorOf(context) >= 1.6 - 0.001;

/// The scaler of a title: it follows 60 % of the change, and the title is never smaller than the body text.
TextScaler titleScalerOf(BuildContext context) => _TitleScaler(
  MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling,
  context.mono.ratio.titleGrowth,
  context.mono.fontSize.body,
);

/// The scaler of a text in a bar with a fixed place, for example the tab bar: it stops at 130 %.
TextScaler barScalerOf(BuildContext context) => (MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling).clamp(
  maxScaleFactor: context.mono.ratio.barTextMax,
);

/// The scaler of a text of [fontSize] in a fixed shape: the text stops at [maxSize] logical pixels.
TextScaler fixedScalerOf(BuildContext context, {required double fontSize, required double maxSize}) =>
    (MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling).clamp(
      maxScaleFactor: math.max(1, maxSize / fontSize),
    );

class _TitleScaler extends TextScaler {
  const _TitleScaler(this.user, this.growth, this.body);

  final TextScaler user;
  final double growth;
  final double body;

  @override
  double scale(double fontSize) => math.max(
    fontSize + (user.scale(fontSize) - fontSize) * growth,
    math.min(fontSize, body) * user.scale(body) / body,
  );

  @override
  // The method is abstract in TextScaler.
  // ignore: deprecated_member_use
  double get textScaleFactor => scale(body) / body;

  @override
  bool operator ==(Object other) =>
      other is _TitleScaler && other.user == user && other.growth == growth && other.body == body;

  @override
  int get hashCode => Object.hash(user, growth, body);
}

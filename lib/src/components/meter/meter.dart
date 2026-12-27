import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/fit_row.dart';
import '../../base/text_style.dart';
import '../../base/value_track.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// The parts that a [MonoMeter] shows.
enum MonoMeterVariant {
  /// The label, the value with its goal, and the bar.
  full,

  /// Only the bar, for a card that shows the label, the value, and the goal in its own texts. A screen reader still gets
  /// them from the meter.
  bar,
}

/// One measured value against a goal or a limit, for example the steps of today or the storage in use.
///
/// It is not a task: for an upload or an export, use a `MonoProgressBar`. For a value that the user sets, use a slider.
///
/// ```dart
/// MonoMeter(label: 'Steps today', value: 8420, max: 10000, valueText: '8,420 of 10,000 steps')
/// ```
///
/// With no goal, or with a goal that is not more than [min], it shows the label and the value with no bar. A value that is not
/// a number shows only the label, with [noValueText] when the app gives it. The variant [MonoMeterVariant.bar] then shows
/// nothing.
///
/// It takes the full width of its parent. In a [Row], put it in an [Expanded]: with no limit of the width, it is only as wide as
/// three targets.
class MonoMeter extends StatelessWidget {
  /// Makes a meter.
  const MonoMeter({
    super.key,
    required this.label,
    required this.value,
    this.min = 0,
    this.max,
    this.variant = MonoMeterVariant.full,
    this.valueText,
    this.format,
    this.noValueText,
    this.locale,
  });

  /// What the value measures, for example "Steps today".
  final String label;

  /// The measured value. It can be above the goal. A value that is not finite is no value, for example from a device that gives
  /// no data.
  final double value;

  /// The minimum. When it is not 0, a screen reader reads it too.
  final double min;

  /// The goal or the limit.
  final double? max;

  /// The parts that show.
  final MonoMeterVariant variant;

  /// The text of the value and the goal, for example "8,420 of 10,000 steps". Write its numbers with `MonoFormats.of(context)`.
  /// The default is "8,420 of 10,000", and only the value when there is no goal.
  ///
  /// When [max] is not a correct goal, for example 0, this text does not show: it can tell the user "8,420 of 0 steps".
  final String? valueText;

  /// The text of each number in the default text, for example with its unit. The default is the number format of the language.
  final String Function(double value)? format;

  /// The text at the place of the value when [value] is not a number, for example "No data".
  final String? noValueText;

  /// The locale of the numbers. The default is the locale of the app.
  final Locale? locale;

  /// Zero has no minus sign, also when it comes from a rounded number.
  static String _number(MonoFormats formats, double number) {
    final text = formats.number(number);
    return text == formats.number(-0.0) ? formats.number(0) : text;
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = MeterGeometry(mono);
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context, locale: locale);
    String text(double number) => format?.call(number) ?? _number(formats, number);

    final max = this.max;
    final measured = value.isFinite;
    final goal = measured && max != null && max.isFinite && max > min ? max : null;
    if (goal == null && variant == MonoMeterVariant.bar) return const SizedBox.shrink();

    final shown = !measured
        ? noValueText
        : valueText != null && (goal != null || max == null)
        ? valueText
        : goal == null
        ? text(value)
        : words.meterValue(text(value), text(goal));
    final bar = goal == null
        ? null
        : ValueTrack(value: ((value - min) / (goal - min)).clamp(0, 1), height: geometry.trackHeight);
    return LimitedBox(
      maxWidth: mono.size.targetMin * 3,
      child: Semantics(
        container: true,
        excludeSemantics: true,
        label: label,
        value: shown == null || goal == null || min == 0 ? shown : words.meterFrom(shown, text(min)),
        child: variant == MonoMeterVariant.bar
            ? bar
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: geometry.labelGap,
                children: [
                  FitRow(
                    gap: geometry.valueGap,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textWraps: false,
                    text: signedText(label, style: textStyleOf(context, MonoTextSize.small)),
                    end: shown == null
                        ? null
                        : DirectedText(
                            shown,
                            style: textStyleOf(context, MonoTextSize.small, color: mono.color.fgMuted, tabular: true),
                          ),
                  ),
                  ?bar,
                ],
              ),
      ),
    );
  }
}

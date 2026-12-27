// The formats of the values and of the dates of the chart.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../l10n/date_text.dart';
import '../../l10n/formats.dart';
import '../../l10n/money.dart';
import 'chart_data.dart';

/// The format of the values of a chart. The locale of the user gives the digits and the signs.
///
/// With no number of decimals, a value has two decimals more than its axis needs, and never fewer than usual for the
/// format. Thus a small value does not read as zero.
@immutable
final class MonoChartFormat {
  /// A number: 1,234.5.
  const MonoChartFormat.number({this.decimals}) : _kind = _Kind.number, currency = null, _trims = false;

  /// A percentage: 0.25 is 25%.
  const MonoChartFormat.percent({this.decimals}) : _kind = _Kind.percent, currency = null, _trims = false;

  /// An amount in the major unit of [currency], an ISO 4217 code: 1,234.50 with the symbol of the currency.
  const MonoChartFormat.money(String this.currency, {this.decimals}) : _kind = _Kind.money, _trims = false;

  /// The short form: 1.2K, 3.4M.
  const MonoChartFormat.compact() : _kind = _Kind.compact, decimals = null, currency = null, _trims = false;

  /// A number with [decimals] or less: the zeros at its end do not show.
  const MonoChartFormat._upTo(this.decimals) : _kind = _Kind.number, currency = null, _trims = true;

  final _Kind _kind;
  final bool _trims;

  /// The number of decimals.
  final int? decimals;

  /// The code of the currency.
  final String? currency;

  /// The format with sufficient decimals for the values of [scale].
  MonoChartFormat _exact(ChartScale scale) {
    if (decimals != null) return this;
    final digits = digitsOf(_kind == _Kind.percent ? scale.step * 100 : scale.step);
    return switch (_kind) {
      _Kind.number => MonoChartFormat._upTo(math.max(3, digits + 2)),
      _Kind.percent => MonoChartFormat.percent(decimals: digits + 2),
      _Kind.money => MonoChartFormat.money(
        currency!,
        decimals: digits == 0 ? null : math.max(MonoMoney.decimals(currency!), digits + 2),
      ),
      _Kind.compact => this,
    };
  }

  String _write(MonoFormats formats, double value, {bool plusSign = false}) => switch (_kind) {
    _Kind.number => formats.number(
      value,
      minDecimals: _trims ? null : decimals,
      maxDecimals: decimals,
      plusSign: plusSign,
    ),
    _Kind.percent => formats.percent(value, decimals: decimals, plusSign: plusSign),
    _Kind.money => formats.money(value, currency!, decimals: decimals, plusSign: plusSign),
    _Kind.compact => formats.compact(value, plusSign: plusSign),
  };

  @override
  bool operator ==(Object other) =>
      other is MonoChartFormat &&
      other._kind == _kind &&
      other.decimals == decimals &&
      other.currency == currency &&
      other._trims == _trims;

  @override
  int get hashCode => Object.hash(_kind, decimals, currency, _trims);
}

enum _Kind { number, percent, money, compact }

/// Writes the values of one chart.
class ValueTexts {
  /// Makes the formats for the axis [scale].
  ValueTexts(this.formats, this.scale, MonoChartFormat? format, this.axisFormat)
    : _format = (format ?? const MonoChartFormat.number())._exact(scale);

  /// The formats of the locale.
  final MonoFormats formats;

  /// The value axis.
  final ChartScale scale;

  /// The format of the app for the labels of the axis.
  final MonoChartFormat? axisFormat;

  final MonoChartFormat _format;

  /// A value.
  String value(double value) => _format._write(formats, value);

  /// The difference of two values, with its sign.
  String change(double value) => _format._write(formats, value, plusSign: true);

  /// The label of the value axis. The unit is in the title of the axis: a label has no currency and no unit. It shows the
  /// decimals that the step needs. From one million, it has the short form.
  String axis(double value) {
    if (axisFormat case final format?) return format._write(formats, value);
    if (_format._kind == _Kind.percent) return formats.percent(value, decimals: digitsOf(scale.step * 100));
    final top = math.max(scale.min.abs(), scale.max.abs());
    // The short form has one decimal. A smaller step needs all the digits: 1,000,010, not 1M.
    if (top >= 1e6 && scale.step * 10 >= _group(top)) return formats.compact(value);
    final digits = digitsOf(scale.step);
    return formats.number(value, minDecimals: digits, maxDecimals: digits);
  }

  static double _group(double top) {
    var group = 1e6;
    while (group * 1000 <= top && group < 1e12) {
      group *= 1000;
    }
    return group;
  }
}

/// A category with its texts.
typedef PlotCategory = ({
  /// The name for a point and for the table.
  String name,

  /// The label of the axis.
  String axis,
});

/// The texts of [categories]: the long form for the names, and the short form for the axis.
List<PlotCategory> plotCategories(MonoChartCategories categories, MonoFormats formats) {
  switch (categories) {
    case ChartNames(:final names):
      return [for (final name in names) (name: name, axis: name)];
    case ChartDates(:final dates, :final format, :final axisFormat):
      final (long, short) = _dateForms(dates, formats);
      return [for (final date in dates) (name: (format ?? long)(date), axis: (axisFormat ?? short)(date))];
  }
}

/// The default forms of the dates, from the time between two categories.
(String Function(DateTime), String Function(DateTime)) _dateForms(List<DateTime> dates, MonoFormats formats) {
  final times = [for (final date in dates) date.microsecondsSinceEpoch]..sort();
  var gap = dates.length < 2 ? Duration.microsecondsPerDay : times.last - times.first;
  for (var i = 1; i < times.length; i++) {
    gap = math.min(gap, times[i] - times[i - 1]);
  }
  if (gap >= 360 * Duration.microsecondsPerDay) {
    String year(DateTime date) => formats.digits(date.year);
    return (year, year);
  }
  if (gap >= 28 * Duration.microsecondsPerDay) {
    final months = DateText.of(formats.locale).symbols.STANDALONESHORTMONTHS;
    return (formats.monthYear, (date) => months[date.month - 1]);
  }
  // 23 hours: the shortest day of a time zone with summer time.
  if (gap >= 23 * Duration.microsecondsPerHour) {
    return ((date) => formats.date(date, style: MonoDateStyle.long), formats.dayMonth);
  }
  return ((date) => formats.dateTime(date, style: MonoDateStyle.long), formats.time);
}

/// A value of a chart with no axis.
String writeValue(MonoFormats formats, MonoChartFormat format, double value) => format._write(formats, value);

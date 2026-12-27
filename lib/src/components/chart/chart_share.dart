import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/fit_row.dart';
import '../../base/group_name.dart';
import '../../base/text_style.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'chart_data.dart';
import 'chart_format.dart';
import 'chart_look.dart';
import 'chart_marks.dart';
import 'chart_table.dart';
import 'chart_text.dart';

/// One part of a [MonoChartShare].
@immutable
class MonoChartPart {
  /// Makes a part.
  const MonoChartPart({required this.label, required this.value});

  /// The name. Each part of a [MonoChartShare] has a different name.
  final String label;

  /// The value. A value below zero is zero.
  final double value;
}

/// The parts of one total: one bar, and a list with the name, the value, and the percentage of each part.
///
/// It has no frame and no title: the app puts it in a card.
///
/// ```dart
/// MonoChartShare(
///   label: 'Storage by file type',
///   unit: 'GB',
///   parts: [
///     MonoChartPart(label: 'Videos', value: 96.5),
///     MonoChartPart(label: 'Photos', value: 48.2),
///   ],
/// )
/// ```
class MonoChartShare extends StatelessWidget {
  /// Shows [parts]. Give the largest part first.
  const MonoChartShare({
    super.key,
    required this.label,
    required this.parts,
    this.unit,
    this.format = const MonoChartFormat.number(),
    this.messages,
  });

  /// The name of the group for a screen reader, for example "Sales by category".
  final String label;

  /// The parts. The first five have a color. The sixth and later parts go into Other. A part with the name of Other goes
  /// into Other too, for example "Other (5)" with this text in [messages].
  final List<MonoChartPart> parts;

  /// The unit after a value, for example "GB".
  final String? unit;

  /// The format of the values.
  final MonoChartFormat format;

  /// The texts of the app. Only the name of Other and the value with its unit have an effect.
  final MonoChartMessages? messages;

  /// The parts of the bar: five with a color or less, then Other with the sum of the remaining parts.
  static List<({String label, double value, int slot})> _shown(List<MonoChartPart> parts, String other) {
    final shown = <({String label, double value, int slot})>[];
    final rest = <double>[];
    for (final part in parts) {
      final value = math.max(clean(part.value) ?? 0, 0.0);
      if (part.label == other || shown.length == maxSeries) {
        rest.add(value);
      } else {
        shown.add((label: part.label, value: value, slot: shown.length));
      }
    }
    return [...shown, if (rest.isNotEmpty) (label: other, value: sumOf(rest), slot: maxSeries)];
  }

  bool _isCorrect() {
    final names = <String>{};
    for (final part in parts) {
      assert(names.add(part.label), 'Two parts of the chart "$label" have the name "${part.label}".');
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    assert(_isCorrect(), 'The check tells the cause.');
    final mono = context.mono;
    final geometry = ChartGeometry(mono);
    final look = ChartLook.of(context);
    final texts = ChartTexts(MonoLocalizations.of(context), messages);
    final formats = MonoFormats.of(context);
    final shown = _shown(parts, texts.other);
    final total = sumOf(shown.map((part) => part.value));
    final name = textStyleOf(context, MonoTextSize.small);
    final value = textStyleOf(context, MonoTextSize.small, color: mono.color.fgStrong, tabular: true);
    final percent = textStyleOf(context, MonoTextSize.caption, color: mono.color.fgMuted, tabular: true);
    String percentOf(double value) {
      final part = total > 0 ? value / total : 0.0;
      // A part that is not zero never shows as 0 %.
      return part > 0 && part < 0.005 ? '<${formats.percent(0.01)}' : formats.percent(part);
    }

    return ListName(
      label,
      builder: (context, listName) => Semantics(
        container: true,
        explicitChildNodes: true,
        label: listName,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: geometry.shareListGap,
          children: [
            SizedBox(
              height: geometry.shareHeight,
              child: CustomPaint(
                painter: ShareBarPainter(
                  parts: [
                    for (final part in shown)
                      if (part.value > 0) (value: part.value / total, color: look.series(part.slot)),
                  ],
                  empty: mono.color.selected,
                  gap: geometry.shareGap,
                  radius: mono.radius.xs,
                  direction: look.direction,
                ),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              spacing: geometry.shareRowGap,
              children: [
                for (final part in shown)
                  MergeSemantics(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: geometry.shareRowHeight),
                      child: Center(
                        heightFactor: 1,
                        // A long value goes below the name, with the percentage.
                        child: FitRow(
                          gap: geometry.shareKeyGap,
                          endAlignment: AlignmentDirectional.centerEnd,
                          text: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: geometry.shareKeyGap,
                            children: [
                              CustomPaint(
                                size: Size.square(geometry.legendKeySize),
                                painter: _KeyPainter(look, part.slot),
                              ),
                              Flexible(child: DirectedText(part.label, style: name)),
                            ],
                          ),
                          end: Wrap(
                            spacing: geometry.shareKeyGap,
                            alignment: WrapAlignment.end,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              ValueText(texts.value(writeValue(formats, format, part.value), unit), style: value),
                              ConstrainedBox(
                                constraints: BoxConstraints(minWidth: geometry.sharePercentWidth),
                                child: ValueText(percentOf(part.value), style: percent),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _KeyPainter extends CustomPainter {
  const _KeyPainter(this.look, this.slot);

  final ChartLook look;
  final int slot;

  @override
  void paint(Canvas canvas, Size size) => drawMarker(canvas, look, size.center(Offset.zero), size.shortestSide, slot);

  @override
  bool shouldRepaint(_KeyPainter oldDelegate) => oldDelegate.look != look || oldDelegate.slot != slot;
}

/// The bar of a [MonoChartShare].
class ShareBarPainter extends CustomPainter {
  /// Draws [parts].
  const ShareBarPainter({
    required this.parts,
    required this.empty,
    required this.gap,
    required this.radius,
    required this.direction,
  });

  /// The parts: their part of the total, and their color.
  final List<({double value, Color color})> parts;

  /// The color of the bar with no value.
  final Color empty;

  /// The space between two parts.
  final double gap;

  /// The radius of the corners.
  final double radius;

  /// The direction of the layout.
  final TextDirection direction;

  /// The width of each part in a bar of [size]. A very small part has the width of the height of the bar.
  List<double> widthsIn(Size size) {
    var free = size.width - gap * (parts.length - 1), rest = 1.0;
    final widths = List<double?>.filled(parts.length, null);
    for (var changes = true; changes;) {
      changes = false;
      for (final (i, part) in parts.indexed) {
        if (widths[i] != null || part.value / rest * free >= size.height) continue;
        widths[i] = size.height;
        free -= size.height;
        rest -= part.value;
        changes = true;
      }
    }
    return [for (final (i, part) in parts.indexed) widths[i] ?? part.value / rest * free];
  }

  @override
  void paint(Canvas canvas, Size size) {
    void box(double start, double width, Color color) {
      final left = direction == TextDirection.ltr ? start : size.width - start - width;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(left, 0, width, size.height), Radius.circular(radius)),
        Paint()..color = color,
      );
    }

    if (parts.isEmpty) return box(0, size.width, empty);
    var start = 0.0;
    for (final (i, width) in widthsIn(size).indexed) {
      box(start, width, parts[i].color);
      start += width + gap;
    }
  }

  @override
  bool shouldRepaint(ShareBarPainter oldDelegate) => true;
}

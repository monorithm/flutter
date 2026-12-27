import 'dart:math' as math;

/// The width of each cell. [shares] are the parts of the full width [width], and [gap] is between two cells of a row. The
/// cells of a row that is not full become wider by the same distance.
List<double> rowWidths(List<double> shares, double width, double gap) {
  final widths = <double>[];
  var start = 0;
  var used = 0.0;
  void endRow() {
    final count = widths.length - start;
    if (count == 0) return;
    // A small part of a pixel keeps the row on one line.
    final free = math.max(0, width - used - gap * (count - 1)) / count - 0.01;
    for (var i = start; i < widths.length; i++) {
      widths[i] += free;
    }
    start = widths.length;
    used = 0;
  }

  for (final share in shares) {
    final own = (width + gap) * share - gap;
    if (widths.length > start && used + own + gap * (widths.length - start) > width + 0.5) endRow();
    widths.add(own);
    used += own;
  }
  endRow();
  return widths;
}

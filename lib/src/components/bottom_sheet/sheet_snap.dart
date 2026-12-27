import 'dart:math' as math;

// The math of a sheet: the snap points, the release, the close line, and the rubber band.
// A place is the height of the sheet in view, from the bottom edge of the screen: 0 is closed. A velocity is in logical
// pixels per second, positive up.
// The design has no token for these numbers. They come from the clauses of the contract.

/// A place where a sheet stops.
enum MonoSheetSnap {
  /// The header and one row, only for a persistent sheet.
  peek,

  /// Half of the screen. A sheet opens here.
  half,

  /// The screen less the top safe area and a gap, or the height of a shorter content.
  full,
}

/// A snap point with its place.
typedef SheetPoint = ({MonoSheetSnap snap, double x});

/// The time that a release looks ahead.
const double sheetProjection = 0.4995;

/// A release that is faster is a fling.
const double sheetFling = 500;

/// The part of the distance from Half to the bottom edge that is above the close line.
const double sheetCloseLine = 0.25;

/// The part of the finger distance that the sheet moves past its limit.
const double sheetBand = 1 / 3;

/// The height of one row. A content that is higher than Half by less than this gives no second snap point.
const double sheetRow = 44;

/// The snap points of a sheet from low to high.
///
/// [screen] is the height of the screen, and [top] is the largest height of the sheet. [content] is the height of the sheet
/// with all its content and with no keyboard. [least] is the height of the header, one row, and the footer: they show at each
/// snap point, also above the [keyboard]. [persistent] adds [MonoSheetSnap.peek]. [single] gives one point at the height of the
/// content, for a menu or a dialog.
///
/// The keyboard does not change the number of the points. Above a high keyboard, two points can have the same place.
List<SheetPoint> sheetPoints({
  required double screen,
  required double top,
  required double content,
  required double half,
  double least = 0,
  double peek = 0,
  double keyboard = 0,
  bool persistent = false,
  bool single = false,
}) {
  final limit = math.max(0.0, top);
  final full = math.min(limit, content + keyboard);
  final low = math.max(peek, least);
  final middle = math.min(limit, math.max(screen * half, least));
  // Two points with less than one row between them are one point.
  if (single || content < middle + sheetRow || limit < middle + 1) return [(snap: MonoSheetSnap.half, x: full)];
  double above(double place) => math.min(full, math.max(place, least + keyboard));
  return [
    if (persistent && low < middle - 1) (snap: MonoSheetSnap.peek, x: above(low)),
    (snap: MonoSheetSnap.half, x: above(middle)),
    (snap: MonoSheetSnap.full, x: full),
  ];
}

/// Below this place, a release closes the sheet. [lowest] is the place of the lowest snap point.
double closeLineOf(double lowest) => lowest * (1 - sheetCloseLine);

/// The place of the sheet for the place [raw] of the finger. Past [upper], and below [lower] for a sheet that does not
/// close, the sheet moves one third of the distance.
double bandOf(double raw, {required double upper, double? lower}) {
  if (raw > upper) return upper + (raw - upper) * sheetBand;
  if (lower != null && raw < lower) return math.max(0, lower - (lower - raw) * sheetBand);
  return math.max(0, raw);
}

/// The place of the finger for a sheet at the place [x]: the opposite of [bandOf].
double rawOf(double x, {required double upper, double? lower}) {
  if (x > upper) return upper + (x - upper) / sheetBand;
  if (lower != null && x < lower) return lower - (lower - x) / sheetBand;
  return x;
}

/// The place that a release at [x] with [velocity] goes to. 0 closes the sheet.
double releaseTarget({
  required double x,
  required double velocity,
  required List<SheetPoint> points,
  required bool closable,
}) {
  final projected = x + velocity * sheetProjection;
  final places = [for (final point in points) point.x];
  var target = places.reduce((a, b) => (b - projected).abs() < (a - projected).abs() ? b : a);
  if (closable && projected < closeLineOf(places.first)) target = 0;
  if (velocity.abs() > sheetFling) {
    final stops = [if (closable) 0.0, ...places];
    // Less than half a pixel is at the point.
    if (velocity > 0) {
      target = math.max(target, stops.where((stop) => stop > x + 0.5).firstOrNull ?? target);
    } else {
      target = math.min(target, stops.where((stop) => stop < x - 0.5).lastOrNull ?? target);
    }
  }
  return target;
}

/// The next point above or below [x], or null.
SheetPoint? nextPoint(List<SheetPoint> points, double x, {required bool up}) =>
    up ? points.where((point) => point.x > x + 0.5).firstOrNull : points.where((point) => point.x < x - 0.5).lastOrNull;

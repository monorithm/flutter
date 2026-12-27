import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The zoom of a photo or of a page: the scale, and the distance of its center from the center of the stage. The stage is the
/// box that shows it.
@immutable
class Zoom {
  /// Makes a zoom.
  const Zoom({this.scale = 1, this.move = Offset.zero});

  /// The complete photo in the center.
  static const Zoom rest = Zoom();

  /// The largest scale.
  static const double max = 4;

  /// The scale after a double tap.
  static const double tap = 2;

  /// One step of an action or of a key.
  static const double _step = 1.5;

  /// Below this scale, the photo looks complete.
  static const double _near = 1.05;

  /// The scale, from 1 to [max].
  final double scale;

  /// The distance from the center of the stage.
  final Offset move;

  /// The size of a photo of the size [photo] that shows complete in [stage].
  static Size fit(Size photo, Size stage) =>
      photo.isEmpty || stage.isEmpty ? stage : applyBoxFit(BoxFit.contain, photo, stage).destination;

  /// The value of a finger past a limit moves the photo by a third of the distance.
  static double band(double value, double min, double max) {
    final limit = value.clamp(min, max);
    return limit + (value - limit) / 3;
  }

  /// The value of a finger from the value that [band] gives.
  static double unband(double value, double min, double max) {
    final limit = value.clamp(min, max);
    return limit + (value - limit) * 3;
  }

  /// This zoom with [change] on each side of its movement. The limit is the largest distance at which the photo has no gap to
  /// the edge of the stage.
  Zoom _moved(Size fitted, Size stage, double Function(double value, double min, double max) change) {
    final x = math.max(0.0, (fitted.width * scale - stage.width) / 2);
    final y = math.max(0.0, (fitted.height * scale - stage.height) / 2);
    return Zoom(scale: scale, move: Offset(change(move.dx, -x, x), change(move.dy, -y, y)));
  }

  /// This zoom in its limits: from 1 to 4 times, and the photo stays in view. [fitted] is the size of the complete photo.
  ///
  /// A scale past a limit goes back at [point], the point between the fingers. It is a distance from the center of the stage.
  Zoom settled(Size fitted, Size stage, {Offset point = Offset.zero}) =>
      at(point, scale.clamp(1.0, max))._moved(fitted, stage, (value, min, max) => value.clamp(min, max));

  /// This zoom of the fingers as it shows: past a limit, the photo follows them by a third. The part of the photo at [point],
  /// the point between the fingers, stays below them.
  Zoom stretched(Size fitted, Size stage, {Offset point = Offset.zero}) =>
      at(point, band(scale, 1, max))._moved(fitted, stage, band);

  /// The zoom of fingers that take the photo as it shows. It is the opposite of [stretched].
  Zoom unstretched(Size fitted, Size stage, {Offset point = Offset.zero}) =>
      _moved(fitted, stage, unband).at(point, unband(scale, 1, max));

  /// A new [scale] at a [point] of the stage, from its center. The part of the photo at this point does not move.
  Zoom at(Offset point, double scale) =>
      scale == this.scale ? this : Zoom(scale: scale, move: point - (point - move) * (scale / this.scale));

  /// True when the photo looks complete. The zoom then goes back to [rest], else a swipe moves the photo by some pixels and
  /// does not show the next one.
  bool get isNearRest => scale < _near;

  /// The next larger scale.
  Zoom get larger => at(Offset.zero, math.min(max, scale * _step));

  /// The next smaller scale. A scale near 1 becomes 1, thus the user can always get the complete photo.
  Zoom get smaller => at(Offset.zero, scale / _step < _near ? 1 : scale / _step);

  /// The zoom between [a] and [b].
  static Zoom lerp(Zoom a, Zoom b, double t) =>
      Zoom(scale: a.scale + (b.scale - a.scale) * t, move: a.move + (b.move - a.move) * t);

  @override
  bool operator ==(Object other) => other is Zoom && other.scale == scale && other.move == move;

  @override
  int get hashCode => Object.hash(scale, move);

  @override
  String toString() => 'Zoom($scale, $move)';
}

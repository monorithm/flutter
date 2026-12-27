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

  /// The largest distance at which the photo has no gap to the edge of the stage.
  static Offset _room(double scale, Size fitted, Size stage) => Offset(
    math.max(0, (fitted.width * scale - stage.width) / 2),
    math.max(0, (fitted.height * scale - stage.height) / 2),
  );

  /// This zoom in its limits: from 1 to 4 times, and the photo stays in view. [fitted] is the size of the complete photo.
  Zoom settled(Size fitted, Size stage) {
    final limit = scale.clamp(1.0, max);
    final room = _room(limit, fitted, stage);
    return Zoom(scale: limit, move: Offset(move.dx.clamp(-room.dx, room.dx), move.dy.clamp(-room.dy, room.dy)));
  }

  /// This zoom while a finger moves the photo past a limit.
  Zoom stretched(Size fitted, Size stage) {
    final room = _room(scale.clamp(1, max), fitted, stage);
    return Zoom(
      scale: band(scale, 1, max),
      move: Offset(band(move.dx, -room.dx, room.dx), band(move.dy, -room.dy, room.dy)),
    );
  }

  /// A new [scale] at a [point] of the stage, from its center. The part of the photo at this point does not move.
  Zoom at(Offset point, double scale) => Zoom(scale: scale, move: point - (point - move) * (scale / this.scale));

  /// The next larger scale.
  Zoom get larger => at(Offset.zero, math.min(max, scale * _step));

  /// The next smaller scale. A scale near 1 becomes 1, thus the user can always get the complete photo.
  Zoom get smaller => at(Offset.zero, scale / _step < 1.05 ? 1 : scale / _step);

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

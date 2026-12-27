import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/physics.dart';

/// One motion of a sheet to a place.
class SheetMotion {
  SheetMotion._(this.to, this.contact, this.end, this._x, this._velocity);

  /// A motion with a spring, that starts with [velocity] in logical pixels per second.
  factory SheetMotion.spring(
    SpringDescription spring, {
    required double from,
    required double to,
    double velocity = 0,
  }) {
    final simulation = SpringSimulation(spring, from, to, velocity);
    double distance(double time) => (simulation.x(time) - to).abs();
    // A sheet that starts at its place goes away from it first, thus the contact is when it comes back.
    var isAway = distance(0) > _contact || velocity.abs() < 1;
    var contact = -1.0, end = 0.0;
    for (var step = 0; step <= _steps; step++) {
      final time = step * _step;
      final now = distance(time);
      if (now > _contact) isAway = true;
      if (contact < 0 && isAway && now <= _contact) contact = time;
      if (now > _rest) end = time + _step;
      // Later, the distance only becomes smaller.
      if (contact >= 0 && now < _rest / 10 && simulation.dx(time).abs() < 1) break;
    }
    contact = math.max(0, contact);
    return SheetMotion._(to, contact, math.max(contact, end), simulation.x, simulation.dx);
  }

  /// A motion with a fixed time, for the entrance and the exit.
  factory SheetMotion.curve(Curve curve, Duration duration, {required double from, required double to}) {
    final time = duration.inMicroseconds / Duration.microsecondsPerSecond;
    double x(double now) => from + (to - from) * curve.transform((now / time).clamp(0, 1));
    return SheetMotion._(to, time, time, x, (now) => (x(now + _step) - x(now)) / _step);
  }

  /// The distance to the place at which the sheet has contact with it.
  static const double _contact = 1;

  /// The distance to the place at which the sheet stops.
  static const double _rest = 0.5;

  /// The step of the search for the contact, in seconds.
  static const double _step = 0.0005;
  static const int _steps = 8000;

  /// The place at the end.
  final double to;

  /// The time of the contact with the place, in seconds.
  final double contact;

  /// The time of the end, in seconds.
  final double end;

  final double Function(double time) _x;
  final double Function(double time) _velocity;

  /// The place at a time in seconds.
  double x(double time) => time >= end ? to : _x(time);

  /// The velocity at a time in seconds.
  double velocity(double time) => time >= end ? 0 : _velocity(time);
}

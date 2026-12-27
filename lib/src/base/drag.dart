import 'package:flutter/gestures.dart';

// The rules of a drag:
// - It starts after 8 px of a finger, or 4 px of a mouse, and only when the movement is larger on its own axis.
// - The velocity comes from the last 40 ms, with 4 samples or more. After a stop of 40 ms it is 0.
// - An own recognizer needs DeviceGestureSettings(touchSlop: 8). A GestureDetector takes the value of the platform.

/// The distance that starts a drag of the design.
const DeviceGestureSettings dragSettings = DeviceGestureSettings(touchSlop: 8);

/// The velocity of a release by the rule of the design, in logical pixels per second.
class ReleaseVelocityTracker extends VelocityTracker {
  /// Makes the tracker of one pointer.
  ReleaseVelocityTracker.withKind(super.kind) : super.withKind();

  static const Duration _window = Duration(milliseconds: 40);
  static const Duration _longest = Duration(milliseconds: 100);
  static const int _samples = 4;
  static const double _limit = 8000;
  static const VelocityEstimate _still = VelocityEstimate(
    pixelsPerSecond: Offset.zero,
    confidence: 1,
    duration: Duration.zero,
    offset: Offset.zero,
  );

  final List<(Duration, Offset)> _places = [];
  final Stopwatch _since = Stopwatch();

  @override
  void addPosition(Duration time, Offset position) {
    super.addPosition(time, position);
    _since
      ..reset()
      ..start();
    _places.add((time, position));
    if (_places.length > 40) _places.removeRange(0, 20);
  }

  @override
  VelocityEstimate? getVelocityEstimate() {
    if (_places.length < 2 || _since.elapsed > _window) return _still;
    final last = _places.last;
    final used = <(Duration, Offset)>[];
    for (final place in _places.reversed) {
      final age = last.$1 - place.$1;
      if (age > _longest || (age > _window && used.length >= _samples)) break;
      used.add(place);
    }
    final time = (last.$1 - used.last.$1).inMicroseconds / Duration.microsecondsPerSecond;
    if (used.length < 2 || time <= 0) return _still;
    final travel = last.$2 - used.last.$2;
    var velocity = travel / time;
    if (velocity.distance > _limit) velocity = velocity / velocity.distance * _limit;
    return VelocityEstimate(pixelsPerSecond: velocity, confidence: 1, duration: last.$1 - used.last.$1, offset: travel);
  }
}

/// A horizontal drag that starts only when the movement is larger to the side than up or down. Thus a scroll of the page
/// wins for a movement that is mostly vertical.
class SidewaysDragRecognizer extends HorizontalDragGestureRecognizer {
  /// Makes the recognizer with the distance and the velocity of the design.
  SidewaysDragRecognizer({super.debugOwner}) {
    gestureSettings = dragSettings;
    velocityTrackerBuilder = (event) => ReleaseVelocityTracker.withKind(event.kind);
  }

  Offset _start = Offset.zero;
  Offset _now = Offset.zero;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _start = _now = event.position;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) _now = event.position;
    super.handleEvent(event);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(PointerDeviceKind pointerDeviceKind, double? deviceTouchSlop) {
    final moved = _now - _start;
    return moved.dx.abs() > moved.dy.abs() &&
        super.hasSufficientGlobalDistanceToAccept(pointerDeviceKind, deviceTouchSlop);
  }
}

/// A vertical drag with the distance and the velocity of the design.
class UpDownDragRecognizer extends VerticalDragGestureRecognizer {
  /// Makes the recognizer.
  UpDownDragRecognizer({super.debugOwner}) {
    gestureSettings = dragSettings;
    velocityTrackerBuilder = (event) => ReleaseVelocityTracker.withKind(event.kind);
  }
}

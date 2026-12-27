import 'package:flutter/gestures.dart';

import '../../base/drag.dart';

/// The fingers on the photo of the viewer.
typedef Hands = ({int count, Offset center, double distance});

/// One or two fingers on the photo of the viewer: a swipe, a movement of a photo with zoom, or a pinch.
///
/// - One finger starts after the slop. With no zoom, only a sideways movement starts it.
/// - A second finger starts at once. A later one does nothing.
/// - Each finger that comes or goes starts a new part of the gesture, thus the photo does not jump.
class PhotoGestureRecognizer extends OneSequenceGestureRecognizer {
  /// Makes the recognizer.
  PhotoGestureRecognizer({super.debugOwner});

  /// Tells if the photo has a zoom. One finger then moves it in each direction.
  bool Function() hasZoom = () => false;

  /// The movement in logical pixels that starts a gesture of one finger.
  double slop = OneFingerDrag.slop;

  /// The gesture starts, or a finger came or went.
  void Function(Hands hands)? onHold;

  /// The fingers moved.
  void Function(Hands hands)? onMove;

  /// The last finger went away. The velocity is that of one finger, else it is zero.
  void Function(Velocity velocity)? onRelease;

  final Map<int, Offset> _fingers = {};
  VelocityTracker? _velocity;
  Offset _start = Offset.zero;
  bool _holds = false;

  Hands get _hands {
    final [first, ...rest] = _fingers.values.toList();
    if (rest.isEmpty) return (count: 1, center: first, distance: 0);
    return (count: 2, center: (first + rest.first) / 2, distance: (first - rest.first).distance);
  }

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      _fingers.length < 2 && event.buttons == kPrimaryButton && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _fingers[event.pointer] = event.localPosition;
    if (_fingers.length == 1) {
      _start = event.localPosition;
      _velocity = ReleaseVelocityTracker.withKind(event.kind)..addPosition(event.timeStamp, event.localPosition);
    } else {
      _velocity = null;
      _hold();
    }
  }

  void _hold() {
    _holds = true;
    resolve(GestureDisposition.accepted);
    onHold?.call(_hands);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (!_fingers.containsKey(event.pointer)) return;
    if (event is PointerMoveEvent) {
      _fingers[event.pointer] = event.localPosition;
      _velocity?.addPosition(event.timeStamp, event.localPosition);
      if (_holds) return onMove?.call(_hands);
      final moved = event.localPosition - _start;
      if (moved.distance < slop) return;
      // The photo does not jump at the end of the slop.
      if (hasZoom() || moved.dx.abs() > moved.dy.abs()) {
        _hold();
      } else {
        _end(event.pointer);
      }
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      if (event is PointerCancelEvent) _velocity = null;
      _end(event.pointer);
    }
  }

  void _end(int pointer) {
    if (_fingers.remove(pointer) == null) return;
    if (_holds && _fingers.isNotEmpty) {
      _velocity = null;
      onHold?.call(_hands);
    } else if (_holds) {
      _holds = false;
      onRelease?.call(_velocity?.getVelocity() ?? Velocity.zero);
    } else {
      resolvePointer(pointer, GestureDisposition.rejected);
    }
    stopTrackingPointer(pointer);
  }

  @override
  void rejectGesture(int pointer) {
    super.rejectGesture(pointer);
    _end(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  String get debugDescription => 'photo of the viewer';
}

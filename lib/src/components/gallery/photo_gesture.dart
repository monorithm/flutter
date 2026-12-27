import 'package:flutter/gestures.dart';

import '../../base/drag.dart';

/// The fingers on the photo of the viewer.
typedef Hands = ({int count, Offset center, double distance});

/// One or two fingers on the photo of the viewer: a swipe, a movement of a photo with zoom, or a pinch.
///
/// - One finger starts after the slop. With no zoom, only a sideways movement starts it.
/// - A second finger starts at once, also when the first one moved up or down before. A later one does nothing.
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

  /// The user released the last finger. The velocity is that of one finger, else it is zero.
  void Function(Velocity velocity)? onRelease;

  /// The system took the last finger away, for example for its own gesture.
  void Function()? onCancel;

  final Map<int, Offset> _fingers = {};
  VelocityTracker? _velocity;
  Offset _start = Offset.zero;
  bool _holds = false;

  /// The first finger moved up or down. It starts no swipe, but a second finger can come.
  bool _isUpDown = false;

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
      _isUpDown = false;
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
      if (_isUpDown || moved.distance < slop) return;
      if (hasZoom() || moved.dx.abs() > moved.dy.abs()) {
        // The photo does not jump at the end of the slop.
        _hold();
      } else {
        _isUpDown = true;
      }
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _end(event.pointer, isCancelled: event is PointerCancelEvent);
    }
  }

  void _end(int pointer, {bool isCancelled = false}) {
    if (_fingers.remove(pointer) == null) return;
    if (_holds && _fingers.isNotEmpty) {
      _velocity = null;
      onHold?.call(_hands);
    } else if (_holds) {
      _holds = false;
      isCancelled ? onCancel?.call() : onRelease?.call(_velocity?.getVelocity() ?? Velocity.zero);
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

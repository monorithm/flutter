import 'dart:math' as math;

import 'package:flutter/gestures.dart';

// The rules of a drag:
// - It starts after 8 px of a finger or a pen, and after 4 px of a mouse. A sheet waits for 8 px of a mouse too.
// - It locks to the axis of the larger movement. A movement on the other axis ends the drag before it starts, thus a scroll
//   of the page wins.
// - It has one finger. A second finger changes nothing. In a list that scrolls, also add a LaterFingersRecognizer.
// - The movement starts at the slop: the start of the drag is the place where the pointer is after the slop.
// - The velocity comes from a curve through the last 40 ms, with 4 samples or more. After a stop of 40 ms it is 0.
// - A scroll with two fingers on a trackpad is not a drag.
//
// The recognizers of the SDK do not do this: they wait for the slop of the platform (18 px on an iPhone, 1 px for a mouse),
// they start with no slop when no other recognizer is there, and they give a slow release the velocity 0.

/// The velocity of a release by the rule of the design, in logical pixels per second.
///
/// A curve goes through the samples of the last 40 ms, with 4 samples or more, but not past 100 ms. The velocity is its slope
/// at the newest sample.
class ReleaseVelocityTracker extends VelocityTracker {
  /// Makes the tracker of one pointer.
  ReleaseVelocityTracker.withKind(super.kind) : super.withKind();

  static const Duration _window = Duration(milliseconds: 40); // ignore-rule: a value of the tracker
  static const Duration _longest = Duration(milliseconds: 100); // ignore-rule: a value of the tracker
  static const Duration _pause = Duration(milliseconds: 40); // ignore-rule: a value of the tracker
  static const int _samples = 4;

  /// The largest velocity on each axis.
  static const double limit = 8000;

  static const VelocityEstimate _still = VelocityEstimate(
    pixelsPerSecond: Offset.zero,
    confidence: 1,
    duration: Duration.zero,
    offset: Offset.zero,
  );

  final List<(Duration, Offset)> _places = [];
  // The clock of the binding also operates in a test.
  final Stopwatch _since = GestureBinding.instance.samplingClock.stopwatch();

  @override
  void addPosition(Duration time, Offset position) {
    _since
      ..reset()
      ..start();
    if (_places.isNotEmpty && time < _places.last.$1) _places.clear();
    _places.add((time, position));
    while (_places.length > _samples && time - _places.first.$1 > _longest) {
      _places.removeAt(0);
    }
  }

  @override
  VelocityEstimate? getVelocityEstimate() {
    if (_places.length < 2 || _since.elapsed >= _pause) return _still;
    final (now, place) = _places.last;
    var used = [
      for (final sample in _places)
        if (now - sample.$1 <= _window) sample,
    ];
    if (used.length < _samples) {
      used = [
        for (final sample in _places.skip(math.max(0, _places.length - _samples)))
          if (now - sample.$1 <= _longest) sample,
      ];
    }
    final time = now - used.first.$1;
    if (used.length < 2 || time <= Duration.zero) return _still;
    final seconds = [for (final sample in used) (sample.$1 - now).inMicroseconds / Duration.microsecondsPerSecond];
    double slope(double Function(Offset place) read) =>
        _slope(seconds, [for (final sample in used) read(sample.$2)]).clamp(-limit, limit);
    return VelocityEstimate(
      pixelsPerSecond: Offset(slope((place) => place.dx), slope((place) => place.dy)),
      confidence: 1,
      duration: time,
      offset: place - used.first.$2,
    );
  }

  /// The slope at the time 0 of a curve through the places, or of a line for two places.
  static double _slope(List<double> times, List<double> places) {
    if (times.length > 2) {
      final fit = LeastSquaresSolver(times, places, List.filled(times.length, 1)).solve(2);
      final slope = fit?.coefficients[1];
      if (slope != null && slope.isFinite) return slope;
    }
    final time = times.last - times.first;
    return time <= 0 ? 0 : (places.last - places.first) / time;
  }
}

/// The rules of a drag on one axis, see the top of this file.
mixin OneFingerDrag on OneSequenceGestureRecognizer {
  /// The distance that starts a drag of a mouse.
  double get mouseSlop;

  /// The distance that starts a drag of a finger or a pen.
  static const double slop = 8;

  /// True when the movement is on the axis of this drag. The same movement on the two axes is a vertical one.
  bool _isOwnAxis(Offset moved);

  int? _pointer;
  Offset _start = Offset.zero;
  Offset _moved = Offset.zero;
  bool _started = false;
  bool _otherAxis = false;
  bool _cancelled = false;

  /// True while a pointer is down on the control. A later finger does nothing.
  bool get isBusy => _pointer != null;

  /// True in `onEnd` when the system took the pointer away, thus the user did not release it. The control goes back to its
  /// place from before the drag.
  bool get isCancelled => _cancelled;

  bool _isPastSlop(PointerDeviceKind kind) =>
      math.max(_moved.dx.abs(), _moved.dy.abs()) >= (kind == PointerDeviceKind.mouse ? mouseSlop : slop);

  @override
  bool isPointerAllowed(PointerEvent event) => _pointer == null && super.isPointerAllowed(event as PointerDownEvent);

  @override
  bool isPointerPanZoomAllowed(PointerPanZoomStartEvent event) => false;

  @override
  void handleNonAllowedPointer(PointerDownEvent event) {
    // The default also rejects the first finger.
    if (_pointer == null) super.handleNonAllowedPointer(event);
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _pointer = event.pointer;
    _start = event.position;
    _moved = Offset.zero;
    _started = _otherAxis = _cancelled = false;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent && !_started && !_otherAxis) {
      _moved = event.position - _start;
      if (_isPastSlop(event.kind) && !_isOwnAxis(_moved)) {
        _otherAxis = true;
        resolvePointer(event.pointer, GestureDisposition.rejected);
        // The arena took the pointer away.
        if (_pointer == null) return;
      }
    }
    if (event is PointerCancelEvent) _cancelled = true;
    super.handleEvent(event);
  }

  /// Tells the recognizer of the SDK if the drag starts.
  bool hasSufficientGlobalDistanceToAccept(PointerDeviceKind pointerDeviceKind, double? deviceTouchSlop) =>
      _started = !_otherAxis && _isPastSlop(pointerDeviceKind) && _isOwnAxis(_moved);

  @override
  void didStopTrackingLastPointer(int pointer) {
    super.didStopTrackingLastPointer(pointer);
    _pointer = null;
  }
}

void _useRules(DragGestureRecognizer drag) => drag
  ..velocityTrackerBuilder = ((event) => ReleaseVelocityTracker.withKind(event.kind))
  // With no other recognizer, the SDK starts the drag at once. The slop is always necessary, else a press is a drag.
  ..onlyAcceptDragOnThreshold = true
  // The velocity of a slow release also counts.
  ..minFlingDistance = 0
  ..minFlingVelocity = 0
  ..maxFlingVelocity = ReleaseVelocityTracker.limit;

/// A horizontal drag with the rules of the design. A scroll of the page wins for a movement that is mostly vertical.
class SidewaysDragRecognizer extends HorizontalDragGestureRecognizer with OneFingerDrag {
  /// Makes the recognizer.
  SidewaysDragRecognizer({super.debugOwner, this.mouseSlop = 4}) {
    _useRules(this);
  }

  @override
  final double mouseSlop;

  @override
  bool _isOwnAxis(Offset moved) => moved.dx.abs() > moved.dy.abs();
}

/// A vertical drag with the rules of the design, for a sheet. A movement that is mostly horizontal does not start it.
class UpDownDragRecognizer extends VerticalDragGestureRecognizer with OneFingerDrag {
  /// Makes the recognizer.
  UpDownDragRecognizer({super.debugOwner, this.mouseSlop = 8}) {
    _useRules(this);
  }

  @override
  final double mouseSlop;

  @override
  bool _isOwnAxis(Offset moved) => moved.dy.abs() >= moved.dx.abs();
}

/// Takes each finger after the first one on a control that the user drags. Without it, a list around the control wins the
/// second finger, and then it also takes the first one.
///
/// Put it before the drag in the map of the gestures. After it, it also takes the first finger.
class LaterFingersRecognizer extends EagerGestureRecognizer {
  /// [isBusy] tells if a finger is down on the control, for example `() => drag.isBusy`.
  LaterFingersRecognizer(this.isBusy);

  /// Tells if a finger is down on the control.
  final bool Function() isBusy;

  @override
  bool isPointerAllowed(PointerDownEvent event) => isBusy() && super.isPointerAllowed(event);
}

import 'package:flutter/gestures.dart';

/// Two fingers on the pages, or a pinch on a trackpad.
///
/// - One finger scrolls the pages, thus this recognizer only looks at it. It takes the two fingers when the second one comes,
///   also when the first one already scrolls.
/// - A third finger does nothing: this recognizer takes it, thus it does not scroll the pages and does not press a control.
class DocumentPinchRecognizer extends OneSequenceGestureRecognizer {
  /// Makes the recognizer.
  DocumentPinchRecognizer({super.debugOwner});

  /// The change of the scale that starts a pinch on a trackpad.
  static const double _slop = 0.02;

  /// A pinch starts at the center of the two fingers.
  void Function(Offset center)? onStart;

  /// The fingers moved. The scale is 1 at the start.
  void Function(Offset center, double scale)? onMove;

  /// One finger went away. The center is the last one.
  void Function(Offset center)? onStop;

  final Map<int, Offset> _fingers = {};
  Offset _center = Offset.zero;
  double _distance = 1;
  ({int pointer, Offset start})? _pad;
  bool _pinches = false;

  Offset get _middle => (_fingers.values.first + _fingers.values.last) / 2;
  double get _between => (_fingers.values.first - _fingers.values.last).distance;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      event.kind != PointerDeviceKind.mouse && event.buttons == kPrimaryButton && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    if (_pinches) return resolvePointer(event.pointer, GestureDisposition.accepted);
    _fingers[event.pointer] = event.localPosition;
    if (_fingers.length < 2) return;
    _distance = _between < 1 ? 1 : _between;
    _start(_middle);
  }

  @override
  void addAllowedPointerPanZoom(PointerPanZoomStartEvent event) {
    super.addAllowedPointerPanZoom(event);
    startTrackingPointer(event.pointer, event.transform);
    _pad = (pointer: event.pointer, start: event.localPosition);
  }

  void _start(Offset center) {
    _pinches = true;
    _center = center;
    resolve(GestureDisposition.accepted);
    onStart?.call(center);
  }

  void _move(Offset center, double scale) {
    _center = center;
    onMove?.call(center, scale);
  }

  @override
  void handleEvent(PointerEvent event) {
    switch (event) {
      case PointerMoveEvent() when _fingers.containsKey(event.pointer):
        _fingers[event.pointer] = event.localPosition;
        if (_pinches) _move(_middle, _between / _distance);
      case PointerPanZoomUpdateEvent(:final scale, :final localPan):
        final center = _pad!.start + localPan;
        if (!_pinches && (scale - 1).abs() > _slop) _start(center);
        if (_pinches) _move(center, scale);
      case PointerUpEvent() || PointerCancelEvent() || PointerPanZoomEndEvent():
        _end(event.pointer);
    }
  }

  void _end(int pointer) {
    final isPad = pointer == _pad?.pointer;
    if (isPad) _pad = null;
    final isPart = _fingers.remove(pointer) != null || isPad;
    if (_pinches && isPart) {
      _pinches = false;
      onStop?.call(_center);
    }
    // A finger with no pinch leaves the press to the control below it.
    resolvePointer(pointer, GestureDisposition.rejected);
    stopTrackingPointer(pointer);
  }

  // The first finger can belong to the scroll. This recognizer still looks at it.
  @override
  void rejectGesture(int pointer) {}

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  String get debugDescription => 'pinch of the pages';
}

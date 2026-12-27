import 'dart:async';

import 'package:flutter/gestures.dart';

/// The time that a finger holds a tile before the drag. A finger that moves before this time scrolls the page.
const Duration _hold = Duration(milliseconds: 250); // ignore-rule: a time of the input, not a motion

/// The drag of a tile: at once with a mouse after the slop, and after a hold with a finger.
class TileDragRecognizer extends OneSequenceGestureRecognizer {
  /// Makes the recognizer.
  TileDragRecognizer({super.debugOwner});

  /// The movement in logical pixels that starts a drag with a mouse. A finger that moves by it before the hold does not drag.
  double slop = 8;

  /// The drag starts at a global position. False: the tile cannot move now, for example because a different finger has a tile.
  bool Function(Offset position)? onStart;

  /// The pointer moved.
  void Function(Offset position)? onMove;

  /// The pointer went up. [canceled]: the system took the pointer.
  void Function({required bool canceled})? onEnd;

  int? _pointer;
  Offset _start = Offset.zero;
  Offset _last = Offset.zero;
  bool _isFinger = false;
  bool _drags = false;
  Timer? _timer;

  /// True while a pointer is down on the tile.
  bool get isBusy => _pointer != null;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      _pointer == null && event.buttons == kPrimaryButton && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _pointer = event.pointer;
    _start = _last = event.position;
    _isFinger = event.kind != PointerDeviceKind.mouse && event.kind != PointerDeviceKind.trackpad;
    if (_isFinger) _timer = Timer(_hold, _begin);
  }

  void _begin() {
    _timer?.cancel();
    // A finger starts at the place of the hold, and a mouse at the place after the slop. Thus the tile does not jump.
    if (!(onStart?.call(_last) ?? false)) return _finish(canceled: true);
    _drags = true;
    resolve(GestureDisposition.accepted);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _pointer) return;
    if (event is PointerMoveEvent) {
      _last = event.position;
      if (_drags) return onMove?.call(event.position);
      if ((_last - _start).distance < slop) return;
      _isFinger ? _finish(canceled: true) : _begin();
    } else if (event is PointerUpEvent) {
      _finish(canceled: false);
    } else if (event is PointerCancelEvent) {
      _finish(canceled: true);
    }
  }

  void _finish({required bool canceled}) {
    final pointer = _pointer;
    if (pointer == null) return;
    _timer?.cancel();
    _pointer = null;
    if (_drags) {
      _drags = false;
      onEnd?.call(canceled: canceled);
    } else {
      resolve(GestureDisposition.rejected);
    }
    stopTrackingPointer(pointer);
  }

  @override
  void rejectGesture(int pointer) {
    super.rejectGesture(pointer);
    if (pointer == _pointer) _finish(canceled: true);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  String get debugDescription => 'tile of a file';
}

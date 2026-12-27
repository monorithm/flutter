import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../base/drag.dart';
import '../../feedback/feedback.g.dart';
import '../../tokens/tokens.g.dart';
import 'sheet_motion.dart';
import 'sheet_snap.dart';

/// The part of the sheet where a drag starts.
enum SheetGrab {
  /// The handle and the header: a drag always moves the sheet.
  header,

  /// The content: a drag moves the sheet or scrolls the content.
  content,

  /// A text field in the content: a drag only scrolls the content.
  field,
}

/// The content of a sheet that scrolls.
abstract interface class SheetContent {
  /// The distance that the content scrolled.
  double get scrolled;

  /// Scrolls by [distance], positive to the end of the content. The result is the distance that the content used.
  double scrollBy(double distance);

  /// The sheet became a side sheet or a bottom sheet.
  void sideChanged();

  /// The finger goes away with [velocity] in logical pixels per second, positive to the end of the content.
  void letGo(double velocity);
}

/// The owner of a sheet: a route, or a persistent sheet.
abstract interface class SheetOwner {
  /// True when a drag down closes the sheet.
  bool get closable;

  /// True when nothing must move.
  bool get reducedMotion;

  /// The times, the curves, and the springs.
  MonoTokens get mono;

  /// Emits a moment of the sheet.
  void emit(MonoMoment moment, {String? variant});

  /// A drag, a key, a field, or a new height of the content selected a different snap point.
  void snapChanged(MonoSheetSnap snap);

  /// Asks the app before a release closes the sheet. False: the sheet goes back to its snap point.
  bool askToClose();

  /// The exit after a release is at its end.
  void closed();
}

/// Calls [work] now, or after the frame during a build and a layout: then no listener can build, and no route can change.
void outsideBuild(VoidCallback work) {
  final scheduler = SchedulerBinding.instance;
  if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
    scheduler.addPostFrameCallback((_) => work());
  } else {
    work();
  }
}

/// The place of a sheet and all that moves it: the drag, the springs, the entrance, and the exit.
///
/// [x] is the extent of the sheet in view: its height above the bottom edge, or the width of a side sheet.
class SheetEngine extends ChangeNotifier {
  /// Makes the engine of one sheet.
  SheetEngine({
    required TickerProvider vsync,
    required this.owner,
    MonoSheetSnap initialSnap = MonoSheetSnap.half,
    this._enters = true,
  }) : _snap = initialSnap,
       _told = initialSnap {
    _ticker = vsync.createTicker(_tick);
  }

  /// The owner.
  final SheetOwner owner;

  /// The content that a drag scrolls, or null.
  SheetContent? content;

  late final Ticker _ticker;
  bool _enters;
  List<SheetPoint> _points = const [];
  bool _side = false;
  MonoSheetSnap _snap;

  /// The last snap point that the app knows.
  MonoSheetSnap _told;
  double _x = 0;
  double _opacity = 1;
  SheetMotion? _motion;
  void Function()? _onContact;
  void Function()? _onEnd;
  bool _fades = false;
  double _time = 0;
  SheetGesture? _gesture;
  bool _isEntering = false;
  bool _closing = false;
  bool _left = false;

  /// The extent of the sheet in view.
  double get x => _x;

  /// The opacity of the sheet. It is less than 1 only at the entrance and at the exit with reduced motion.
  double get opacity => _opacity;

  /// The snap points from low to high. Empty before the first layout.
  List<SheetPoint> get points => _points;

  /// The selected snap point.
  MonoSheetSnap get snap => _points.isEmpty ? _snap : _point.snap;

  SheetPoint get _point => _points.where((point) => point.snap == _snap).firstOrNull ?? _points.first;

  /// True for a short content: the sheet has one snap point, and its size does not change.
  ValueListenable<bool> get hasOnePoint => _hasOnePoint;
  final ValueNotifier<bool> _hasOnePoint = ValueNotifier(false);

  /// The place of the selected snap point.
  double get rest => _points.isEmpty ? 0 : _point.x;

  /// True at the highest snap point: here the content scrolls.
  bool get isFull => _points.isNotEmpty && _point.x >= _points.last.x - 0.5;

  /// True for a side sheet: it has no drag, and its content scrolls by itself.
  bool get isSide => _side;

  /// True while a finger moves the sheet or the content, or while the sheet moves.
  bool get isBusy => _motion != null || isDragged;

  /// True after a release that closes the sheet, until its exit ends or a touch stops it.
  bool get isClosing => _closing;

  /// True while the sheet goes out: after a release that closes it, and after its route goes away.
  bool get isLeaving => _closing || _left;

  /// The part of the scrim that shows, from 0 to 1. It follows the sheet up to its lowest snap point. A side sheet has none.
  double get scrim {
    if (_side || _points.isEmpty) return 0;
    final low = _points.first.x;
    return (low <= 0 ? 1.0 : (_x / low).clamp(0.0, 1.0)) * _opacity;
  }

  bool get _canDrag => !_side && !_left && _points.isNotEmpty;

  /// The place of a finger that holds the sheet at its place now.
  double get _raw => rawOf(_x, upper: _points.last.x, lower: owner.closable ? null : _points.first.x);

  /// Gives the snap points from the layout. A sheet at rest stays at its snap point, for example while the keyboard opens.
  void layOut(List<SheetPoint> points, {required bool side}) {
    final before = rest;
    final turned = side != _side && _points.isNotEmpty;
    final isChanged = !listEquals(points, _points);
    _points = points;
    if (side != _side) {
      _side = side;
      content?.sideChanged();
    }
    if (_left) return;
    _whenThere(() => _hasOnePoint.value = !_side && _points.length == 1);
    // For example, the content became short at Full.
    if (snap != _told) _whenThere(_tellSnap);
    if (_enters) {
      _enters = false;
      return _enter();
    }
    if (turned) {
      _dropGesture();
      _finish();
      _set(rest);
      return;
    }
    if (_fades) {
      _x = rest;
    } else if (!isDragged) {
      final motion = _motion;
      if (motion == null) {
        if (_gesture == null || (_x - before).abs() < 0.5) _set(rest);
      } else if (!_closing && motion.to != rest && (motion.to - before).abs() < 0.5) {
        // The place of the snap point changed: the same motion goes to the new place.
        final velocity = motion.velocity(_time);
        final contact = _onContact, end = _onEnd;
        _run(SheetMotion.spring(owner.mono.spring.sheet, from: _x, to: rest, velocity: velocity), contact, end);
      }
    }
    // The finger continues from the place where the sheet is now.
    if (isChanged) _gesture?._raw = _raw;
    if (_fades) _tell();
  }

  void _enter() {
    final mono = owner.mono;
    if (owner.reducedMotion) {
      _x = rest;
      _opacity = 0;
      _fades = true;
      _run(SheetMotion.curve(mono.easing.easeOut, mono.timing.reducedIn, from: 0, to: 1));
    } else {
      _x = 0;
      _run(SheetMotion.curve(mono.easing.easeOut, mono.duration.sheet, from: 0, to: rest));
      _isEntering = true;
    }
  }

  /// Moves the sheet out of view, because its route goes away. The result is the time of the exit.
  Duration leave() {
    _dropGesture();
    if (_left) return Duration.zero;
    _left = true;
    final mono = owner.mono;
    if (_closing && _motion != null) {
      final left = math.max(0.0, _motion!.end - _time);
      _onEnd = null;
      return Duration(microseconds: (left * Duration.microsecondsPerSecond).ceil());
    }
    if (_x <= 0 || _opacity <= 0 || _points.isEmpty) return Duration.zero;
    if (owner.reducedMotion) {
      _fades = true;
      _run(SheetMotion.curve(mono.easing.easeIn, mono.timing.reducedOut, from: _opacity, to: 0));
      return mono.timing.reducedOut;
    }
    _run(SheetMotion.curve(mono.easing.easeIn, mono.duration.base, from: _x, to: 0));
    return mono.duration.base;
  }

  /// Selects a snap point and moves the sheet to it, with the moment snap at the contact.
  void goTo(MonoSheetSnap snap) {
    if (_left) return;
    final target = _points.where((point) => point.snap == snap).firstOrNull;
    if (target == null) {
      if (_points.isEmpty) _snap = snap;
      return;
    }
    final velocity = _velocity;
    _closing = false;
    _dropGesture();
    _select(snap);
    if (!_side) _spring(target, velocity);
  }

  /// Selects the snap point of a controlled sheet. The app wins against a finger that drags the sheet.
  void follow(MonoSheetSnap snap) {
    if (snap == _snap) return;
    _snap = _told = snap;
    if (_side || !_points.any((point) => point.snap == snap)) return;
    final velocity = _velocity;
    _dropGesture();
    _spring(_point, velocity);
  }

  /// Moves the sheet one snap point up or down. The result is false when there is no such point.
  bool step({required bool up}) {
    final next = nextPoint(_points, rest, up: up);
    if (next == null || _side) return false;
    goTo(next.snap);
    return true;
  }

  /// Changes the sheet between Half and Full.
  void toggle() => goTo(snap == MonoSheetSnap.full ? MonoSheetSnap.half : MonoSheetSnap.full);

  /// Moves the sheet up to the first snap point that is [height] high or higher, else to the highest one.
  void showHeight(double height) {
    if (_side || _left || _points.isEmpty || height <= rest + 0.5) return;
    final next = _points.where((point) => point.x >= height - 0.5).firstOrNull ?? _points.last;
    if (next.x > rest) return goTo(next.snap);
    // Above the keyboard, Half can be as high as Full. When the keyboard closes, the sheet stays at Full.
    if (!isDragged) _select(next.snap);
  }

  /// A wheel or two fingers on a trackpad: below Full, a scroll to the end of the content moves the sheet up. The result is
  /// false when the content scrolls.
  bool wheel(double delta) {
    if (_side || _points.isEmpty || isFull) return false;
    if (delta > 0 && !isBusy) goTo(_points.last.snap);
    return true;
  }

  /// The system back gesture is in progress: the sheet goes down a little.
  void peel(double progress) {
    if (_left || _side || _closing || _points.isEmpty || owner.reducedMotion) return;
    _dropGesture();
    _finish();
    _set(rest - _points.first.x * sheetCloseLine * progress);
  }

  /// The system back gesture stopped.
  void unpeel() {
    if (!_left && !_side && !_closing && _points.isNotEmpty) _spring(_point, 0, tells: false);
  }

  // The gesture.

  /// True while a finger moves the sheet or the content.
  bool get isDragged => _gesture?._isDrag ?? false;

  /// A pointer goes down on the sheet. It stops a motion. The result is null when the pointer has no effect, for example a
  /// second finger.
  ///
  /// The later functions get the result. When the app moved the sheet, or when a new finger is there, the old gesture has no
  /// effect.
  SheetGesture? pointerDown(Offset place, SheetGrab grab) {
    if (!_canDrag || _gesture != null) return null;
    // An exit that only fades continues until the drag starts.
    final isCaught = _motion != null && !_fades, isEntering = _isEntering;
    if (isCaught) {
      _stop();
      _closing = false;
    }
    final snap = _point.snap;
    return _gesture = SheetGesture._(place, grab, snap: snap, raw: _raw, isCaught: isCaught, isEntering: isEntering);
  }

  /// The movement is past the slop.
  void dragStart(SheetGesture gesture, Offset place) {
    if (gesture != _gesture) return;
    gesture._isDrag = true;
    if (_fades) {
      _finish();
      _closing = false;
    }
    final travel = gesture._place.dy - place.dy;
    // The movement starts at the slop, thus the sheet does not jump.
    gesture._travel = travel.sign * OneFingerDrag.slop;
    _consume(gesture, travel - gesture._travel, travel, starts: true);
    gesture._travel = travel;
  }

  /// The pointer moves.
  void dragUpdate(SheetGesture gesture, Offset place) {
    if (gesture != _gesture || !gesture._isDrag) return;
    final travel = gesture._place.dy - place.dy;
    final distance = travel - gesture._travel;
    gesture._travel = travel;
    _consume(gesture, distance, distance);
  }

  /// The release with [velocity] in logical pixels per second, positive up.
  void dragEnd(SheetGesture gesture, double velocity) {
    if (gesture != _gesture) return;
    _gesture = null;
    if (gesture._moved && gesture._movedLast) {
      if (gesture._scrolled) content?.letGo(0);
      return _release(gesture, velocity);
    }
    if (gesture._moved) {
      // The sheet went to Full, then the content scrolled.
      _select(_points.last.snap);
      _spring(_points.last, 0);
    } else {
      _continue(gesture);
    }
    if (gesture._scrolled) content?.letGo(velocity);
  }

  /// The pointer went up before a drag, or a different control took it.
  void pointerUp(SheetGesture gesture) {
    if (gesture != _gesture) return;
    _gesture = null;
    _continue(gesture);
  }

  /// A press with no drag stopped a motion. The entrance continues: the press can be the second one on the control that opened
  /// the sheet. A different motion ends as after a drag.
  void _continue(SheetGesture gesture) {
    if (gesture._isEntering) {
      _spring(_point, 0, tells: false);
    } else if (gesture._isCaught) {
      _release(gesture, 0);
    }
  }

  /// The system took the pointer away: the sheet goes back to its snap point from the start of the drag, with no moment.
  void dragCancel(SheetGesture gesture) {
    if (gesture != _gesture) return;
    _dropGesture();
    if (!gesture._moved && !gesture._isCaught) return;
    _select(gesture._snap);
    _spring(_point, 0, tells: false);
  }

  /// Ends the gesture. From here, the movement of its finger has no effect.
  void _dropGesture() {
    final scrolled = _gesture?._scrolled ?? false;
    _gesture = null;
    // Until the end of a scroll, the content takes no press.
    if (scrolled) _whenThere(() => content?.letGo(0));
  }

  void _consume(SheetGesture gesture, double distance, double direction, {bool starts = false}) {
    if (gesture._grab == SheetGrab.header) return _move(gesture, distance, starts: starts);
    final full = _points.last.x;
    final atFull = gesture._raw >= full - 0.5;
    if (gesture._grab == SheetGrab.field) {
      if (atFull) _scroll(gesture, distance);
    } else if (direction < 0) {
      // Down: first the content goes to its top, then the sheet moves.
      final atTop = (content?.scrolled ?? 0) <= 0;
      final used = atFull ? _scroll(gesture, distance) : 0.0;
      _move(gesture, distance - used, starts: starts && (!atFull || atTop));
    } else if (direction > 0) {
      // Up: first the sheet goes to Full, then the content scrolls.
      final up = atFull ? 0.0 : math.min(full - gesture._raw, distance);
      _move(gesture, up, starts: starts && !atFull);
      if (distance - up > 0) _scroll(gesture, distance - up);
    }
  }

  double _scroll(SheetGesture gesture, double distance) {
    final used = distance == 0 ? 0.0 : content?.scrollBy(distance) ?? 0;
    if (used != 0) {
      gesture._scrolled = true;
      gesture._movedLast = false;
    }
    return used;
  }

  void _move(SheetGesture gesture, double distance, {bool starts = false}) {
    if (distance == 0 && (!starts || gesture._moved)) return;
    final closable = owner.closable;
    final low = _points.first.x;
    gesture._raw += distance;
    _x = bandOf(gesture._raw, upper: _points.last.x, lower: closable ? null : low);
    if (!gesture._moved) {
      gesture._moved = true;
      owner.emit(MonoMoment.dragStart);
    }
    final isArmed = closable && _x < closeLineOf(low);
    if (isArmed != gesture._isArmed) {
      gesture._isArmed = isArmed;
      owner.emit(MonoMoment.threshold, variant: isArmed ? 'on' : 'off');
    }
    gesture._movedLast = true;
    notifyListeners();
  }

  void _release(SheetGesture gesture, double velocity) {
    final closable = owner.closable;
    final low = _points.first.x, full = _points.last.x;
    final target = releaseTarget(x: _x, velocity: velocity, points: _points, closable: closable);
    // Past the limit, the sheet moves with one third of the velocity of the finger.
    final isPast = gesture._raw > full || (!closable && gesture._raw < low);
    final start = isPast ? velocity * sheetBand : velocity;
    if (closable && target == 0) {
      if (!owner.askToClose()) return _spring(_point, start);
      _closing = true;
      owner.emit(MonoMoment.close);
      void end() {
        if (!_left) owner.closed();
      }

      if (owner.reducedMotion) {
        _fades = true;
        final mono = owner.mono;
        _run(SheetMotion.curve(mono.easing.easeIn, mono.timing.reducedOut, from: _opacity, to: 0), null, end);
      } else {
        _run(SheetMotion.spring(owner.mono.spring.sheet, from: _x, to: 0, velocity: start), null, end);
      }
      return;
    }
    final there = _points.where((point) => point.x == target);
    // Above the keyboard, two snap points can have the same place. The sheet keeps its name, else it takes the higher one.
    final point = there.where((point) => point.snap == snap).firstOrNull ?? there.lastOrNull ?? _points.first;
    _select(point.snap);
    _spring(point, start);
  }

  void _select(MonoSheetSnap snap) {
    if (snap == this.snap) return;
    _snap = snap;
    _tellSnap();
  }

  void _tellSnap() {
    if (snap == _told) return;
    _told = snap;
    owner.snapChanged(snap);
  }

  // The motion.

  /// The velocity of the motion now.
  double get _velocity => _fades ? 0 : _motion?.velocity(_time) ?? 0;

  void _spring(SheetPoint point, double velocity, {bool tells = true}) {
    void contact() => owner.emit(MonoMoment.snap);
    if (_fades) _finish();
    if (owner.reducedMotion) {
      _stop();
      _set(point.x);
      if (tells) _whenThere(contact);
      return;
    }
    _run(
      SheetMotion.spring(owner.mono.spring.sheet, from: _x, to: point.x, velocity: velocity),
      tells ? contact : null,
    );
  }

  void _run(SheetMotion motion, [void Function()? onContact, void Function()? onEnd]) {
    _ticker.stop();
    _isEntering = false;
    _motion = motion;
    _onContact = onContact;
    _onEnd = onEnd;
    _time = 0;
    _ticker.start();
    _tell();
  }

  void _tick(Duration elapsed) {
    final motion = _motion;
    if (motion == null) return;
    _time = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    final value = motion.x(_time);
    if (_fades) {
      _opacity = value.clamp(0, 1);
    } else {
      _x = math.max(0, value);
    }
    final onContact = _time >= motion.contact ? _onContact : null;
    if (onContact != null) _onContact = null;
    final isEnd = _time >= motion.end;
    final onEnd = _onEnd;
    if (isEnd) _stop();
    notifyListeners();
    onContact?.call();
    if (isEnd) onEnd?.call();
  }

  void _stop() {
    _ticker.stop();
    _isEntering = false;
    _motion = null;
    _onContact = _onEnd = null;
    _fades = false;
  }

  /// Ends a motion at once.
  void _finish() {
    if (_fades) _opacity = 1;
    _stop();
  }

  void _set(double x) {
    if (_x == x && _opacity == 1) return;
    _x = x;
    _tell();
  }

  /// During the layout, the sheet already reads the new place, and a listener that builds must wait.
  void _tell() => _whenThere(notifyListeners);

  bool _isDisposed = false;

  /// Calls [work] now, or after the build and the layout if the sheet is still there.
  void _whenThere(VoidCallback work) => outsideBuild(() {
    if (!_isDisposed) work();
  });

  @override
  void dispose() {
    _isDisposed = true;
    _gesture = null;
    content = null;
    _ticker.dispose();
    _hasOnePoint.dispose();
    super.dispose();
  }
}

/// The movement of one finger on a sheet.
final class SheetGesture {
  SheetGesture._(
    this._place,
    this._grab, {
    required this._snap,
    required this._raw,
    required this._isCaught,
    required this._isEntering,
  });

  /// The place of the pointer at the start.
  final Offset _place;
  final SheetGrab _grab;

  /// The snap point at the start.
  final MonoSheetSnap _snap;

  /// The touch stopped a motion.
  final bool _isCaught;

  /// The touch stopped the entrance.
  final bool _isEntering;

  /// The place of the sheet with no rubber band.
  double _raw;

  /// The movement of the pointer up to now, positive up.
  double _travel = 0;

  /// The movement is past the slop.
  bool _isDrag = false;

  /// The sheet moved.
  bool _moved = false;

  /// The last movement was of the sheet, not of the content.
  bool _movedLast = false;

  /// The content scrolled.
  bool _scrolled = false;

  /// The sheet is below the close line.
  bool _isArmed = false;
}

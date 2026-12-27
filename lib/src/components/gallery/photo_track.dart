import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../../base/drag.dart';
import '../../base/motion.dart';
import '../../base/zoom.dart';
import '../../theme/mono_theme.dart';

/// The photos in one row. One photo fills the frame, and a swipe moves the row by one photo.
class PhotoTrack extends StatefulWidget {
  /// Shows the photo at [index].
  const PhotoTrack({
    super.key,
    required this.index,
    required this.count,
    required this.loadsNear,
    this.takesFingers = true,
    required this.onSwipe,
    required this.itemBuilder,
  });

  /// The photo of the app.
  final int index;

  /// The number of photos.
  final int count;

  /// True also makes the photo before and the photo after, thus they load.
  final bool loadsNear;

  /// False: the parent takes the fingers, and moves the row with [PhotoTrackState].
  final bool takesFingers;

  /// The user swiped to a different photo. If the app keeps the old photo, the row goes back to it.
  final ValueChanged<int> onSwipe;

  /// Builds the photo at an index.
  final IndexedWidgetBuilder itemBuilder;

  @override
  State<PhotoTrack> createState() => PhotoTrackState();
}

/// Moves the row.
class PhotoTrackState extends State<PhotoTrack> with SingleTickerProviderStateMixin {
  /// A release with this velocity in logical pixels per second goes to the next photo, also after a short movement.
  static const double _flick = 300;

  /// The distance of a wheel for one photo, and the time with no event after which the next photo can come.
  static const double _wheel = 40;
  static const Duration _quiet = Duration(milliseconds: 160); // ignore-rule: a time of the input, not a motion

  /// The place in the row, in photos.
  late final AnimationController _place = AnimationController.unbounded(
    vsync: this,
    value: widget.index.toDouble(),
    animationBehavior: AnimationBehavior.preserve,
  );

  /// The place of the finger, with no resistance at the ends. Null: no finger holds the row.
  double? _held;
  double _width = 0;
  SidewaysDragRecognizer? _drag;
  double _turned = 0;
  Timer? _turns;

  double get _way => Directionality.of(context) == TextDirection.rtl ? -1 : 1;

  /// True while a finger holds the row.
  bool get isHeld => _held != null;

  @override
  void didUpdateWidget(PhotoTrack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_held case final held?) {
      if (oldWidget.index == widget.index && oldWidget.count == widget.count) return;
      if (widget.count < 2) {
        // The row takes no finger now, thus no release comes.
        _held = null;
        _goBack(moves: false);
      } else {
        // The finger keeps its distance from the photo of the app.
        _held = held + widget.index - oldWidget.index;
        moveBy(0);
      }
      return;
    }
    if (oldWidget.index == widget.index && _place.value <= widget.count - 1) return;
    // One photo further: the row moves. A photo that is further away shows at once, because the row would show each photo
    // between the two. The photo that the app removed does not show again.
    final isNear = (oldWidget.index - widget.index).abs() == 1 && _place.value <= widget.count - 1;
    _goBack(moves: isNear);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_place.isAnimating && reducedMotionOf(context)) _place.value = widget.index.toDouble();
  }

  @override
  void dispose() {
    _turns?.cancel();
    _place.dispose();
    super.dispose();
  }

  /// Moves the row to the photo of the app.
  void _goBack({bool moves = true, double velocity = 0}) {
    final to = widget.index.toDouble();
    if (!moves || reducedMotionOf(context)) {
      _place.value = to;
    } else {
      springTo(_place, to, context.mono.spring.sheet, velocity: velocity, precision: 0.0005);
    }
  }

  /// The places of the photo before and of the photo after. One swipe moves one photo.
  (double, double) get _ends =>
      (math.max(0, widget.index - 1).toDouble(), math.min(widget.count - 1, widget.index + 1).toDouble());

  /// A finger takes the row, also a row that goes back from its end.
  void hold() {
    _place.stop();
    final (first, last) = _ends;
    setState(() => _held = Zoom.unband(_place.value, first, last));
  }

  /// The finger moved by [dx] logical pixels.
  void moveBy(double dx) {
    final held = _held;
    if (held == null || _width <= 0) return;
    final next = _held = held - dx / _width * _way;
    final (first, last) = _ends;
    _place.value = Zoom.band(next, first, last);
  }

  /// The user did not release the finger: the system took it away, or a second finger came. The row goes back to its photo.
  void cancel() {
    if (!isHeld) return;
    setState(() => _held = null);
    _goBack();
  }

  /// The user released the finger with a [velocity] in logical pixels per second.
  void release([double velocity = 0]) {
    if (!isHeld) return;
    final speed = _width > 0 ? -velocity / _width * _way : 0.0;
    final place = _place.value;
    final to = velocity.abs() < _flick ? place.round() : (speed > 0 ? place.ceil() : place.floor());
    setState(() => _held = null);
    _swipeTo(to);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !isHeld) _goBack(velocity: speed);
    });
  }

  void _swipeTo(int index) {
    final to = math.max(math.max(0, widget.index - 1), math.min(index, math.min(widget.count - 1, widget.index + 1)));
    if (to != widget.index) widget.onSwipe(to);
  }

  /// Moves by one photo to the side of a wheel. One turn of the wheel is one photo.
  void turn(double dx) {
    final isNew = _turns == null;
    _turns?.cancel();
    _turns = Timer(_quiet, () => _turns = null);
    if (isNew) _turned = 0;
    if (_turned.isInfinite) return;
    _turned += dx * _way;
    if (_turned.abs() < _wheel) return;
    final step = _turned.sign.toInt();
    _turned = double.infinity;
    _swipeTo(widget.index + step);
  }

  void _onSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || event.scrollDelta.dx.abs() <= event.scrollDelta.dy.abs()) return;
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (event) => turn((event as PointerScrollEvent).scrollDelta.dx),
    );
  }

  @override
  Widget build(BuildContext context) {
    // A frame of the motion does not build a photo again.
    final photos = <int, Widget>{};
    Widget photo(int i) => photos[i] ??= ExcludeFocus(
      excluding: i != widget.index,
      child: ExcludeSemantics(excluding: i != widget.index, child: widget.itemBuilder(context, i)),
    );
    final row = AnimatedBuilder(
      animation: _place,
      builder: (context, _) {
        final near = widget.loadsNear || isHeld ? 1 : 0;
        final first = math.max(0, math.min(_place.value.floor(), widget.index - near));
        final last = math.min(widget.count - 1, math.max(_place.value.ceil(), widget.index + near));
        return Stack(
          fit: StackFit.expand,
          children: [
            for (var i = first; i <= last; i++)
              FractionalTranslation(
                key: ValueKey(i),
                translation: Offset((i - _place.value) * _way, 0),
                child: photo(i),
              ),
          ],
        );
      },
    );
    final sized = LayoutBuilder(
      builder: (context, box) {
        _width = box.maxWidth;
        return ClipRect(child: row);
      },
    );
    if (!widget.takesFingers || widget.count < 2) return sized;
    return Listener(
      onPointerSignal: _onSignal,
      child: RawGestureDetector(
        excludeFromSemantics: true,
        gestures: {
          // A second finger does nothing, and the page does not take it.
          LaterFingersRecognizer: GestureRecognizerFactoryWithHandlers<LaterFingersRecognizer>(
            () => LaterFingersRecognizer(() => _drag?.isBusy ?? false),
            (recognizer) {},
          ),
          SidewaysDragRecognizer: GestureRecognizerFactoryWithHandlers<SidewaysDragRecognizer>(
            () => _drag = SidewaysDragRecognizer(debugOwner: this),
            (drag) => drag
              // A mouse does not move the row. It has the arrows.
              ..supportedDevices = const {PointerDeviceKind.touch, PointerDeviceKind.stylus}
              ..onStart = ((_) => hold())
              ..onUpdate = ((details) => moveBy(details.primaryDelta ?? 0))
              ..onEnd = ((details) => drag.isCancelled ? cancel() : release(details.primaryVelocity ?? 0))
              ..onCancel = cancel,
          ),
          // Two fingers on a trackpad.
          HorizontalDragGestureRecognizer: GestureRecognizerFactoryWithHandlers<HorizontalDragGestureRecognizer>(
            () =>
                HorizontalDragGestureRecognizer(debugOwner: this, supportedDevices: const {PointerDeviceKind.trackpad}),
            (drag) => drag
              ..onStart = ((_) => hold())
              ..onUpdate = ((details) => moveBy(details.primaryDelta ?? 0))
              ..onEnd = ((details) => release(details.primaryVelocity ?? 0))
              ..onCancel = cancel,
          ),
        },
        child: sized,
      ),
    );
  }
}

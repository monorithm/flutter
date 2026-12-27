import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../base/drag.dart';

/// A page that a back gesture can move.
abstract interface class PageBackTarget {
  /// The route of the page.
  PageRoute<dynamic> get route;

  /// True when the page follows a back gesture now.
  bool get followsFinger;

  /// Ends the gesture. The page goes away, or it goes back to its place. The unit of [velocity] is the width of the page in
  /// one second, and a positive velocity goes to the place of the page.
  void endBackGesture({required bool pops, double velocity});
}

/// Gives the back gestures to a page: the swipe from the start edge on iOS, and the back gesture of the system on Android.
///
/// When navigators are one in the other, only the page of the inner one moves. A page with a question before it closes does
/// not follow the gesture, and the page around it also does not: the system then sends a normal Back.
class PageBackArea extends StatefulWidget {
  /// Adds the gestures to [child].
  const PageBackArea({super.key, required this.target, required this.child});

  /// The page.
  final PageBackTarget target;

  /// The content.
  final Widget child;

  @override
  State<PageBackArea> createState() => _PageBackAreaState();
}

class _PageBackAreaState extends State<PageBackArea> {
  /// The width of the area for the swipe, as in the apps of the system.
  static const double _edge = 20;

  /// The velocity that decides alone, in logical pixels per second.
  static const double _fling = 500;

  static final _BackObserver _observer = _BackObserver();

  late final SidewaysDragRecognizer _swipe = SidewaysDragRecognizer(debugOwner: this)
    ..onUpdate = _onUpdate
    ..onEnd = _onEnd
    ..onCancel = _onCancel;
  Offset _down = Offset.zero;
  bool _drags = false;
  bool _scrolls = false;

  @override
  void initState() {
    super.initState();
    _observer.add(this);
  }

  @override
  void dispose() {
    _observer.remove(this);
    _swipe.dispose();
    // The page went away under the finger.
    if (_drags) {
      final target = widget.target;
      WidgetsBinding.instance.addPostFrameCallback((_) => target.endBackGesture(pops: false));
    }
    super.dispose();
  }

  double _part(double pixels) {
    final width = context.size?.width ?? 0;
    if (width <= 0) return 0;
    return pixels / width * (Directionality.of(context) == TextDirection.ltr ? 1 : -1);
  }

  void _onDown(PointerDownEvent event) {
    if (_observer.pageForBack() != this) return;
    _down = event.position;
    _scrolls = false;
    _swipe.addPointer(event);
  }

  /// Starts the motion of the page. A recognizer with no competitor starts at the first pixel, thus this function asks for
  /// the distance and the direction again.
  bool _starts(DragUpdateDetails details) {
    final slop = dragSettings.touchSlop!;
    final moved = details.globalPosition - _down;
    if (moved.distance < slop || _scrolls) return false;
    _scrolls = moved.dy.abs() >= moved.dx.abs();
    // The page can be different from the page at the pointer down.
    if (_scrolls || !widget.target.followsFinger) return false;
    _drags = true;
    widget.target.route.handleStartBackGesture(progress: 1);
    return (moved - details.delta).distance >= slop;
  }

  void _onUpdate(DragUpdateDetails details) {
    if (!_drags && !_starts(details)) return;
    final route = widget.target.route;
    route.handleUpdateBackGestureProgress(progress: route.animation!.value - _part(details.primaryDelta!));
  }

  void _onEnd(DragEndDetails details) {
    if (!_drags) return;
    _drags = false;
    final velocity = details.primaryVelocity ?? 0;
    final part = _part(velocity);
    widget.target.endBackGesture(
      pops: velocity.abs() >= _fling ? part > 0 : widget.target.route.animation!.value < 0.5,
      velocity: -part,
    );
  }

  void _onCancel() {
    if (!_drags) return;
    _drags = false;
    widget.target.endBackGesture(pops: false);
  }

  @override
  Widget build(BuildContext context) {
    // The browser of an iPhone has its own swipe.
    if (defaultTargetPlatform != TargetPlatform.iOS || kIsWeb) return widget.child;
    final padding = MediaQuery.paddingOf(context);
    final start = Directionality.of(context) == TextDirection.ltr ? padding.left : padding.right;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        PositionedDirectional(
          start: 0,
          top: 0,
          bottom: 0,
          width: math.max(_edge, start),
          child: Listener(behavior: HitTestBehavior.translucent, onPointerDown: _onDown),
        ),
      ],
    );
  }
}

/// Finds the page for a back gesture, and gives it the back gesture of Android.
class _BackObserver with WidgetsBindingObserver {
  final List<_PageBackAreaState> _pages = [];
  PageBackTarget? _moves;

  void add(_PageBackAreaState page) {
    if (_pages.isEmpty) WidgetsBinding.instance.addObserver(this);
    _pages.add(page);
  }

  void remove(_PageBackAreaState page) {
    _pages.remove(page);
    if (_pages.isEmpty) WidgetsBinding.instance.removeObserver(this);
  }

  /// The page that a back gesture moves, or null when Back does something different.
  _PageBackAreaState? pageForBack() {
    final shown = [
      for (final page in _pages)
        if (_shows(page)) page,
    ]..sort((a, b) => (b.context as Element).depth.compareTo((a.context as Element).depth));
    for (final page in shown) {
      final route = page.widget.target.route;
      // A page with a question, or with an open part that Back closes.
      if (route.popDisposition == RoutePopDisposition.doNotPop || route.willHandlePopInternally) return null;
      // The first page of an inner navigator: the page around it gets the gesture.
      if (route.isFirst) continue;
      return page.widget.target.followsFinger ? page : null;
    }
    return null;
  }

  /// True for a page that the user sees with nothing above it.
  static bool _shows(_PageBackAreaState page) {
    if (!page.mounted || !page.widget.target.route.isCurrent) return false;
    if (!Visibility.of(page.context) || !TickerMode.valuesOf(page.context).enabled) return false;
    for (
      NavigatorState? navigator = page.widget.target.route.navigator;
      navigator != null;
      navigator = navigator.context.findAncestorStateOfType<NavigatorState>()
    ) {
      if (ModalRoute.isCurrentOf(navigator.context) == false) return false;
    }
    return true;
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (backEvent.isButtonEvent) return false;
    final target = _moves = pageForBack()?.widget.target;
    target?.route.handleStartBackGesture(progress: 1 - backEvent.progress);
    return target != null;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) =>
      _moves?.route.handleUpdateBackGestureProgress(progress: 1 - backEvent.progress);

  @override
  void handleCommitBackGesture() => _end(pops: true);

  @override
  void handleCancelBackGesture() => _end(pops: false);

  void _end({required bool pops}) {
    _moves?.endBackGesture(pops: pops);
    _moves = null;
  }
}

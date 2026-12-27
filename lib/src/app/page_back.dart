import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../base/drag.dart';
import 'page_shown.dart';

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
/// When navigators are one in the other, only the page of the inner one moves. When they are next to each other, the swipe
/// moves the page at the finger. A page with a question before it closes does not follow the gesture, and the page around it
/// also does not: the system then sends a normal Back.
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
    ..onStart = _onStart
    ..onUpdate = _onUpdate
    ..onEnd = _onEnd
    ..onCancel = _onCancel;
  bool _drags = false;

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

  /// What this page does with a back gesture.
  _BackAnswer _answer() {
    final route = widget.target.route;
    if (!mounted || !isPageShown(context)) return _BackAnswer.asksPageAround;
    // A page with a question, or with an open part that Back closes.
    if (route.popDisposition == RoutePopDisposition.doNotPop || route.willHandlePopInternally) return _BackAnswer.stays;
    if (route.isFirst) return _BackAnswer.asksPageAround;
    return widget.target.followsFinger ? _BackAnswer.moves : _BackAnswer.stays;
  }

  double _part(double pixels) {
    final width = context.size?.width ?? 0;
    if (width <= 0) return 0;
    return pixels / width * (Directionality.of(context) == TextDirection.ltr ? 1 : -1);
  }

  void _onDown(PointerDownEvent event) {
    if (_observer.pageForBack(at: event.position) == this) _swipe.addPointer(event);
  }

  /// The width of the area for the swipe at the start edge.
  double get _edgeWidth {
    final padding = MediaQuery.paddingOf(context);
    return math.max(_edge, Directionality.of(context) == TextDirection.ltr ? padding.left : padding.right);
  }

  /// True when [place] of the window is in the area for the swipe.
  bool _hasAtEdge(Offset place) {
    final box = context.findRenderObject()! as RenderBox;
    final local = box.globalToLocal(place);
    final isLtr = Directionality.of(context) == TextDirection.ltr;
    return box.size.contains(local) && (isLtr ? local.dx : box.size.width - local.dx) <= _edgeWidth;
  }

  void _onStart(DragStartDetails details) {
    // The page can be different from the page at the pointer down.
    if (!widget.target.followsFinger) return;
    _drags = true;
    widget.target.route.handleStartBackGesture(progress: 1);
  }

  void _onUpdate(DragUpdateDetails details) {
    if (!_drags) return;
    final route = widget.target.route;
    route.handleUpdateBackGestureProgress(progress: route.animation!.value - _part(details.primaryDelta!));
  }

  void _onEnd(DragEndDetails details) {
    if (!_drags) return;
    _drags = false;
    final velocity = details.primaryVelocity ?? 0;
    final part = _part(velocity);
    // The system can take the finger away. Then the user did not release it.
    widget.target.endBackGesture(
      pops: !_swipe.isCancelled && (velocity.abs() >= _fling ? part > 0 : widget.target.route.animation!.value < 0.5),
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
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        PositionedDirectional(
          start: 0,
          top: 0,
          bottom: 0,
          width: _edgeWidth,
          child: Listener(behavior: HitTestBehavior.translucent, onPointerDown: _onDown),
        ),
      ],
    );
  }
}

/// What a page does with a back gesture.
enum _BackAnswer {
  /// It follows the gesture.
  moves,

  /// It does not move, and the pages around it also do not.
  stays,

  /// It is the first page of its navigator, or the user does not see it.
  asksPageAround,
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

  /// The page that a back gesture moves, or null when Back does something different. The innermost page decides.
  ///
  /// [at] is the place of the finger: only the pages with their start edge at this place count. The gesture of Android has no
  /// place in the window, thus each page counts.
  _PageBackAreaState? pageForBack({Offset? at}) {
    final pages = [..._pages]..sort((a, b) => (b.context as Element).depth.compareTo((a.context as Element).depth));
    for (final page in pages) {
      final answer = page._answer();
      if (answer == _BackAnswer.asksPageAround || (at != null && !page._hasAtEdge(at))) continue;
      return answer == _BackAnswer.moves ? page : null;
    }
    return null;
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

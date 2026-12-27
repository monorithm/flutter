import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A scroll on a bar with nothing to scroll moves the content next to it, as on a web page: with a wheel, a trackpad, a
/// finger, and a pen.
class ScrollRelay extends StatefulWidget {
  /// Relays from the bar in [child] to [content].
  const ScrollRelay({super.key, required this.content, required this.child});

  /// The content that scrolls.
  final GlobalKey content;

  /// The bar.
  final Widget child;

  @override
  State<ScrollRelay> createState() => _ScrollRelayState();
}

class _ScrollRelayState extends State<ScrollRelay> {
  late final VerticalDragGestureRecognizer _finger = VerticalDragGestureRecognizer(debugOwner: this)
    ..onStart = _start
    ..onUpdate = ((details) => _drag?.update(details))
    ..onEnd = ((details) => _drag?.end(details))
    ..onCancel = (() => _drag?.cancel());
  Drag? _drag;
  bool _scrolls = false;

  @override
  void dispose() {
    _drag?.cancel();
    _finger.dispose();
    super.dispose();
  }

  /// The parts of the content at its center, from the innermost one. A page that does not show is not one of them.
  List<HitTestEntry> _center(int view) {
    final box = widget.content.currentContext?.findRenderObject();
    if (_scrolls || box is! RenderBox || !box.hasSize) return const [];
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, box.localToGlobal(box.size.center(Offset.zero)), view);
    final path = result.path.toList();
    return path.sublist(0, path.indexWhere((entry) => entry.target == box) + 1);
  }

  /// A wheel, or the start of a movement on a trackpad. No event of this type is a press.
  void _relay(PointerEvent event) {
    for (final entry in _center(event.viewId)) {
      entry.target.handleEvent(event.transformed(entry.transform), entry);
    }
  }

  /// The outermost scroll view at the center of the content that a finger can move up and down.
  ScrollPosition? get _page {
    final shown = <RenderObject>{};
    final targets = _center(View.of(context).viewId).map((entry) => entry.target).whereType<RenderObject>();
    for (RenderObject? node = targets.firstOrNull; node != null; node = node.parent) {
      shown.add(node);
    }
    ScrollPosition? page;
    void visit(Element element) {
      if (page != null || element is RenderObjectElement && !shown.contains(element.renderObject)) return;
      if (element case StatefulElement(state: ScrollableState(:final widget, :final position))
          when widget.axis == Axis.vertical &&
              position.hasContentDimensions &&
              position.physics.shouldAcceptUserOffset(position)) {
        page = position;
      } else {
        element.visitChildren(visit);
      }
    }

    widget.content.currentContext?.visitChildElements(visit);
    return page;
  }

  void _onDown(PointerDownEvent event) {
    // The scroll view of the bar takes the movement.
    if (_scrolls) return;
    final behavior = ScrollConfiguration.of(context);
    _finger
      ..supportedDevices = behavior.dragDevices
      ..velocityTrackerBuilder = behavior.velocityTrackerBuilder(context)
      ..multitouchDragStrategy = behavior.getMultitouchDragStrategy(context)
      ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
      ..addPointer(event);
  }

  void _start(DragStartDetails details) {
    final page = _page;
    _finger
      ..minFlingDistance = page?.physics.minFlingDistance
      ..minFlingVelocity = page?.physics.minFlingVelocity
      ..maxFlingVelocity = page?.physics.maxFlingVelocity;
    _drag = page?.drag(details, () => _drag = null);
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollMetricsNotification>(
    onNotification: (notification) {
      _scrolls = notification.metrics.maxScrollExtent > notification.metrics.minScrollExtent;
      return false;
    },
    child: Listener(
      onPointerDown: _onDown,
      onPointerSignal: _relay,
      onPointerPanZoomStart: _relay,
      child: widget.child,
    ),
  );
}

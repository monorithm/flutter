import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/scroll_behavior.dart';
import '../../base/last_input.dart';
import '../../base/motion.dart';
import '../../base/zoom.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import 'document_layout.dart';
import 'document_page.dart';
import 'document_pinch.dart';
import 'document_scroll.dart';

/// Makes a page. [rest] is the width of a page at 100 %, [zoom] is the zoom at the end of a motion, and [isNear] is false for a
/// page that is far from the part that shows.
typedef DocumentPageBuilder = DocumentPage Function(
  int index, {
  required double rest,
  required double zoom,
  required bool isNear,
});

/// The pages in one area that scrolls in the two directions, with the zoom.
class DocumentArea extends StatefulWidget {
  /// Shows [count] pages.
  const DocumentArea({
    super.key,
    required this.count,
    required this.padding,
    required this.focusNode,
    required this.onIndex,
    required this.onZoom,
    required this.pageBuilder,
  });

  /// The number of pages.
  final int count;

  /// The space around the pages.
  final EdgeInsets padding;

  /// The focus of the area. A press on a page gives it the focus.
  final FocusNode focusNode;

  /// Called when a different page is at the middle of the area.
  final ValueChanged<int> onIndex;

  /// Called with each new zoom. In a motion, it is the zoom at the end.
  final ValueChanged<double> onZoom;

  /// Makes a page.
  final DocumentPageBuilder pageBuilder;

  @override
  State<DocumentArea> createState() => DocumentAreaState();
}

/// The state of [DocumentArea], for the keys and for the actions of the header.
class DocumentAreaState extends State<DocumentArea> with SingleTickerProviderStateMixin {
  /// Two taps in this time and at this distance are a double tap.
  static const Duration _doubleTime = Duration(milliseconds: 300); // ignore-rule: a time of the input, not a motion
  static const double _doubleDistance = 32;

  /// The wheel and a pinch give many steps. When they stop for this time, the pages draw for the new zoom.
  static const Duration _restTime = Duration(milliseconds: 150); // ignore-rule: a time of the input, not a motion

  /// The change of the zoom for one pixel of the wheel. One notch of a mouse gives 100 pixels, thus one event has a limit.
  static const double _wheel = 0.01;
  static const double _wheelMax = 40;

  /// A release near 100 % gives 100 %, thus the user can always get the complete width of a page.
  static const double _near = 1.05;

  /// The scroll of one arrow key.
  static const double _line = 50;

  final GlobalKey _layout = GlobalKey();
  final ScrollController _vertical = DocumentScroll();
  final ScrollController _horizontal = DocumentScroll();

  late final AnimationController _way = AnimationController.unbounded(
    vsync: this,
    value: 1,
    animationBehavior: AnimationBehavior.preserve,
  )..addListener(_onWay);
  ({double from, double to, DocumentPlace place, Offset point})? _motion;
  ({double zoom, DocumentPlace place})? _pinch;
  double _goal = 1;

  /// The zoom that the pages draw for. The layout makes them larger at each step, and does not build them again for it.
  double _drawn = 1;
  Timer? _rest;

  DocumentRange _view = (index: 0, first: 0, last: 1);

  /// The pages of the last build. A page that is the same keeps its widget, thus a page that is far away does not build again.
  List<({DocumentPage page, Widget item})> _items = const [];

  /// The page of the last key. The next key counts from it, also while the area scrolls, and also when the page is lower
  /// than half of the area.
  int? _target;
  bool _travels = false;

  Offset? _tap;
  Timer? _taps;

  RenderDocumentLayout? get _render => switch (_layout.currentContext?.findRenderObject()) {
    final RenderDocumentLayout render when render.hasSize => render,
    _ => null,
  };

  /// The zoom at the end of the motion. 1 is 100 %.
  double get zoom => _goal;

  @override
  void initState() {
    super.initState();
    // The user, the system, or a screen reader scrolls: the next key counts from the page that shows.
    _vertical.addListener(() {
      if (!_travels) _target = null;
    });
  }

  @override
  void dispose() {
    _taps?.cancel();
    _rest?.cancel();
    _way.dispose();
    _vertical.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  // The zoom.

  void _onWay() {
    final (render, motion) = (_render, _motion);
    if (render == null || motion == null) return;
    final (:from, :to, :place, :point) = motion;
    // The user can scroll while the zoom moves: the place goes with the page. When it goes out of the area, the nearest place
    // that shows is the new one.
    final next = point - render.moved;
    final inside = Offset(next.dx.clamp(0, render.size.width), next.dy.clamp(0, render.size.height));
    final now = (from: from, to: to, place: inside == next ? place : render.placeAt(inside), point: inside);
    _motion = now;
    render.show(from + (to - from) * _way.value, now.place, now.point);
  }

  /// A zoom that moves keeps the part that shows at this height of the area, because the user goes to this part.
  void _keepAt(double y) {
    final (render, motion) = (_render, _motion);
    if (render == null || motion == null) return;
    final point = Offset(motion.point.dx, y);
    final place = render.placeAt(point);
    _motion = (from: motion.from, to: motion.to, place: place, point: point);
    render.show(render.zoom, place, point);
  }

  /// Tells the new zoom. With [isStep], more steps can come.
  void _tell(double goal, {required bool isStep}) {
    _rest?.cancel();
    if (isStep) {
      _rest = Timer(_restTime, _draw);
    }
    if (goal != _goal) {
      _goal = goal;
      widget.onZoom(goal);
    }
    if (!isStep) _draw();
  }

  void _draw() {
    if (_drawn != _goal) setState(() => _drawn = _goal);
  }

  static double _limit(double zoom) => zoom.clamp(1, Zoom.max).toDouble();

  /// Goes to [goal], and the place at [point] stays there. The default is the center of the area.
  void _go(double goal, {Offset? point, bool moves = true}) {
    _way.stop();
    _motion = null;
    _stopTravel();
    _tell(goal, isStep: !moves);
    final render = _render;
    if (render == null || goal == render.zoom) return;
    final at = point ?? render.size.center(Offset.zero);
    final place = render.placeAt(at);
    if (!moves || reducedMotionOf(context)) return render.show(goal, place, at);
    _way.value = 0;
    // The motion starts at the scroll of this time.
    render.show(render.zoom, place, at);
    _motion = (from: render.zoom, to: goal, place: place, point: at);
    springTo(_way, 1, context.mono.spring.sheet, velocity: 0, precision: 0.001);
  }

  /// One step larger. The result is the new zoom.
  double larger() => _step(Zoom(scale: _goal).larger.scale);

  /// One step smaller. The result is the new zoom.
  double smaller() => _step(Zoom(scale: _goal).smaller.scale);

  /// Goes back to 100 %.
  double reset() => _step(1);

  double _step(double goal) {
    _go(goal);
    return goal;
  }

  void _onPinch(Offset center) {
    final render = _render;
    if (render == null) return;
    // The scroll of the first finger stops, and it does not go on after the pinch.
    for (final scroll in [_vertical, _horizontal]) {
      scroll.jumpTo(scroll.offset);
    }
    _way.stop();
    _motion = null;
    _target = null;
    _forgetTap();
    _pinch = (zoom: render.zoom, place: render.placeAt(center));
  }

  void _onPinchMove(Offset center, double scale) {
    final (:zoom, :place) = _pinch ?? (zoom: 1, place: null);
    if (place == null) return;
    final next = Zoom.band(zoom * scale, 1, Zoom.max);
    _render?.show(next, place, center);
    _tell(_limit(next), isStep: true);
  }

  void _onPinchStop(Offset center) {
    if (_pinch == null) return;
    _pinch = null;
    final zoom = _render?.zoom ?? 1;
    _go(zoom < _near ? 1 : _limit(zoom), point: center);
  }

  void _onSignal(PointerSignalEvent event) {
    final double scale;
    switch (event) {
      case PointerScaleEvent():
        scale = event.scale;
      case PointerScrollEvent(:final scrollDelta) when HardwareKeyboard.instance.isControlPressed:
        scale = math.exp(-scrollDelta.dy.clamp(-_wheelMax, _wheelMax) * _wheel);
      case _:
        return;
    }
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (_) => _go(_limit((_render?.zoom ?? 1) * scale), point: event.localPosition, moves: false),
    );
  }

  void _forgetTap() {
    _taps?.cancel();
    _tap = null;
  }

  /// A press on a page, and not on a control of the page.
  void _onTap(TapUpDetails details) {
    widget.focusNode.requestFocus();
    if (details.kind == PointerDeviceKind.mouse) return;
    final (before, now) = (_tap, details.localPosition);
    _forgetTap();
    if (before != null && (now - before).distance < _doubleDistance) {
      return _go(_goal > 1 ? 1 : Zoom.tap, point: now);
    }
    _tap = now;
    _taps = Timer(_doubleTime, () => _tap = null);
  }

  // The position.

  void _onView(DocumentRange view) {
    if (!mounted || view == _view) return;
    final isNew = view.index != _view.index;
    setState(() => _view = view);
    if (isNew) widget.onIndex(view.index);
  }

  /// Goes to the start of the next page or of the previous page. The result is null if there is no such page.
  int? turn(int step) {
    final to = (_target ?? _view.index) + step;
    final render = _render;
    if (to < 0 || to >= widget.count || render == null) return null;
    render.keepsEnd = false;
    unawaited(_travel(to));
    return to;
  }

  /// A new zoom keeps the part that shows, thus the area does not go on to a page.
  void _stopTravel() {
    if (_travels) _vertical.jumpTo(_vertical.offset);
    _travels = false;
    _target = null;
  }

  Future<void> _travel(int to) async {
    double start() => _render?.startOf(to) ?? 0;
    final goal = start();
    _target = to;
    _travels = true;
    if (reducedMotionOf(context) || (goal - _vertical.offset).abs() < 1) {
      _vertical.jumpTo(goal);
    } else {
      final mono = context.mono;
      await _vertical.animateTo(goal, duration: travelTime(mono, goal - _vertical.offset), curve: mono.easing.easeOut);
      // A later key started a new travel.
      if (!mounted || _target != to) return;
      if ((_vertical.offset - goal).abs() >= 1) {
        // The user stopped it.
        _travels = false;
        _target = null;
        return;
      }
      // A page can get its height while the area scrolls.
      if ((start() - goal).abs() >= 1) _vertical.jumpTo(start());
    }
    _keepAt(widget.padding.top);
    _travels = false;
  }

  /// Scrolls with a key. False when the key has no task here.
  bool scrollWith(LogicalKeyboardKey key, {required bool isShift}) {
    final height = _render?.size.height;
    if (height == null) return false;
    // A part of the text stays in view.
    final screen = math.max(_line, height - _line);
    final (controller, by) = switch (key) {
      LogicalKeyboardKey.arrowDown => (_vertical, _line),
      LogicalKeyboardKey.arrowUp => (_vertical, -_line),
      LogicalKeyboardKey.arrowRight => (_horizontal, _line),
      LogicalKeyboardKey.arrowLeft => (_horizontal, -_line),
      LogicalKeyboardKey.space => (_vertical, isShift ? -screen : screen),
      LogicalKeyboardKey.pageDown => (_vertical, screen),
      LogicalKeyboardKey.pageUp => (_vertical, -screen),
      LogicalKeyboardKey.home => (_vertical, double.negativeInfinity),
      LogicalKeyboardKey.end => (_vertical, double.infinity),
      _ => (null, 0.0),
    };
    if (controller == null) return false;
    _travels = false;
    _target = null;
    controller.jumpTo((controller.offset + by).clamp(0, controller.position.maxScrollExtent));
    if (by.isInfinite) _keepAt(by < 0 ? 0 : height);
    // The last pages can get their height only now.
    if (by == double.infinity) _render?.keepsEnd = true;
    return true;
  }

  // The content.

  List<Widget> _pagesFor(double rest) {
    final before = _items;
    _items = [for (var i = 0; i < widget.count; i++) _itemOf(i, i < before.length ? before[i] : null, rest: rest)];
    return [for (final (page: _, :item) in _items) item];
  }

  ({DocumentPage page, Widget item}) _itemOf(
    int i,
    ({DocumentPage page, Widget item})? before, {
    required double rest,
  }) {
    final isNear = i >= _view.first && i <= _view.last;
    // A page that is far away draws nothing for the zoom.
    final page = widget.pageBuilder(i, rest: rest, zoom: isNear ? _drawn : 1, isNear: isNear);
    if (before != null && page.isSameAs(before.page)) return before;
    return (
      page: page,
      item: Semantics(
        key: ValueKey(i),
        container: true,
        explicitChildNodes: true,
        role: SemanticsRole.listItem,
        child: page,
      ),
    );
  }

  /// The scrollbars of a list, one for each direction. The scroll view for two directions has none.
  Widget _withScrollbars(BuildContext context, Widget area) {
    final behavior = ScrollConfiguration.of(context);
    final details = ScrollableDetails.vertical(controller: _vertical);
    // The scroll of the app gives a bar on a computer. It gives none for the other direction, but a page with a zoom needs it.
    final hasBars = !identical(behavior.buildScrollbar(context, area, details), area);
    if (!hasBars) return area;
    bool isHorizontal(ScrollMetrics metrics) => metrics.axis == Axis.horizontal;
    return behavior.buildScrollbar(
      context,
      // The vertical bar takes the numbers of each message, thus it gets only its own ones.
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (message) => isHorizontal(message.metrics),
        child: NotificationListener<ScrollNotification>(
          onNotification: (message) => isHorizontal(message.metrics),
          child: ThinScrollbar(controller: _horizontal, axis: Axis.horizontal, child: area),
        ),
      ),
      details,
    );
  }

  @override
  Widget build(BuildContext context) {
    final geometry = DocumentViewerGeometry(context.mono);
    final media = MediaQuery.of(context);
    // The viewer keeps the pages out of the bars of the phone, thus a list in a page adds no space for them.
    final inner = media.removePadding(removeLeft: true, removeTop: true, removeRight: true, removeBottom: true);
    // A movement in two directions starts after two times the distance of a list. Here it starts as in a list.
    final slop = (media.gestureSettings.touchSlop ?? kTouchSlop) / 2;
    return LayoutBuilder(
      builder: (context, box) {
        final rest = math.max(1.0, math.min(box.maxWidth - widget.padding.horizontal, geometry.pageMaxWidth));
        // The scroll view takes no new finger while it scrolls, thus the gestures are around it.
        return RawGestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          gestures: {
            DocumentPinchRecognizer: GestureRecognizerFactoryWithHandlers<DocumentPinchRecognizer>(
              () => DocumentPinchRecognizer(debugOwner: this),
              (pinch) => pinch
                ..onStart = _onPinch
                ..onMove = _onPinchMove
                ..onStop = _onPinchStop,
            ),
            TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              () => TapGestureRecognizer(debugOwner: this),
              (tap) => tap.onTapUp = _onTap,
            ),
          },
          child: _withScrollbars(
            context,
            MediaQuery(
              data: media.copyWith(gestureSettings: DeviceGestureSettings(touchSlop: slop)),
              child: TwoDimensionalScrollable(
                diagonalDragBehavior: DiagonalDragBehavior.free,
                verticalDetails: ScrollableDetails.vertical(controller: _vertical),
                // The pages have no mirror.
                horizontalDetails: ScrollableDetails.horizontal(controller: _horizontal),
                viewportBuilder: (context, vertical, horizontal) => Listener(
                  onPointerSignal: _onSignal,
                  child: MediaQuery(
                    data: inner,
                    child: Semantics(
                      container: true,
                      explicitChildNodes: true,
                      role: SemanticsRole.list,
                      child: DocumentLayout(
                        key: _layout,
                        vertical: vertical,
                        horizontal: horizontal,
                        padding: widget.padding,
                        gap: geometry.pagesGap,
                        maxWidth: geometry.pageMaxWidth,
                        onView: _onView,
                        children: _pagesFor(rest),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The focus of the area, and its ring on the inner side of its edge, above the pages. A page can have each color, thus the ring has a second
/// line in the color of the surface.
class DocumentRing extends StatefulWidget {
  /// Shows the ring of [focusNode] above [child].
  const DocumentRing({super.key, required this.focusNode, required this.label, required this.child, this.above});

  /// The focus of the area.
  final FocusNode focusNode;

  /// The name of the area.
  final String label;

  /// The area.
  final Widget child;

  /// The part above the area and below the ring.
  final Widget? above;

  @override
  State<DocumentRing> createState() => _DocumentRingState();
}

class _DocumentRingState extends State<DocumentRing> with FocusRingState {
  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() => focusChanged(widget.focusNode.hasPrimaryFocus);

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final width = mono.focus.ringWidth;
    Border border(Color color) => Border.all(color: color, width: width);
    return Stack(
      fit: StackFit.expand,
      children: [
        Focus(
          focusNode: widget.focusNode,
          includeSemantics: false,
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            focusable: true,
            focused: isFocused,
            onFocus: widget.focusNode.requestFocus,
            label: widget.label,
            child: widget.child,
          ),
        ),
        ?widget.above,
        if (showsRing)
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(border: border(mono.color.ring)),
              child: Padding(
                padding: EdgeInsets.all(width),
                child: DecoratedBox(decoration: BoxDecoration(border: border(mono.color.surface))),
              ),
            ),
          ),
      ],
    );
  }
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/last_input.dart';
import '../../base/motion.dart';
import '../../base/zoom.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import 'document_layout.dart';
import 'document_pinch.dart';

/// Builds a page. [rest] is the width of a page at 100 %, [zoom] is the zoom at the end of a motion, and [isNear] is false for
/// a page that is far from the part that shows.
typedef DocumentPageBuilder = Widget Function(
  BuildContext context,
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

  /// Builds a page.
  final DocumentPageBuilder pageBuilder;

  @override
  State<DocumentArea> createState() => DocumentAreaState();
}

/// The state of [DocumentArea], for the keys and for the actions of the header.
class DocumentAreaState extends State<DocumentArea> with SingleTickerProviderStateMixin {
  /// Two taps in this time and at this distance are a double tap.
  static const Duration _doubleTime = Duration(milliseconds: 300); // ignore-rule: a time of the input, not a motion
  static const double _doubleDistance = 32;

  /// The change of the zoom for one pixel of the wheel. One notch of a mouse gives 100 pixels, thus one event has a limit.
  static const double _wheel = 0.01;
  static const double _wheelMax = 40;

  /// A release near 100 % gives 100 %, thus the user can always get the complete width of a page.
  static const double _near = 1.05;

  /// The scroll of one arrow key.
  static const double _line = 50;

  final GlobalKey _layout = GlobalKey();
  final ScrollController _vertical = ScrollController();
  final ScrollController _horizontal = ScrollController();

  late final AnimationController _way = AnimationController.unbounded(
    vsync: this,
    value: 1,
    animationBehavior: AnimationBehavior.preserve,
  )..addListener(_onWay);
  ({double from, double to, DocumentPlace place, Offset point})? _motion;
  ({double zoom, DocumentPlace place})? _pinch;
  double _goal = 1;

  DocumentRange _view = (index: 0, first: 0, last: 1);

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
    _way.dispose();
    _vertical.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  // The zoom.

  void _onWay() {
    if (_motion case (:final from, :final to, :final place, :final point)) {
      _render?.show(from + (to - from) * _way.value, place, point);
    }
  }

  void _tell(double goal) {
    if (goal == _goal) return;
    setState(() => _goal = goal);
    widget.onZoom(goal);
  }

  static double _limit(double zoom) => zoom.clamp(1, Zoom.max).toDouble();

  /// Goes to [goal], and the place at [point] stays there. The default is the center of the area.
  void _go(double goal, {Offset? point, bool moves = true}) {
    _way.stop();
    _motion = null;
    _target = null;
    _tell(goal);
    final render = _render;
    if (render == null || goal == render.zoom) return;
    final at = point ?? render.size.center(Offset.zero);
    final place = render.placeAt(at);
    if (!moves || reducedMotionOf(context)) return render.show(goal, place, at);
    _motion = (from: render.zoom, to: goal, place: place, point: at);
    _way.value = 0;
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
    _tell(_limit(next));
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
    if (to < 0 || to >= widget.count || _render == null) return null;
    unawaited(_travel(to));
    return to;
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
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final geometry = DocumentViewerGeometry(context.mono);
    final media = MediaQuery.of(context);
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
          child: MediaQuery(
            data: media.copyWith(gestureSettings: DeviceGestureSettings(touchSlop: slop)),
            child: TwoDimensionalScrollable(
              diagonalDragBehavior: DiagonalDragBehavior.free,
              verticalDetails: ScrollableDetails.vertical(controller: _vertical),
              // The pages have no mirror.
              horizontalDetails: ScrollableDetails.horizontal(controller: _horizontal),
              viewportBuilder: (context, vertical, horizontal) => Listener(
                onPointerSignal: _onSignal,
                child: MediaQuery(
                  data: media,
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
                      children: [
                        for (var i = 0; i < widget.count; i++)
                          Semantics(
                            key: ValueKey(i),
                            container: true,
                            explicitChildNodes: true,
                            role: SemanticsRole.listItem,
                            child: widget.pageBuilder(
                              context,
                              i,
                              rest: rest,
                              zoom: _goal,
                              isNear: i >= _view.first && i <= _view.last,
                            ),
                          ),
                      ],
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

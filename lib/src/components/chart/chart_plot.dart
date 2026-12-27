// The plot of the chart: the axes, the marks, the points, and the value label. The plot has one focus node. The active point
// is a state: hover, a tap, a scrub, and the keyboard use the same one.
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/open_surfaces.dart';
import '../../app/page_shown.dart';
import '../../base/drag.dart';
import '../../base/group_name.dart';
import '../../base/last_input.dart';
import '../../base/motion.dart';
import '../../base/press_keys.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import 'chart_boxes.dart';
import 'chart_layout.dart';
import 'chart_legend.dart';
import 'chart_look.dart';
import 'chart_model.dart';
import 'chart_motion.dart';
import 'chart_nodes.dart';
import 'chart_painter.dart';
import 'chart_points.dart';
import 'chart_value_label.dart';

/// What stays while the plot does not show, for example during a load.
class PlotMemory {
  /// The last point with the focus.
  PointAt? point;

  /// The marks started from the baseline. It occurs one time.
  bool hasEntered = false;
}

/// The plot with its axes and its texts.
class ChartPlot extends StatefulWidget {
  /// Makes the plot.
  const ChartPlot({
    super.key,
    required this.model,
    required this.title,
    required this.summary,
    required this.axisTitle,
    required this.isPhone,
    this.drawsLegend = true,
    required this.selected,
    required this.onSelected,
    required this.focusNode,
    required this.memory,
    this.autofocus = false,
  });

  /// The model.
  final ChartModel model;

  /// The name of the chart.
  final String title;

  /// The description of the chart.
  final String summary;

  /// The title of the value axis.
  final String? axisTitle;

  /// The layout of a phone: fewer labels at the axes.
  final bool isPhone;

  /// False: a legend is at a different place, for example in the header of a card.
  final bool drawsLegend;

  /// The selected point.
  final PointAt? selected;

  /// A press on a point.
  final ValueChanged<PointAt> onSelected;

  /// The one Tab stop.
  final FocusNode focusNode;

  /// The values that stay.
  final PlotMemory memory;

  /// True takes the focus at the start.
  final bool autofocus;

  @override
  State<ChartPlot> createState() => _ChartPlotState();
}

class _ChartPlotState extends State<ChartPlot> with TickerProviderStateMixin, FocusRingState<ChartPlot> {
  late final ChartMotion _motion;
  late final AnimationController _grow = AnimationController.unbounded(
    vsync: this,
    value: 1,
    animationBehavior: AnimationBehavior.preserve,
  );
  final ScrollController _scroll = ScrollController();
  final GlobalKey _marks = GlobalKey();

  late ChartLook _look;
  PlotLayout? _layout;
  double _minHeight = 0;

  /// The point below the pointer, and the point that a tap, a scrub, or the keyboard shows.
  PointAt? _hovered, _shown;
  PointAt? _active, _before;
  bool _isTouch = false;
  bool _hidden = false;
  bool _listens = false;

  ChartModel get _model => widget.model;

  /// The point with the focus: the last one, or the nearest one of its series. Before the first focus, it is the selected
  /// point or the first point.
  PointAt? get _stop => pointNear(_model, widget.memory.point) ?? _present(widget.selected) ?? firstPoint(_model);

  PointAt? _present(PointAt? at) => at != null && _model.valueAt(at) != null ? at : null;

  @override
  void initState() {
    super.initState();
    _motion = ChartMotion(
      vsync: this,
      goal: widget.model.positions,
      isStacked: widget.model.stacked,
      entrance: !widget.memory.hasEntered,
    );
    _scroll.addListener(_onScroll);
    // The node can have the focus before the plot shows, for example after a load.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.focusNode.hasFocus && !isFocused) focusChanged(true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _look = ChartLook.of(context);
    if (_layout?.look != _look) _freeLayout();
    final reduced = reducedMotionOf(context);
    if (!widget.memory.hasEntered) {
      widget.memory.hasEntered = true;
      _motion.start(height: _look.geometry.plotHeight, mono: _look.mono, reduced: reduced);
    } else if (reduced) {
      _motion.stop();
      _grow.value = 1;
    }
  }

  @override
  void didUpdateWidget(ChartPlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.model != _model ||
        oldWidget.axisTitle != widget.axisTitle ||
        oldWidget.isPhone != widget.isPhone ||
        oldWidget.drawsLegend != widget.drawsLegend) {
      _motion.goTo(
        _model.positions,
        stacked: _model.stacked,
        height: _layout?.plot.height ?? _look.geometry.plotHeight,
        mono: _look.mono,
        reduced: reducedMotionOf(context),
      );
      _freeLayout();
      _hovered = _present(_hovered);
      // A point that lost its value gives the focus to the nearest one of its series.
      if (_present(_shown) == null) _shown = _shown != null && isFocused ? _stop : null;
      _findActive();
    }
  }

  @override
  void dispose() {
    _setListens(false);
    _motion.dispose();
    _grow.dispose();
    _scroll.dispose();
    _freeLayout();
    super.dispose();
  }

  void _freeLayout() {
    _layout?.dispose();
    _layout = null;
  }

  PlotLayout _layoutFor(double width, double minHeight) {
    final last = _layout;
    if (last != null && last.width == width && _minHeight == minHeight) return last;
    _minHeight = minHeight;
    // The painters of the last frame can still have the old texts. They go away after this frame.
    if (last != null) WidgetsBinding.instance.addPostFrameCallback((_) => last.dispose());
    if (isFocused) {
      // The point with the focus stays in the part that shows, also when the width changes.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && isFocused) _reveal(_stop);
      });
    }
    final layout = _layout = _measure(width, minHeight);
    if (layout.scrolls && _isTouch && _hovered != null) {
      // A plot that starts to scroll has no scrub. The end of the drag does not come.
      WidgetsBinding.instance.addPostFrameCallback((_) => _endScrub());
    }
    return layout;
  }

  PlotLayout _measure(double width, double minHeight) => PlotLayout(
    model: _model,
    look: _look,
    width: width,
    minHeight: minHeight,
    axisTitle: widget.axisTitle,
    isPhone: widget.isPhone,
    drawsLegend: widget.drawsLegend,
  );

  double _heightFor(double width) {
    if (_layout case final layout? when layout.width == width && _minHeight == 0) return layout.height;
    final layout = _measure(width, 0);
    final height = layout.height;
    layout.dispose();
    return height;
  }

  /// Finds the active point again. The marker of a new one becomes larger.
  void _findActive() {
    final next = _hidden ? null : _present(_hovered) ?? _present(_shown);
    _setListens(next != null);
    if (next == _active) return;
    _before = _present(_active);
    _active = next;
    if (reducedMotionOf(context)) {
      _grow.value = 1;
    } else {
      _grow.value = 0;
      springTo(_grow, 1, _look.mono.spring.control);
    }
  }

  void _setListens(bool listens) {
    if (_listens == listens) return;
    _listens = listens;
    final manager = FocusManager.instance;
    listens ? manager.addEarlyKeyEventHandler(_onEscape) : manager.removeEarlyKeyEventHandler(_onEscape);
  }

  /// True below a dialog, a menu, or a different page. A chart in a dialog is not below it.
  bool get _isCovered {
    if (!isPageShown(context)) return true;
    final scope = FocusManager.instance.primaryFocus?.nearestScope;
    return OpenSurfaces.any && scope != null && !widget.focusNode.ancestors.contains(scope);
  }

  /// Escape hides the value label, also when the focus is out of the chart. The key does not go to a dialog around the
  /// chart. A surface above the chart gets the key first.
  KeyEventResult _onEscape(KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.escape || event is! KeyDownEvent || !mounted || _isCovered) {
      return KeyEventResult.ignored;
    }
    _change(() => _hidden = true);
    return KeyEventResult.handled;
  }

  void _change(VoidCallback change) {
    if (!mounted) return;
    setState(() {
      change();
      _findActive();
    });
  }

  void _emit() => emitMoment(context, MonoMoment.select, source: 'chart');

  @override
  void focusChanged(bool focused) {
    super.focusChanged(focused);
    _change(() {
      // After a press, the user did not ask for the value label of a new point: only the keyboard shows it.
      _shown = focused && showsRing ? _stop : null;
      if (focused) {
        _hidden = false;
        widget.memory.point = _stop;
      }
    });
    if (focused && showsRing) _reveal(_stop, inPage: true);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final keys = HardwareKeyboard.instance;
    if (event is KeyUpEvent || keys.isAltPressed || keys.isControlPressed || keys.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final from = _stop;
    if (from == null) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (pressKeys.contains(key)) {
      if (event is KeyDownEvent) _select(from);
      return KeyEventResult.handled;
    }
    if (!moveKeys.contains(key)) return KeyEventResult.ignored;
    _moveTo(nextPoint(_model, from, key, _look.direction) ?? from, from: from);
    return KeyEventResult.handled;
  }

  /// A key or a screen reader goes from a point to the point [to].
  void _moveTo(PointAt to, {PointAt? from}) {
    _change(() {
      // The keyboard is now the input. A pointer that rests on the plot does not keep its value label.
      _hovered = null;
      _isTouch = false;
      _hidden = false;
      widget.memory.point = _shown = to;
    });
    if (to == from) return;
    _reveal(to, inPage: true);
    _emit();
  }

  void _select(PointAt at) {
    _change(() {
      _hidden = false;
      widget.memory.point = _shown = at;
    });
    _emit();
    widget.onSelected(at);
  }

  /// A press of a screen reader. The point can be out of the part that shows.
  void _press(PointAt at) {
    _select(at);
    _reveal(at);
  }

  /// The point of [series] for a screen reader. All series are at the category of the last point.
  PointAt? _pointOf(int series) =>
      pointNear(_model, (series: series, index: (widget.memory.point ?? _present(widget.selected))?.index ?? 0));

  /// Moves a plot that scrolls until the bar shows. With [inPage], the page also scrolls to the point.
  void _reveal(PointAt? at, {bool inPage = false}) {
    final layout = _layout;
    if (at == null || layout == null || _model.valueAt(at) == null) return;
    if (layout.scrolls && _scroll.hasClients) {
      final column = layout.columnOf(at);
      final view = layout.plot.width;
      final room = _look.mono.space.x16.clamp(0.0, (view - column.width).clamp(0.0, double.infinity) / 2);
      final offset = _scroll.offset;
      final to = offset.clamp(
        (column.right + room - view).clamp(0.0, double.infinity),
        (column.left - room).clamp((column.right + room - view).clamp(0.0, double.infinity), double.infinity),
      );
      if (to != offset) _scroll.jumpTo(to.clamp(0.0, _scroll.position.maxScrollExtent));
    }
    if (inPage) _marks.currentContext?.findRenderObject()?.showOnScreen(rect: MarksPainter.targetIn(layout, at));
  }

  void _onScroll() {
    // A different bar is now below the pointer. The next movement tells which one.
    if (_hovered != null) _change(() => _hovered = null);
  }

  /// The point at a place in the drawing of the marks.
  PointAt? _pointAt(Offset place) {
    final layout = _layout!;
    final x = Mirror(_look, layout.contentWidth).x(place.dx - layout.margin);
    return nearestPoint(layout, Offset(x, place.dy - layout.margin));
  }

  void _hover(PointAt? at) {
    if (at == _hovered) return;
    _change(() {
      _hovered = at;
      _isTouch = false;
      if (at != null) _hidden = false;
    });
  }

  void _onTapUp(TapUpDetails details) {
    final at = _pointAt(details.localPosition);
    if (at == null) return;
    _isTouch = details.kind != PointerDeviceKind.mouse && details.kind != PointerDeviceKind.trackpad;
    // A press with a finger does not move the focus, thus the on-screen keyboard stays. A press with a mouse does.
    if (!_isTouch) widget.focusNode.requestFocus();
    _select(at);
  }

  void _scrub(Offset place) {
    final at = _pointAt(place);
    if (at == null || at == _active) return;
    _change(() {
      _isTouch = true;
      _hidden = false;
      _hovered = at;
    });
    _emit();
  }

  /// The value label stays after a scrub.
  void _endScrub() {
    final at = _hovered;
    _change(() {
      _hovered = null;
      if (at != null) widget.memory.point = _shown = at;
    });
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    // The title and the summary are the texts directly before the chart.
    label: shownBefore(widget.title),
    hint: shownBefore(widget.summary),
    child: Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      // The same node was out of the Tab order while the plot did not show.
      skipTraversal: false,
      includeSemantics: false,
      onFocusChange: focusChanged,
      onKeyEvent: _onKey,
      child: TapRegion(
        onTapOutside: (_) {
          if (_shown != null && !isFocused) _change(() => _shown = null);
        },
        child: KnownHeight(
          width: 2 * _look.geometry.plotMinWidth,
          heightFor: _heightFor,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.hasBoundedWidth ? constraints.maxWidth : 2 * _look.geometry.plotMinWidth;
              return _buildPlot(_layoutFor(width, constraints.minHeight));
            },
          ),
        ),
      ),
    ),
  );

  Widget _buildPlot(PlotLayout layout) {
    final PlotLayout(:plot, :margin, :scrolls) = layout;
    final size = MarksPainter.sizeOf(layout);
    final goal = _model.goal;
    final state = PointState(
      active: _active,
      before: _before,
      selected: _present(widget.selected),
      ring: showsRing ? _stop : null,
      focused: isFocused ? _stop : null,
    );
    final hasNodes = _model.points.length <= maxPointNodes;
    final Widget marks = MouseRegion(
      cursor: SystemMouseCursors.click,
      onHover: (event) => _hover(_pointAt(event.localPosition)),
      onExit: (_) => _hover(null),
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        gestures: {
          TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
            TapGestureRecognizer.new,
            (tap) => tap.onTapUp = _onTapUp,
          ),
          // In a plot that scrolls, a drag moves the plot, and only a tap selects.
          if (!scrolls)
            _ScrubRecognizer: GestureRecognizerFactoryWithHandlers<_ScrubRecognizer>(
              _ScrubRecognizer.new,
              (drag) => drag
                ..onStart = ((details) => _scrub(details.localPosition))
                ..onUpdate = ((details) => _scrub(details.localPosition))
                ..onEnd = ((_) => _endScrub())
                ..onCancel = (() => _hover(null)),
            ),
        },
        child: CustomPaint(
          key: _marks,
          size: size,
          painter: MarksPainter(layout: layout, motion: _motion, grow: _grow, state: state),
        ),
      ),
    );
    // The buttons of the points are in the box that scrolls, thus it goes to them.
    final points = Stack(
      children: [
        if (hasNodes)
          Positioned.fill(
            child: PointNodes(layout: layout, state: state, onPressed: _press),
          ),
        marks,
      ],
    );
    // The plot has its own layer. Thus a scroll of the page does not draw it again, and a finger on it draws only this plot.
    return RepaintBoundary(
      child: SizedBox(
        width: layout.width,
        height: layout.height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: ExcludeSemantics(
                child: CustomPaint(painter: AxisPainter(layout, showsLast: _active == null)),
              ),
            ),
            if (layout.legend case final legend?)
              PositionedDirectional(
                start: 0,
                top: 0,
                width: layout.width,
                height: legend.size.height,
                child: Semantics(
                  container: true,
                  sortKey: const OrdinalSortKey(0),
                  label: legendLabel(context, _model),
                ),
              ),
            if (goal != null)
              PositionedDirectional(
                start: plot.left + layout.goalRect!.left,
                top: plot.top + layout.goalRect!.top,
                width: layout.goalRect!.width,
                height: layout.goalRect!.height,
                child: Semantics(
                  container: true,
                  sortKey: const OrdinalSortKey(1),
                  label: '${goal.label} ${goal.value}',
                ),
              ),
            if (!hasNodes)
              PositionedDirectional(
                start: plot.left,
                top: plot.top,
                width: plot.width,
                height: plot.height,
                child: Semantics(
                  container: true,
                  explicitChildNodes: true,
                  sortKey: const OrdinalSortKey(2),
                  child: SeriesNodes(
                    model: _model,
                    state: state,
                    pointOf: _pointOf,
                    onMoved: _moveTo,
                    onPressed: _press,
                  ),
                ),
              ),
            PositionedDirectional(
              start: plot.left - margin,
              top: plot.top - margin,
              width: plot.width + 2 * margin,
              height: size.height,
              child: Semantics(
                container: true,
                explicitChildNodes: true,
                sortKey: const OrdinalSortKey(2),
                child: ExcludeSemantics(
                  excluding: !hasNodes,
                  child: scrolls
                      ? ClipRect(
                          clipper: _StartClipper(_scroll, margin, _look.direction),
                          child: SingleChildScrollView(
                            controller: _scroll,
                            scrollDirection: Axis.horizontal,
                            clipBehavior: Clip.none,
                            child: points,
                          ),
                        )
                      : points,
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: CustomPaint(
                    painter: TextsPainter(layout: layout, motion: _motion, scroll: _scroll, showsLast: _active == null),
                  ),
                ),
              ),
            ),
            if (_active case final active?)
              Positioned.fill(
                child: ValueLabel(layout: layout, at: active, scroll: _scroll, isTouch: _isTouch),
              ),
          ],
        ),
      ),
    );
  }
}

/// A scrub: a drag of a finger or of a pen along the axis. A movement that is mainly vertical scrolls the page.
class _ScrubRecognizer extends SidewaysDragRecognizer {
  _ScrubRecognizer();

  @override
  bool isPointerAllowed(PointerEvent event) =>
      event.kind != PointerDeviceKind.mouse &&
      event.kind != PointerDeviceKind.trackpad &&
      super.isPointerAllowed(event);
}

/// Cuts the bars before the value axis after the start of a scroll. At the start, the ring of the first bar has its space.
class _StartClipper extends CustomClipper<Rect> {
  _StartClipper(this.scroll, this.margin, this.direction) : super(reclip: scroll);

  final ScrollController scroll;
  final double margin;
  final TextDirection direction;

  @override
  Rect getClip(Size size) {
    final cut = offsetOf(scroll) > 0 ? margin : 0.0;
    return direction == TextDirection.ltr
        ? Rect.fromLTRB(cut, 0, size.width, size.height)
        : Rect.fromLTRB(0, 0, size.width - cut, size.height);
  }

  @override
  bool shouldReclip(_StartClipper oldClipper) =>
      oldClipper.scroll != scroll || oldClipper.margin != margin || oldClipper.direction != direction;
}

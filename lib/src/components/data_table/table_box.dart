import 'dart:ui' show SemanticsRole, clampDouble;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/scroll_behavior.dart';
import '../../base/focus_ring.dart';
import '../../base/last_input.dart';
import 'table_grid.dart';

/// The scroll positions of a [TableBox].
class TableBoxController {
  /// The position from the top.
  final ScrollController vertical = ScrollController(debugLabel: 'data table rows');

  /// The position from the start side.
  final ScrollController horizontal = ScrollController(debugLabel: 'data table columns');

  /// Shows the first row.
  void toTop() {
    if (vertical.hasClients) vertical.jumpTo(0);
  }

  /// Ends the two positions.
  void dispose() {
    vertical.dispose();
    horizontal.dispose();
  }
}

/// The box of the rows. It scrolls in the two directions, and it is a stop of Tab only while it scrolls: the arrow keys then
/// move it. At its top or its bottom, a drag goes on to the page.
class TableBox extends StatefulWidget {
  /// Makes the box.
  const TableBox({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.corners,
    required this.maxHeight,
    required this.revealGap,
    required this.caption,
    required this.columns,
    required this.rows,
  });

  /// The scroll positions.
  final TableBoxController controller;

  /// The node of the box. The code can always give it the focus.
  final FocusNode focusNode;

  /// The corners of the focus ring.
  final BorderRadius corners;

  /// The largest height.
  final double maxHeight;

  /// The space between the header and a control that gets the focus.
  final double revealGap;

  /// The name for a screen reader.
  final String caption;

  /// The columns.
  final List<GridColumn> columns;

  /// Makes the rows. The first one is the header.
  final List<Widget> Function(ViewportOffset horizontal) rows;

  @override
  State<TableBox> createState() => _TableBoxState();
}

class _TableBoxState extends State<TableBox> with FocusRingState {
  bool _scrolls = false;
  bool _hasFocus = false;

  /// The rows, and the scroll position that they follow. They stay the same widgets when only the focus or [_scrolls] changes, thus
  /// Flutter does not build all cells again.
  (ViewportOffset, List<Widget>)? _rows;

  List<Widget> _rowsFor(ViewportOffset horizontal) {
    if (_rows case (final last, final rows) when last == horizontal) return rows;
    final rows = widget.rows(horizontal);
    _rows = (horizontal, rows);
    return rows;
  }

  @override
  void didUpdateWidget(TableBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    _rows = null;
  }

  Iterable<ScrollPosition> get _positions => [
    for (final controller in [widget.controller.vertical, widget.controller.horizontal])
      if (controller.hasClients && controller.position.hasContentDimensions) controller.position,
  ];

  /// The notification comes after the layout.
  bool _onMetrics(ScrollMetricsNotification notification) {
    if (notification.depth > 1) return false;
    final scrolls = _positions.any((position) => position.maxScrollExtent > 0);
    if (scrolls != _scrolls) setState(() => _scrolls = scrolls);
    return false;
  }

  /// A finger that is at the end of the rows moves the page.
  bool _onOverscroll(OverscrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    final page = Scrollable.maybeOf(context, axis: Axis.vertical);
    if (page == null || page.axisDirection != AxisDirection.down) return false;
    final position = page.position;
    if (notification.dragDetails != null) {
      final to = position.pixels + notification.overscroll;
      position.jumpTo(clampDouble(to, position.minScrollExtent, position.maxScrollExtent));
    } else if (position is ScrollPositionWithSingleContext && notification.velocity != 0) {
      position.goBallistic(notification.velocity);
    }
    return false;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!node.hasPrimaryFocus || event is KeyUpEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isMetaPressed || keyboard.isControlPressed || keyboard.isAltPressed) return KeyEventResult.ignored;
    final TableBoxController(:vertical, :horizontal) = widget.controller;
    if (!vertical.hasClients || !horizontal.hasClients) return KeyEventResult.ignored;
    const step = 44.0;
    final page = vertical.position.viewportDimension - 2 * step;
    final side = Directionality.of(context) == TextDirection.ltr ? step : -step;
    final (controller, by) = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowDown => (vertical, step),
      LogicalKeyboardKey.arrowUp => (vertical, -step),
      LogicalKeyboardKey.arrowRight => (horizontal, side),
      LogicalKeyboardKey.arrowLeft => (horizontal, -side),
      LogicalKeyboardKey.pageDown => (vertical, page),
      LogicalKeyboardKey.pageUp => (vertical, -page),
      LogicalKeyboardKey.space => (vertical, keyboard.isShiftPressed ? -page : page),
      LogicalKeyboardKey.home => (vertical, double.negativeInfinity),
      LogicalKeyboardKey.end => (vertical, double.infinity),
      _ => (null, 0.0),
    };
    if (controller == null) return KeyEventResult.ignored;
    final position = controller.position;
    final to = clampDouble(position.pixels + by, position.minScrollExtent, position.maxScrollExtent);
    // At the end of the box, the key moves the page.
    if (to == position.pixels) return KeyEventResult.ignored;
    position.jumpTo(to);
    return KeyEventResult.handled;
  }

  /// On a computer, the scrollbar also shows at rest: the box can end between two rows, and nothing else tells that more rows
  /// follow.
  Widget _withBar(Widget rows) {
    final behavior = ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      TargetPlatform.linux || TargetPlatform.macOS || TargetPlatform.windows => ScrollConfiguration(
        behavior: behavior.copyWith(scrollbars: false),
        child: ThinScrollbar(controller: widget.controller.vertical, always: true, child: rows),
      ),
      _ => rows,
    };
  }

  @override
  Widget build(BuildContext context) => FocusTraversalGroup(
    policy: OrderedTraversalPolicy(),
    child: FocusTraversalOrder(
      order: const NumericFocusOrder(double.negativeInfinity),
      child: Focus(
        focusNode: widget.focusNode,
        skipTraversal: !_scrolls,
        includeSemantics: false,
        onFocusChange: (_) {
          setState(() => _hasFocus = widget.focusNode.hasPrimaryFocus);
          focusChanged(_hasFocus);
        },
        onKeyEvent: _onKey,
        child: FocusRing(
          show: showsRing,
          form: FocusRingForm.inside,
          corners: widget.corners,
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: _onMetrics,
            child: NotificationListener<OverscrollNotification>(
              onNotification: _onOverscroll,
              child: _withBar(
                TwoDimensionalScrollable(
                  verticalDetails: ScrollableDetails.vertical(
                    controller: widget.controller.vertical,
                    physics: const ClampingScrollPhysics(),
                  ),
                  horizontalDetails: ScrollableDetails(
                    direction: Directionality.of(context) == TextDirection.ltr
                        ? AxisDirection.right
                        : AxisDirection.left,
                    controller: widget.controller.horizontal,
                    physics: const ClampingScrollPhysics(),
                  ),
                  viewportBuilder: (context, vertical, horizontal) => Semantics(
                    container: true,
                    explicitChildNodes: true,
                    role: SemanticsRole.table,
                    label: widget.caption,
                    focused: _hasFocus,
                    child: TableGrid(
                      vertical: vertical,
                      horizontal: horizontal,
                      columns: widget.columns,
                      maxHeight: widget.maxHeight,
                      revealGap: widget.revealGap,
                      rows: _rowsFor(horizontal),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

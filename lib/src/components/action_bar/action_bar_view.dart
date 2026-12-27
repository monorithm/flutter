import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../app/toast_layer.dart';
import '../../base/bottom_edge.dart';
import '../../base/in_view.dart';
import '../../base/side_clip.dart';
import '../../base/written_text.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import 'action_bar.dart';

/// Content that scrolls, with a [MonoActionBar] that stays at the bottom edge.
///
/// ```dart
/// MonoActionBarView(
///   bar: MonoActionBar(primary: save, secondary: [cancel]),
///   child: const OrderFields(),
/// )
/// ```
///
/// - The bar stays above the on-screen keyboard, the bottom safe area, and the tab bar. In a panel that does not go to the
///   bottom edge of the window, it moves up only by the part of the panel that they cover.
/// - When less than 320 px of the window are free, for example on a phone in landscape with an open keyboard, the bar is at
///   the end of the content.
/// - The control with the focus, and the line that the user writes, never go below the bar.
class MonoActionBarView extends StatefulWidget {
  /// Shows [child] above [bar].
  MonoActionBarView({
    super.key,
    required this.bar,
    this.flush = false,
    this.maxWidth,
    this.controller,
    required Widget child,
  }) : slivers = [
         SliverToBoxAdapter(
           child: _Limited(maxWidth: maxWidth, child: child),
         ),
       ];

  /// Shows slivers above [bar], for example a long list.
  const MonoActionBarView.slivers({
    super.key,
    required this.bar,
    this.flush = false,
    this.controller,
    required this.slivers,
  }) : maxWidth = null;

  /// The bar.
  final MonoActionBar bar;

  /// True in a page with the margin of the app shell: the bar has no padding at its sides, thus the actions align with the
  /// content. The fill and the line go over the margin.
  final bool flush;

  /// The largest width of the content and of the actions, at the start side. The fill and the line keep the full width.
  final double? maxWidth;

  /// Controls the scroll of the content.
  final ScrollController? controller;

  /// The content.
  final List<Widget> slivers;

  @override
  State<MonoActionBarView> createState() => _MonoActionBarViewState();
}

class _MonoActionBarViewState extends State<MonoActionBarView> {
  final GlobalKey _bar = GlobalKey();
  final GlobalKey _content = GlobalKey();

  /// The height of the bar with no part for the safe area or the keyboard.
  double _barHeight = 0;

  /// The distance from the bottom edge of this view to the bottom edge of the window, at a height of the keyboard.
  double _below = 0;
  double _belowKeyboard = 0;

  /// True in a sheet, which moves up together with the keyboard.
  bool _followsKeyboard = false;

  /// The space at each side of a column in the middle of a wide page. Null: this view has the width of the page.
  double? _side;

  double _covered = 0;
  double? _viewport;
  int _pointers = 0;
  bool _revealsLater = false;
  bool _measures = false;
  ScrollPosition? _page;
  Animation<double>? _route;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final page = Scrollable.maybeOf(context)?.position;
    if (page != _page) {
      _page?.removeListener(_measure);
      _page = page?..addListener(_measure);
    }
    final route = ModalRoute.of(context)?.animation;
    if (route != _route) {
      _route?.removeStatusListener(_onRoute);
      _route = route?..addStatusListener(_onRoute);
    }
  }

  void _onRoute(AnimationStatus status) => _measure();

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocus);
    _page?.removeListener(_measure);
    _route?.removeStatusListener(_onRoute);
    super.dispose();
  }

  // The place of the view is known only after the layout.
  void _measure() {
    if (_measures || !mounted) return;
    _measures = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _measures = false;
        if (mounted) _read();
      })
      ..ensureVisualUpdate();
  }

  void _read() {
    final view = context.findRenderObject()! as RenderBox;
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final below = math.max<double>(0, media.size.height - view.localToGlobal(Offset(0, view.size.height)).dy);
    final bar = _bar.currentContext?.findRenderObject() as RenderBox?;
    final barHeight = bar == null ? 0.0 : math.max<double>(0, bar.size.height - _covered);
    final page = Navigator.maybeOf(context)?.context.findRenderObject();
    final margin = MonoWindow.of(context).pageMargin;
    double? side;
    if (widget.flush && page is RenderBox && page.hasSize) {
      final left = view.localToGlobal(Offset.zero, ancestor: page).dx;
      final right = page.size.width - left - view.size.width;
      // A column with something next to it is not in the middle, and its bar keeps the normal margin.
      if (left > margin + 1 && (left - right).abs() <= 1) side = left;
    }
    if ((below - _below).abs() < 0.5 &&
        keyboard == _belowKeyboard &&
        (barHeight - _barHeight).abs() < 0.5 &&
        side == _side) {
      return;
    }
    setState(() {
      _side = side;
      if (keyboard != _belowKeyboard) {
        _followsKeyboard = (below - _below - (keyboard - _belowKeyboard)).abs() < 1;
      }
      _below = below;
      _belowKeyboard = keyboard;
      _barHeight = barHeight;
    });
  }

  bool get _hasFocus {
    final place = primaryFocus?.context;
    final content = _content.currentContext;
    if (place == null || !place.mounted || content == null) return false;
    var isHere = false;
    place.visitAncestorElements((element) => !(isHere = element == content));
    return isHere;
  }

  void _onFocus() {
    // A text field brings itself into view, with its label and its message.
    if (_hasFocus && WrittenText.focused == null) _reveal();
  }

  EditableTextState? get _entry => primaryFocus?.context?.findAncestorStateOfType<EditableTextState>();

  /// Scrolls the control with the focus above the bar. During a press it waits, thus the press operates the correct control.
  void _reveal({bool animate = true}) {
    if (_pointers > 0) {
      _revealsLater = true;
      return;
    }
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted || !_hasFocus) return;
        // The rich text editor brings its line into view itself.
        if (WrittenText.focused?.lineOfCaret != null) return;
        bringIntoView(primaryFocus!.context!, animate: animate);
        final entry = _entry;
        // The line that the user writes can be at the end of a high field.
        final selection = entry?.textEditingValue.selection;
        if (selection != null && selection.isValid) entry!.bringIntoView(selection.extent);
      })
      ..ensureVisualUpdate();
  }

  void _onPointerEnd(PointerEvent event) {
    _pointers = math.max(0, _pointers - 1);
    if (_pointers > 0 || !_revealsLater) return;
    _revealsLater = false;
    _reveal();
  }

  bool _onMetrics(ScrollMetricsNotification notification) {
    if (notification.depth > 0) return false;
    final viewport = notification.metrics.viewportDimension;
    // The bar or the keyboard became higher.
    if (_viewport != null && viewport < _viewport! - 0.5) _reveal(animate: false);
    _viewport = viewport;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final below = _below + (_followsKeyboard ? keyboard - _belowKeyboard : 0);
    final edge = BottomEdge.of(context);
    final covered = math.max<double>(0, edge - math.max(0, below));
    final free = MediaQuery.sizeOf(context).height - keyboard;
    final isLow = free < ActionBarGeometry(mono).barMinWindowHeight;
    // In a low window, the keyboard makes the view smaller, and the safe area is at the end of the content.
    _covered = isLow && keyboard > 0 ? 0 : covered;
    _measure();
    final bar = _Bar(
      key: _bar,
      flush: widget.flush,
      margin: widget.flush ? _side ?? MonoWindow.of(context).pageMargin : 0,
      covered: _covered,
      child: _Limited(maxWidth: widget.maxWidth, child: widget.bar),
    );
    // The distance from the bottom edge of the window to the top edge of the bar. A bar in the middle of the window, for example
    // in a dialog, needs no space.
    final isAtEdge = !isLow && _barHeight > 0 && below <= edge + 1;
    final top = math.max<double>(0, below) + _covered + _barHeight;
    return ToastSpace(
      bottom: isAtEdge ? math.max(0, top - MediaQuery.viewPaddingOf(context).bottom) : 0,
      child: Listener(
        onPointerDown: (_) => _pointers++,
        onPointerUp: _onPointerEnd,
        onPointerCancel: _onPointerEnd,
        child: NotificationListener<SizeChangedLayoutNotification>(
          onNotification: (_) {
            _measure();
            return false;
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: BottomEdge(
                  barsAboveKeyboard: isLow ? 0 : _barHeight,
                  child: NotificationListener<ScrollMetricsNotification>(
                    onNotification: _onMetrics,
                    child: MediaQuery.removePadding(
                      context: context,
                      removeBottom: true,
                      // Else Tab would go to the bar between two controls, when the second one is behind the bar.
                      child: FocusTraversalGroup(
                        child: SideClip(
                          enabled: widget.flush,
                          child: CustomScrollView(
                            key: _content,
                            controller: widget.controller,
                            clipBehavior: widget.flush ? Clip.none : Clip.hardEdge,
                            slivers: [
                              ...widget.slivers,
                              if (isLow) SliverToBoxAdapter(child: bar),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (!isLow) bar,
              if (isLow && keyboard > 0) SizedBox(height: covered),
            ],
          ),
        ),
      ),
    );
  }
}

/// A child at the start side with a largest width.
class _Limited extends StatelessWidget {
  const _Limited({required this.maxWidth, required this.child});

  final double? maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (maxWidth) {
    null => child,
    final maxWidth => Align(
      alignment: AlignmentDirectional.topStart,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    ),
  };
}

/// The bar with its fill, its line, and the space for the safe area or for the keyboard. The fill and the line go over the
/// [margin] at each side. In the middle of a wide page, they go to its edges, else the user sees a box there.
class _Bar extends StatelessWidget {
  const _Bar({super.key, required this.flush, required this.margin, required this.covered, required this.child});

  final bool flush;
  final double margin;
  final double covered;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final line = ActionBarGeometry(mono).barLineWidth;
    final padding = mono.space.x4;
    return CustomPaint(
      painter: _BarPainter(fill: mono.color.surface, line: mono.color.lineSubtle, lineWidth: line, margin: margin),
      child: Padding(
        padding: EdgeInsets.fromLTRB(flush ? 0 : padding, line + padding, flush ? 0 : padding, padding + covered),
        child: SizeChangedLayoutNotifier(child: child),
      ),
    );
  }
}

/// Paints the fill and the line, also over the [margin] of the page. A larger box would make the page wider.
class _BarPainter extends CustomPainter {
  const _BarPainter({required this.fill, required this.line, required this.lineWidth, required this.margin});

  final Color fill;
  final Color line;
  final double lineWidth;
  final double margin;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Rect.fromLTRB(-margin, 0, size.width + margin, size.height);
    canvas
      ..drawRect(area, Paint()..color = fill)
      ..drawRect(area.topLeft & Size(area.width, lineWidth), Paint()..color = line);
  }

  @override
  bool shouldRepaint(_BarPainter oldDelegate) =>
      fill != oldDelegate.fill ||
      line != oldDelegate.line ||
      lineWidth != oldDelegate.lineWidth ||
      margin != oldDelegate.margin;
}

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../app/toast_layer.dart';
import '../../base/bottom_edge.dart';
import '../../base/in_view.dart';
import '../../base/side_clip.dart';
import '../../base/tab_order.dart';
import '../../base/text_style.dart';
import '../../base/written_text.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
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
///   the end of the content. It is also there when it leaves no space for a text field above it, for example on a small phone
///   with large text and an open keyboard.
/// - The control with the focus, and the line that the user writes, never go below the bar. A toast shows above the bar.
/// - On a phone in landscape, the actions stay out of the camera area at the side, and the fill goes below it. The content
///   keeps out of this area itself, for example in a [SafeArea].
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

/// The view of a page with a margin of its own. The scroll view goes from edge to edge, thus the margin scrolls too. The slivers
/// have the margin themselves.
class PageActionBarView extends MonoActionBarView {
  /// Shows [slivers] above [bar].
  const PageActionBarView({
    super.key,
    required super.bar,
    required this.sides,
    required this.contentKey,
    super.controller,
    required super.slivers,
  }) : super.slivers();

  /// The scroll view of a page, with an action bar and with none. With the same [key], the page keeps its content, the place of
  /// the scroll, and the focus when the bar comes or goes.
  ///
  /// A list in the page does not get the controller of the page.
  static Widget scrollView({required Key key, ScrollController? controller, required List<Widget> slivers}) =>
      PrimaryScrollController.none(
        key: key,
        child: CustomScrollView(
          controller: controller,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: slivers,
        ),
      );

  /// The key of the scroll view.
  final GlobalKey contentKey;

  /// The space next to the actions: the margin of the page with the safe area.
  final EdgeInsets sides;
}

class _MonoActionBarViewState extends State<MonoActionBarView> {
  final GlobalKey _bar = GlobalKey();
  final GlobalKey _ownContent = GlobalKey();
  final PageTabOrder _tabOrder = PageTabOrder();

  GlobalKey get _content => switch (widget) {
    PageActionBarView(:final contentKey) => contentKey,
    _ => _ownContent,
  };

  /// The height of the bar with no part for the safe area or the keyboard.
  double _barHeight = 0;

  /// The distance from the bottom edge of this view to the bottom edge of the window, at a height of the keyboard. It is
  /// negative for a view that goes out of the window.
  double _below = 0;
  double _belowKeyboard = 0;

  /// True in a sheet, which always ends above the keyboard.
  bool _isInSheet = false;

  /// True in each surface that moves up together with the keyboard.
  bool _followsKeyboard = false;

  /// The space between this view and the sides of the page.
  EdgeInsets _sides = EdgeInsets.zero;

  /// The part of this space that has the fill of a [MonoActionBarView.flush] bar. Null before the first layout.
  EdgeInsets? _margins;

  /// The height of this view, and the height of the content without the bar.
  double _height = 0;
  double _length = 0;

  /// True when the bar leaves no space for a text field above it.
  bool _isCrowded = false;

  /// True when the bar is at the end of the content. [_wasLow] is the value of the last frame.
  bool _isLow = false;
  bool? _wasLow;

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
    // An action or a field with the focus stays in view when the bar goes to a different place.
    if (_isLow != (_wasLow ?? _isLow)) _reveal(animate: false);
    _wasLow = _isLow;
    final view = context.findRenderObject()! as RenderBox;
    // The page is below a different page from its first frame. The view measures again when it is built for the screen.
    if (!view.hasSize) return;
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final bar = _bar.currentContext?.findRenderObject() as RenderBox?;
    final barHeight = bar == null ? 0.0 : math.max<double>(0, bar.size.height - _covered);
    _isInSheet = BottomEdge.isInSurface(view);
    // The distance of a bar that is out of the window has no effect. Thus a scroll of the page around it builds nothing.
    final below = math.max(_isInSheet ? keyboard : -barHeight, media.size.height - BottomEdge.bottomOf(view));
    // A page of a swipe that stays alive out of view has no place: the number is NaN. The last measures stay.
    if (below.isNaN) return;
    _height = view.size.height;
    if (_scroll case final scroll? when scroll.hasContentDimensions) _length = _lengthOf(scroll, barHeight);
    final isCrowded = _crowds(barHeight, math.max(0, BottomEdge.of(context) - math.max(0, below)));
    final (sides, margins) = _readSides(view);
    if ((below - _below).abs() < 0.5 &&
        keyboard == _belowKeyboard &&
        (barHeight - _barHeight).abs() < 0.5 &&
        isCrowded == _isCrowded &&
        sides == _sides &&
        margins == _margins) {
      return;
    }
    setState(() {
      _sides = sides;
      _margins = margins;
      if (keyboard != _belowKeyboard) {
        _followsKeyboard = (below - _below - (keyboard - _belowKeyboard)).abs() < 1;
      }
      _below = below;
      _belowKeyboard = keyboard;
      _barHeight = barHeight;
    });
  }

  /// The height of the content without a bar at its end.
  double _lengthOf(ScrollMetrics scroll, double bar) =>
      scroll.viewportDimension + scroll.maxScrollExtent - (_isLow ? bar + _covered : 0);

  ScrollPosition? get _scroll {
    ScrollPosition? scroll;
    void visit(Element part) {
      if (part case StatefulElement(state: final ScrollableState state)) {
        scroll = state.position;
      } else {
        part.visitChildElements(visit);
      }
    }

    _content.currentContext?.visitChildElements(visit);
    return scroll;
  }

  /// True when a bar with the height [bar] leaves no space for a text field with one line of its label. The field has the
  /// space around it with which it comes into view. Content that shows fully above the bar needs no more space.
  bool _crowds(double bar, double covered) {
    final space = _height - covered - bar;
    // Before the first layout, the height is not known.
    if (_height == 0 || _length <= space + 0.5) return false;
    final mono = context.mono;
    final field = TextFieldGeometry(mono);
    final scaler = MediaQuery.textScalerOf(context);
    double lineOf(MonoTextSize size) {
      final style = textStyleOf(context, size);
      return scaler.scale(style.fontSize!) * style.height!;
    }

    final entry = math.max(mono.size.controlMd, lineOf(MonoTextSize.body) + 2 * field.inputBorder);
    final least = lineOf(MonoTextSize.small) + field.labelGap + entry + 2 * mono.space.x4;
    // The bar does not jump when a height changes by some pixels.
    return space < least + (_isCrowded ? mono.space.x4 : 0);
  }

  /// The space at the sides of [view], and the part of it that has the fill of the bar. A motion or a swipe moves the page, thus
  /// the place in the page counts, and not the place in the window.
  (EdgeInsets, EdgeInsets) _readSides(RenderBox view) {
    final place = ModalRoute.of(context)?.subtreeContext;
    final safe = (place ?? context).getInheritedWidgetOfExactType<MediaQuery>()?.data.viewPadding ?? EdgeInsets.zero;
    final route = place?.findRenderObject() as RenderBox?;
    var page = view;
    for (RenderObject? part = view; page != route && part != null; part = part.parent) {
      if (part is RenderViewportBase && part.axis == Axis.horizontal) break;
      if (part is RenderBox) page = part;
    }
    final margin = MonoWindow.of(context).pageMargin;
    final left = math.max<double>(0, view.localToGlobal(Offset.zero, ancestor: page).dx);
    final right = math.max<double>(0, page.size.width - left - view.size.width);
    // A column in the middle of a wide page has the fill up to the two edges. With something next to the column, the fill
    // covers only the normal margin.
    final isInMiddle = (left - safe.left - right + safe.right).abs() <= 1;
    double fill(double space, double safe) => isInMiddle || space - safe <= margin + 1 ? space : margin;
    return (
      EdgeInsets.only(left: left, right: right), // ignore-rule: sides of the device
      EdgeInsets.only(left: fill(left, safe.left), right: fill(right, safe.right)), // ignore-rule: sides of the device
    );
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
    final before = _viewport ?? viewport;
    _viewport = viewport;
    // A part of the app below this view can come or go, or the content becomes longer, and nothing builds this view.
    if (viewport != before || (_lengthOf(notification.metrics, _barHeight) - _length).abs() > 0.5) _measure();
    // The bar or the keyboard became higher.
    if (viewport < before - 0.5) _reveal(animate: false);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final below = _below + (_isInSheet || _followsKeyboard ? keyboard - _belowKeyboard : 0);
    final edge = BottomEdge.of(context);
    final covered = math.max<double>(0, edge - math.max(0, below));
    // In the same frame in which the keyboard opens. Else the text field goes to a place for the small space.
    _isCrowded = _crowds(_barHeight, covered);
    final free = MediaQuery.sizeOf(context).height - keyboard;
    final isLow = _isLow = _isCrowded || free < ActionBarGeometry(mono).barMinWindowHeight;
    // With the bar at the end of the content, the keyboard makes the view smaller, and the safe area is below the bar.
    _covered = isLow && keyboard > 0 ? 0 : covered;
    _measure();
    final safe = MediaQuery.viewPaddingOf(context);
    final padding = widget.flush ? 0.0 : mono.space.x4;
    final sides = switch (widget) {
      PageActionBarView(:final sides) => sides,
      // The space next to this view can be in the camera area.
      _ => EdgeInsets.only(
        left: padding + math.max(0, safe.left - _sides.left), // ignore-rule: sides of the device
        right: padding + math.max(0, safe.right - _sides.right), // ignore-rule: sides of the device
      ),
    };
    final bar = _Bar(
      key: _bar,
      padding: sides + EdgeInsets.only(top: mono.space.x4, bottom: mono.space.x4 + _covered),
      margins: widget.flush
          ? _margins ?? EdgeInsets.symmetric(horizontal: MonoWindow.of(context).pageMargin)
          : EdgeInsets.zero,
      child: _Limited(maxWidth: widget.maxWidth, child: widget.bar),
    );
    final slivers = [...widget.slivers, if (isLow) SliverToBoxAdapter(child: bar)];
    return ToastSpace(
      bottom: isLow ? 0 : _toastSpace(below, edge),
      child: Listener(
        onPointerDown: (_) => _pointers++,
        onPointerUp: _onPointerEnd,
        onPointerCancel: _onPointerEnd,
        child: NotificationListener<SizeChangedLayoutNotification>(
          onNotification: (_) {
            _measure();
            return false;
          },
          child: CustomMultiChildLayout(
            delegate: _ViewLayout(end: isLow && keyboard > 0 ? covered : 0),
            children: [
              LayoutId(
                id: _Part.content,
                child: BottomEdge(
                  barsAboveKeyboard: isLow ? 0 : _barHeight,
                  child: NotificationListener<ScrollMetricsNotification>(
                    onNotification: _onMetrics,
                    child: MediaQuery.removePadding(
                      context: context,
                      removeBottom: true,
                      // Else Tab would go to the bar between two controls, when the second one is behind the bar.
                      child: FocusTraversalGroup(
                        policy: _tabOrder,
                        child: SideClip(
                          enabled: widget.flush,
                          child: widget is PageActionBarView
                              ? PageActionBarView.scrollView(
                                  key: _content,
                                  controller: widget.controller,
                                  slivers: slivers,
                                )
                              : CustomScrollView(
                                  key: _content,
                                  controller: widget.controller,
                                  clipBehavior: widget.flush ? Clip.none : Clip.hardEdge,
                                  slivers: slivers,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (!isLow) LayoutId(id: _Part.bar, child: bar),
            ],
          ),
        ),
      ),
    );
  }

  /// The space of the bar for the toasts: the distance from its top edge to the safe area of the window. A bar that has space
  /// for a toast below it needs no space, for example in the middle of the window.
  double _toastSpace(double below, double edge) {
    final window = ToastLayer.maybeOf(context)?.context.getInheritedWidgetOfExactType<MediaQuery>()?.data;
    final safe = window?.viewPadding.bottom ?? 0;
    // A `Scaffold` ends its body above the keyboard, and tells the body nothing about it.
    final keyboard = window?.viewInsets.bottom ?? 0;
    final mono = context.mono;
    final toast = ToastGeometry(mono);
    final toastHeight = toast.discSize + 2 * toast.containerPaddingBlock + 2 * mono.space.x4;
    if (_barHeight == 0 || below - math.max(edge, math.max(safe, keyboard)) >= mono.size.tabBar + toastHeight) return 0;
    return math.max(0, below + _covered + _barHeight - safe);
  }
}

enum _Part { content, bar }

/// Puts the bar at the bottom edge, and the content above it. A bar that is higher than the view goes out at its bottom edge for
/// one frame, and it is not an error: then the bar goes to the end of the content.
class _ViewLayout extends MultiChildLayoutDelegate {
  _ViewLayout({required this.end});

  /// The height at the bottom edge that stays free when there is no bar.
  final double end;

  @override
  void performLayout(Size size) {
    final hasBar = hasChild(_Part.bar);
    final bar = hasBar ? layoutChild(_Part.bar, BoxConstraints.tightFor(width: size.width)).height : end;
    final height = math.max<double>(0, size.height - bar);
    layoutChild(_Part.content, BoxConstraints.tight(Size(size.width, height)));
    if (hasBar) positionChild(_Part.bar, Offset(0, height));
  }

  @override
  bool shouldRelayout(_ViewLayout oldDelegate) => end != oldDelegate.end;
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

/// The bar with its fill and its line, which also go over the [margins] of the page at the sides. In the middle of a wide page,
/// they go to its edges, else the user sees a box there.
class _Bar extends StatelessWidget {
  const _Bar({super.key, required this.padding, required this.margins, required this.child});

  /// The space around the actions, with the safe area or the keyboard at the bottom.
  final EdgeInsets padding;
  final EdgeInsets margins;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final line = ActionBarGeometry(mono).barLineWidth;
    return CustomPaint(
      painter: _BarPainter(fill: mono.color.surface, line: mono.color.lineSubtle, lineWidth: line, margins: margins),
      child: Padding(
        padding: padding + EdgeInsets.only(top: line),
        child: SizeChangedLayoutNotifier(child: child),
      ),
    );
  }
}

/// Paints the fill and the line, also over the [margins] of the page. A larger box would make the page wider.
class _BarPainter extends CustomPainter {
  const _BarPainter({required this.fill, required this.line, required this.lineWidth, required this.margins});

  final Color fill;
  final Color line;
  final double lineWidth;
  final EdgeInsets margins;

  @override
  void paint(Canvas canvas, Size size) {
    final area = margins.inflateRect(Offset.zero & size);
    canvas
      ..drawRect(area, Paint()..color = fill)
      ..drawRect(area.topLeft & Size(area.width, lineWidth), Paint()..color = line);
  }

  @override
  bool shouldRepaint(_BarPainter oldDelegate) =>
      fill != oldDelegate.fill ||
      line != oldDelegate.line ||
      lineWidth != oldDelegate.lineWidth ||
      margins != oldDelegate.margins;
}

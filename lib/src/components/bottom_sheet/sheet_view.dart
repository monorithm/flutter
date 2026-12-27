import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../app/toast_layer.dart';
import '../../base/anchored_surface.dart';
import '../../base/bottom_edge.dart';
import '../../base/drag.dart';
import '../../base/focus_ring.dart';
import '../../base/last_input.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/tab_order.dart';
import '../../base/text_style.dart';
import '../../base/written_text.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'sheet_engine.dart';
import 'sheet_frame.dart';
import 'sheet_scroll.dart';
import 'sheet_snap.dart';

/// The parts of a sheet around its content: the handle, the header, the scroll, and the footer. A route or a persistent sheet
/// owns the [engine].
class SheetView extends StatefulWidget {
  /// Shows the parts of one sheet.
  const SheetView({
    super.key,
    required this.engine,
    required this.source,
    this.isSide = false,
    this.isPersistent = false,
    this.isSingle = false,
    this.isDialog = false,
    this.openerPlace,
    this.resizeLabel,
    this.onHandleDown,
    this.header,
    this.scrolls = true,
    this.padding,
    required this.content,
    this.footer,
    this.titleNode,
  });

  /// The place of the sheet.
  final SheetEngine engine;

  /// The id of the contract, for the moments of the handle.
  final String source;

  /// True for a side sheet: it has no handle and no drag.
  final bool isSide;

  /// True adds the snap point Peek.
  final bool isPersistent;

  /// True gives one snap point at the height of the content. The handle is then only a picture.
  final bool isSingle;

  /// True for a dialog: a toast is above the full sheet, also when the text of the dialog scrolls.
  final bool isDialog;

  /// The place of the control that opened the sheet, in the window. On a foldable, a bottom sheet stays on this side of the
  /// fold. With null, it is on the end side.
  final Rect? openerPlace;

  /// The name of the handle.
  final String? resizeLabel;

  /// The down arrow and the action Collapse at the lowest snap point. Null for a sheet that never closes.
  final VoidCallback? onHandleDown;

  /// The part below the handle. A drag on it moves the sheet.
  final Widget? header;

  /// False: [content] has its own scroll view, which uses the primary scroll controller.
  final bool scrolls;

  /// The space around the content when [scrolls] is true. The default is 8 px at the top, and 16 px at the other edges.
  final EdgeInsetsGeometry? padding;

  /// The content.
  final Widget content;

  /// The part at the bottom edge of the screen.
  final Widget? footer;

  /// The focus of the title. It gets the focus when the handle goes away.
  final FocusNode? titleNode;

  @override
  State<SheetView> createState() => _SheetViewState();
}

class _SheetViewState extends State<SheetView> {
  final GlobalKey _frameKey = GlobalKey();
  final FocusNode _handleNode = FocusNode(debugLabel: 'sheet handle');
  final PageTabOrder _tabOrder = PageTabOrder();
  late final OrderedTraversalPolicy _partOrder = OrderedTraversalPolicy(
    secondary: _tabOrder,
    requestFocusCallback: showFocused,
  );
  late final Map<Type, Action<Intent>> _actions = {ScrollIntent: _ScrollKeys(this)};
  late SheetScrollController _scroll = SheetScrollController(widget.engine);
  FocusNode? _seen;
  bool _footerHasFocus = false;

  /// True while the sheet has one snap point.
  bool _hasOnePoint = false;
  double _keyboard = 0;

  /// The place of the area of the sheet in the window: it can be above a tab bar, or next to a rail. Null before the layout.
  Rect? _area;

  RenderSheetFrame? get _frame => _frameKey.currentContext?.findRenderObject() as RenderSheetFrame?;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_focusChanged);
    _listen(widget.engine);
  }

  void _listen(SheetEngine engine) {
    engine.hasOnePoint.addListener(_pointsChanged);
    _hasOnePoint = engine.hasOnePoint.value;
  }

  void _pointsChanged() {
    setState(() => _hasOnePoint = widget.engine.hasOnePoint.value);
    if (!_hasHandle && _handleNode.hasFocus) widget.titleNode?.requestFocus();
  }

  /// False when a press, a key, and a screen reader can do nothing with the handle. A drag still operates.
  bool get _hasHandle => !widget.isSide && !widget.isSingle && !(_hasOnePoint && widget.onHandleDown == null);

  @override
  void didUpdateWidget(SheetView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.engine != widget.engine) {
      _scroll.dispose();
      _scroll = SheetScrollController(widget.engine);
      oldWidget.engine.hasOnePoint.removeListener(_pointsChanged);
      _listen(widget.engine);
    }
    // The handle goes away with the focus: the title gets it.
    if (widget.isSide && !oldWidget.isSide && _handleNode.hasFocus) widget.titleNode?.requestFocus();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A route has the area of its navigator, which has a layout before the sheet opens.
    _area ??= widget.isPersistent ? null : _placeOf(Overlay.maybeOf(context)?.context.findRenderObject());
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    if (keyboard != _keyboard) {
      _keyboard = keyboard;
      _centerFieldLater();
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_focusChanged);
    widget.engine.hasOnePoint.removeListener(_pointsChanged);
    _handleNode.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // The focus.

  static WrittenText? _fieldOf(FocusNode? node) {
    final field = WrittenText.of(node);
    return field == null || field.isReadOnly ? null : field;
  }

  void _focusChanged() {
    final node = FocusManager.instance.primaryFocus;
    if (node == _seen) return;
    _seen = node;
    final box = node?.context?.findRenderObject();
    final frame = _frame;
    // A list that opens from the sheet is not in the frame.
    if (box is! RenderBox || !box.attached || !box.hasSize || frame == null || !frame.has(box)) return;
    if (_fieldOf(node) != null) {
      // A field opens the keyboard, and the sheet goes to Full.
      widget.engine.showHeight(double.infinity);
      _centerFieldLater();
    } else if (LastInput.isKey && frame.hasInContent(box)) {
      frame.showContent(frame.placeInContent(box).bottom);
    }
  }

  void _centerFieldLater() {
    if (_keyboard > 0) WidgetsBinding.instance.addPostFrameCallback((_) => _centerField());
  }

  /// Above the keyboard, the field goes to the middle of the content. Thus its label and the next field show. In a text
  /// editor, the line of the caret goes there.
  void _centerField() {
    final frame = mounted ? _frame : null;
    final field = _fieldOf(FocusManager.instance.primaryFocus);
    final box = field?.box;
    if (frame == null || field == null || box == null || !box.attached || !frame.hasInContent(box)) return;
    final list = _scroll.listAround(field.context);
    if (list == null || widget.engine.isDragged) return;
    final all = frame.placeInContent(box);
    final place = field.lineOfCaret?.shift(all.topLeft) ?? all;
    final height = frame.contentHeight + BottomEdge.leavingOf(context);
    final double move;
    if (place.height < height / 2) {
      move = place.center.dy - height / 2;
    } else if (place.top < 0 || place.height > height) {
      move = place.top;
    } else {
      move = math.max(0, place.bottom - height);
    }
    final to = (list.pixels + move).clamp(list.minScrollExtent, list.maxScrollExtent);
    if ((to - list.pixels).abs() > 0.5) list.jumpTo(to);
  }

  // The keys and the wheel.

  void _up() => widget.engine.step(up: true);

  void _down() {
    if (!widget.engine.step(up: false)) widget.onHandleDown?.call();
  }

  KeyEventResult _onHandleKey(FocusNode node, KeyEvent event) {
    final isUp = event.logicalKey == LogicalKeyboardKey.arrowUp;
    if (!isUp && event.logicalKey != LogicalKeyboardKey.arrowDown) return KeyEventResult.ignored;
    // A key that the user holds down moves the sheet one time.
    if (event is KeyDownEvent) isUp ? _up() : _down();
    return KeyEventResult.handled;
  }

  void _onSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || widget.isSide) return;
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (event) => widget.engine.wheel((event as PointerScrollEvent).scrollDelta.dy),
    );
  }

  void _readerScroll({required bool toEnd}) => _scrollPage(_scroll.list, toEnd: toEnd);

  /// Below Full, the sheet goes up first. At Full and in a side sheet, [list] scrolls by [line], or by the most of its height.
  void _scrollPage(SheetScrollPosition? list, {required bool toEnd, double? line}) {
    final engine = widget.engine;
    if (toEnd && !engine.isFull) return _up();
    if (list == null) return;
    final distance = line ?? list.viewportDimension * 0.8;
    final to = (list.pixels + (toEnd ? distance : -distance)).clamp(list.minScrollExtent, list.maxScrollExtent);
    if (reducedMotionOf(context)) return list.jumpTo(to);
    final mono = context.mono;
    unawaited(list.animateTo(to, duration: travelTime(mono, to - list.pixels), curve: mono.easing.easeInOut));
  }

  bool _onMetrics(ScrollMetricsNotification notification) {
    _frame?.metricsChanged();
    return false;
  }

  /// The place of [area] in the window, or null before its layout.
  static Rect? _placeOf(RenderObject? area) => area is RenderBox && area.attached && area.hasSize
      ? MatrixUtils.transformRect(area.getTransformTo(null), Offset.zero & area.size)
      : null;

  void _measureArea() {
    final area = mounted ? _placeOf(_frame) : null;
    if (area == null) return;
    final before = _area;
    bool moved(double Function(Rect area) edge) => before == null || (edge(area) - edge(before)).abs() > 0.5;
    // Without a fold, the edges at the two sides have no effect. A page that slides in moves them in each frame.
    final hasFold = MonoWindow.of(context).hinge != null;
    if (moved((area) => area.bottom) || hasFold && (moved((area) => area.left) || moved((area) => area.right))) {
      setState(() => _area = area);
    }
  }

  /// The parts of the area at the left and at the right that a bottom sheet does not cover: the other side of a fold.
  EdgeInsets _besideFold(Size window, Rect area) {
    if (widget.isSide) return EdgeInsets.zero;
    final isLtr = Directionality.of(context) == TextDirection.ltr;
    final opener = widget.openerPlace ?? Offset(isLtr ? window.width : 0, 0) & Size.zero;
    final fold = besideHinge(EdgeInsets.zero, window, MonoWindow.of(context).hinge, opener);
    return EdgeInsets.zero.copyWith(
      left: fold.left == 0 ? 0 : math.max(0, fold.left - area.left),
      right: fold.right == 0 ? 0 : math.max(0, fold.right - (window.width - area.right)),
    );
  }

  Widget _handle(BuildContext context) {
    final mono = context.mono;
    final size = mono.size;
    final radius = math.min(mono.radius.full, size.sheetHandleHeight / 2);
    final bar = DecoratedBox(
      decoration: BoxDecoration(color: mono.color.lineStrong, borderRadius: BorderRadius.circular(radius)),
      child: SizedBox(width: size.sheetHandleWidth, height: size.sheetHandleHeight),
    );
    Widget box(Widget child) => SizedBox(
      width: size.sheetHandleWidth + size.targetMin,
      height: size.targetMin,
      child: Align(alignment: widget.header == null ? Alignment.bottomCenter : Alignment.center, child: child),
    );
    if (!_hasHandle) return ExcludeSemantics(child: box(bar));
    final words = MonoLocalizations.of(context);
    final down = {CustomSemanticsAction(label: words.bottomSheetCollapse): _down};
    if (_hasOnePoint) {
      return _ClosingHandle(
        label: widget.resizeLabel ?? words.bottomSheetResize,
        focusNode: _handleNode,
        onKeyEvent: _onHandleKey,
        actions: down,
        builder: (ring) => box(FocusRing(show: ring, radius: radius, child: bar)),
      );
    }
    return MergeSemantics(
      child: Semantics(
        customSemanticsActions: {
          CustomSemanticsAction(label: words.bottomSheetExpand): _up,
          ...down,
        },
        child: Pressable(
          source: widget.source,
          moment: null,
          label: widget.resizeLabel ?? words.bottomSheetResize,
          focusNode: _handleNode,
          cursor: SystemMouseCursors.grab,
          onKeyEvent: _onHandleKey,
          onPressed: widget.engine.toggle,
          builder: (context, state) => box(FocusRing(show: state.ring, radius: radius, child: bar)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = BottomSheetGeometry(mono);
    final media = MediaQuery.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureArea());
    final area = _area ?? Offset.zero & media.size;
    final below = math.max(0.0, media.size.height - area.bottom);
    final keyboard = math.max(0.0, media.viewInsets.bottom - below);
    final safe = media.viewInsets.bottom > 0 ? 0.0 : math.max(0.0, media.padding.bottom - below);
    final hasFooter = widget.footer != null;
    final side = mono.space.x4;

    Widget content = widget.content;
    if (widget.scrolls) {
      content = PrimaryScrollController.none(
        child: SingleChildScrollView(
          controller: _scroll,
          padding: (widget.padding ?? EdgeInsetsDirectional.fromSTEB(side, mono.space.x2, side, side)).add(
            EdgeInsetsDirectional.only(bottom: hasFooter ? 0 : safe),
          ),
          child: content,
        ),
      );
    } else {
      content = PrimaryScrollController(
        controller: _scroll,
        automaticallyInheritForPlatforms: TargetPlatform.values.toSet(),
        child: NotificationListener<ScrollMetricsNotification>(onNotification: _onMetrics, child: content),
      );
    }

    Widget? footer = widget.footer;
    if (footer != null) {
      footer = ColoredBox(
        color: mono.color.raised,
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onFocusChange: (hasFocus) => setState(() => _footerHasFocus = hasFocus),
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(side, mono.space.x2, side, mono.space.x2 + safe),
            child: footer,
          ),
        ),
      );
    }

    // With too little space above the keyboard, the content keeps it. A field in the footer stays above the keyboard.
    final footerStays = _footerHasFocus || media.size.height - media.viewInsets.bottom >= _leastForFooter;
    final frame = SheetFrame(
      key: _frameKey,
      engine: widget.engine,
      scroll: _scroll,
      sizes: SheetSizes(
        screen: media.size.height,
        maxWidth: mono.size.sheetMaxWidth,
        sideWidth: mono.size.sheetSideWidth,
        gap: mono.size.sheetGap,
        half: mono.ratio.sheetHalf,
        peek: mono.size.sheetPeek,
        row: mono.space.x2 + sheetRow,
        handleTop: geometry.handleTop,
        handleHeight: mono.size.sheetHandleHeight,
        safe: media.padding,
        beside: _besideFold(media.size, area),
        keyboard: keyboard,
      ),
      isSide: widget.isSide,
      isPersistent: widget.isPersistent,
      isSingle: widget.isSingle,
      footerStays: footerStays,
      surface: BoxDecoration(color: mono.color.raised, boxShadow: mono.shadow.overlay),
      radius: mono.radius.xl,
      lineColor: mono.color.lineSubtle,
      strip: widget.isSide ? null : _DragArea(view: this, child: const SizedBox.expand()),
      handle: widget.isSide
          ? null
          : _Ordered(
              1,
              order: _tabOrder,
              child: _DragArea(view: this, child: _handle(context)),
            ),
      header: widget.header == null
          ? null
          : _Ordered(
              2,
              order: _tabOrder,
              child: _DragArea(
                view: this,
                child: RepaintBoundary(child: widget.header),
              ),
            ),
      content: _Ordered(
        3,
        order: _tabOrder,
        child: _DragArea(
          view: this,
          isContent: true,
          child: Semantics(
            onScrollUp: () => _readerScroll(toEnd: true),
            onScrollDown: () => _readerScroll(toEnd: false),
            child: RepaintBoundary(child: content),
          ),
        ),
      ),
      footer: footer == null
          ? null
          : _Ordered(
              4,
              order: _tabOrder,
              // The actions of a dialog are its largest part, thus a drag on them closes it too.
              child: widget.isSingle
                  ? _DragArea(
                      view: this,
                      isFooter: true,
                      child: RepaintBoundary(child: footer),
                    )
                  : RepaintBoundary(child: footer),
            ),
    );
    return ToastSpace(
      end: widget.isSide ? mono.size.sheetSideWidth : 0,
      part: () => mounted ? _frame?.partFor(isDialog: widget.isDialog) : null,
      child: Listener(
        onPointerSignal: _onSignal,
        child: Actions(
          actions: _actions,
          child: MediaQuery(
            // The frame keeps all the parts out of the safe areas. Only a list of the app leaves the bottom one free itself. A
            // part that measures its distance from the bottom edge of the window, for example the actions of a form, needs the
            // real one. A carousel waits for the same distance as the sheet.
            data: media
                .removePadding(removeTop: true, removeLeft: true, removeRight: true, removeBottom: true)
                .copyWith(
                  padding: EdgeInsets.only(bottom: hasFooter || widget.scrolls ? 0 : safe),
                  viewPadding: EdgeInsets.only(bottom: media.viewPadding.bottom),
                  gestureSettings: DeviceGestureSettings(touchSlop: geometry.carouselLock),
                ),
            child: DefaultTextStyle(
              style: textStyleOf(context, MonoTextSize.body, color: mono.color.fg),
              child: FocusTraversalGroup(policy: _partOrder, child: frame),
            ),
          ),
        ),
      ),
    );
  }

  /// The height above the keyboard that the footer needs, as for the actions of a form.
  static const double _leastForFooter = 320;
}

/// The handle of a sheet with one snap point. The down arrow and the action Collapse close the sheet. There is nothing to press
/// and nothing to expand.
class _ClosingHandle extends StatefulWidget {
  const _ClosingHandle({
    required this.label,
    required this.focusNode,
    required this.onKeyEvent,
    required this.actions,
    required this.builder,
  });

  final String label;
  final FocusNode focusNode;
  final FocusOnKeyEventCallback onKeyEvent;
  final Map<CustomSemanticsAction, VoidCallback> actions;
  final Widget Function(bool ring) builder;

  @override
  State<_ClosingHandle> createState() => _ClosingHandleState();
}

class _ClosingHandleState extends State<_ClosingHandle> with FocusRingState<_ClosingHandle> {
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: widget.label,
    customSemanticsActions: widget.actions,
    child: MouseRegion(
      cursor: SystemMouseCursors.grab,
      child: Focus(
        focusNode: widget.focusNode,
        onFocusChange: focusChanged,
        onKeyEvent: widget.onKeyEvent,
        child: widget.builder(showsRing),
      ),
    ),
  );
}

/// A part of the sheet with its place in the order of the focus and of a screen reader. The handle is first.
class _Ordered extends StatelessWidget {
  const _Ordered(this.place, {required this.order, required this.child});

  final double place;
  final PageTabOrder order;
  final Widget child;

  @override
  Widget build(BuildContext context) => FocusTraversalOrder(
    order: NumericFocusOrder(place),
    child: FocusTraversalGroup(
      policy: order,
      child: Semantics(container: true, explicitChildNodes: true, sortKey: OrdinalSortKey(place), child: child),
    ),
  );
}

/// A part of the sheet that the user drags.
class _DragArea extends StatefulWidget {
  const _DragArea({required this.view, this.isContent = false, this.isFooter = false, required this.child});

  final _SheetViewState view;
  final bool isContent;
  final bool isFooter;
  final Widget child;

  @override
  State<_DragArea> createState() => _DragAreaState();
}

class _DragAreaState extends State<_DragArea> {
  /// The gesture of the finger on this part. Null when the finger has no effect.
  SheetGesture? _gesture;

  SheetEngine get _engine => widget.view.widget.engine;

  @override
  void dispose() {
    // The part goes away below the finger, and its recognizer does not tell the end of the drag.
    final engine = _engine;
    _end((gesture) => WidgetsBinding.instance.addPostFrameCallback((_) => engine.dragCancel(gesture)));
    super.dispose();
  }

  void _down(DragDownDetails details) {
    final place = details.globalPosition;
    final parts = widget.isContent || widget.isFooter ? _partsAt(place) : const <HitTestTarget>{};
    // A drag that starts on a text field selects or scrolls. It does not move the sheet.
    final isOnField = WrittenText.isIn(parts);
    if (widget.isFooter && isOnField) return;
    _gesture = _engine.pointerDown(
      place,
      !widget.isContent
          ? SheetGrab.header
          : isOnField
          ? SheetGrab.field
          : SheetGrab.content,
    );
    if (_gesture != null && widget.isContent) widget.view._scroll.touch(parts);
  }

  Set<HitTestTarget> _partsAt(Offset place) {
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, place, View.of(context).viewId);
    return {for (final entry in result.path) entry.target};
  }

  void _end(void Function(SheetGesture gesture) work) {
    final gesture = _gesture;
    _gesture = null;
    if (gesture != null) work(gesture);
  }

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    gestures: widget.view.widget.isSide
        ? const {}
        : {
            UpDownDragRecognizer: GestureRecognizerFactoryWithHandlers<UpDownDragRecognizer>(
              () => UpDownDragRecognizer(debugOwner: this),
              (drag) => drag
                ..onDown = _down
                ..onStart = (details) {
                  if (_gesture case final gesture?) _engine.dragStart(gesture, details.globalPosition);
                }
                ..onUpdate = (details) {
                  if (_gesture case final gesture?) _engine.dragUpdate(gesture, details.globalPosition);
                }
                ..onEnd = (details) {
                  final velocity = -details.velocity.pixelsPerSecond.dy;
                  _end(drag.isCancelled ? _engine.dragCancel : (gesture) => _engine.dragEnd(gesture, velocity));
                }
                ..onCancel = () => _end(_engine.pointerUp),
            ),
            _TrackpadScroll: GestureRecognizerFactoryWithHandlers<_TrackpadScroll>(
              () => _TrackpadScroll(debugOwner: this),
              (scroll) => scroll
                ..onDown = (details) {
                  if (widget.isContent) widget.view._scroll.touch(_partsAt(details.globalPosition));
                }
                ..onUpdate = (details) {
                  final distance = -details.delta.dy;
                  if (!_engine.wheel(distance) && widget.isContent) _engine.content?.scrollBy(distance);
                }
                ..onEnd = (details) {
                  if (widget.isContent && _engine.isFull) _engine.content?.letGo(-details.velocity.pixelsPerSecond.dy);
                },
            ),
          },
    child: widget.child,
  );
}

/// A scroll with two fingers on a trackpad.
class _TrackpadScroll extends VerticalDragGestureRecognizer {
  _TrackpadScroll({super.debugOwner}) : super(supportedDevices: {PointerDeviceKind.trackpad});
}

/// Page Down, Page Up, and the other keys of a scroll operate the content, also when the focus is on the title.
class _ScrollKeys extends ScrollAction {
  _ScrollKeys(this.view);

  final _SheetViewState view;

  /// True for a scroll to the side, and in a list that is not the one of the sheet: it scrolls as in a page.
  static bool _isOther(ScrollIntent intent, BuildContext context) {
    if (axisDirectionToAxis(intent.direction) == Axis.horizontal) return true;
    final around = Scrollable.maybeOf(context, axis: Axis.vertical);
    return around != null && around.position is! SheetScrollPosition;
  }

  @override
  bool isEnabled(ScrollIntent intent, [BuildContext? context]) =>
      context != null && (!_isOther(intent, context) || super.isEnabled(intent, context));

  @override
  void invoke(ScrollIntent intent, [BuildContext? context]) {
    if (context == null || _isOther(intent, context)) return super.invoke(intent, context);
    view._scrollPage(
      view._scroll.listAround(context),
      toEnd: intent.direction == AxisDirection.down,
      line: intent.type == ScrollIncrementType.line ? sheetRow : null,
    );
  }
}

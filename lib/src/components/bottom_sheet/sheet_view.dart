import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/drag.dart';
import '../../base/focus_ring.dart';
import '../../base/last_input.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/text_style.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'sheet_engine.dart';
import 'sheet_frame.dart';
import 'sheet_scroll.dart';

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

  /// The name of the handle.
  final String? resizeLabel;

  /// The down arrow and the action Collapse at the lowest snap point.
  final VoidCallback? onHandleDown;

  /// The part below the handle. A drag on it moves the sheet.
  final Widget? header;

  /// False: [content] has its own scroll view, which uses the primary scroll controller.
  final bool scrolls;

  /// The space around the content. The default is the padding of the sheet at the two sides.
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
  late SheetScrollController _scroll = SheetScrollController(widget.engine);
  FocusNode? _seen;
  bool _footerHasFocus = false;
  double _keyboard = 0;
  double? _natural;

  /// The height of the screen below the area of the sheet, for example of a tab bar.
  double _below = 0;

  RenderSheetFrame? get _frame => _frameKey.currentContext?.findRenderObject() as RenderSheetFrame?;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_focusChanged);
  }

  @override
  void didUpdateWidget(SheetView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.engine != widget.engine) {
      _scroll.dispose();
      _scroll = SheetScrollController(widget.engine);
    }
    // The handle goes away with the focus: the title gets it.
    if (widget.isSide && !oldWidget.isSide && _handleNode.hasFocus) widget.titleNode?.requestFocus();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    if (keyboard != _keyboard) {
      _keyboard = keyboard;
      _centerFieldLater();
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_focusChanged);
    _handleNode.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // The focus.

  static EditableTextState? _fieldOf(FocusNode? node) {
    final field = node?.context?.findAncestorStateOfType<EditableTextState>();
    return field == null || field.widget.readOnly ? null : field;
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

  /// Above the keyboard, the field goes to the middle of the content. Thus its label and the next field show.
  void _centerField() {
    final frame = mounted ? _frame : null;
    final box = _fieldOf(FocusManager.instance.primaryFocus)?.context.findRenderObject();
    if (frame == null || box is! RenderBox || !box.attached || !frame.hasInContent(box)) return;
    if (!_scroll.hasClients || widget.engine.isDragged) return;
    final place = frame.placeInContent(box);
    final height = frame.contentHeight;
    final double move;
    if (place.height < height / 2) {
      move = place.center.dy - height / 2;
    } else if (place.top < 0 || place.height > height) {
      move = place.top;
    } else {
      move = math.max(0, place.bottom - height);
    }
    final position = _scroll.position;
    final to = (position.pixels + move).clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((to - position.pixels).abs() > 0.5) position.jumpTo(to);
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

  void _readerScroll({required bool toEnd}) {
    final engine = widget.engine;
    if (toEnd && !engine.isFull) return _up();
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final to = (position.pixels + position.viewportDimension * (toEnd ? 0.8 : -0.8)).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (reducedMotionOf(context)) {
      position.jumpTo(to);
    } else {
      final mono = context.mono;
      unawaited(position.animateTo(to, duration: travelTime(mono, to - position.pixels), curve: mono.easing.easeInOut));
    }
  }

  bool _onMetrics(ScrollMetricsNotification notification) {
    // A lazy list does not tell the frame that its content is longer now.
    final natural = _scroll.naturalExtent;
    if (natural != _natural) {
      _natural = natural;
      _frame?.markNeedsLayout();
    }
    return false;
  }

  void _measureBelow() {
    final box = mounted ? _frame : null;
    if (box == null || !box.attached || !box.hasSize) return;
    final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
    final below = math.max(0.0, MediaQuery.sizeOf(context).height - bottom);
    if ((below - _below).abs() > 0.5) setState(() => _below = below);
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
      child: Center(child: child),
    );
    if (widget.isSingle) return ExcludeSemantics(child: box(bar));
    final words = MonoLocalizations.of(context);
    return MergeSemantics(
      child: Semantics(
        customSemanticsActions: {
          CustomSemanticsAction(label: words.bottomSheetExpand): _up,
          CustomSemanticsAction(label: words.bottomSheetCollapse): _down,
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
    if (widget.isPersistent) WidgetsBinding.instance.addPostFrameCallback((_) => _measureBelow());
    final keyboard = math.max(0.0, media.viewInsets.bottom - _below);
    final safe = media.viewInsets.bottom > 0 ? 0.0 : math.max(0.0, media.padding.bottom - _below);
    final hasFooter = widget.footer != null;
    final side = mono.space.x4;
    final bottomPadding = EdgeInsetsDirectional.only(bottom: hasFooter ? 0 : safe);

    Widget content = widget.content;
    if (widget.scrolls) {
      content = PrimaryScrollController.none(
        child: SingleChildScrollView(
          controller: _scroll,
          padding: (widget.padding ?? EdgeInsetsDirectional.symmetric(horizontal: side)).add(bottomPadding),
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
    content = MediaQuery(
      // The sheet counts the keyboard and the safe areas. A carousel in the content waits for the same distance as the sheet.
      data: media
          .removePadding(removeTop: true, removeLeft: true, removeRight: true, removeBottom: hasFooter)
          .copyWith(gestureSettings: DeviceGestureSettings(touchSlop: geometry.carouselLock)),
      child: content,
    );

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
        handleTop: geometry.handleTop,
        handleHeight: mono.size.sheetHandleHeight,
        topSafe: media.padding.top,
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
              child: _DragArea(view: this, child: _handle(context)),
            ),
      header: widget.header == null
          ? null
          : _Ordered(
              2,
              child: _DragArea(
                view: this,
                child: RepaintBoundary(child: widget.header),
              ),
            ),
      content: _Ordered(
        3,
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
      footer: footer == null ? null : _Ordered(4, child: RepaintBoundary(child: footer)),
    );
    return Listener(
      onPointerSignal: _onSignal,
      child: DefaultTextStyle(
        style: textStyleOf(context, MonoTextSize.body, color: mono.color.fg),
        child: FocusTraversalGroup(policy: OrderedTraversalPolicy(), child: frame),
      ),
    );
  }

  /// The height above the keyboard that the footer needs, as for the actions of a form.
  static const double _leastForFooter = 320;
}

/// A part of the sheet with its place in the order of the focus and of a screen reader. The handle is first.
class _Ordered extends StatelessWidget {
  const _Ordered(this.place, {required this.child});

  final double place;
  final Widget child;

  @override
  Widget build(BuildContext context) => FocusTraversalOrder(
    order: NumericFocusOrder(place),
    child: FocusTraversalGroup(
      child: Semantics(container: true, explicitChildNodes: true, sortKey: OrdinalSortKey(place), child: child),
    ),
  );
}

/// A part of the sheet that the user drags.
class _DragArea extends StatefulWidget {
  const _DragArea({required this.view, this.isContent = false, required this.child});

  final _SheetViewState view;
  final bool isContent;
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
    _gesture = _engine.pointerDown(
      details.globalPosition,
      !widget.isContent
          ? SheetGrab.header
          : _isOnField(details.globalPosition)
          ? SheetGrab.field
          : SheetGrab.content,
    );
  }

  /// A drag that starts on a text field selects or scrolls. It does not move the sheet.
  bool _isOnField(Offset place) {
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, place, View.of(context).viewId);
    return result.path.any((entry) => entry.target is RenderEditable);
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

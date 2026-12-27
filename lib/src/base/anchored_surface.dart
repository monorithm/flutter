import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../app/mono_window.dart';
import '../app/open_surfaces.dart';
import '../app/page_shown.dart';
import '../components/bottom_sheet/side_space.dart';
import '../feedback/feedback.g.dart';
import '../feedback/moments.dart';
import '../theme/mono_theme.dart';
import '../theme/theme_defaults.dart';
import '../tokens/geometry.g.dart';
import 'bar_text.dart';
import 'dismiss.dart';
import 'field_value.dart';
import 'kept_focus.dart';
import 'motion.dart';
import 'name_tip.dart';
import 'reader_focus.dart';
import 'reveal.dart';
import 'tab_order.dart';
import 'trigger_node.dart';

/// Opens and closes a surface next to its trigger, for example a popover, a menu, or a list.
class MonoOverlayController extends ChangeNotifier {
  /// Makes the controller of one surface.
  MonoOverlayController({this._isOpen = false});

  bool _isOpen;

  /// True while the surface is open.
  bool get isOpen => _isOpen;

  /// Opens the surface.
  void open() => _set(true);

  /// Closes the surface.
  void close() => _set(false);

  /// Changes between open and closed.
  void toggle() => _set(!_isOpen);

  void _set(bool open) {
    if (_isOpen == open) return;
    _isOpen = open;
    notifyListeners();
  }

  /// The part of the page that shows the surface.
  Object? _host;
  bool _isDisposed = false;

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

/// Tells that [host] shows the surface of [controller].
void hostSurface(MonoOverlayController controller, Object host) => controller._host = host;

/// Closes [controller] after the frame, because [host] went away together with the surface, and then calls [onClose]. Else the
/// surface opens again by itself when its trigger comes back. A different host that shows the surface now keeps it open.
///
/// [onClose] can belong to one of the states [around] that ended together with [host], for example to its row, see [callLate].
void leaveSurface(
  MonoOverlayController controller,
  Object host, {
  VoidCallback? onClose,
  Iterable<State> around = const [],
}) {
  if (!controller.isOpen && onClose == null) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (controller._host != host) return;
    if (!controller._isDisposed) controller.close();
    if (onClose != null) callLate(onClose, around);
  });
}

/// Calls [tell], a function of the app, after the end of its component. The function can belong to one of the states [around] that
/// ended too. Such a state cannot change, thus its error does not go to the app.
void callLate(VoidCallback tell, Iterable<State> around) {
  try {
    tell();
  } on Object {
    if (around.every((state) => state.mounted)) rethrow;
  }
}

/// The states around [context], the nearest one first. They can go away together with it: get them in `deactivate`.
List<State> statesAround(BuildContext context) {
  final states = <State>[];
  context.visitAncestorElements((element) {
    if (element is StatefulElement) states.add(element.state);
    return true;
  });
  return states;
}

/// The side of the trigger that a surface opens at.
enum SurfaceSide {
  /// Below the trigger, or above it when there is more space.
  below,

  /// Above the trigger, or below it when there is more space.
  above,

  /// At the end side of the trigger.
  end,
}

/// The edge of the trigger that a surface has in common with it.
enum SurfaceAlign {
  /// The start edge.
  start,

  /// The center.
  center,

  /// The end edge.
  end,
}

/// A surface next to its trigger. It is in front of each page and each dialog that is open.
///
/// - It stays in the window: out of the safe areas, the on-screen keyboard, and the fold. It follows its trigger at a scroll.
///   With little free height on the two sides, for example above an on-screen keyboard, it covers its trigger. With
///   [movesFocus] false it does not, because the user types in the trigger.
/// - It opens in 150 ms from a scale of 0.98 at the corner of the trigger, and it closes in 100 ms. With reduced motion, it
///   only fades.
/// - Escape, Back, and a press outside close it. One press closes one surface: in a dialog, the next press on the scrim closes
///   the dialog. A press on the trigger goes to the trigger.
/// - It closes when a new page covers its trigger, when the page of its trigger goes away, and when a parent hides its trigger,
///   but not with [staysWhenHidden]. When a row scrolls out of a lazy list, the surface stays at the last place of the trigger.
/// - The focus goes to [initialFocusNode], or to the first control. At the close, it goes back to the trigger, if it is
///   still in the surface. When the trigger is hidden or gone, it goes to a place near the trigger.
/// - The theme, the direction, and the language are those of the trigger, because the surface is below it in the tree. The text
///   and the icons have the look of a page, and not that of the text around the trigger.
class AnchoredSurface extends StatefulWidget {
  /// Opens [surface] next to [child].
  const AnchoredSurface({
    super.key,
    required this.controller,
    required this.source,
    required this.surface,
    this.side = SurfaceSide.below,
    this.align = SurfaceAlign.start,
    this.flipsAlign = false,
    this.gap = 4,
    this.margin = 8,
    this.minWidth = 0,
    this.maxWidth = double.infinity,
    this.maxHeight = double.infinity,
    this.matchesWidth = false,
    this.movesFocus = true,
    this.initialFocusNode,
    this.returnFocusNode,
    this.closesOnPressOutside = true,
    this.consumesPressOutside = false,
    this.emitsMoments = true,
    this.staysWhenHidden = false,
    this.onOpenChanged,
    required this.child,
  });

  /// Opens and closes the surface.
  final MonoOverlayController controller;

  /// The id of the contract, for the moments open and close.
  final String source;

  /// Builds the surface with its fill, its border, and its content.
  final WidgetBuilder surface;

  /// The side of the trigger.
  final SurfaceSide side;

  /// The edge of the trigger.
  final SurfaceAlign align;

  /// True: a surface that does not fit at the start edge of the trigger aligns with its end edge, and the other way round.
  /// False: it only moves into the window.
  final bool flipsAlign;

  /// The gap to the trigger.
  final double gap;

  /// The minimum distance to the edge of the window.
  final double margin;

  /// The minimum width.
  final double minWidth;

  /// The maximum width. The surface is never wider than the window.
  final double maxWidth;

  /// The maximum height. The surface is never higher than the free space.
  final double maxHeight;

  /// True: the surface is as wide as the trigger, or wider.
  final bool matchesWidth;

  /// False keeps the focus where it is, for example in the text of a combobox.
  final bool movesFocus;

  /// The control that gets the focus at the open.
  final FocusNode? initialFocusNode;

  /// The control that gets the focus at the close. The default is the trigger.
  final FocusNode? returnFocusNode;

  /// False: a press outside does not close the surface.
  final bool closesOnPressOutside;

  /// True: the press outside only closes the surface, and does nothing at its place.
  final bool consumesPressOutside;

  /// False emits no moment, because the component emits its own moments.
  final bool emitsMoments;

  /// True: the surface stays at the last place of its trigger when the page hides the trigger, for example a popover with a
  /// text that the user typed.
  final bool staysWhenHidden;

  /// Called at the open and at the start of the close. There is no call when the app removes the trigger: the [controller] then
  /// closes after the frame.
  final ValueChanged<bool>? onOpenChanged;

  /// The trigger.
  final Widget child;

  @override
  State<AnchoredSurface> createState() => _AnchoredSurfaceState();
}

class _AnchoredSurfaceState extends State<AnchoredSurface> with AutomaticKeepAliveClientMixin {
  final OverlayPortalController _portal = OverlayPortalController();
  final FocusScopeNode _scope = FocusScopeNode(
    debugLabel: 'anchored surface',
    traversalEdgeBehavior: TraversalEdgeBehavior.parentScope,
  );
  final FocusNode _trigger = FocusNode(debugLabel: 'trigger', canRequestFocus: false, skipTraversal: true);
  final _Place _place = _Place();
  AnimationController? _shows;

  /// The surface shows in the overlay, thus its time also runs when a parent hides the trigger.
  AnimationController get _show => _shows ??= AnimationController(
    vsync: Overlay.of(context, rootOverlay: true),
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_onStatus);
  CurvedAnimation? _fades;
  CurvedAnimation get _fade => _fades ??= CurvedAnimation(
    parent: _show,
    curve: context.mono.easing.easeOut,
    // The animation goes back from 1 to 0, thus the start of the curve is at its end.
    reverseCurve: context.mono.easing.easeIn.flipped,
  );
  late final BackGuard _back = BackGuard(_close);
  ModalRoute<Object?>? _route;
  FocusNode? _opener;

  /// The controls of the page in the reading order, and the parts of the page around the trigger, from the time of the open.
  List<FocusNode> _order = const [];
  List<FocusNode> _homes = const [];

  /// The size of the window at the open.
  Size? _openSize;

  /// The part of the overlay that takes the place of a hidden trigger for a screen reader.
  OverlayEntry? _node;
  VoidCallback? _endTip;
  MonoMomentHandler? _moments;
  bool _open = false;

  /// The last place of the trigger that the page showed.
  Rect? _anchor;

  /// True when a parent hides the trigger.
  bool _isHidden = false;

  /// A lazy list keeps the row of the trigger until the end of the exit, thus the surface does not go away with the row.
  @override
  bool get wantKeepAlive => _portal.isShowing;

  @override
  void initState() {
    super.initState();
    // A surface can open at the start of a press.
    PressWatch.hold();
    hostSurface(widget.controller, this);
    widget.controller.addListener(_onController);
    if (widget.controller.isOpen) WidgetsBinding.instance.addPostFrameCallback((_) => _onController());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_open) _watchPage();
  }

  @override
  void didUpdateWidget(AnchoredSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    oldWidget.controller.removeListener(_onController);
    hostSurface(widget.controller, this);
    widget.controller.addListener(_onController);
    _onController();
  }

  @override
  void deactivate() {
    // After this, the state finds nothing in the tree.
    if (_open && widget.emitsMoments) _moments = momentsAt(context);
    if (_scope.hasFocus) _leaveFocus();
    super.deactivate();
  }

  /// The trigger goes away together with the focus in its surface. A place near the trigger gets the focus.
  void _leaveFocus() {
    final focused = FocusManager.instance.primaryFocus;
    final page = _scope.enclosingScope;
    // A page that removes the trigger at a change of the window has a new layout. It then has no control near the trigger.
    final toControl = goesByControls && _windowSize == _openSize;
    ignoreHeldKeys();
    // Else Flutter gives the focus to the control that had it before, for example to a text field.
    _scope.unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // The manager of the focus gives the focus to an `autofocus` in a microtask, thus this one comes after it.
      scheduleMicrotask(() {
        // The app can give the focus to a different control.
        if (page == null || !page.hasPrimaryFocus) return;
        // A global key can move the trigger to a different place.
        mounted ? focused?.requestFocus() : _focusNear(toControl: toControl);
      });
    });
  }

  @override
  void dispose() {
    // The app removes the trigger of an open surface.
    if (_open) _moments?.call(MonoMomentEvent(MonoMoment.close, source: widget.source));
    OpenSurfaces.instance.remove(this);
    _removeNode();
    _leavePage();
    _back.release();
    PressWatch.release();
    _endTip?.call();
    widget.controller.removeListener(_onController);
    leaveSurface(widget.controller, this);
    _fades?.dispose();
    _shows?.dispose();
    _scope.dispose();
    _trigger.dispose();
    super.dispose();
  }

  void _close() => widget.controller.close();

  /// The surface is above all pages, thus it does not go away with the page of its trigger.
  void _watchPage() {
    final route = ModalRoute.of(context);
    if (route == _route) return;
    final moves = _route != null;
    _leavePage();
    _route = route;
    route?.animation?.addStatusListener(_onPageLeaves);
    route?.secondaryAnimation?.addStatusListener(_onPageCovered);
    // A side sheet can become a modal sheet while the surface is open. The surface is then above the new route.
    if (moves) {
      _back
        ..release()
        ..hold(context);
    }
  }

  void _leavePage() {
    _route?.animation?.removeStatusListener(_onPageLeaves);
    _route?.secondaryAnimation?.removeStatusListener(_onPageCovered);
    _route = null;
  }

  void _onPageLeaves(AnimationStatus status) {
    if (status == AnimationStatus.reverse) _close();
  }

  /// A page with no transition is there at once.
  void _onPageCovered(AnimationStatus status) {
    if (status.isForwardOrCompleted) _close();
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.dismissed || _open) return;
    _portal.hide();
    updateKeepAlive();
    OpenSurfaces.instance.remove(this);
  }

  void _addNode() {
    // A browser reads the surface at its place in the overlay.
    if (kIsWeb) return;
    final portal = _trigger.context!.findAncestorStateOfType<State<OverlayPortal>>()!;
    final trigger = context.findRenderObject()! as RenderTriggerPart;
    _node = OverlayEntry(
      builder: (_) => TriggerNode(portal: portal, trigger: trigger),
    );
    Overlay.of(context, rootOverlay: true).insert(_node!);
  }

  void _removeNode() {
    _node
      ?..remove()
      ..dispose();
    _node = null;
  }

  void _onController() {
    if (!mounted || _open == widget.controller.isOpen) return;
    // The app can give an open controller during a build. An overlay does not change then.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      return SchedulerBinding.instance.addPostFrameCallback((_) => _onController());
    }
    setState(() => _open = widget.controller.isOpen);
    // Tab does not go into a surface that closes.
    _scope.skipTraversal = !_open;
    final mono = context.mono;
    if (widget.emitsMoments) {
      emitMoment(context, _open ? MonoMoment.open : MonoMoment.close, source: widget.source);
    }
    widget.onOpenChanged?.call(_open);
    if (_open) {
      OpenSurfaces.instance.add(this);
      _back.hold(context);
      _watchPage();
      _endTip = PopupTrigger.open(context, this);
      _opener = _findOpener();
      if (widget.movesFocus) {
        _order = readingOrder({...?_trigger.enclosingScope?.traversalDescendants, _trigger});
        _homes = FocusHome.allOf(context);
        _openSize = _windowSize;
      }
      _portal.show();
      _addNode();
      updateKeepAlive();
      _show
        ..duration = mono.duration.fast
        ..forward();
      if (widget.movesFocus) WidgetsBinding.instance.addPostFrameCallback((_) => _takeFocus());
    } else {
      _removeNode();
      _back.release();
      _leavePage();
      _endTip?.call();
      _endTip = null;
      // A press on a different control keeps its own focus.
      if (_scope.hasFocus) {
        _giveFocusBack();
      } else if (!widget.movesFocus) {
        // The focus of the keyboard did not leave the field, but a screen reader can be in the list that goes away.
        final field = widget.returnFocusNode ?? _opener;
        if (field?.hasFocus ?? false) moveReaderTo(field!.context);
      }
      _show
        ..reverseDuration = mono.duration.press
        ..reverse();
    }
  }

  /// The control of the trigger. A press with a finger does not give it the focus, thus a different control can have it.
  FocusNode? _findOpener() {
    final focused = FocusManager.instance.primaryFocus;
    if (_trigger.hasFocus || !widget.movesFocus) return focused;
    return _trigger.descendants.where((node) => node.canRequestFocus && !node.skipTraversal).firstOrNull ?? focused;
  }

  void _giveFocusBack() {
    final node = widget.returnFocusNode ?? _opener;
    if (node != null && isFocusable(node)) {
      node.requestFocus();
      return moveReaderTo(node.context);
    }
    _focusNear(toControl: goesByControls);
  }

  Size? get _windowSize => context.getInheritedWidgetOfExactType<MediaQuery>()?.data.size;

  /// Gives the focus to a place near the trigger, because the trigger cannot have it: to the next control of the page, else to the
  /// previous one, and after a press to the part of the page around the trigger.
  void _focusNear({required bool toControl}) {
    final next = toControl
        ? nearestNode(_order, _trigger, (node) => isFocusable(node) && !node.ancestors.contains(_scope))
        : null;
    if (next != null) return showFocused(next);
    final home = _homes.where(isFocusable).firstOrNull;
    home == null ? _scope.unfocus() : home.requestFocus();
  }

  void _onOutside(PointerDownEvent event) {
    if (_open && widget.closesOnPressOutside && _back.takesPress(event)) _close();
  }

  void _takeFocus() {
    if (!mounted || !_open) return;
    if (!_scope.hasFocus) {
      final first = widget.initialFocusNode;
      if (first != null) {
        first.requestFocus();
      } else if (!_scope.nextFocus()) {
        _scope.requestFocus();
      }
      FocusManager.instance.applyFocusChangesIfNeeded();
    }
    final focused = FocusManager.instance.primaryFocus?.context;
    final surface = _scope.context;
    if (focused == null || surface == null || !_scope.hasFocus) return;
    if (!isInDialog(focused, surface: surface)) moveReaderTo(focused);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    _isHidden = isInHiddenPart(context);
    final hasTime = TickerMode.valuesOf(context).enabled;
    if (_open) {
      // The time does not run in a page below a new page. It also does not run in the content of a surface with a hidden trigger.
      final closes = _isHidden
          ? !widget.staysWhenHidden || isPageLeft(context)
          : !hasTime && context.findAncestorWidgetOfExactType<SurfaceContent>() == null;
      if (closes) {
        _closeAfterFrame();
      } else if (_isHidden) {
        _keepFocus();
      }
    }
    return Actions(
      // Only while it is open. Else Escape goes to the surface around it, for example a dialog. The surface is below its
      // trigger in the widget tree, thus Escape in the surface comes here.
      actions: {
        if (_open)
          DismissIntent: CallbackAction<DismissIntent>(
            onInvoke: (_) {
              _close();
              return null;
            },
          ),
      },
      child: TriggerPart(
        child: OverlayPortal.overlayChildLayoutBuilder(
          controller: _portal,
          overlayLocation: OverlayChildLocation.rootOverlay,
          overlayChildBuilder: _build,
          child: PopupTrigger(
            isOpen: _open,
            box: () => mounted ? context.findRenderObject() as RenderBox? : null,
            child: OutsidePress(
              group: this,
              child: Focus(focusNode: _trigger, includeSemantics: false, child: widget.child),
            ),
          ),
        ),
      ),
    );
  }

  /// A hidden part of the page cannot have the focus. The surface shows, thus its scope moves out of this part and gets the focus
  /// again. A part that closes does it two times: at the start, and when a `Visibility` around it hides it.
  void _keepFocus() {
    final focused = FocusManager.instance.primaryFocus;
    if (!_scope.hasFocus || focused == null || focused.canRequestFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_open && focused.context != null) focused.requestFocus();
    });
  }

  /// The part of the page around each part that hides the trigger. Null: the usual place in the page.
  FocusNode? get _shownParent =>
      _isHidden ? _trigger.ancestors.where((node) => !node.descendantsAreFocusable).lastOrNull?.parent : null;

  void _closeAfterFrame() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _close();
  });

  /// The values of the full window. A parent of the trigger can remove its own bars from the values of [context].
  static MediaQueryData _window(BuildContext context) {
    final overlay = Overlay.of(context, rootOverlay: true).context;
    final element = overlay.getElementForInheritedWidgetOfExactType<MediaQuery>();
    return element == null ? MediaQuery.of(context) : (context.dependOnInheritedElement(element) as MediaQuery).data;
  }

  Widget _build(BuildContext context, OverlayChildLayoutInfo info) => ValueListenableBuilder(
    valueListenable: SideSpace.of(context).width,
    builder: (context, sideSheet, _) => _placed(context, info, sideSheet),
  );

  /// The place of the trigger in the window. When the trigger does not show, the surface stays at its last place.
  Rect _anchorOf(OverlayChildLayoutInfo info) {
    final transform = info.childPaintTransform;
    final place = MatrixUtils.transformRect(transform, Offset.zero & info.childSize);
    // A lazy list gives a transform of zero to a row that it keeps out of view.
    final isPlaced = transform.determinant() != 0 && place.isFinite;
    if (isPlaced && !place.isEmpty && !_isHidden && !isOffstage(context)) return _anchor = place;
    // The app can open the surface of a trigger that the user never saw.
    return _anchor ?? (isPlaced ? place : info.overlaySize.center(Offset.zero) & Size.zero);
  }

  Widget _placed(BuildContext context, OverlayChildLayoutInfo info, double sideSheet) {
    final mono = context.mono;
    final direction = Directionality.of(context);
    final media = _window(context);
    final anchor = _anchorOf(info);
    final bars = media.viewPadding.copyWith(bottom: math.max(media.viewPadding.bottom, media.viewInsets.bottom));
    final delegate = AnchorDelegate(
      anchor: anchor,
      direction: direction,
      window:
          besideSheet(
            besideHinge(bars, media.size, MonoWindow.of(context).hinge, anchor),
            media.size,
            sideSheet,
            direction,
            anchor,
          ) +
          EdgeInsets.all(widget.margin),
      side: widget.side,
      align: widget.align,
      flipsAlign: widget.flipsAlign,
      gap: widget.gap,
      minWidth: widget.matchesWidth ? math.max(anchor.width, widget.minWidth) : widget.minWidth,
      maxWidth: widget.maxWidth,
      maxHeight: widget.maxHeight,
      // Three rows of a list.
      minFreeHeight: widget.movesFocus ? 3 * mono.size.targetMin : 0,
      onPlaced: _place.take,
    );
    return Positioned.fill(
      child: CustomSingleChildLayout(
        delegate: delegate,
        child: OutsidePress(
          group: this,
          onOutside: _onOutside,
          consumes: _open && widget.closesOnPressOutside && widget.consumesPressOutside,
          child: Listener(
            onPointerUp: (_) => BackGuard.lift(),
            child: IgnorePointer(
              ignoring: !_open,
              child: FocusScope(
                node: _scope,
                parentNode: _shownParent,
                canRequestFocus: _open,
                // Else Flutter keeps the value of the close, and the next open cannot take the focus.
                descendantsAreFocusable: true,
                child: FadeTransition(
                  opacity: _fade,
                  // The screen reader goes into the surface after its first frame, when the surface is still clear.
                  alwaysIncludeSemantics: true,
                  child: _GrowFrom(
                    place: _place,
                    animation: _fade,
                    scale: reducedMotionOf(context) ? 1 : mono.scale.menuIn,
                    offset: reducedMotionOf(context) ? 0 : PopoverGeometry(mono).openOffset,
                    beside: widget.side == SurfaceSide.end,
                    child: PopupTrigger.content(
                      SurfaceContent(
                        // A trigger in a bar has a limit of the text size, and its surface does not.
                        child: ThemeDefaults(
                          child: BarText.none(child: Builder(builder: widget.surface)),
                        ),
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
}

/// Adds the space of a side sheet with a [width] at the end side to [window]. A surface of the page does not go below the
/// sheet. A surface whose [anchor] is in the sheet has the full window.
EdgeInsets besideSheet(EdgeInsets window, Size size, double width, TextDirection direction, Rect anchor) {
  if (width <= 0) return window;
  return switch (direction) {
    TextDirection.ltr when anchor.center.dx < size.width - width => window.copyWith(
      right: math.max(window.right, width),
    ),
    TextDirection.rtl when anchor.center.dx > width => window.copyWith(left: math.max(window.left, width)),
    _ => window,
  };
}

/// Adds the part of the window on the other side of [hinge] to [window]. A surface stays on the side of its [anchor].
EdgeInsets besideHinge(EdgeInsets window, Size size, Rect? hinge, Rect anchor) {
  if (hinge == null) return window;
  if (hinge.height >= size.height) {
    return anchor.center.dx < hinge.center.dx
        ? window.copyWith(right: math.max(window.right, size.width - hinge.left))
        : window.copyWith(left: math.max(window.left, hinge.right));
  }
  if (hinge.width >= size.width) {
    return anchor.center.dy < hinge.center.dy
        ? window.copyWith(bottom: math.max(window.bottom, size.height - hinge.top))
        : window.copyWith(top: math.max(window.top, hinge.bottom));
  }
  return window;
}

/// The point of the surface that is nearest to its trigger. The layout finds it, and the motion reads it.
class _Place {
  Offset origin = Offset.zero;

  void take(Offset origin) => this.origin = origin;
}

class _GrowFrom extends SingleChildRenderObjectWidget {
  const _GrowFrom({
    required this.place,
    required this.animation,
    required this.scale,
    required this.offset,
    required this.beside,
    required super.child,
  });

  final _Place place;
  final Animation<double> animation;
  final double scale;
  final double offset;
  final bool beside;

  @override
  _RenderGrowFrom createRenderObject(BuildContext context) =>
      _RenderGrowFrom(place, animation, scale, offset, beside: beside);

  @override
  void updateRenderObject(BuildContext context, _RenderGrowFrom renderObject) => renderObject
    ..scale = scale
    ..offset = offset
    ..beside = beside;
}

class _RenderGrowFrom extends RenderProxyBox {
  _RenderGrowFrom(this.place, this.animation, this._scale, this._offset, {required this.beside});

  final _Place place;
  final Animation<double> animation;

  /// True for a surface at the side of its trigger.
  bool beside;

  double _scale;
  set scale(double scale) {
    if (_scale == scale) return;
    _scale = scale;
    markNeedsPaint();
  }

  double _offset;
  set offset(double offset) {
    if (_offset == offset) return;
    _offset = offset;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _step();
    animation.addListener(_step);
  }

  @override
  void detach() {
    animation.removeListener(_step);
    super.detach();
  }

  /// The part of the way that the surface went. At the close, the surface only fades, thus it stays in its place.
  double _way = 0;

  void _step() {
    switch (animation.status) {
      case AnimationStatus.dismissed:
        _way = 0;
      case AnimationStatus.forward || AnimationStatus.completed:
        _way = math.max(_way, animation.value);
      case AnimationStatus.reverse:
        break;
    }
    markNeedsPaint();
  }

  Matrix4? get _matrix {
    if (_way == 1) return null;
    final scale = _scale + (1 - _scale) * _way;
    final origin = place.origin;
    // It starts nearer to the trigger, for example higher when it is below the trigger.
    final move = (1 - _way) * ((beside ? origin.dx : origin.dy) == 0 ? -_offset : _offset);
    return Matrix4.translationValues(origin.dx + (beside ? move : 0), origin.dy + (beside ? 0 : move), 0)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-origin.dx, -origin.dy, 0, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final matrix = _matrix;
    if (matrix == null) {
      layer = null;
      return super.paint(context, offset);
    }
    layer = context.pushTransform(needsCompositing, offset, matrix, super.paint, oldLayer: layer as TransformLayer?);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_matrix case final matrix?) transform.multiply(matrix);
  }
}

/// Puts a surface next to [anchor] and keeps it in the window.
class AnchorDelegate extends SingleChildLayoutDelegate {
  /// Makes the layout of one surface.
  const AnchorDelegate({
    required this.anchor,
    required this.direction,
    required this.window,
    this.side = SurfaceSide.below,
    this.align = SurfaceAlign.start,
    this.flipsAlign = false,
    this.gap = 0,
    this.minWidth = 0,
    this.maxWidth = double.infinity,
    this.maxHeight = double.infinity,
    this.minFreeHeight = 0,
    this.onPlaced,
  });

  /// The place of the trigger in the overlay.
  final Rect anchor;

  /// The direction of the layout.
  final TextDirection direction;

  /// The parts of the window that the surface must not cover.
  final EdgeInsets window;

  /// The side of the trigger.
  final SurfaceSide side;

  /// The edge of the trigger.
  final SurfaceAlign align;

  /// True: the other edge of the trigger, when the surface does not fit at [align].
  final bool flipsAlign;

  /// The gap to the trigger.
  final double gap;

  /// The minimum width.
  final double minWidth;

  /// The maximum width.
  final double maxWidth;

  /// The maximum height.
  final double maxHeight;

  /// With less free height than this on the two sides, the surface has the full height of the window and covers the trigger.
  final double minFreeHeight;

  /// Tells the point of the surface that is nearest to the trigger, during the layout.
  final ValueChanged<Offset>? onPlaced;

  double _below(Size size) => size.height - window.bottom - anchor.bottom - gap;
  double get _above => anchor.top - gap - window.top;

  /// The free height next to the trigger, or in the window.
  double _free(Size size) {
    final all = math.max(0.0, size.height - window.vertical);
    if (side == SurfaceSide.end) return all;
    final beside = math.max(_below(size), _above);
    return beside < math.min(minFreeHeight, all) ? all : beside;
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final size = constraints.biggest;
    final free = math.max(0.0, size.width - window.horizontal);
    final widest = math.min(maxWidth, free);
    return BoxConstraints(
      minWidth: math.min(minWidth, widest),
      maxWidth: widest,
      maxHeight: math.max(0, math.min(maxHeight, _free(size))),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final isLtr = direction == TextDirection.ltr;
    double xOf(SurfaceAlign align) => switch (align) {
      SurfaceAlign.center => anchor.center.dx - childSize.width / 2,
      SurfaceAlign.start => isLtr ? anchor.left : anchor.right - childSize.width,
      SurfaceAlign.end => isLtr ? anchor.right - childSize.width : anchor.left,
    };
    // Only the side that the surface grows to. At its other side, the surface moves into the window and keeps its edge.
    bool fits(SurfaceAlign align) => isLtr == (align == SurfaceAlign.start)
        ? xOf(align) + childSize.width <= size.width - window.right
        : xOf(align) >= window.left;
    final other = switch (align) {
      SurfaceAlign.start => SurfaceAlign.end,
      SurfaceAlign.end => SurfaceAlign.start,
      SurfaceAlign.center => align,
    };
    final edge = flipsAlign && !fits(align) && fits(other) ? other : align;
    double x, y;
    if (side == SurfaceSide.end) {
      final atEnd = isLtr ? anchor.right + gap : anchor.left - gap - childSize.width;
      final atStart = isLtr ? anchor.left - gap - childSize.width : anchor.right + gap;
      final fits = atEnd >= window.left && atEnd + childSize.width <= size.width - window.right;
      x = fits ? atEnd : atStart;
      y = anchor.top;
    } else {
      final below = switch (side) {
        SurfaceSide.above => childSize.height > _above && _below(size) > _above,
        _ => childSize.height <= _below(size) || _below(size) >= _above,
      };
      y = below ? anchor.bottom + gap : anchor.top - gap - childSize.height;
      x = xOf(edge);
    }
    final at = Offset(
      clampDouble(x, window.left, math.max(window.left, size.width - window.right - childSize.width)),
      clampDouble(y, window.top, math.max(window.top, size.height - window.bottom - childSize.height)),
    );
    final near = switch (edge) {
      _ when side == SurfaceSide.end => at.dx >= anchor.center.dx ? at.dx : at.dx + childSize.width,
      SurfaceAlign.center => anchor.center.dx,
      SurfaceAlign.start => isLtr ? anchor.left : anchor.right,
      SurfaceAlign.end => isLtr ? anchor.right : anchor.left,
    };
    onPlaced?.call(
      Offset(
        clampDouble(near - at.dx, 0, childSize.width),
        side == SurfaceSide.end || at.dy >= anchor.center.dy ? 0 : childSize.height,
      ),
    );
    return at;
  }

  @override
  bool shouldRelayout(AnchorDelegate oldDelegate) =>
      oldDelegate.anchor != anchor ||
      oldDelegate.direction != direction ||
      oldDelegate.window != window ||
      oldDelegate.side != side ||
      oldDelegate.align != align ||
      oldDelegate.flipsAlign != flipsAlign ||
      oldDelegate.gap != gap ||
      oldDelegate.minWidth != minWidth ||
      oldDelegate.maxWidth != maxWidth ||
      oldDelegate.maxHeight != maxHeight ||
      oldDelegate.minFreeHeight != minFreeHeight;
}

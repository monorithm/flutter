import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../feedback/feedback.g.dart';
import '../feedback/moments.dart';
import '../theme/mono_theme.dart';
import 'dismiss.dart';
import 'motion.dart';
import 'name_tip.dart';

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
/// - It stays in the window: out of the safe areas, the on-screen keyboard, and the fold.
/// - It opens in 150 ms from a scale of 0.98 at the corner of the trigger, and it closes in 100 ms. With reduced motion, it
///   only fades.
/// - Escape, Back, and a press outside close it. A press on the trigger goes to the trigger.
/// - The focus goes to [initialFocusNode], or to the first control. At the close, it goes back to the trigger, if it is
///   still in the surface.
/// - The theme, the direction, and the language are those of the trigger, because the surface is below it in the tree.
class AnchoredSurface extends StatefulWidget {
  /// Opens [surface] next to [child].
  const AnchoredSurface({
    super.key,
    required this.controller,
    required this.source,
    required this.surface,
    this.side = SurfaceSide.below,
    this.align = SurfaceAlign.start,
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

  /// The control that gets the focus at the close. The default is the control that had the focus at the open.
  final FocusNode? returnFocusNode;

  /// False: a press outside does not close the surface.
  final bool closesOnPressOutside;

  /// True: the press outside only closes the surface, and does nothing at its place.
  final bool consumesPressOutside;

  /// False emits no moment, because the component emits its own moments.
  final bool emitsMoments;

  /// Called at the open and at the start of the close.
  final ValueChanged<bool>? onOpenChanged;

  /// The trigger.
  final Widget child;

  @override
  State<AnchoredSurface> createState() => _AnchoredSurfaceState();
}

class _AnchoredSurfaceState extends State<AnchoredSurface> with SingleTickerProviderStateMixin {
  final OverlayPortalController _portal = OverlayPortalController();
  final FocusScopeNode _scope = FocusScopeNode(
    debugLabel: 'anchored surface',
    traversalEdgeBehavior: TraversalEdgeBehavior.parentScope,
  );
  late final AnimationController _show = AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve)
    ..addStatusListener(_onStatus);
  late final BackGuard _back = BackGuard(() => widget.controller.close());
  FocusNode? _opener;
  VoidCallback? _endTip;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onController);
    if (widget.controller.isOpen) WidgetsBinding.instance.addPostFrameCallback((_) => _onController());
  }

  @override
  void didUpdateWidget(AnchoredSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    oldWidget.controller.removeListener(_onController);
    widget.controller.addListener(_onController);
    _onController();
  }

  @override
  void dispose() {
    _back.release();
    _endTip?.call();
    widget.controller.removeListener(_onController);
    _show.dispose();
    _scope.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && !_open) _portal.hide();
  }

  void _onController() {
    if (!mounted || _open == widget.controller.isOpen) return;
    setState(() => _open = widget.controller.isOpen);
    final mono = context.mono;
    if (widget.emitsMoments) {
      emitMoment(context, _open ? MonoMoment.open : MonoMoment.close, source: widget.source);
    }
    widget.onOpenChanged?.call(_open);
    if (_open) {
      _back.hold(context);
      _endTip = PopupTrigger.open(context, this);
      _opener = widget.returnFocusNode ?? FocusManager.instance.primaryFocus;
      _portal.show();
      _show
        ..duration = mono.duration.fast
        ..forward();
      if (widget.movesFocus) WidgetsBinding.instance.addPostFrameCallback((_) => _takeFocus());
    } else {
      _back.release();
      _endTip?.call();
      _endTip = null;
      // A press on a different control keeps its own focus.
      if (_scope.hasFocus) (widget.returnFocusNode ?? _opener)?.requestFocus();
      _show
        ..reverseDuration = mono.duration.press
        ..reverse();
    }
  }

  void _onOutside() {
    if (_open && widget.closesOnPressOutside && _back.isTop) widget.controller.close();
  }

  void _takeFocus() {
    if (!mounted || !_open || _scope.hasFocus) return;
    final first = widget.initialFocusNode;
    if (first != null) return first.requestFocus();
    if (!_scope.nextFocus()) _scope.requestFocus();
  }

  @override
  Widget build(BuildContext context) => Actions(
    // Only while it is open. Else Escape goes to the surface around it, for example a dialog. The surface is below its
    // trigger in the widget tree, thus Escape in the surface comes here.
    actions: {
      if (_open)
        DismissIntent: CallbackAction<DismissIntent>(
          onInvoke: (_) {
            widget.controller.close();
            return null;
          },
        ),
    },
    child: OverlayPortal.overlayChildLayoutBuilder(
      controller: _portal,
      overlayLocation: OverlayChildLocation.rootOverlay,
      overlayChildBuilder: _build,
      child: PopupTrigger(
        isOpen: _open,
        box: () => context.findRenderObject() as RenderBox?,
        child: OutsidePress(group: this, child: widget.child),
      ),
    ),
  );

  Widget _build(BuildContext context, OverlayChildLayoutInfo info) {
    final mono = context.mono;
    final direction = Directionality.of(context);
    final window =
        MediaQuery.viewPaddingOf(context).copyWith(
          bottom: math.max(MediaQuery.viewPaddingOf(context).bottom, MediaQuery.viewInsetsOf(context).bottom),
        ) +
        EdgeInsets.all(widget.margin);
    final anchor = MatrixUtils.transformRect(info.childPaintTransform, Offset.zero & info.childSize);
    final delegate = AnchorDelegate(
      anchor: anchor,
      direction: direction,
      window: window,
      side: widget.side,
      align: widget.align,
      gap: widget.gap,
      minWidth: widget.matchesWidth ? math.max(anchor.width, widget.minWidth) : widget.minWidth,
      maxWidth: widget.maxWidth,
      maxHeight: widget.maxHeight,
    );
    final fade = CurvedAnimation(parent: _show, curve: mono.easing.easeOut, reverseCurve: mono.easing.easeIn);
    return Positioned.fill(
      child: CustomSingleChildLayout(
        delegate: delegate,
        child: OutsidePress(
          group: this,
          onOutside: _onOutside,
          consumes: _open && widget.closesOnPressOutside && widget.consumesPressOutside,
          child: IgnorePointer(
            ignoring: !_open,
            child: FocusScope(
              node: _scope,
              canRequestFocus: _open,
              child: FadeTransition(
                opacity: fade,
                child: ScaleTransition(
                  scale: reducedMotionOf(context)
                      ? const AlwaysStoppedAnimation(1)
                      : Tween(begin: mono.scale.menuIn, end: 1.0).animate(fade),
                  alignment: switch (widget.align) {
                    SurfaceAlign.start => AlignmentDirectional.topStart,
                    SurfaceAlign.center => AlignmentDirectional.topCenter,
                    SurfaceAlign.end => AlignmentDirectional.topEnd,
                  }.resolve(direction),
                  child: PopupTrigger.content(Builder(builder: widget.surface)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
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
    this.gap = 0,
    this.minWidth = 0,
    this.maxWidth = double.infinity,
    this.maxHeight = double.infinity,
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

  /// The gap to the trigger.
  final double gap;

  /// The minimum width.
  final double minWidth;

  /// The maximum width.
  final double maxWidth;

  /// The maximum height.
  final double maxHeight;

  double _below(Size size) => size.height - window.bottom - anchor.bottom - gap;
  double get _above => anchor.top - gap - window.top;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final size = constraints.biggest;
    final free = math.max(0.0, size.width - window.horizontal);
    final widest = math.min(maxWidth, free);
    final high = side == SurfaceSide.end ? size.height - window.vertical : math.max(_below(size), _above);
    return BoxConstraints(
      minWidth: math.min(minWidth, widest),
      maxWidth: widest,
      maxHeight: math.max(0, math.min(maxHeight, high)),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final isLtr = direction == TextDirection.ltr;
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
      x = switch (align) {
        SurfaceAlign.center => anchor.center.dx - childSize.width / 2,
        SurfaceAlign.start => isLtr ? anchor.left : anchor.right - childSize.width,
        SurfaceAlign.end => isLtr ? anchor.right - childSize.width : anchor.left,
      };
    }
    return Offset(
      clampDouble(x, window.left, math.max(window.left, size.width - window.right - childSize.width)),
      clampDouble(y, window.top, math.max(window.top, size.height - window.bottom - childSize.height)),
    );
  }

  @override
  bool shouldRelayout(AnchorDelegate oldDelegate) =>
      oldDelegate.anchor != anchor ||
      oldDelegate.direction != direction ||
      oldDelegate.window != window ||
      oldDelegate.side != side ||
      oldDelegate.align != align ||
      oldDelegate.gap != gap ||
      oldDelegate.minWidth != minWidth ||
      oldDelegate.maxWidth != maxWidth ||
      oldDelegate.maxHeight != maxHeight;
}

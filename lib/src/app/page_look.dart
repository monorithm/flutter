import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../base/motion.dart';
import '../theme/mono_theme.dart';

/// The look of the change to a page.
enum PageLook {
  /// The page comes from the end side, and the page below moves and becomes darker.
  push,

  /// The page comes from the bottom edge and covers the page below.
  cover,

  /// The old content goes out, and then the new content comes in.
  fade,

  /// The two contents fade at the same time.
  crossFade,

  /// No motion.
  none,
}

// The language gives the time of a push, but not its distance: the page below moves by 30 % and becomes 30 % darker.
const double _belowTravel = 0.3;
const double _belowShade = 0.3;

/// The motion of a page of a different library that is below a page of the package.
Widget? moveBelow(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  bool allowSnapshotting,
  Widget? child,
) {
  if (reducedMotionOf(context)) return child;
  final sign = Directionality.of(context) == TextDirection.ltr ? 1 : -1;
  final linear = Navigator.maybeOf(context)?.userGestureInProgress ?? false;
  final curve = linear ? Curves.linear : context.mono.easing.easeOut;
  return AnimatedBuilder(
    animation: secondaryAnimation,
    builder: (context, child) => ClipRect(
      child: FractionalTranslation(
        translation: Offset(-_belowTravel * sign * curve.transform(secondaryAnimation.value), 0),
        child: child,
      ),
    ),
    child: child,
  );
}

/// Draws a page for each value of its two animations. The route builds it for each frame.
class PageLookView extends StatefulWidget {
  /// Draws [child].
  const PageLookView({
    super.key,
    required this.look,
    required this.above,
    required this.animation,
    required this.aboveAnimation,
    required this.followsFinger,
    required this.child,
  });

  /// The look of this page.
  final PageLook look;

  /// The look of the page above it.
  final PageLook above;

  /// From 0 to 1 when this page comes in.
  final Animation<double> animation;

  /// From 0 to 1 when the page above comes in.
  final Animation<double> aboveAnimation;

  /// True: the pages follow a finger, thus with no curve.
  final bool followsFinger;

  /// The page.
  final Widget child;

  @override
  State<PageLookView> createState() => _PageLookViewState();
}

/// Remembers the end that a motion started from. A motion that turns back before its end keeps its curve, thus the page does
/// not jump.
class _Side {
  Animation<double>? _animation;
  bool? _entered;

  void follow(Animation<double> animation) {
    if (_animation == animation) return;
    stop();
    _animation = animation..addStatusListener(_onStatus);
    _onStatus(animation.status);
  }

  void stop() => _animation?.removeStatusListener(_onStatus);

  void _onStatus(AnimationStatus status) => _entered = switch (status) {
    AnimationStatus.forward => _entered ?? true,
    AnimationStatus.reverse => _entered ?? false,
    _ => null,
  };

  double get value => _animation?.value ?? 1;

  /// True while a page comes in, and false while it goes out.
  bool get comesIn => _entered ?? true;
}

class _PageLookViewState extends State<PageLookView> {
  final _Side _own = _Side();
  final _Side _above = _Side();

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(PageLookView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _follow();
  }

  void _follow() {
    _own.follow(widget.animation);
    _above.follow(widget.aboveAnimation);
  }

  @override
  void dispose() {
    _own.stop();
    _above.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final easing = mono.easing;
    final reduced = reducedMotionOf(context);
    final sign = Directionality.of(context) == TextDirection.ltr ? 1 : -1;

    /// The progress of a page that moves: ease-out in the two directions.
    double progress(_Side side) => widget.followsFinger
        ? side.value
        : side.comesIn
        ? easing.easeOut.transform(side.value)
        : 1 - easing.easeOut.transform(1 - side.value);

    // The two steps of a fade as parts of its full time.
    final out = mono.duration.pageOut.inMicroseconds;
    final total = reduced ? out + mono.timing.reducedIn.inMicroseconds : mono.duration.page.inMicroseconds;
    final end = reduced ? total : out + mono.duration.pageIn.inMicroseconds;
    double stepOut(double time) => easing.easeIn.transform((time * total / out).clamp(0, 1));
    double stepIn(double time) => easing.easeOut.transform(((time * total - out) / (end - out)).clamp(0, 1));

    var move = Offset.zero;
    var down = 0.0;
    var opacity = 1.0;
    // The layer between this page and the page below. It hides or shades the page below, also a page of a different library
    // and a page that this one replaces.
    var veil = 0.0;
    var veilColor = mono.color.bg;
    var fills = true;

    final value = _own.value;
    switch (widget.look) {
      case PageLook.none:
        break;
      case PageLook.fade:
        fills = false;
        if (_own.comesIn) {
          veil = stepOut(value);
          opacity = stepIn(value);
          if (!reduced) down = mono.space.x2 * (1 - opacity);
        } else {
          veil = 1 - stepIn(1 - value);
          opacity = 1 - stepOut(1 - value);
        }
      case PageLook.push || PageLook.cover || PageLook.crossFade when reduced:
      case PageLook.crossFade:
        opacity = easing.standard.transform(value);
      case PageLook.push:
        final place = progress(_own);
        move = Offset((1 - place) * sign, 0);
        veil = value == 1 ? 0 : _belowShade * place;
        veilColor = const Color(0xFF000000); // ignore-rule: a shade is black in the two themes
      case PageLook.cover:
        move = Offset(0, 1 - progress(_own));
    }

    if (!reduced && _above.value > 0) {
      if (widget.above == PageLook.push) move -= Offset(_belowTravel * sign * progress(_above), 0);
      if (widget.above == PageLook.fade && !_above.comesIn) down += mono.space.x2 * (1 - stepIn(1 - _above.value));
    }

    return PageCanvas(
      move: move,
      down: down,
      opacity: opacity,
      veil: veilColor.withValues(alpha: veil),
      fill: fills ? mono.color.bg : null,
      child: widget.child,
    );
  }
}

/// Paints a page at a place, with an opacity, above a layer that covers the full place of the page.
class PageCanvas extends SingleChildRenderObjectWidget {
  /// Paints [child].
  const PageCanvas({
    super.key,
    required this.move,
    required this.down,
    required this.opacity,
    required this.veil,
    required this.fill,
    super.child,
  });

  /// The distance as a part of the size of the page.
  final Offset move;

  /// The distance to the bottom in logical pixels.
  final double down;

  /// The opacity of the page.
  final double opacity;

  /// The color of the layer below the page.
  final Color veil;

  /// The background of the page.
  final Color? fill;

  @override
  RenderPageCanvas createRenderObject(BuildContext context) => RenderPageCanvas(this);

  @override
  void updateRenderObject(BuildContext context, RenderPageCanvas renderObject) => renderObject.page = this;
}

/// The render object of a [PageCanvas].
class RenderPageCanvas extends RenderProxyBox {
  /// Makes the render object for [_page].
  RenderPageCanvas(this._page);

  final LayerHandle<ClipRectLayer> _clip = LayerHandle();
  final LayerHandle<OpacityLayer> _fade = LayerHandle();
  PageCanvas _page;

  /// The values of the widget.
  PageCanvas get page => _page;
  set page(PageCanvas value) {
    final old = _page;
    _page = value;
    if (_fades(old) != _fades(value)) markNeedsCompositingBitsUpdate();
    if ((old.opacity == 0) != (value.opacity == 0)) markNeedsSemanticsUpdate();
    if (old.move != value.move || old.down != value.down) markNeedsSemanticsUpdate();
    if (old.move != value.move ||
        old.down != value.down ||
        old.opacity != value.opacity ||
        old.veil != value.veil ||
        old.fill != value.fill) {
      markNeedsPaint();
    }
  }

  static bool _fades(PageCanvas page) => page.opacity > 0 && page.opacity < 1;

  Offset get _place => Offset(page.move.dx * size.width, page.move.dy * size.height + page.down);

  @override
  bool get alwaysNeedsCompositing => _fades(page);

  void _paintPage(PaintingContext context, Offset offset) {
    if (page.fill case final fill?) context.canvas.drawRect(offset & size, Paint()..color = fill);
    super.paint(context, offset);
  }

  void _paintAll(PaintingContext context, Offset offset) {
    if (page.veil.a > 0) context.canvas.drawRect(offset & size, Paint()..color = page.veil);
    if (_fades(page)) {
      final alpha = (page.opacity * 255).round();
      _fade.layer = context.pushOpacity(offset + _place, alpha, _paintPage, oldLayer: _fade.layer);
      return;
    }
    _fade.layer = null;
    if (page.opacity > 0) _paintPage(context, offset + _place);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_place == Offset.zero) {
      _clip.layer = null;
      _paintAll(context, offset);
    } else {
      _clip.layer = context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        _paintAll,
        oldLayer: _clip.layer,
      );
    }
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final place = _place;
    transform.translateByDouble(place.dx, place.dy, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => result.addWithPaintOffset(
    offset: _place,
    position: position,
    hitTest: (result, position) => super.hitTestChildren(result, position: position),
  );

  // A press on the page never goes to the page below.
  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (page.opacity > 0) super.visitChildrenForSemantics(visitor);
  }

  @override
  void dispose() {
    _clip.layer = null;
    _fade.layer = null;
    super.dispose();
  }
}

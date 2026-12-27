import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../base/motion.dart';
import '../theme/mono_theme.dart';
import '../tokens/tokens.g.dart';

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

/// The two steps of a change of the content, as parts of its full time: the old content goes out, then the new content comes
/// in. With reduced motion, the second step is shorter and nothing moves.
final class FadeSteps {
  /// The steps for a change of the content only.
  const FadeSteps(this._mono, {required this.reduced}) : _isPage = false;

  /// The steps for a page. Its full time is longer than the two steps, because a photo that is on the two pages needs it.
  const FadeSteps.page(this._mono, {required this.reduced}) : _isPage = true;

  final MonoTokens _mono;

  final bool _isPage;

  /// True when nothing must move.
  final bool reduced;

  Duration get _out => _mono.duration.pageOut;

  Duration get _in => reduced ? _mono.timing.reducedIn : _mono.duration.pageIn;

  /// The full time.
  Duration get duration => _isPage && !reduced ? _mono.duration.page : _out + _in;

  /// The progress of the first step at [time], from 0 to 1. The opacity of the old content is 1 minus this value.
  double stepOut(double time) => _mono.easing.easeIn.transform(_part(time, Duration.zero, _out));

  /// The progress of the second step: the opacity of the new content.
  double stepIn(double time) => _mono.easing.easeOut.transform(_part(time, _out, _in));

  /// The distance of the new content to its place.
  double down(double time) => reduced ? 0 : _mono.space.x2 * (1 - stepIn(time));

  double _part(double time, Duration start, Duration length) =>
      ((time * duration.inMicroseconds - start.inMicroseconds) / length.inMicroseconds).clamp(0.0, 1.0);
}

/// The motion of a page of a different library that is below a page of the package.
Widget? moveBelow(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  bool allowSnapshotting,
  Widget? child,
) => _MoveBelow(animation: secondaryAnimation, child: child);

class _MoveBelow extends StatefulWidget {
  const _MoveBelow({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget? child;

  @override
  State<_MoveBelow> createState() => _MoveBelowState();
}

class _MoveBelowState extends State<_MoveBelow> {
  final _Side _above = _Side();

  @override
  void initState() {
    super.initState();
    _above.follow(widget.animation);
  }

  @override
  void didUpdateWidget(_MoveBelow oldWidget) {
    super.didUpdateWidget(oldWidget);
    _above.follow(widget.animation);
  }

  @override
  void dispose() {
    _above.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sign = Directionality.of(context) == TextDirection.ltr ? 1 : -1;
    final travel = reducedMotionOf(context) ? 0.0 : MonoRatio.tokens.pageBelow;
    final easeOut = context.mono.easing.easeOut;
    return AnimatedBuilder(
      animation: widget.animation,
      builder: (context, child) => ClipRect(
        child: FractionalTranslation(
          translation: Offset(
            -travel *
                sign *
                _above.progress(easeOut, linear: Navigator.maybeOf(context)?.userGestureInProgress ?? false),
            0,
          ),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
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

  /// The progress of a page that moves: [easeOut] in the two directions, and [linear] below a finger.
  double progress(Curve easeOut, {required bool linear}) => linear
      ? value
      : comesIn
      ? easeOut.transform(value)
      : 1 - easeOut.transform(1 - value);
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

    double progress(_Side side) => side.progress(easing.easeOut, linear: widget.followsFinger);
    final steps = FadeSteps.page(mono, reduced: reduced);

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
          veil = steps.stepOut(value);
          opacity = steps.stepIn(value);
          down = steps.down(value);
        } else {
          veil = 1 - steps.stepIn(1 - value);
          opacity = 1 - steps.stepOut(1 - value);
        }
      case PageLook.push || PageLook.cover || PageLook.crossFade when reduced:
      case PageLook.crossFade:
        opacity = easing.standard.transform(value);
      case PageLook.push:
        final place = progress(_own);
        move = Offset((1 - place) * sign, 0);
        veil = value == 1 ? 0 : MonoOpacity.tokens.pageBelow * place;
        veilColor = const Color(0xFF000000); // ignore-rule: a shade is black in the two themes
      case PageLook.cover:
        move = Offset(0, 1 - progress(_own));
    }

    if (!reduced && _above.value > 0) {
      if (widget.above == PageLook.push) move -= Offset(MonoRatio.tokens.pageBelow * sign * progress(_above), 0);
      if (widget.above == PageLook.fade && !_above.comesIn) down += steps.down(1 - _above.value);
    }

    return PageCanvas(
      animation: widget.animation,
      moves: !reduced && (widget.look == PageLook.push || widget.look == PageLook.cover),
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
    required this.animation,
    required this.moves,
    required this.move,
    required this.down,
    required this.opacity,
    required this.veil,
    required this.fill,
    super.child,
  });

  /// The animation of the page. While the page goes away, a press operates the page below.
  final Animation<double> animation;

  /// True for a page that comes from an edge, and false for a page that fades.
  final bool moves;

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

  /// A page below a different page can have no size yet, and a part of it can ask for its place at that time.
  Offset get _place =>
      hasSize ? Offset(page.move.dx * size.width, page.move.dy * size.height + page.down) : Offset(0, page.down);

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

  // A press on the page does not go to the page below. While this page goes away, the user is already on the page below: only
  // a page that moves takes a press, at the place where the user sees it.
  @override
  bool hitTestSelf(Offset position) =>
      page.animation.status != AnimationStatus.reverse || (page.moves && (_place & size).contains(position));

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

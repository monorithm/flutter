import 'package:flutter/widgets.dart';

import '../base/motion.dart';
import '../theme/mono_theme.dart';
import 'mono_page_route.dart';

/// A photo that is on a card and on the page that the card opens. It moves from the one place to the other with the motion of
/// the page, and it follows a back gesture (clause image-frame/shared-element).
///
/// The two photos have the same [tag]. With reduced motion, the photo does not move, and the pages fade.
class SharedPhoto extends StatefulWidget {
  /// Moves [child] between two pages.
  const SharedPhoto({super.key, required this.tag, this.corners = BorderRadius.zero, required this.child});

  /// The identity of the photo. It is different for each photo of a page.
  final Object tag;

  /// The corners of the photo at this place. They change during the motion.
  final BorderRadius corners;

  /// The photo. It must fill its box and keep its proportions, for example with [BoxFit.cover].
  final Widget child;

  @override
  State<SharedPhoto> createState() => _SharedPhotoState();
}

class _SharedPhotoState extends State<SharedPhoto> {
  /// The pages that have this photo: its own one, and the ones around the navigators in them.
  List<MonoPageTransition<dynamic>> _pages = const [];

  void _leave(Object tag) {
    for (final page in _pages) {
      page.sharedPhotos.remove(tag);
    }
    _pages = const [];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _leave(widget.tag);
    final pages = <MonoPageTransition<dynamic>>[];
    for (
      BuildContext? place = context;
      place != null;
      place = place.findAncestorStateOfType<NavigatorState>()?.context
    ) {
      if (ModalRoute.of(place) case final MonoPageTransition<dynamic> page) {
        pages.add(page..sharedPhotos.add(widget.tag));
      }
    }
    _pages = pages;
  }

  @override
  void didUpdateWidget(SharedPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tag == widget.tag) return;
    for (final page in _pages) {
      page.sharedPhotos
        ..remove(oldWidget.tag)
        ..add(widget.tag);
    }
  }

  @override
  void dispose() {
    _leave(widget.tag);
    super.dispose();
  }

  static Widget _flight(
    BuildContext context,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext from,
    BuildContext to,
  ) {
    BorderRadius corners(BuildContext hero) =>
        hero.findAncestorWidgetOfExactType<SharedPhoto>()?.corners ?? BorderRadius.zero;
    // The animation goes from 0 to 1 for a push, and from 1 to 0 for a return.
    final (card, page) = direction == HeroFlightDirection.push ? (from, to) : (to, from);
    final between = BorderRadiusTween(begin: corners(card), end: corners(page));
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) => ClipRRect(borderRadius: between.evaluate(animation)!, child: child),
      child: (page.widget as Hero).child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final curve = context.mono.easing.easeInOut;
    return HeroMode(
      enabled: !reducedMotionOf(context),
      child: Hero(
        tag: widget.tag,
        curve: curve,
        reverseCurve: curve.flipped,
        transitionOnUserGestures: true,
        createRectTween: (begin, end) => RectTween(begin: begin, end: end),
        flightShuttleBuilder: _flight,
        child: widget.child,
      ),
    );
  }
}

/// Makes the photos of the navigator in [child] move between its pages. [Navigator] needs a controller of its own for this,
/// also when it is in a different navigator.
class SharedPhotoScope extends StatefulWidget {
  /// Adds the controller for the navigator in [child].
  const SharedPhotoScope({super.key, required this.child});

  /// The navigator.
  final Widget child;

  @override
  State<SharedPhotoScope> createState() => _SharedPhotoScopeState();
}

class _SharedPhotoScopeState extends State<SharedPhotoScope> {
  final HeroController _controller = HeroController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HeroControllerScope(controller: _controller, child: widget.child);
}

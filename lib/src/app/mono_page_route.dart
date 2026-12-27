import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../base/dismiss.dart';
import '../base/kept_focus.dart';
import '../base/motion.dart';
import '../components/bottom_sheet/side_space.dart';
import '../theme/mono_theme.dart';
import '../tokens/tokens.g.dart';
import 'mono_window.dart';
import 'open_surfaces.dart';
import 'page_back.dart';
import 'page_look.dart';
import 'router_page.dart';
import 'status_bar_tap.dart';

/// The motion of a page.
enum MonoPageMotion {
  /// The page of a stack. A phone and a tablet push it, and a computer changes the content with a fade in two steps.
  page,

  /// A different destination of the main navigation. With a tab bar, its content changes with a cross-fade of 150 ms. Next to
  /// a rail or a sidebar, it changes with the fade in two steps.
  destination,

  /// The page changes immediately.
  none,
}

/// A page of the app with the motion of the design.
///
/// - A phone and a tablet push the page from the end side in 360 ms. The page below moves by 30 % of its width and becomes
///   darker. The page follows a back gesture: the swipe from the start edge on an iPhone, and the gesture of the system on
///   Android.
/// - A computer changes the content with a fade: the old content goes out in 90 ms, then the new content comes in for
///   210 ms from 8 px below its place. A press or a key ends the motion.
/// - With [PageRoute.fullscreenDialog], the page covers the page below from the bottom edge, for example an editor.
/// - With reduced motion, the pages only fade.
///
/// `Navigator.pop` closes the page together with a popover, a menu, or a select that is open on it. On a route that is not from
/// this package, for example a `MaterialPageRoute`, a pop with no result closes only the open part. There, close this part
/// before the page.
///
/// The density of the theme tells if the device is a computer.
class MonoPageRoute<T> extends PageRoute<T> with HoldsBack<T>, MonoPageTransition<T> {
  /// Makes the route of a page.
  MonoPageRoute({
    required this.builder,
    this.motion = MonoPageMotion.page,
    super.settings,
    this.maintainState = true,
    super.fullscreenDialog,
    super.allowSnapshotting,
  });

  /// Builds the page.
  final WidgetBuilder builder;

  @override
  final MonoPageMotion motion;

  @override
  final bool maintainState;

  @override
  Widget buildContent(BuildContext context) => builder(context);
}

/// A page for a router that has a list of pages, with the motion of [MonoPageRoute].
class MonoPage<T> extends Page<T> {
  /// Makes the page.
  const MonoPage({
    required this.child,
    this.motion = MonoPageMotion.page,
    this.maintainState = true,
    this.fullscreenDialog = false,
    super.key,
    super.name,
    super.arguments,
    super.restorationId,
    super.canPop,
    super.onPopInvoked,
  });

  /// The content.
  final Widget child;

  /// The motion of the page.
  final MonoPageMotion motion;

  /// True keeps the state of the page while a different page is above it.
  final bool maintainState;

  /// True for a page that opens above the task, for example an editor.
  final bool fullscreenDialog;

  @override
  Route<T> createRoute(BuildContext context) => _PageBasedRoute<T>(this);
}

class _PageBasedRoute<T> extends PageRoute<T> with HoldsBack<T>, MonoPageTransition<T> {
  _PageBasedRoute(MonoPage<T> page) : super(settings: page);

  MonoPage<T> get _page => settings as MonoPage<T>;

  @override
  MonoPageMotion get motion => _page.motion;

  @override
  bool get maintainState => _page.maintainState;

  @override
  bool get fullscreenDialog => _page.fullscreenDialog;

  @override
  Widget buildContent(BuildContext context) => _page.child;
}

/// The motion of a page. Two routes use it: [MonoPageRoute], and the route of a [MonoPage].
mixin MonoPageTransition<T> on PageRoute<T> implements PageBackTarget {
  /// Builds the content of the page.
  Widget buildContent(BuildContext context);

  /// The motion that the app selected.
  MonoPageMotion get motion;

  /// The look of the page above this one, for the motion of this page.
  PageLook _above = PageLook.push;
  bool _watches = false;

  /// True after a pop that the app permitted.
  bool _goes = false;

  /// The names of the shared photos on this page. A photo adds its name while it is on the page.
  @internal
  final List<Object> sharedPhotos = [];

  /// The page below this one, when it can share a photo with it.
  MonoPageTransition<dynamic>? _below;

  /// True when a photo moves between this page and the page below.
  bool get _sharesPhoto => _below != null && sharedPhotos.any(_below!.sharedPhotos.contains);

  BuildContext? get _context => navigator?.context;

  bool get _isReduced => _context != null && reducedMotionOf(_context!);

  /// The look of the motion on this device.
  @internal
  PageLook get look {
    final context = _context;
    return switch (motion) {
      MonoPageMotion.none => PageLook.none,
      // Only a tab bar has the cross-fade.
      MonoPageMotion.destination when context == null || MonoWindow.of(context).layout == MonoLayout.phone =>
        PageLook.crossFade,
      MonoPageMotion.destination => PageLook.fade,
      MonoPageMotion.page when context == null => PageLook.push,
      MonoPageMotion.page when context!.mono.density == MonoDensity.pointer => PageLook.fade,
      MonoPageMotion.page when fullscreenDialog => PageLook.cover,
      MonoPageMotion.page => PageLook.push,
    };
  }

  /// A press and a key end a fade. A push continues, because the page follows the finger.
  bool get _endsAtInput => _isReduced || look == PageLook.fade || look == PageLook.crossFade;

  /// While a surface is open or closes, the new content shows immediately below it.
  bool get _isCovered =>
      _endsAtInput &&
      (OpenSurfaces.any || (_context != null && _context!.mounted && ModalRoute.isCurrentOf(_context!) == false));

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  Duration get transitionDuration {
    final mono = _context?.mono;
    if (mono == null || _isCovered) return Duration.zero;
    return switch (look) {
      PageLook.none => Duration.zero,
      PageLook.fade => FadeSteps.page(mono, reduced: _isReduced).duration,
      _ when _isReduced => mono.timing.reducedIn,
      PageLook.crossFade => mono.duration.fast,
      PageLook.cover => mono.timing.max,
      PageLook.push => mono.duration.page,
    };
  }

  @override
  Duration get reverseTransitionDuration {
    final mono = _context?.mono;
    if (mono == null || _isCovered) return Duration.zero;
    return switch (look) {
      PageLook.none || PageLook.fade => transitionDuration,
      _ when _isReduced => mono.timing.reducedOut,
      PageLook.crossFade => mono.duration.fast,
      // A photo needs the same time in the two directions (clause image-frame/shared-element), and it moves with its page.
      PageLook.cover || PageLook.push => _sharesPhoto ? mono.duration.page : mono.duration.slide,
    };
  }

  @override
  AnimationController createAnimationController() => AnimationController(
    duration: transitionDuration,
    reverseDuration: reverseTransitionDuration,
    vsync: navigator!,
    animationBehavior: AnimationBehavior.preserve,
  );

  /// The page of a different library below this page also moves to the side.
  @override
  DelegatedTransitionBuilder? get delegatedTransition => look == PageLook.push && !_isReduced ? moveBelow : null;

  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) =>
      nextRoute is MonoPageTransition || (nextRoute is PageRoute && !nextRoute.fullscreenDialog);

  @override
  TickerFuture didPush() {
    final done = super.didPush();
    _watch();
    return done;
  }

  @override
  bool didPop(T? result) {
    // The window, the density, and the setting for reduced motion can be different now.
    controller?.reverseDuration = reverseTransitionDuration;
    final pops = super.didPop(result);
    if (pops) {
      _goes = true;
      _watch();
    }
    return pops;
  }

  @override
  void didChangePrevious(Route<dynamic>? previousRoute) {
    super.didChangePrevious(previousRoute);
    _below = previousRoute is MonoPageTransition ? previousRoute : null;
  }

  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    if (nextRoute is MonoPageTransition) _above = nextRoute.look;
    // A surface that opens during a fade ends it.
    if (nextRoute is PopupRoute && _endsAtInput) _finish();
    super.didChangeNext(nextRoute);
  }

  @override
  void didPopNext(Route<dynamic> nextRoute) {
    if (nextRoute is MonoPageTransition) _above = nextRoute.look;
    super.didPopNext(nextRoute);
  }

  // The end of a motion.

  void _watch() {
    if (_watches || !_endsAtInput || !(controller?.isAnimating ?? false)) return;
    _watches = true;
    controller!.addStatusListener(_onStatus);
    HardwareKeyboard.instance.addHandler(_onKey);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    OpenSurfaces.instance.addListener(_onSurface);
  }

  void _unwatch() {
    if (!_watches) return;
    _watches = false;
    controller?.removeStatusListener(_onStatus);
    HardwareKeyboard.instance.removeHandler(_onKey);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    OpenSurfaces.instance.removeListener(_onSurface);
  }

  void _onStatus(AnimationStatus status) {
    if (!status.isAnimating) _unwatch();
  }

  bool _onKey(KeyEvent event) {
    if (event is KeyDownEvent) _finish();
    return false;
  }

  void _onPointer(PointerEvent event) {
    if (event is PointerDownEvent) _finish();
  }

  void _onSurface() {
    if (OpenSurfaces.any) _finish();
  }

  /// Shows the end of the motion immediately.
  void _finish() {
    final controller = this.controller;
    if (controller == null || !controller.isAnimating || (navigator?.userGestureInProgress ?? false)) return;
    _unwatch();
    controller.value = controller.status == AnimationStatus.reverse ? 0 : 1;
  }

  @override
  void dispose() {
    _unwatch();
    super.dispose();
  }

  // The back gesture.

  @internal
  @override
  PageRoute<dynamic> get route => this;

  @internal
  @override
  bool get followsFinger => look == PageLook.push && popGestureEnabled;

  @override
  void handleCancelBackGesture() => endBackGesture(pops: false);

  @override
  void handleCommitBackGesture() => endBackGesture(pops: true);

  @internal
  @override
  void endBackGesture({required bool pops, double velocity = 0}) {
    final navigator = this.navigator;
    final controller = this.controller;
    if (navigator == null || controller == null) return;
    // A page that the app covered during the gesture goes back to its place. A page that the app closed continues to close.
    final isGone = _goes;
    if (isCurrent && pops && popDisposition != RoutePopDisposition.doNotPop) navigator.pop();
    // A router can refuse the pop, for example to ask a question first. The page then goes back to its place.
    final back = _goes && !isGone;
    if (back || isActive) _settle(controller, navigator.context, back: back, velocity: velocity);
    if (!controller.isAnimating) {
      navigator.didStopUserGesture();
      return;
    }
    void onStatus(AnimationStatus status) {
      controller.removeStatusListener(onStatus);
      navigator.didStopUserGesture();
    }

    controller.addStatusListener(onStatus);
  }

  /// Moves the page to its end from the place of the finger, with the spring of a release.
  void _settle(AnimationController controller, BuildContext context, {required bool back, required double velocity}) {
    final target = back ? 0.0 : 1.0;
    if (controller.value == target) return;
    if (_isReduced) {
      if (back) {
        controller.reverse();
      } else {
        controller.forward();
      }
      return;
    }
    final simulation = SpringSimulation(
      context.mono.spring.sheet,
      controller.value,
      target,
      velocity,
      snapToEnd: true,
      tolerance: const Tolerance(distance: 0.001, velocity: 0.01),
    );
    if (back) {
      controller.animateBackWith(simulation);
    } else {
      controller.animateWith(simulation);
    }
  }

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) =>
      Semantics(
        scopesRoute: true,
        explicitChildNodes: true,
        child: MonoSideSheetSpace(
          child: StatusBarTap(
            child: FocusHome(
              child: RouterPage(route: this, child: buildContent(context)),
            ),
          ),
        ),
      );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => PageBackArea(
    target: this,
    child: PageLookView(
      look: look,
      above: _above,
      animation: animation,
      aboveAnimation: secondaryAnimation,
      followsFinger: navigator?.userGestureInProgress ?? false,
      child: child,
    ),
  );
}

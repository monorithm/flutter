import 'package:flutter/widgets.dart';

import '../base/motion.dart';
import '../theme/mono_theme.dart';
import 'mono_window.dart';

/// A page of the app with the motion of the design.
///
/// A phone and a tablet push the page from the end side in 360 ms, and the page below moves by 30 % of its width. A computer
/// changes the content with a fade. With reduced motion, the pages only fade.
class MonoPageRoute<T> extends PageRoute<T> with MonoPageTransition<T> {
  /// Makes the route of a page.
  MonoPageRoute({
    required this.builder,
    super.settings,
    this.maintainState = true,
    super.fullscreenDialog,
    super.allowSnapshotting,
  });

  /// Builds the page.
  final WidgetBuilder builder;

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

  /// True keeps the state of the page while a different page is above it.
  final bool maintainState;

  /// True for a page that opens above the task, for example an editor.
  final bool fullscreenDialog;

  @override
  Route<T> createRoute(BuildContext context) => _PageBasedRoute<T>(this);
}

class _PageBasedRoute<T> extends PageRoute<T> with MonoPageTransition<T> {
  _PageBasedRoute(MonoPage<T> page) : super(settings: page);

  MonoPage<T> get _page => settings as MonoPage<T>;

  @override
  bool get maintainState => _page.maintainState;

  @override
  bool get fullscreenDialog => _page.fullscreenDialog;

  @override
  Widget buildContent(BuildContext context) => _page.child;
}

/// The motion of a page. Two routes use it: [MonoPageRoute], and the route of a [MonoPage].
mixin MonoPageTransition<T> on PageRoute<T> {
  /// Builds the content of the page.
  Widget buildContent(BuildContext context);

  BuildContext? get _context => navigator?.context;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  bool get _isReduced => _context != null && reducedMotionOf(_context!);

  @override
  Duration get transitionDuration {
    final context = _context;
    if (context == null) return Duration.zero;
    return _isReduced ? context.mono.timing.reducedIn : context.mono.duration.page;
  }

  @override
  Duration get reverseTransitionDuration {
    final context = _context;
    if (context == null) return Duration.zero;
    return _isReduced ? context.mono.timing.reducedOut : context.mono.duration.slide;
  }

  @override
  AnimationController createAnimationController() => AnimationController(
    duration: transitionDuration,
    reverseDuration: reverseTransitionDuration,
    vsync: navigator!,
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) => nextRoute is MonoPageTransition;

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) =>
      Semantics(scopesRoute: true, explicitChildNodes: true, child: buildContent(context));

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final mono = context.mono;
    final isDesktop = MonoWindow.of(context).layout == MonoLayout.desktop;
    if (reducedMotionOf(context) || isDesktop) return FadeTransition(opacity: animation, child: child);
    final direction = Directionality.of(context);
    final curve = mono.easing.easeOut;
    return SlideTransition(
      textDirection: direction,
      position: CurvedAnimation(
        parent: secondaryAnimation,
        curve: curve,
        reverseCurve: curve.flipped,
      ).drive(Tween(begin: Offset.zero, end: const Offset(-0.3, 0))),
      child: SlideTransition(
        textDirection: direction,
        position: CurvedAnimation(
          parent: animation,
          curve: curve,
          reverseCurve: curve.flipped,
        ).drive(Tween(begin: const Offset(1, 0), end: Offset.zero)),
        child: DecoratedBox(
          decoration: BoxDecoration(color: mono.color.bg),
          child: child,
        ),
      ),
    );
  }
}

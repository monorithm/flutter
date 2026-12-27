import 'package:flutter/widgets.dart';

import '../feedback/feedback.g.dart';
import '../feedback/moments.dart';
import '../l10n/localizations.dart';
import '../theme/mono_theme.dart';
import 'announcer.dart';
import 'follow_opener.dart';
import 'motion.dart';

/// The times and the curves of a modal surface.
@immutable
final class ModalMotion {
  /// Makes the motion.
  const ModalMotion({required this.enter, required this.exit, required this.enterCurve, required this.exitCurve});

  /// The time of the entrance.
  final Duration enter;

  /// The time of the exit.
  final Duration exit;

  /// The curve of the entrance.
  final Curve enterCurve;

  /// The curve of the exit.
  final Curve exitCurve;
}

/// Opens a modal surface above the page and completes with the result.
///
/// - The page behind gets no press, no focus, and no reading. A scrim covers it.
/// - Escape, Back, and a press on the scrim close the surface with no result when [dismissible] is true.
/// - The surface has the theme, the direction, and the language of [context], and it follows a change while it is open.
/// - The focus goes into the surface. At the close, it goes back to the control that had it.
/// - With reduced motion, the scrim and the surface only fade: 150 ms in, 100 ms out. [builder] gets the animation and must
///   not move the surface then (see `reducedMotionOf`).
Future<T?> showModalSurface<T>({
  required BuildContext context,
  required String source,
  required ModalMotion motion,
  required Widget Function(BuildContext context, Animation<double> animation) builder,
  bool dismissible = true,
  String? barrierLabel,
  FocusNode? initialFocusNode,
  bool useRootNavigator = true,
  RouteSettings? settings,
}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  return navigator.push(
    ModalSurfaceRoute<T>(
      opener: context,
      link: OpenerLink.of(context, to: navigator.context),
      source: source,
      motion: reducedMotionOf(context)
          ? ModalMotion(
              enter: context.mono.timing.reducedIn,
              exit: context.mono.timing.reducedOut,
              enterCurve: context.mono.easing.easeOut,
              exitCurve: context.mono.easing.easeIn,
            )
          : motion,
      surfaceBuilder: builder,
      dismissible: dismissible,
      label: barrierLabel ?? MonoLocalizations.of(context).commonClose,
      initialFocusNode: initialFocusNode,
      scrim: context.mono.color.scrim,
      settings: settings,
    ),
  );
}

/// The route of a modal surface. Use [showModalSurface].
class ModalSurfaceRoute<T> extends PopupRoute<T> {
  /// Makes the route.
  ModalSurfaceRoute({
    required this.opener,
    required this.link,
    required this.source,
    required this.motion,
    required this.surfaceBuilder,
    required this.dismissible,
    required this.label,
    required this.scrim,
    this.initialFocusNode,
    super.settings,
  });

  /// The place that opened the surface. It gets the moments.
  final BuildContext opener;

  /// The values of the place that opened the surface.
  final OpenerLink link;

  /// The id of the contract, for the moments open and close.
  final String source;

  /// The times and the curves.
  final ModalMotion motion;

  /// Builds the surface and its place in the window.
  final Widget Function(BuildContext context, Animation<double> animation) surfaceBuilder;

  /// True: Escape, Back, and a press on the scrim close the surface.
  final bool dismissible;

  /// The name of the scrim for a screen reader.
  final String label;

  /// The color of the scrim.
  final Color scrim;

  /// The control that gets the focus at the open.
  final FocusNode? initialFocusNode;

  @override
  Duration get transitionDuration => motion.enter;

  @override
  Duration get reverseTransitionDuration => motion.exit;

  @override
  bool get barrierDismissible => dismissible;

  @override
  Color get barrierColor => scrim;

  @override
  String get barrierLabel => label;

  @override
  TraversalEdgeBehavior get traversalEdgeBehavior => TraversalEdgeBehavior.closedLoop;

  @override
  AnimationController createAnimationController() => AnimationController(
    duration: transitionDuration,
    reverseDuration: reverseTransitionDuration,
    vsync: navigator!,
    // The fade stays when the system turns animations off.
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  TickerFuture didPush() {
    emitMoment(opener, MonoMoment.open, source: source);
    final first = initialFocusNode;
    if (first != null) WidgetsBinding.instance.addPostFrameCallback((_) => first.requestFocus());
    return super.didPush();
  }

  @override
  bool didPop(T? result) {
    final closes = super.didPop(result);
    if (closes) emitMoment(navigator?.context ?? opener, MonoMoment.close, source: source);
    return closes;
  }

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) {
    final curved = CurvedAnimation(parent: animation, curve: motion.enterCurve, reverseCurve: motion.exitCurve);
    return FollowOpener(
      link: link,
      child: AnnouncerHost(child: Builder(builder: (context) => surfaceBuilder(context, curved))),
    );
  }
}

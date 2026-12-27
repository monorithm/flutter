import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../app/open_surfaces.dart';
import '../feedback/feedback.g.dart';
import '../feedback/moments.dart';
import '../l10n/localizations.dart';
import '../theme/mono_theme.dart';
import '../components/bottom_sheet/sheet_focus.dart';
import 'announcer.dart';
import 'dismiss.dart';
import 'follow_opener.dart';
import 'last_input.dart';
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
/// - Escape, Back, and a press on the scrim close the surface with no result when [dismissible] is true. A press on the scrim
///   that closes a list or a menu of the surface does not close the surface.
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
  bool Function(BuildContext context)? fills,
  FocusNode? initialFocusNode,
  bool useRootNavigator = true,
  RouteSettings? settings,
}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  return navigator.push(
    modalSurfaceRoute<T>(
      context: context,
      navigator: navigator,
      source: source,
      motion: motion,
      builder: builder,
      dismissible: dismissible,
      barrierLabel: barrierLabel,
      fills: fills,
      initialFocusNode: initialFocusNode,
      settings: settings,
    ),
  );
}

/// The route of [showModalSurface], for a part that also closes the surface. Push it on [navigator].
///
/// With [hasScrim] false, no scrim covers the page. It is for a surface that fills the window.
ModalSurfaceRoute<T> modalSurfaceRoute<T>({
  required BuildContext context,
  required NavigatorState navigator,
  required String source,
  required ModalMotion motion,
  required Widget Function(BuildContext context, Animation<double> animation) builder,
  bool dismissible = true,
  bool hasScrim = true,
  String? barrierLabel,
  bool Function(BuildContext context)? fills,
  FocusNode? initialFocusNode,
  RouteSettings? settings,
}) => ModalSurfaceRoute<T>(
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
  hasScrim: hasScrim,
  label: barrierLabel ?? MonoLocalizations.of(context).commonClose,
  fills: fills,
  initialFocusNode: initialFocusNode,
  settings: settings,
);

/// The route of a modal surface. Use [showModalSurface].
class ModalSurfaceRoute<T> extends PopupRoute<T> with HoldsBack<T> {
  /// Makes the route.
  ModalSurfaceRoute({
    required this.opener,
    required this.link,
    required this.source,
    required this.motion,
    required this.surfaceBuilder,
    required this.dismissible,
    this.hasScrim = true,
    required this.label,
    this.fills,
    this.initialFocusNode,
    super.settings,
  }) : _origin = FocusOrigin.of(opener),
       _below = ModalRoute.of(opener);

  /// The place of the focus before the surface opened, and the page or the surface below this one.
  final FocusOrigin _origin;
  final ModalRoute<Object?>? _below;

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

  /// False: the surface fills the window, thus the page behind it does not become darker.
  final bool hasScrim;

  /// The name of the scrim for a screen reader.
  final String label;

  /// True: the surface fills the window at this time. There is no area next to it, thus VoiceOver does not get the action that
  /// closes the surface from there. The surface has its own control for it. Without a scrim, it always fills the window.
  final bool Function(BuildContext context)? fills;

  /// The control that gets the focus at the open.
  final FocusNode? initialFocusNode;

  @override
  Duration get transitionDuration => motion.enter;

  @override
  Duration get reverseTransitionDuration => motion.exit;

  @override
  bool get barrierDismissible => dismissible;

  @override
  Color? get barrierColor => null;

  @override
  String get barrierLabel => label;

  @override
  TraversalEdgeBehavior get traversalEdgeBehavior => TraversalEdgeBehavior.closedLoop;

  /// False when a list or a menu was open above the surface at the start of the press.
  bool _takesPress = true;

  @override
  Widget buildModalBarrier() => FollowOpener(
    link: link,
    child: Builder(
      builder: (context) {
        final scrim = context.mono.color.scrim;
        final color = hasScrim ? scrim : scrim.withValues(alpha: 0);
        return Listener(
          onPointerDown: (_) => _takesPress = isTop,
          child: AnimatedModalBarrier(
            color: _curve.drive(ColorTween(begin: color.withValues(alpha: 0), end: color)),
            // When the scrim cannot close the surface, the barrier of the framework makes a sound at a press.
            dismissible: true,
            onDismiss: () {
              if (dismissible && _takesPress) unawaited(navigator?.maybePop());
              _takesPress = true;
            },
            semanticsLabel: label,
            barrierSemanticsDismissible: dismissible && hasScrim && !(fills?.call(context) ?? false),
          ),
        );
      },
    ),
  );

  late final CurvedAnimation _curve = CurvedAnimation(
    parent: animation!,
    curve: motion.enterCurve,
    // The animation goes back from 1 to 0, thus the start of the exit curve is at its end.
    reverseCurve: motion.exitCurve.flipped,
  );

  @override
  void install() {
    super.install();
    OpenSurfaces.instance.add(this);
  }

  @override
  void dispose() {
    OpenSurfaces.instance.remove(this);
    _curve.dispose();
    super.dispose();
  }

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
    if (closes) {
      // The part of the page that got the open also gets the close.
      emitMoment(opener.mounted ? opener : navigator?.context ?? opener, MonoMoment.close, source: source);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // The framework gives the focus back to a control that is still there. The app can also open a different page or
        // dialog at the same time, or move the focus itself. After a press, a part of the page that closes decides.
        if (!LastInput.isKey || !(_below?.isCurrent ?? true)) return;
        final now = FocusManager.instance.primaryFocus;
        if (now == null || now is FocusScopeNode || now.context == null) _origin.restore();
      });
    }
    return closes;
  }

  /// The user can hold Escape down after it closed a surface above this one. This surface then stays open.
  static KeyEventResult _stopHeldEscape(FocusNode node, KeyEvent event) =>
      event is KeyRepeatEvent && event.logicalKey == LogicalKeyboardKey.escape
      ? KeyEventResult.handled
      : KeyEventResult.ignored;

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) =>
      FollowOpener(
        link: link,
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          includeSemantics: false,
          onKeyEvent: _stopHeldEscape,
          child: AnnouncerHost(child: Builder(builder: (context) => surfaceBuilder(context, _curve))),
        ),
      );
}

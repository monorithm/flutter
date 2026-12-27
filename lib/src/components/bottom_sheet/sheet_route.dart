import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/open_surfaces.dart';
import '../../base/anchored_surface.dart';
import '../../base/announcer.dart';
import '../../base/dismiss.dart';
import '../../base/follow_opener.dart';
import '../../base/motion.dart';
import '../../base/tab_steps.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/tokens.g.dart';
import 'sheet_engine.dart';
import 'sheet_focus.dart';
import 'sheet_snap.dart';
import 'sheet_view.dart';
import 'side_keys.dart';
import 'side_space.dart';

/// The parts of a sheet with one snap point: a menu, a dialog, a popover, a list, or a calendar on a phone.
@immutable
final class SheetParts {
  /// Makes the parts.
  const SheetParts({
    this.description,
    this.header,
    required this.content,
    this.footer,
    this.scrolls = true,
    this.padding,
  });

  /// One line about the sheet for a screen reader, which reads it after the name.
  final String? description;

  /// The part below the handle. It stays when the content scrolls, and a drag on it moves the sheet. `SheetHeader` shows a
  /// title and a close button.
  final Widget? header;

  /// The content. The sheet puts it in a scroll view.
  final Widget content;

  /// The part at the bottom edge, above the keyboard and the safe area, for example the actions.
  final Widget? footer;

  /// False: [content] has its own scroll view, for example a `ListView.builder` with no controller: the sheet has the
  /// controller. When there is more than one list, the list below the finger scrolls.
  final bool scrolls;

  /// The space around [content] when [scrolls] is true. The default is 8 px at the top, and 16 px at the other edges. The
  /// sheet adds the safe area at the bottom edge. The focus ring of the first control needs 4 px or more at the top.
  final EdgeInsetsGeometry? padding;
}

/// Opens a modal bottom sheet with one snap point at the height of its content, and completes with the result of
/// `Navigator.pop`.
///
/// - A drag down on the handle, on the header, or on the content closes it, with the rules of the bottom sheet. A content that
///   is higher than the screen scrolls first.
/// - Back, Escape, and a press on the scrim close it when [dismissible] is true. A `PopScope` in the content can refuse. When
///   [dismissible] is false, only the app closes it, and Back calls the function of the `PopScope` with `didPop` false.
/// - The sheet emits the moments open and close of [source], for example `menu`.
/// - [label] is the name for a screen reader, for example the title of a dialog. [role] is its role.
/// - The focus goes to [initialFocusNode], else into the sheet. At the close, it goes back to the control that had it.
/// - The sheet goes up with the on-screen keyboard. A field with the focus goes to the middle of the content.
/// - The sheet has the theme, the density, the direction, and the language of [context], and follows a change.
Future<T?> showContentSheet<T>({
  required BuildContext context,
  required String source,
  required String label,
  required SheetParts Function(BuildContext context) builder,
  SemanticsRole role = SemanticsRole.dialog,
  bool dismissible = true,
  FocusNode? initialFocusNode,
  bool useRootNavigator = true,
  RouteSettings? settings,
}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  return navigator.push(
    _contentRoute<T>(
      context,
      navigator,
      source: source,
      label: () => label,
      role: role,
      builder: builder,
      isDismissible: () => dismissible,
      initialFocusNode: initialFocusNode,
      settings: settings,
    ),
  );
}

SheetRoute<T> _contentRoute<T>(
  BuildContext context,
  NavigatorState navigator, {
  required String source,
  required String Function() label,
  SemanticsRole role = SemanticsRole.dialog,
  required SheetParts Function(BuildContext context) builder,
  required bool Function() isDismissible,
  FocusNode? initialFocusNode,
  RouteSettings? settings,
}) => SheetRoute<T>(
  opener: context,
  navigator: navigator,
  source: source,
  isDismissible: isDismissible,
  initialFocusNode: initialFocusNode,
  settings: settings,
  viewBuilder: (context, route) {
    final parts = builder(context);
    return SheetSemantics(
      route: route,
      role: role,
      label: label(),
      description: parts.description,
      child: SheetView(
        engine: route.engine,
        source: source,
        isSingle: true,
        openerPlace: route.openerPlace,
        header: parts.header,
        scrolls: parts.scrolls,
        padding: parts.padding,
        content: parts.content,
        footer: parts.footer,
        titleNode: route.titleNode,
      ),
    );
  },
);

/// The node of a sheet above a page for a screen reader. The gesture of the screen reader that closes a surface closes the sheet.
class SheetSemantics extends StatelessWidget {
  /// Gives [child] the name [label].
  const SheetSemantics({
    super.key,
    required this.route,
    this.role = SemanticsRole.dialog,
    required this.label,
    this.description,
    required this.child,
  });

  /// The route of the sheet.
  final SheetRoute<dynamic> route;

  /// The role of a sheet with a scrim. A side sheet has none, because the page next to it continues to operate.
  final SemanticsRole role;

  /// The name of the sheet.
  final String label;

  /// One line about the sheet, after the name.
  final String? description;

  /// The sheet.
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    scopesRoute: true,
    namesRoute: true,
    explicitChildNodes: true,
    role: route.isSide ? null : role,
    label: label,
    hint: description,
    onDismiss: route.isDismissible() ? () => unawaited(Navigator.maybePop(context)) : null,
    child: child,
  );
}

/// Shows the sheet of [showContentSheet] while [controller] is open. It takes the place of an `AnchoredSurface` on a phone.
///
/// The parts and [dismissible] follow each change of this widget, for example a different value of a list. When [child] goes
/// away, the sheet closes.
class ControlledSheet extends StatefulWidget {
  /// Opens a sheet for [child].
  const ControlledSheet({
    super.key,
    required this.controller,
    required this.source,
    required this.label,
    required this.builder,
    this.dismissible = true,
    this.initialFocusNode,
    this.onOpenChanged,
    required this.child,
  });

  /// Opens and closes the sheet. The sheet also closes the controller.
  final MonoOverlayController controller;

  /// The id of the contract, for the moments.
  final String source;

  /// The name for a screen reader.
  final String label;

  /// Builds the parts.
  final SheetParts Function(BuildContext context) builder;

  /// True: Back, Escape, a press on the scrim, and a drag close the sheet.
  final bool dismissible;

  /// The control that gets the focus at the open.
  final FocusNode? initialFocusNode;

  /// Tells that the sheet opened or closed.
  final ValueChanged<bool>? onOpenChanged;

  /// The trigger.
  final Widget child;

  @override
  State<ControlledSheet> createState() => _ControlledSheetState();
}

class _ControlledSheetState extends State<ControlledSheet> with AutomaticKeepAliveClientMixin {
  SheetRoute<void>? _route;

  /// The sheet closes when its trigger goes away. A turn of the phone makes the page lower, and a lazy list then removes the
  /// rows at its end.
  @override
  bool get wantKeepAlive => _route != null;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    if (widget.controller.isOpen) outsideBuild(_changed);
  }

  @override
  void didUpdateWidget(ControlledSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
      outsideBuild(_changed);
    }
    outsideBuild(() => _route?.rebuild());
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    final route = _route;
    _route = null;
    if (route != null) outsideBuild(route.remove);
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    if (widget.controller.isOpen && _route == null) {
      unawaited(_open());
    } else if (!widget.controller.isOpen) {
      final route = _route;
      _route = null;
      route?.close();
    }
  }

  Future<void> _open() async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = _route = _contentRoute<void>(
      context,
      navigator,
      source: widget.source,
      label: () => widget.label,
      builder: (context) => widget.builder(context),
      isDismissible: () => widget.dismissible,
      initialFocusNode: widget.initialFocusNode,
    );
    updateKeepAlive();
    // The focus is back at the trigger then.
    unawaited(route.completed.whenComplete(() => mounted ? updateKeepAlive() : null));
    widget.onOpenChanged?.call(true);
    await navigator.push(route);
    if (!mounted) return;
    if (_route == route) {
      _route = null;
      widget.controller.close();
    }
    widget.onOpenChanged?.call(false);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

bool _always() => true;

/// The route of a modal sheet, and of a side sheet.
///
/// The engine moves the sheet, and the scrim follows it. The animation of the route only gives the time of the exit. A menu or
/// a list that is open in the sheet gets Back, Escape, and a press before the sheet.
class SheetRoute<T> extends PopupRoute<T> with HoldsBack<T> implements SheetOwner, FocusSurface {
  /// Makes the route for [navigator]. A sheet that takes the place of a different surface gets the [focusOrigin] of that surface.
  SheetRoute({
    required this.opener,
    required NavigatorState navigator,
    required this.source,
    required this.viewBuilder,
    this.isDismissible = _always,
    this.canBeSide = false,
    this.initialSnap = MonoSheetSnap.half,
    this.onSnapChanged,
    this.initialFocusNode,
    FocusOrigin? focusOrigin,
    super.settings,
  }) : _link = OpenerLink.of(opener, to: navigator.context),
       _origin = focusOrigin ?? FocusOrigin.of(opener),
       _mono = opener.mono,
       _reducedMotion = reducedMotionOf(opener),
       barrierLabel = MonoLocalizations.of(opener).commonClose,
       _space = SideSpace.of(opener) {
    openerPlace = _origin.place ?? _placeOf(opener.findRenderObject());
  }

  static Rect _placeOf(RenderObject? box) =>
      box is RenderBox && box.attached && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : Rect.zero;

  /// The place that opened the sheet.
  final BuildContext opener;

  /// The id of the contract, for the moments.
  final String source;

  /// Builds the `SheetView` with its semantics.
  final Widget Function(BuildContext context, SheetRoute<T> route) viewBuilder;

  /// Tells if Back, Escape, a press on the scrim, and a drag close the sheet. It can change while the sheet is open.
  final bool Function() isDismissible;

  /// True: on a large window, the sheet is a side sheet.
  final bool canBeSide;

  /// The snap point at the open.
  final MonoSheetSnap initialSnap;

  /// Gets each new snap point.
  final ValueChanged<MonoSheetSnap>? onSnapChanged;

  /// The control that gets the focus at the open. The default is the title.
  final FocusNode? initialFocusNode;

  /// The focus of the title.
  final FocusNode titleNode = FocusNode(debugLabel: 'sheet title');

  /// The place of the control that opened the sheet, in the window. On a foldable, the sheet stays on this side of the fold.
  late final Rect openerPlace;

  final OpenerLink _link;
  final FocusOrigin _origin;
  final SideSpace _space;
  final ValueNotifier<int> _changes = ValueNotifier(0);
  final GlobalKey _viewKey = GlobalKey();

  /// The one view of the sheet. The app can give a different widget with the same sheet, for example after a load: the place,
  /// the scroll, and the focus then stay.
  final GlobalKey partsKey = GlobalKey(debugLabel: 'a sheet has one MonoSheet');
  late final Listenable _scrimChanges = Listenable.merge([engine, _changes]);
  late final _BackGesture _backGesture = _BackGesture(this);
  late final SideKeys _keys = SideKeys(
    page: () => _scopeOf(_page),
    sheet: () => _sheetScope,
    isActive: () => isActive && isTop,
    onEscape: () {
      if (isDismissible()) navigator?.maybePop();
    },
  );
  MonoTokens _mono;
  bool _reducedMotion;
  bool _isSide = false;
  bool _isCovered = false;
  bool _isGone = false;

  /// False when a menu or a list was open in the sheet at the start of the press. This press closes only the menu.
  bool _takesPress = true;
  Route<Object?>? _previous;

  /// The place of the sheet.
  late final SheetEngine engine = SheetEngine(vsync: navigator!, owner: this, initialSnap: initialSnap);

  /// True while the sheet is a side sheet.
  bool get isSide => _isSide;

  @override
  FocusOrigin get focusOrigin => _origin;

  @override
  Route<Object?>? get pageBeside => _isSide ? _previous : null;

  // The owner of the engine.

  @override
  bool get closable => isDismissible() && _takesPress;

  @override
  bool get reducedMotion => _reducedMotion;

  @override
  MonoTokens get mono => _mono;

  @override
  void emit(MonoMoment moment, {String? variant}) {
    final context = _viewKey.currentContext ?? (opener.mounted ? opener : navigator?.context);
    if (context != null) emitMoment(context, moment, variant: variant, source: source);
  }

  @override
  void snapChanged(MonoSheetSnap snap) => onSnapChanged?.call(snap);

  /// A drag that closes does the same as Back: the app can refuse it, and an own step of the content goes back first.
  @override
  bool askToClose() {
    if (popDisposition == RoutePopDisposition.doNotPop) {
      onPopInvokedWithResult(false, null);
      return false;
    }
    if (!willHandlePopInternally) return true;
    navigator?.pop();
    return false;
  }

  @override
  void closed() => close();

  /// The close button, and the down arrow on the handle at the lowest snap point: the same as Back, but a popover that is open in
  /// the sheet, or in the page next to it, closes together with the sheet.
  void back() {
    if (!isActive) return;
    BackGuard.closeAbove(this);
    unawaited(navigator?.maybePop());
  }

  /// Closes the sheet with no question to the app. The own steps of the content go away with it.
  void close() {
    if (!isActive) return;
    if (isCurrent) {
      navigator?.popUntil((route) => route != this);
    } else {
      remove();
    }
  }

  /// Takes the sheet away with no motion.
  void remove() {
    if (!isActive) return;
    if (!engine.isClosing) emit(MonoMoment.close);
    _leaveSpace();
    final hadFocus = _hasFocus;
    navigator?.removeRoute(this);
    // The next frame takes the sheet away, and the focus with it.
    if (hadFocus) WidgetsBinding.instance.addPostFrameCallback((_) => _giveFocusBack());
  }

  /// Builds the content again.
  void rebuild() {
    if (!_isGone) _changes.value++;
  }

  // The route.

  @override
  Duration get transitionDuration => _mono.duration.sheet;

  @override
  Duration get reverseTransitionDuration => _mono.duration.base;

  @override
  bool get barrierDismissible => isDismissible();

  @override
  RoutePopDisposition get popDisposition =>
      isDismissible() || willHandlePopInternally ? super.popDisposition : RoutePopDisposition.doNotPop;

  @override
  Color? get barrierColor => null;

  @override
  final String barrierLabel;

  @override
  TraversalEdgeBehavior get traversalEdgeBehavior =>
      _isSide ? TraversalEdgeBehavior.stop : TraversalEdgeBehavior.closedLoop;

  @override
  AnimationController createAnimationController() => AnimationController(
    duration: transitionDuration,
    reverseDuration: reverseTransitionDuration,
    vsync: navigator!,
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  TickerFuture didPush() {
    WidgetsBinding.instance.addObserver(_backGesture);
    emit(MonoMoment.open);
    _isSide = canBeSide && hasSideSheet(opener);
    _keepSpace();
    // A text field asks for its autofocus after the first frame, thus the title waits for all fields.
    WidgetsBinding.instance.addPostFrameCallback((_) => scheduleMicrotask(_takeFocus));
    return super.didPush();
  }

  /// Gives the focus to the control of the app, else to a control in the sheet with `autofocus`, else to the title.
  void _takeFocus() {
    // The app can open a different page or a menu at the same time.
    if (!isActive || !isTop) return;
    if (initialFocusNode case final first?) return first.requestFocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
    final title = titleNode.context;
    if (title == null || _sheetScope?.focusedChild != null) return;
    titleNode.requestFocus();
    // The screen reader also starts there, and not at the handle.
    title.findRenderObject()?.sendSemanticsEvent(const FocusSemanticEvent());
  }

  @override
  bool didPop(T? result) {
    if (willHandlePopInternally) return super.didPop(result);
    if (!engine.isClosing) emit(MonoMoment.close);
    _leaveSpace();
    controller!
      ..reverseDuration = engine.leave()
      ..value = 1;
    // The user can have moved the focus from a side sheet to the page.
    if (!_isSide || _hasFocus) _giveFocusBack();
    return super.didPop(result);
  }

  void _giveFocusBack() {
    outsideBuild(_origin.restore);
    // The framework gives the focus to the side sheet below, also when the page next to it opened this sheet.
    final below = _previous;
    if (below is SheetRoute && below.isSide) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (below._hasFocus) _origin.restore();
      });
    }
  }

  /// The user can hold Escape down after it closed a surface above the sheet. The sheet then stays open.
  static KeyEventResult _onKey(FocusNode node, KeyEvent event) =>
      event is KeyRepeatEvent && event.logicalKey == LogicalKeyboardKey.escape
      ? KeyEventResult.handled
      : KeyEventResult.ignored;

  FocusScopeNode? get _sheetScope => _scopeOf(this);

  static FocusScopeNode? _scopeOf(ModalRoute<Object?>? route) {
    final context = route?.subtreeContext;
    return context == null ? null : FocusScope.of(context, createDependency: false);
  }

  /// The page next to the side sheet. A side sheet that opened this one is below it, or the guard of a popover in the page.
  ModalRoute<Object?>? get _page {
    final previous = _previous;
    final below = previous == null ? null : BackGuard.routeBelow(previous) ?? previous;
    if (below is SheetRoute && below.isSide) return below._page;
    return below is ModalRoute<Object?> ? below : null;
  }

  bool get _hasFocus => _sheetScope?.hasFocus ?? true;

  @override
  void didChangePrevious(Route<dynamic>? previousRoute) {
    super.didChangePrevious(previousRoute);
    _previous = previousRoute;
  }

  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    super.didChangeNext(nextRoute);
    _isCovered = nextRoute is TransitionRoute && nextRoute.opaque;
    _keepSpace();
  }

  @override
  void didPopNext(Route<dynamic> nextRoute) {
    super.didPopNext(nextRoute);
    _isCovered = false;
    _keepSpace();
  }

  @override
  void dispose() {
    _isGone = true;
    OpenSurfaces.instance.remove(this);
    WidgetsBinding.instance.removeObserver(_backGesture);
    _leaveSpace();
    engine.dispose();
    titleNode.dispose();
    _changes.dispose();
    super.dispose();
  }

  void _keepSpace() {
    if (_isSide && !_isCovered) {
      _space.hold(this, _mono.size.sheetSideWidth);
    } else {
      _space.release(this);
    }
    // The page behind a modal sheet changes with no motion. The page next to a side sheet has its motion.
    _isSide ? OpenSurfaces.instance.remove(this) : OpenSurfaces.instance.add(this);
    // After the frame, the page has its own value for the edge of the Tab order again.
    WidgetsBinding.instance.addPostFrameCallback((_) => _isSide && isActive ? _keys.start() : _keys.stop());
  }

  void _leaveSpace() {
    _space.release(this);
    _keys.stop();
  }

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) =>
      FollowOpener(
        link: _link,
        child: AnnouncerHost(
          child: ValueListenableBuilder<int>(
            valueListenable: _changes,
            builder: (context, _, _) {
              _mono = context.mono;
              _reducedMotion = reducedMotionOf(context);
              final isSide = canBeSide && hasSideSheet(context);
              if (isSide != _isSide) {
                _isSide = isSide;
                FocusScope.of(context, createDependency: false).traversalEdgeBehavior = traversalEdgeBehavior;
                if (isActive) outsideBuild(_keepSpace);
              }
              return Listener(
                onPointerDown: _onPress,
                child: Focus(
                  key: _viewKey,
                  canRequestFocus: false,
                  skipTraversal: true,
                  includeSemantics: false,
                  onKeyEvent: _onKey,
                  child: TabSteps(onStep: isSide ? SideKeys.step : null, child: viewBuilder(context, this)),
                ),
              );
            },
          ),
        ),
      );

  // The menu closes after this, thus it is open here.
  void _onPress(PointerDownEvent event) => _takesPress = isTop;

  @override
  Widget buildModalBarrier() => FollowOpener(
    link: _link,
    child: Builder(
      builder: (context) {
        // The page behind a side sheet continues to operate.
        if (canBeSide && hasSideSheet(context)) return const SizedBox.shrink();
        final scrim = context.mono.color.scrim;
        return Listener(
          onPointerDown: _onPress,
          child: ListenableBuilder(
            listenable: _scrimChanges,
            builder: (context, _) => ModalBarrier(
              color: scrim.withValues(alpha: scrim.a * engine.scrim),
              // During the entrance, the press can be the second one on the control that opened the sheet.
              onDismiss: () {
                if (closable && animation!.isCompleted) navigator?.maybePop();
                _takesPress = true;
              },
              semanticsLabel: barrierLabel,
              barrierSemanticsDismissible: isDismissible(),
            ),
          ),
        );
      },
    ),
  );
}

/// The back gesture of Android: the sheet goes down with the finger, and it comes back after a cancel.
class _BackGesture with WidgetsBindingObserver {
  _BackGesture(this.route);

  final SheetRoute<dynamic> route;

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) =>
      route.isActive &&
      route.isCurrent &&
      route.isDismissible() &&
      !route.isSide &&
      !route.willHandlePopInternally &&
      route.popDisposition == RoutePopDisposition.pop;

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) => route.engine.peel(backEvent.progress);

  @override
  void handleCancelBackGesture() => route.engine.unpeel();

  @override
  void handleCommitBackGesture() => route.close();
}

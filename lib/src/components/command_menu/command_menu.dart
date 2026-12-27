import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/anchored_surface.dart';
import '../../base/controlled_route.dart';
import '../../base/dismiss.dart';
import '../../base/field_surface.dart';
import '../../base/modal_surface.dart';
import '../../base/motion.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../bottom_sheet/sheet_focus.dart';
import 'command.dart';
import 'command_keys.dart';
import 'command_panel.dart';

export 'command.dart';

/// Finds a page or an action with a search.
///
/// The user opens the menu with Control K (Command K on an Apple keyboard), with the key "/" outside a text, or with a
/// button:
///
/// ```dart
/// MonoCommandMenu(
///   groups: [
///     MonoCommandGroup(label: 'Pages', commands: [
///       MonoCommand(id: 'orders', label: 'Orders', detail: '3 new', onSelected: _openOrders),
///     ]),
///   ],
///   builder: (context, controller) => MonoIconButton(
///     label: 'Search',
///     icon: const MonoIcon(MonoIcons.search),
///     onPressed: controller.open,
///   ),
/// )
/// ```
///
/// - Give only the commands that the user can do. The label of an action starts with a verb. If the user cannot undo the
///   action, its [MonoCommand.onSelected] opens a dialog that confirms it.
/// - Put the menu on the page that has the keys, for example in the bar of the app. While a dialog or a different page covers
///   this page, the keys do nothing.
/// - One press of the keys opens one menu. When a page shows more than one, it is the last one that the app added.
/// - Below 768 px and on a phone, the menu fills the window.
class MonoCommandMenu extends StatefulWidget {
  /// Makes the menu for [groups].
  const MonoCommandMenu({
    super.key,
    required this.groups,
    this.onSearch,
    this.keys = MonoCommandKeys.all,
    this.label,
    this.placeholder,
    this.controller,
    this.onOpenChanged,
    this.onCloseRequest,
    this.builder,
  });

  /// The commands. With [onSearch], they show while the input is empty.
  final List<MonoCommandGroup> groups;

  /// Gets the commands from a server. Null: the menu searches in [groups].
  final MonoCommandSearch? onSearch;

  /// The keys that open the menu.
  final MonoCommandKeys keys;

  /// The name of the menu for a screen reader. Null gives the text of the package.
  final String? label;

  /// The name of the input, and the text in the empty input. Null gives the text of the package.
  final String? placeholder;

  /// Opens and closes the menu.
  final MonoOverlayController? controller;

  /// Called when the menu opens and when it closes.
  ///
  /// It also tells the close when the app removes an open menu, for example together with its page.
  final ValueChanged<bool>? onOpenChanged;

  /// Called when the user closes the menu with Back, Escape, the scrim, or the close button. False keeps the menu open. Null
  /// closes it.
  final bool Function()? onCloseRequest;

  /// Builds the button that opens the menu, for a user who does not know the keys. A screen reader tells the keys after the
  /// name of the button. Null shows nothing.
  final Widget Function(BuildContext context, MonoOverlayController controller)? builder;

  @override
  State<MonoCommandMenu> createState() => _MonoCommandMenuState();
}

class _MonoCommandMenuState extends State<MonoCommandMenu> {
  MonoOverlayController? _own;
  final FocusNode _trigger = FocusNode(debugLabel: 'command menu trigger', canRequestFocus: false, skipTraversal: true);
  final FocusNode _input = FocusNode(debugLabel: 'command menu input');
  late final CommandKeys _keys = CommandKeys(isOpen: () => _controller.isOpen, onToggle: _onKeys);
  ModalSurfaceRoute<void>? _surface;
  FocusOrigin? _origin;
  List<State> _around = const [];
  bool _open = false;

  MonoOverlayController get _controller => widget.controller ?? (_own ??= MonoOverlayController());

  @override
  void initState() {
    super.initState();
    _listen();
    _keys.connect();
    if (_controller.isOpen) WidgetsBinding.instance.addPostFrameCallback((_) => _changed());
  }

  @override
  void didUpdateWidget(MonoCommandMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    (oldWidget.controller ?? _own)?.removeListener(_changed);
    _own?.dispose();
    // With no controller of the app, an open menu stays open.
    _own = widget.controller == null ? MonoOverlayController(isOpen: _open) : null;
    _listen();
    _changed();
  }

  void _listen() {
    _controller.addListener(_changed);
    hostSurface(_controller, this);
  }

  @override
  void deactivate() {
    if (_open) _around = statesAround(context);
    super.deactivate();
  }

  @override
  void dispose() {
    _keys.disconnect();
    _controller.removeListener(_changed);
    if (_open) leaveSurface(_controller, this, around: _around, onClose: () => widget.onOpenChanged?.call(false));
    // The menu can fade out after this widget.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _surface?.completed;
      _own?.dispose();
      _input.dispose();
    });
    _trigger.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted || _open == _controller.isOpen) return;
    // The app can open the menu or give a new controller during a build. It cannot change its own state then.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      return SchedulerBinding.instance.addPostFrameCallback((_) => _changed());
    }
    _open = _controller.isOpen;
    if (_open) {
      _origin = FocusOrigin.of(context);
    } else {
      afterFocusMoves(_returnFocus);
    }
    widget.onOpenChanged?.call(_open);
  }

  /// The place that had the focus can be gone, for example a row that the app removed. The button then gets it, or the nearest
  /// control.
  void _returnFocus() {
    if (!mounted) return;
    final now = FocusManager.instance.primaryFocus;
    if (now != null && now is! FocusScopeNode && now.context != null && now != _input) return;
    final trigger = _trigger.descendants.where((node) => node.canRequestFocus && !node.skipTraversal).firstOrNull;
    trigger == null ? _origin?.restore() : trigger.requestFocus();
  }

  /// True while a dialog or a page is above the page of the menu, in its navigator or in a navigator around it. A side sheet
  /// and a popover are not modal, thus the keys open the menu above them.
  bool get _isCovered {
    for (BuildContext? place = context; place != null;) {
      final page = ModalRoute.of(place);
      if (page == null) return false;
      Route<Object?>? above;
      page.navigator?.popUntil((top) {
        above = top;
        return true;
      });
      while (above != null && above != page) {
        above = switch (above) {
          FocusSurface(:final pageBeside) => pageBeside,
          final route? => BackGuard.routeBelow(route),
          null => null,
        };
      }
      if (above == null) return true;
      place = page.navigator?.context;
    }
    return false;
  }

  /// True while the page of the menu shows. A tab that does not show can also have a menu.
  bool get _isShown => Visibility.of(context) && TickerMode.valuesOf(context).enabled;

  bool _onKeys({required bool isSlash}) {
    switch (widget.keys) {
      case MonoCommandKeys.none:
        return false;
      case MonoCommandKeys.controlK when isSlash:
        return false;
      case MonoCommandKeys.controlK || MonoCommandKeys.all:
        break;
    }
    if (_controller.isOpen) {
      // In the open menu, "/" is a character of the query. A dialog of the app can be above the menu, for example a question
      // before the close.
      if (isSlash || !(_surface?.isCurrent ?? false)) return false;
      _close();
      return true;
    }
    if (!_isShown || _isCovered) return false;
    _controller.open();
    return true;
  }

  void _close() {
    if (widget.onCloseRequest?.call() ?? true) _controller.close();
  }

  void _run(MonoCommand command) {
    if (!_controller.isOpen) return;
    emitMoment(context, MonoMoment.select, source: 'command-menu');
    _controller.close();
    // The focus is back at its place, thus the command can move it or open a dialog.
    afterFocusMoves(command.onSelected);
  }

  ModalSurfaceRoute<void> _route(BuildContext context, NavigatorState navigator, Listenable changes) {
    final mono = context.mono;
    return _surface = modalSurfaceRoute<void>(
      context: context,
      navigator: navigator,
      source: 'command-menu',
      initialFocusNode: _input,
      barrierLabel: MonoLocalizations.of(context).commandMenuClose,
      motion: ModalMotion(
        enter: mono.duration.fast,
        exit: mono.duration.press,
        enterCurve: mono.easing.easeOut,
        exitCurve: mono.easing.easeIn,
      ),
      builder: (context, animation) => ListenableBuilder(
        listenable: changes,
        builder: (context, _) => PopScope(
          canPop: widget.onCloseRequest == null,
          onPopInvokedWithResult: (didPop, _) {
            // Each Back asks the app again.
            if (!didPop) _close();
          },
          child: _Surface(
            animation: animation,
            label: widget.label ?? MonoLocalizations.of(context).commandMenuLabel,
            builder: (context, {required fills}) => CommandPanel(
              groups: widget.groups,
              onSearch: widget.onSearch,
              placeholder: widget.placeholder,
              focusNode: _input,
              fills: fills,
              onRun: _run,
              onClose: _close,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trigger = widget.builder?.call(context, _controller);
    return ControlledRoute(
      controller: _controller,
      route: _route,
      child: trigger == null
          ? const SizedBox.shrink()
          : Focus(
              focusNode: _trigger,
              includeSemantics: false,
              // The parts around the button do not depend on the keys, thus it keeps its focus when the app changes them.
              child: MergeSemantics(
                child: Semantics(
                  hint: widget.keys == MonoCommandKeys.none
                      ? null
                      : MonoLocalizations.of(context).commandMenuKeys(isApple: CommandKeys.isApple),
                  child: trigger,
                ),
              ),
            ),
    );
  }
}

/// The place and the look of the menu.
class _Surface extends StatelessWidget {
  const _Surface({required this.animation, required this.label, required this.builder});

  final Animation<double> animation;
  final String label;
  final Widget Function(BuildContext context, {required bool fills}) builder;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = CommandMenuGeometry(mono);
    final fills = MonoWindow.of(context).opensSheets;
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final safe = media.padding;
    final top = math.max(geometry.surfaceTop, safe.top + geometry.surfaceMargin);
    final room = media.size.height - top - geometry.surfaceMargin - math.max(keyboard, safe.bottom);
    final content = MediaQuery.removeViewInsets(
      context: context,
      removeBottom: true,
      child: MediaQuery.removePadding(
        context: context,
        removeLeft: true,
        removeTop: true,
        removeRight: true,
        // The keyboard covers the safe area at the bottom.
        removeBottom: !fills || keyboard > 0,
        child: Builder(builder: (context) => builder(context, fills: fills)),
      ),
    );
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: fills
            ? EdgeInsets.zero
            : safe.copyWith(top: top, bottom: 0) + EdgeInsets.symmetric(horizontal: geometry.surfaceMargin),
        child: FadeTransition(
          opacity: animation,
          child: _Grow(
            animation: animation,
            from: fills || reducedMotionOf(context) ? 1 : mono.scale.menuIn,
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              scopesRoute: true,
              namesRoute: true,
              role: SemanticsRole.dialog,
              label: label,
              child: ConstrainedBox(
                constraints: fills
                    ? const BoxConstraints.expand()
                    : BoxConstraints(
                        minWidth: math.min(geometry.surfaceWidth, media.size.width),
                        maxWidth: geometry.surfaceWidth,
                        maxHeight: math.max(geometry.inputHeight, math.min(geometry.surfaceMaxHeight, room)),
                      ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: mono.color.raised,
                    borderRadius: fills ? null : BorderRadius.circular(mono.radius.lg),
                    boxShadow: fills ? null : mono.shadow.overlay,
                  ),
                  child: Padding(
                    // The surface goes on behind the keyboard, because the keyboard of a phone can have round corners.
                    padding: fills ? safe.copyWith(bottom: keyboard) : EdgeInsets.zero,
                    child: ClipRRect(borderRadius: BorderRadius.circular(fills ? 0 : mono.radius.lg), child: content),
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

/// The scale of the entrance. At the close, the menu only fades.
class _Grow extends AnimatedWidget {
  const _Grow({required Animation<double> animation, required this.from, required this.child})
    : super(listenable: animation);

  final double from;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final animation = listenable as Animation<double>;
    final way = animation.status == AnimationStatus.reverse ? 1.0 : animation.value;
    return Transform.scale(scale: from + (1 - from) * way, alignment: Alignment.topCenter, child: child);
  }
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../app/open_surfaces.dart';
import '../../app/toast_layer.dart';
import '../../base/anchored_surface.dart';
import '../../base/kept_focus.dart';
import '../../base/motion.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../bottom_sheet/side_space.dart';
import 'toast_item.dart';
import 'toast_queue.dart';
import 'toast_stack.dart';

/// The place that gets the focus when a toast closes with the focus.
final class ToastCause {
  const ToastCause._(this._node, this._home);

  /// The control with the focus now, else null. In a toast, it is the cause of this toast.
  static ToastCause? now() {
    final node = FocusManager.instance.primaryFocus;
    final place = node?.context;
    if (place == null || node is FocusScopeNode) return null;
    final toast = place.findAncestorWidgetOfExactType<ToastItem>();
    if (toast != null) return toast.entry.cause as ToastCause?;
    return ToastCause._(node!, FocusHome.maybeOf(place));
  }

  final FocusNode _node;
  final FocusNode? _home;
}

/// The area of the toasts. It fills the window, and a press next to a toast goes to the page.
///
/// It runs the timers, keeps the toasts out of the bars and away from the control with the focus, and gives a keyboard the
/// way to the toasts: Tab from the last control of the page, and F6 from each place.
class ToastHost extends StatefulWidget {
  /// Shows the toasts of [queue].
  const ToastHost({super.key, required this.queue});

  /// The toasts.
  final ToastQueue queue;

  @override
  State<ToastHost> createState() => _ToastHostState();
}

class _ToastHostState extends State<ToastHost> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _move = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );
  final FocusScopeNode _scope = FocusScopeNode(debugLabel: 'toasts');
  final GlobalKey _stackKey = GlobalKey();
  final Map<ToastEntry, _ToastTimer> _timers = {};
  final Set<ToastEntry> _hovered = {};
  ToastLayerState? _layer;

  /// The last control with the focus that is not in a toast.
  FocusNode? _from;

  /// The space below the toasts, thus they do not cover the control with the focus.
  double _lift = 0;
  bool _measures = false;

  ToastQueue get _queue => widget.queue;

  @override
  void initState() {
    super.initState();
    _queue
      ..addListener(_changed)
      ..onLeave = _onLeave
      ..onChange = _onChange;
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance
      ..addListener(_onFocus)
      ..addEarlyKeyEventHandler(_onKey);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final layer = ToastLayer.maybeOf(context);
    if (layer != _layer) {
      _layer?.space.removeListener(_rebuild);
      _layer = layer?..space.addListener(_rebuild);
    }
    _onFocus();
  }

  @override
  void dispose() {
    _queue
      ..removeListener(_changed)
      ..onLeave = null
      ..onChange = null;
    WidgetsBinding.instance.removeObserver(this);
    FocusManager.instance
      ..removeListener(_onFocus)
      ..removeEarlyKeyEventHandler(_onKey);
    _layer?.space.removeListener(_rebuild);
    for (final timer in _timers.values) {
      timer.pause();
    }
    _scope.dispose();
    _move.dispose();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  void _changed() {
    _hovered.removeWhere((entry) => entry.phase != ToastPhase.shows);
    _runTimers();
    _rebuild();
  }

  // The timers.

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _runTimers();

  void _onHover(ToastEntry entry, {required bool isIn}) {
    isIn ? _hovered.add(entry) : _hovered.remove(entry);
    _runTimers();
  }

  void _runTimers() {
    final app = WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed;
    // When a toast goes out, the others move. Thus all the timers wait while the user is at one of them.
    final waits = _hovered.isNotEmpty || _scope.hasFocus || app != AppLifecycleState.resumed;
    for (final entry in _queue.shown) {
      if (entry.content.stays) continue;
      final timer = _timers[entry] ??= _ToastTimer(context.mono.duration.toast, () => _queue.close(entry));
      waits ? timer.pause() : timer.run();
    }
  }

  void _onLeave(ToastEntry entry) {
    _timers.remove(entry)?.pause();
    if (_hasFocus(entry)) _giveBack(entry.cause as ToastCause?);
  }

  void _onChange(ToastEntry entry, ToastContent next) {
    _timers.remove(entry)?.pause();
    // The buttons go away.
    if (!next.stays && _hasFocus(entry)) _giveBack(entry.cause as ToastCause?);
  }

  // The focus.

  static ToastEntry? _entryOf(FocusNode? node) => node?.context?.findAncestorWidgetOfExactType<ToastItem>()?.entry;

  bool _hasFocus(ToastEntry entry) => _entryOf(FocusManager.instance.primaryFocus) == entry;

  void _onFocus() {
    final focused = FocusManager.instance.primaryFocus;
    if (_scope.hasPrimaryFocus) {
      // The button with the focus went away.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scope.hasPrimaryFocus) _giveBack(null);
      });
    } else if (!_scope.hasFocus) {
      _from = focused is FocusScopeNode ? null : focused;
    }
    _runTimers();
    _measure();
  }

  /// Gives the focus to the cause, else to the start of the page content, else to the first control of the page.
  void _giveBack(ToastCause? cause) {
    final first = _pageControls.firstOrNull;
    final place = first?.context;
    final to = [
      cause?._node,
      cause?._home,
      if (place != null) FocusHome.maybeOf(place),
      first,
    ].nonNulls.where(_canGoTo).firstOrNull;
    to == null ? _scope.unfocus() : to.requestFocus();
  }

  bool _canGoTo(FocusNode node) {
    final place = node.context;
    return place != null && place.mounted && node.canRequestFocus && Visibility.of(place) && _isOnTop(place);
  }

  /// False below a dialog. A page next to a side sheet is not below it.
  static bool _isOnTop(BuildContext place) {
    if (!OpenSurfaces.any && SideSpace.of(place).width.value > 0) return true;
    for (BuildContext? at = place; at != null; at = at.findAncestorStateOfType<NavigatorState>()?.context) {
      if (ModalRoute.isCurrentOf(at) == false) return false;
    }
    return true;
  }

  List<FocusNode> get _pageControls => readingOrder(
    FocusManager.instance.rootScope.traversalDescendants.where(
      (node) => node is! FocusScopeNode && !node.ancestors.contains(_scope) && _canGoTo(node),
    ),
  );

  List<FocusNode> get _toastControls => readingOrder(_scope.traversalDescendants);

  /// The toasts are not in the scope of the page. Thus Tab at the last control of the page goes to them, and back.
  KeyEventResult _onKey(KeyEvent event) {
    final key = event.logicalKey;
    final keys = HardwareKeyboard.instance;
    if (key != LogicalKeyboardKey.tab && key != LogicalKeyboardKey.f6 ||
        event is KeyUpEvent ||
        keys.isControlPressed ||
        keys.isAltPressed ||
        keys.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final isHere = _scope.hasFocus;
    final controls = _toastControls;
    if (controls.isEmpty) return KeyEventResult.ignored;
    if (key == LogicalKeyboardKey.f6) {
      if (event is KeyRepeatEvent) return KeyEventResult.handled;
      final from = _from;
      if (!isHere) {
        // The newest toast.
        final newest = _entryOf(controls.last);
        _goTo(controls.firstWhere((node) => _entryOf(node) == newest));
      } else if (from != null && _canGoTo(from)) {
        _goTo(from);
      } else {
        _giveBack(null);
      }
      return KeyEventResult.handled;
    }
    final focused = FocusManager.instance.primaryFocus;
    final place = focused?.context;
    if (place == null || !isHere && !_isInPage(place)) return KeyEventResult.ignored;
    final isBack = keys.isShiftPressed;
    if (_edge(focused!, isLast: !isBack) != focused) return KeyEventResult.ignored;
    FocusNode? to;
    if (!isHere) {
      to = isBack ? controls.last : controls.first;
    } else if (_from case final from? when _canGoTo(from)) {
      to = _edge(from, isLast: isBack);
    } else {
      final page = _pageControls;
      to = isBack ? page.lastOrNull : page.firstOrNull;
    }
    if (to == null) return KeyEventResult.ignored;
    // As in each change to a different navigator: the next Tab into the page then starts at the first control, and not at
    // this one.
    if (!isHere) focused.unfocus();
    _goTo(to);
    return KeyEventResult.handled;
  }

  static void _goTo(FocusNode node) => FocusTraversalPolicy.defaultTraversalRequestFocusCallback(node);

  /// True in a page. Tab does not go out of a dialog, a menu, or a sheet: there, F6 goes to the toasts.
  static bool _isInPage(BuildContext place) {
    final route = ModalRoute.of(place);
    return !OpenSurfaces.any && (route == null || route is PageRoute);
  }

  /// The first or the last control in the Tab sequence of the page of [node].
  FocusNode? _edge(FocusNode node, {required bool isLast}) {
    FocusNode? edge = _pageScope(node);
    // The first or the last item can be a navigator in the page. Its own first or last control is then the result.
    while (edge is FocusScopeNode) {
      final scope = edge;
      final policy = FocusTraversalGroup.maybeOf(scope.context!) ?? ReadingOrderTraversalPolicy();
      edge = isLast
          ? policy.findLastFocus(scope, ignoreCurrentFocus: true)
          : policy.findFirstFocus(scope, ignoreCurrentFocus: true);
      // A navigator with no control gives itself.
      if (edge == scope) return null;
    }
    return edge;
  }

  /// The scope of the full page. A page can have a navigator in it, for example the content of an app shell. Tab goes from
  /// the last control of this navigator to the next control of the page, and not to the toasts.
  FocusScopeNode _pageScope(FocusNode node) {
    var scope = node.nearestScope!;
    while (scope.traversalEdgeBehavior != TraversalEdgeBehavior.closedLoop) {
      final around = scope.enclosingScope;
      final place = around?.context;
      if (around == null || place == null || ModalRoute.of(place) == null) break;
      scope = around;
    }
    return scope;
  }

  // The place.

  void _measure() {
    if (_measures) return;
    _measures = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measures = false;
      if (mounted) _updateLift();
    });
  }

  /// A toast never fully covers the control with the focus: then the toasts go above it.
  void _updateLift() {
    final stack = _stackKey.currentContext?.findRenderObject();
    var lift = 0.0;
    if (stack is RenderToastStack && stack.hasSize && _queue.shown.isNotEmpty) {
      if (_scope.hasFocus) return;
      final place = _from?.context;
      final control = place != null && place.mounted ? place.findRenderObject() : null;
      if (control is RenderBox && control.attached && control.hasSize) {
        final rect = control.localToGlobal(Offset.zero) & control.size;
        final start = stack.localToGlobal(Offset.zero);
        final covers = stack.places.any((place) {
          final toast = place.shift(start).inflate(0.5);
          return toast.contains(rect.topLeft) && toast.contains(rect.bottomRight);
        });
        if (covers) lift = start.dy + stack.size.height - rect.top + context.mono.space.x4;
      }
    }
    if ((lift - _lift).abs() > 0.5) setState(() => _lift = lift);
  }

  @override
  Widget build(BuildContext context) {
    if (_queue.items.isEmpty) return const SizedBox.shrink();
    _measure();
    final mono = context.mono;
    final geometry = ToastGeometry(mono);
    final window = MonoWindow.of(context);
    final media = MediaQuery.of(context);
    final direction = Directionality.of(context);
    final margin = mono.space.x4;
    final bars = (_layer?.space.value ?? EdgeInsetsDirectional.zero).resolve(direction);
    final safe = media.viewPadding;
    final corner = direction == TextDirection.ltr ? window.size.width : 0.0;
    final free = besideHinge(
      EdgeInsets.fromLTRB(
        math.max(safe.left, bars.left),
        math.max(safe.top, bars.top),
        math.max(safe.right, bars.right),
        math.max(media.viewInsets.bottom, safe.bottom + bars.bottom),
      ),
      window.size,
      window.hinge,
      Rect.fromLTWH(corner, window.size.height, 0, 0),
    );
    final room = math.max(0.0, window.size.width - free.horizontal - 2 * margin);
    final reduced = reducedMotionOf(context);
    _move.duration = mono.duration.base;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.region,
      label: MonoLocalizations.of(context).toastRegion,
      child: FocusScope(
        node: _scope,
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          // Three toasts with a large text can be higher than the space above the keyboard.
          child: SingleChildScrollView(
            reverse: true,
            primary: false,
            hitTestBehavior: HitTestBehavior.deferToChild,
            padding: free + EdgeInsets.all(margin),
            child: Align(
              alignment: AlignmentDirectional.bottomEnd,
              heightFactor: 1,
              child: SizedBox(
                width: window.opensSheets ? room : math.min(room, geometry.containerWidth),
                child: ToastStack(
                  key: _stackKey,
                  gap: geometry.stackGap,
                  lift: _lift,
                  mover: _move,
                  curve: mono.easing.easeInOut,
                  moves: !reduced,
                  children: [
                    for (final entry in _queue.items)
                      ToastSlot(
                        key: ObjectKey(entry),
                        leaves: entry.phase == ToastPhase.leaves,
                        child: ToastItem(
                          entry: entry,
                          content: entry.content,
                          leaves: entry.phase == ToastPhase.leaves,
                          queue: _queue,
                          onHover: (isIn) => _onHover(entry, isIn: isIn),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A timer that can wait.
class _ToastTimer {
  _ToastTimer(this._length, this._onEnd);

  final Duration _length;
  final VoidCallback _onEnd;
  final Stopwatch _since = GestureBinding.instance.samplingClock.stopwatch();
  Timer? _timer;

  void run() {
    if (_timer != null) return;
    _since.start();
    final left = _length - _since.elapsed;
    _timer = Timer(left.isNegative ? Duration.zero : left, _onEnd);
  }

  void pause() {
    _timer?.cancel();
    _timer = null;
    _since.stop();
  }
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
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
import '../../base/visible_part.dart';
import '../../base/written_text.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../bottom_sheet/sheet_header.dart';
import '../bottom_sheet/sheet_route.dart';
import '../bottom_sheet/side_space.dart';
import 'toast_item.dart';
import 'toast_queue.dart';
import 'toast_reader.dart';
import 'toast_stack.dart';

/// The place that gets the focus when a toast closes with the focus.
final class ToastCause {
  const ToastCause._(this._node, this._home, this._part);

  /// The control with the focus now, and the part of the screen with the cursor of a screen reader. In a toast, it is the cause
  /// of this toast.
  factory ToastCause.now(ToastLayerState layer) {
    final node = FocusManager.instance.primaryFocus;
    final place = node?.context;
    final part = layer.mounted ? ReaderCursor.now : null;
    final around = _entryOf(node) ?? (part == null ? null : ReaderCursor.toastAt(part, layer.context));
    if (around?.cause case final ToastCause cause?) return cause;
    if (place == null || node is FocusScopeNode) return ToastCause._(null, null, part);
    return ToastCause._(node, FocusHome.maybeOf(place), part);
  }

  final FocusNode? _node;
  final FocusNode? _home;
  final int? _part;
}

/// The toast around a control, or null.
ToastEntry? _entryOf(FocusNode? node) => node?.context?.findAncestorWidgetOfExactType<ToastItem>()?.entry;

/// The area of the toasts. It fills the window, and a press next to a toast goes to the page.
///
/// It runs the timers, keeps the toasts out of the bars, the sheets, and the controls at the bottom edge, and away from the
/// control with the focus. It gives a keyboard the way to the toasts: Tab from the last control of the page, and F6 from each
/// place. When a toast closes, the focus and the cursor of a screen reader go back to the page.
class ToastHost extends StatefulWidget {
  /// Shows the toasts of [queue].
  const ToastHost({super.key, required this.queue, required this.parts});

  /// The toasts.
  final ToastQueue queue;

  /// The parts at the bottom edge before the first build. Thus also the first toast of the app comes in at its place.
  final List<BottomPart> parts;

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

  /// The toast below each finger, also after the finger moves out of it.
  final Map<int, ToastEntry> _fingers = {};
  ToastLayerState? _layer;

  /// The last control with the focus that is not in a toast.
  FocusNode? _from;

  /// The space below the toasts, thus they do not cover the control with the focus.
  double _lift = 0;

  /// True when the toasts are not above a sheet, because they cover the control there.
  bool _isLow = false;

  /// The heights of the sheet or the control below the toasts, and the room in the last build.
  ({double below, double footer}) _heights = (below: 0, footer: 0);
  ToastRoom _room = const ToastRoom(height: 0);
  bool _watches = false;

  /// Android moves the cursor of the screen reader by itself when the part with it goes away. A move before that has no effect.
  /// The navigator of Flutter waits for the same time.
  static const Duration _readerWait = Duration(milliseconds: 300); // ignore-rule: a time of Android, not a motion
  Timer? _readerTimer;

  /// With a screen reader, a toast stays four times as long.
  static const int _readerFactor = 4;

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
      _heights = _heightsOf(widget.parts);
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
    _readerTimer?.cancel();
    _scope.dispose();
    _move.dispose();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  void _changed() {
    _hovered.removeWhere((entry) => entry.phase != ToastPhase.shows);
    _fingers.removeWhere((_, entry) => entry.phase != ToastPhase.shows);
    _runTimers();
    _heights = _heightsOf(_layer?.parts);
    _rebuild();
  }

  // The timers.

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _runTimers();

  void _onHover(ToastEntry entry, {required bool isIn}) {
    isIn ? _hovered.add(entry) : _hovered.remove(entry);
    _runTimers();
  }

  void _onFinger(ToastEntry entry, PointerEvent event) {
    // The app can go away below the finger.
    if (!mounted) return;
    event is PointerDownEvent ? _fingers[event.pointer] = entry : _fingers.remove(event.pointer);
    _runTimers();
  }

  void _runTimers() {
    final app = WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed;
    // When a toast goes out, the others move. Thus all the timers wait while the user is at one of them.
    final waits = _hovered.isNotEmpty || _fingers.isNotEmpty || _scope.hasFocus || app != AppLifecycleState.resumed;
    final time = context.mono.duration.toast;
    // A screen reader first reads the message, and then the user goes to the toast.
    final length = MediaQuery.accessibleNavigationOf(context) ? time * _readerFactor : time;
    for (final entry in _queue.shown) {
      if (entry.content.stays) continue;
      final timer = _timers[entry] ??= _ToastTimer(() => _queue.close(entry));
      waits ? timer.pause() : timer.run(length);
    }
  }

  void _onLeave(ToastEntry entry, {required bool byUser}) {
    _timers.remove(entry)?.pause();
    final cause = entry.cause as ToastCause?;
    if (_hasFocus(entry)) _giveBack(cause);
    // With no known cursor, a press on a button of the toast tells that the user is there.
    final cursor = ReaderCursor.now;
    if (cursor == null ? byUser : ReaderCursor.toastAt(cursor, context) == entry) _returnReader(cause);
  }

  void _onChange(ToastEntry entry, ToastContent next) {
    _timers.remove(entry)?.pause();
    // The buttons go away.
    if (!next.stays && _hasFocus(entry)) _giveBack(entry.cause as ToastCause?);
  }

  // The focus.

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
    // The next frame examines the place of the control.
    if (_queue.items.isNotEmpty) WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _giveBack(ToastCause? cause) {
    final to = _placesFor(cause).where(_canGoTo).firstOrNull;
    to == null ? _scope.unfocus() : to.requestFocus();
  }

  /// The places that can get the focus back: the cause, the start of the page content, and the first control of the page.
  List<FocusNode> _placesFor(ToastCause? cause) {
    final controls = _pageControls;
    // The bars of an app shell are not the content. The page of its destination has a scope of its own.
    final first = controls.where((node) => node.nearestScope != _areaOf(node)).firstOrNull ?? controls.firstOrNull;
    return [?cause?._node, ?cause?._home, if (first?.context case final place?) ?FocusHome.maybeOf(place), ?first];
  }

  /// Moves the cursor of a screen reader from a toast that goes out to the cause of the toast. On a computer, the screen reader
  /// follows the focus.
  void _returnReader(ToastCause? cause) {
    if (!SemanticsBinding.instance.semanticsEnabled) return;
    final isAndroid = defaultTargetPlatform == TargetPlatform.android;
    if (!isAndroid && defaultTargetPlatform != TargetPlatform.iOS) return;
    final places = _placesFor(cause);
    void go() {
      if (!mounted || ReaderCursor.goToPart(cause?._part, context)) return;
      // The action of the toast can open a page or a surface. Then the cursor goes there, and no place is on top.
      if (places.where(_canGoTo).firstOrNull case final to?) ReaderCursor.goTo(to);
    }

    // The toast goes out of the semantics with the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _readerTimer?.cancel();
      if (!isAndroid) return go();
      if (mounted) _readerTimer = Timer(_readerWait, go);
    });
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

  /// The controls of the page, and of the surface above it.
  Iterable<FocusNode> get _reachable => FocusManager.instance.rootScope.traversalDescendants.where(
    (node) => node is! FocusScopeNode && !node.ancestors.contains(_scope) && _canGoTo(node),
  );

  List<FocusNode> get _pageControls => readingOrder(_reachable);

  List<FocusNode> get _toastControls => readingOrder(_scope.traversalDescendants);

  /// The toasts are not in the scope of the page. Thus Tab at the last control of the page goes to them, and back.
  KeyEventResult _onKey(KeyEvent event) {
    final key = event.logicalKey;
    final keys = HardwareKeyboard.instance;
    if (key != LogicalKeyboardKey.tab && key != LogicalKeyboardKey.f6 ||
        event is KeyUpEvent ||
        WrittenText.isForMethod ||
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
    if (focused?.context == null) return KeyEventResult.ignored;
    final isBack = keys.isShiftPressed;
    final FocusNode? to;
    if (isHere) {
      if (focused != (isBack ? controls.first : controls.last)) return KeyEventResult.ignored;
      to = _edgeOfPage(isLast: isBack);
    } else {
      if (!_isAtEdge(focused!, isLast: !isBack)) return KeyEventResult.ignored;
      to = isBack ? controls.last : controls.first;
    }
    if (to == null) return KeyEventResult.ignored;
    _goTo(to);
    return KeyEventResult.handled;
  }

  /// Moves the focus between the page and the toasts. As with each Tab, the scopes that lose the focus forget their last
  /// control. Else Tab comes back to that control, and it does not go to the ones before it.
  static void _goTo(FocusNode node) {
    final around = {...node.ancestors};
    var last = FocusManager.instance.primaryFocus;
    while (last != null && last.enclosingScope != null && !around.contains(last.enclosingScope)) {
      last.unfocus();
      last = last.enclosingScope;
    }
    FocusTraversalPolicy.defaultTraversalRequestFocusCallback(node);
  }

  /// True at the first or the last control of the page. Tab does not go out of a dialog, a menu, or a bottom sheet: there, F6
  /// goes to the toasts.
  bool _isAtEdge(FocusNode focused, {required bool isLast}) {
    if (OpenSurfaces.any) return false;
    final area = _areaOf(focused);
    final route = ModalRoute.of(area.context!);
    if (route != null && route is! PageRoute && !(route is SheetRoute && route.isSide)) return false;
    final edge = _edge(area, isLast: isLast);
    if (edge != null && edge != focused) return false;
    // A side sheet has its own keys between it and the page.
    final areas = _areas;
    return areas.length < 2 || area == (isLast ? areas.last : areas.first);
  }

  FocusNode? _edgeOfPage({required bool isLast}) {
    // An open menu or dialog keeps the focus in it.
    final from = _from;
    if (OpenSurfaces.any && from != null && _canGoTo(from)) return _edge(from.nearestScope!, isLast: isLast);
    final areas = _areas;
    return areas.isEmpty ? null : _edge(isLast ? areas.last : areas.first, isLast: isLast);
  }

  /// The parts that Tab goes through before the toasts: the page, and then a side sheet next to it.
  List<FocusScopeNode> get _areas => {for (final node in _reachable) _areaOf(node)}.toList();

  /// The scope of the full page, or of the surface, around [node]. In an app shell, each destination has one more scope in it.
  FocusScopeNode _areaOf(FocusNode node) {
    final navigator = Navigator.maybeOf(node.context!, rootNavigator: true)?.focusNode;
    var area = node.nearestScope!;
    for (final above in node.ancestors) {
      if (above == navigator || _scope.ancestors.contains(above)) break;
      if (above is FocusScopeNode) area = above;
    }
    return area;
  }

  /// The first or the last control of [area] in the Tab sequence, or null with no control.
  FocusNode? _edge(FocusScopeNode area, {required bool isLast}) {
    for (var scope = area; ;) {
      final policy = FocusTraversalGroup.maybeOfNode(scope) ?? ReadingOrderTraversalPolicy();
      final node = isLast
          ? policy.findLastFocus(scope, ignoreCurrentFocus: true)
          : policy.findFirstFocus(scope, ignoreCurrentFocus: true);
      if (node is! FocusScopeNode) return node;
      if (node == scope || node == _scope) break;
      scope = node;
    }
    // The part at the edge has no control, for example a destination with only a text.
    final controls = readingOrder(_reachable.where((node) => node.ancestors.contains(area)));
    return isLast ? controls.lastOrNull : controls.firstOrNull;
  }

  // The place.

  /// Examines the parts at the bottom edge and the control with the focus after each frame while toasts show, because a sheet
  /// opens, a page scrolls, or a layout changes. It asks for no frame.
  void _watch() {
    if (_watches) return;
    _watches = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _watches = false;
      if (!mounted || _queue.items.isEmpty) return;
      _updatePlace();
      _watch();
    });
  }

  void _updatePlace() {
    final stack = _stackKey.currentContext?.findRenderObject();
    if (stack is! RenderToastStack || !stack.hasSize) return;
    _heights = _heightsOf(_layer?.parts);
    final room = _roomIn(_edges);
    // The toasts do not go away from a user who is at one of them.
    final (:lift, :isLow) = _scope.hasFocus ? (lift: _lift, isLow: _isLow) : _besideFocus(stack, room);
    if ((lift - _lift).abs() <= 0.5 && isLow == _isLow && room.isLike(_room)) return;
    setState(() {
      _lift = lift;
      _isLow = isLow;
    });
  }

  /// A toast never fully covers the control with the focus: then the toasts go above it. With too little space there, for
  /// example at the top of the window, they go to their usual place.
  ({double lift, bool isLow}) _besideFocus(RenderToastStack stack, ToastRoom room) {
    const none = (lift: 0.0, isLow: false);
    final place = _from?.context;
    if (place == null || !place.mounted) return none;
    final control = place.findRenderObject();
    if (control is! RenderBox) return none;
    // A scroll view can hide a part of the control.
    final visible = visiblePartOf(control);
    if (visible.isEmpty) return none;
    final rect = MatrixUtils.transformRect(control.getTransformTo(null), visible);
    final start = stack.localToGlobal(Offset.zero);
    bool covers(double floor) => stack.placesAt(floor).any((place) {
      final toast = place.shift(start).inflate(0.5);
      return toast.contains(rect.topLeft) && toast.contains(rect.bottomRight);
    });
    if (!covers(room.floorFor(stack.toasts))) return none;
    final lift = start.dy + stack.size.height - rect.top + context.mono.space.x4;
    if (lift + stack.toasts <= room.height || covers(room.footer)) return (lift: lift, isLow: false);
    // The title of a sheet can have the focus, but it is not a control.
    final isTitle = _from == place.findAncestorWidgetOfExactType<SheetHeader>()?.titleNode;
    return (lift: 0, isLow: !isTitle);
  }

  /// The edges of the window that the toasts keep free: the bars, a side sheet, the keyboard, the safe area, and the margin.
  EdgeInsets get _edges {
    final window = MonoWindow.of(context);
    final direction = Directionality.of(context);
    final bars = (_layer?.space.value ?? EdgeInsetsDirectional.zero).resolve(direction);
    final safe = MediaQuery.viewPaddingOf(context);
    final corner = direction == TextDirection.ltr ? window.size.width : 0.0;
    return besideHinge(
          EdgeInsets.fromLTRB(
            math.max(safe.left, bars.left),
            math.max(safe.top, bars.top),
            math.max(safe.right, bars.right),
            math.max(MediaQuery.viewInsetsOf(context).bottom, safe.bottom + bars.bottom),
          ),
          window.size,
          window.hinge,
          Rect.fromLTWH(corner, window.size.height, 0, 0),
        ) +
        EdgeInsets.all(context.mono.space.x4);
  }

  double _widthIn(EdgeInsets edges) {
    final window = MonoWindow.of(context);
    final room = math.max(0.0, window.size.width - edges.horizontal);
    return window.opensSheets ? room : math.min(room, ToastGeometry(context.mono).containerWidth);
  }

  /// The heights of [parts] above the lowest place for a toast. The keyboard moves the toasts and the parts together, thus it
  /// does not change them.
  ({double below, double footer}) _heightsOf(List<BottomPart>? parts) {
    final edges = _edges;
    final size = MonoWindow.of(context).size;
    final width = _widthIn(edges);
    final left = Directionality.of(context) == TextDirection.ltr ? size.width - edges.right - width : edges.left;
    // A toast is as far from a sheet as from the edge of the window.
    final bottom = size.height - edges.bottom + context.mono.space.x4;
    var below = 0.0, footer = 0.0;
    for (final part in parts ?? const <BottomPart>[]) {
      // Next to the toasts, for example on the other side of a fold.
      if (part.place.left >= left + width || part.place.right <= left) continue;
      below = math.max(below, bottom - part.place.top);
      footer = math.max(footer, bottom - part.footerTop);
    }
    return (below: below, footer: footer);
  }

  ToastRoom _roomIn(EdgeInsets edges) => ToastRoom(
    height: math.max(0, MonoWindow.of(context).size.height - edges.vertical),
    below: _heights.below,
    footer: _heights.footer,
  );

  @override
  Widget build(BuildContext context) {
    if (_queue.items.isEmpty) {
      _lift = 0;
      _isLow = false;
      return const SizedBox.shrink();
    }
    _watch();
    final mono = context.mono;
    final edges = _edges;
    final room = _room = _roomIn(edges);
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
            padding: edges,
            child: Align(
              alignment: AlignmentDirectional.bottomEnd,
              heightFactor: 1,
              child: SizedBox(
                width: _widthIn(edges),
                child: ToastStack(
                  key: _stackKey,
                  gap: ToastGeometry(mono).stackGap,
                  room: _isLow ? room.low : room,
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
                          repeats: entry.repeats,
                          leaves: entry.phase == ToastPhase.leaves,
                          queue: _queue,
                          onHover: (isIn) => _onHover(entry, isIn: isIn),
                          onFinger: (event) => _onFinger(entry, event),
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
  _ToastTimer(this._onEnd);

  final VoidCallback _onEnd;
  final Stopwatch _since = GestureBinding.instance.samplingClock.stopwatch();
  Duration? _length;
  Timer? _timer;

  /// Runs to the end of [length], which can change while the timer runs.
  void run(Duration length) {
    if (_timer != null && length == _length) return;
    _timer?.cancel();
    _length = length;
    _since.start();
    final left = length - _since.elapsed;
    _timer = Timer(left.isNegative ? Duration.zero : left, _onEnd);
  }

  void pause() {
    _timer?.cancel();
    _timer = null;
    _since.stop();
  }
}

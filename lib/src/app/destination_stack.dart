import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../base/motion.dart';
import '../theme/mono_theme.dart';
import 'mono_window.dart';
import 'open_surfaces.dart';
import 'page_look.dart';
import 'page_shown.dart';
import 'status_bar_tap.dart';

/// The contents of the main destinations, one at a time. Each content keeps its state and its scroll position.
///
/// A different destination does not slide. With a tab bar, its content changes with a cross-fade of 150 ms (clause
/// tab-bar/motion). Next to a rail or a sidebar, the old content goes out and then the new content comes in (clause
/// app-shell/page-motion). A press or a key ends the motion. A hidden content has no focus, no semantics, and no animation, and `Visibility.of` is false in it.
class DestinationStack extends StatefulWidget {
  /// Shows the content [index] of the destinations [names].
  const DestinationStack({super.key, required this.index, required this.names, required this.builder});

  /// The current destination.
  final int index;

  /// The names of the destinations, all different. A name is the key of its content: when the app adds a destination before it, the
  /// content keeps its state.
  final List<String> names;

  /// Builds the content of a destination, for the first time when the user goes to it.
  final IndexedWidgetBuilder builder;

  @override
  State<DestinationStack> createState() => _DestinationStackState();
}

class _DestinationStackState extends State<DestinationStack> with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    value: 1,
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_onStatus);
  late final Set<String> _visited = {?_nameOf(widget)};
  String? _old;

  /// The two steps of the motion, or null for a cross-fade.
  FadeSteps? _steps;

  /// The name of the current destination, or null when the index has no destination.
  static String? _nameOf(DestinationStack stack) => stack.index < 0 ? null : stack.names.elementAtOrNull(stack.index);

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    OpenSurfaces.instance.addListener(_onSurface);
  }

  @override
  void didUpdateWidget(DestinationStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = _nameOf(oldWidget);
    final now = _nameOf(widget);
    if (now != null) _visited.add(now);
    _visited.retainAll(widget.names);
    if (!widget.names.contains(_old)) _old = null;
    if (before == now) return;
    // A destination that the app removed has no content that can go out.
    if (OpenSurfaces.any || !widget.names.contains(before)) {
      _old = null;
      _fade.value = 1;
      return;
    }
    _old = before;
    final mono = context.mono;
    final hasTabBar = MonoWindow.of(context).layout == MonoLayout.phone;
    _steps = hasTabBar ? null : FadeSteps(mono, reduced: reducedMotionOf(context));
    _fade
      ..duration = _steps?.duration ?? mono.duration.fast
      ..forward(from: 0);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    OpenSurfaces.instance.removeListener(_onSurface);
    _fade.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && _old != null) setState(() => _old = null);
  }

  void _finish() {
    if (_fade.isAnimating) _fade.value = 1;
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

  @override
  Widget build(BuildContext context) {
    // The current content is the last one, thus it is above the old one.
    final now = _nameOf(widget);
    final contents = [..._visited.where((name) => name != now && name != _old), ?_old, ?now];
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final name in contents)
          Visibility(
            key: ValueKey(name),
            visible: name == now || name == _old,
            maintainState: true,
            child: KeptPage(
              isCurrent: name == now,
              child: _Content(
                current: name == now,
                fade: _fade,
                steps: _steps,
                child: Builder(builder: (context) => widget.builder(context, widget.names.indexOf(name))),
              ),
            ),
          ),
      ],
    );
  }
}

class _Content extends StatefulWidget {
  const _Content({required this.current, required this.fade, required this.steps, required this.child});

  final bool current;
  final Animation<double> fade;
  final FadeSteps? steps;
  final Widget child;

  @override
  State<_Content> createState() => _ContentState();
}

class _ContentState extends State<_Content> {
  /// Each destination has its own main scroll position.
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// The opacity of this content at a time of the motion.
  double _opacity(double time) => switch (widget.steps) {
    final steps? => widget.current ? steps.stepIn(time) : 1 - steps.stepOut(time),
    null => widget.current ? context.mono.easing.standard.transform(time) : 1,
  };

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return IgnorePointer(
      ignoring: !widget.current,
      child: ExcludeSemantics(
        excluding: !widget.current,
        child: ExcludeFocus(
          excluding: !widget.current,
          child: FadeTransition(
            opacity: widget.fade.drive(Animatable.fromCallback(_opacity)),
            child: AnimatedBuilder(
              animation: widget.fade,
              builder: (context, child) => Transform.translate(
                offset: Offset(0, widget.current ? widget.steps?.down(widget.fade.value) ?? 0 : 0),
                child: child,
              ),
              child: ColoredBox(
                color: mono.color.bg,
                child: PrimaryScrollController(
                  controller: _scroll,
                  child: StatusBarTap(child: widget.child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

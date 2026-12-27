import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'open_surfaces.dart';
import 'status_bar_tap.dart';

/// The contents of the main destinations, one at a time. Each content keeps its state and its scroll position.
///
/// A different destination does not slide: its content changes with a cross-fade of 150 ms (clause tab-bar/motion). A press
/// or a key ends the fade. A hidden content has no focus, no semantics, and no animation, and `Visibility.of` is false in it.
class DestinationStack extends StatefulWidget {
  /// Shows the content [index] of [count] contents.
  const DestinationStack({super.key, required this.index, required this.count, required this.builder});

  /// The current destination.
  final int index;

  /// The number of the destinations.
  final int count;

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
  late final Set<int> _visited = {widget.index};
  int? _old;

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
    _visited
      ..add(widget.index)
      ..removeWhere((index) => index >= widget.count);
    if (oldWidget.index == widget.index) return;
    if (OpenSurfaces.any) {
      _old = null;
      _fade.value = 1;
      return;
    }
    _old = oldWidget.index;
    _fade
      ..duration = context.mono.duration.fast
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
    final contents = [..._visited.where((index) => index != widget.index && index != _old), ?_old, widget.index];
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final index in contents)
          Visibility(
            key: ValueKey(index),
            visible: index == widget.index || index == _old,
            maintainState: true,
            child: _Content(
              current: index == widget.index,
              fade: index == widget.index ? _fade : kAlwaysCompleteAnimation,
              child: Builder(builder: (context) => widget.builder(context, index)),
            ),
          ),
      ],
    );
  }
}

class _Content extends StatefulWidget {
  const _Content({required this.current, required this.fade, required this.child});

  final bool current;
  final Animation<double> fade;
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
            opacity: widget.fade.drive(CurveTween(curve: mono.easing.standard)),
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
    );
  }
}

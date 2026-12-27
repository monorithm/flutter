import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../base/drag.dart';
import '../../base/field_value.dart';
import '../../base/focus_ring.dart';
import '../../base/last_input.dart';
import '../../base/motion.dart';
import '../../base/reveal.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// The content of one view.
typedef TabPanel = ({Object? id, String label, bool enabled, Widget child});

/// The panels of the tabs. Only the selected one shows, and each one that the user saw keeps its state. In a form, each panel
/// of an enabled tab is in the tree from the start, thus the form knows its fields.
class TabPanels extends StatefulWidget {
  /// Makes the panels.
  const TabPanels({
    super.key,
    required this.panels,
    required this.selected,
    required this.onOpen,
    required this.onSwipe,
    required this.onFocusLost,
  });

  /// The panels, in the sequence of the tabs.
  final List<TabPanel> panels;

  /// The index of the panel that shows, or null.
  final int? selected;

  /// Called with the index of a panel when a form goes to a field in it.
  final ValueChanged<int> onOpen;

  /// Called with 1 for the next view and with -1 for the previous one. Null: the user cannot swipe.
  final ValueChanged<int>? onSwipe;

  /// Called when the panel with the focus goes away.
  final VoidCallback onFocusLost;

  /// The identity of the selected panel.
  Object? get selectedId => selected == null ? null : panels[selected!].id;

  @override
  State<TabPanels> createState() => _TabPanelsState();
}

class _TabPanelsState extends State<TabPanels> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, value: 1, animationBehavior: AnimationBehavior.preserve)
        ..addStatusListener((status) {
          if (status.isCompleted) setState(() => _leaving = null);
        });

  late final Set<Object?> _seen = {if (widget.selected != null) widget.selectedId};
  final Map<Object?, FocusNode> _nodes = {};

  /// The panel that goes out, with its opacity at the start.
  ({Object? id, double opacity})? _leaving;

  /// The opacity of the panel that comes in, at the start.
  double _from = 0;
  bool _slides = false;
  int _way = 1;
  double _swiped = 0;

  @override
  void didUpdateWidget(TabPanels oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.selectedId, next = widget.selectedId;
    final ids = {for (final panel in widget.panels) panel.id};
    _seen.retainAll(ids);
    if (widget.selected != null) _seen.add(next);
    if (old == next && (oldWidget.selected == null) == (widget.selected == null)) return;
    final scope = FocusScope.of(context);
    bool hasFocus(Object? id) {
      final panel = _nodes[id], focused = scope.focusedChild;
      return focused != null && (focused == panel || focused.ancestors.contains(panel));
    }

    if (hasFocus(old)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // The summary of a form gave the focus to a field in the new panel.
        if (!mounted || hasFocus(widget.selectedId)) return;
        // A surface above the page, for example a dialog, keeps the focus. The tab gets it when this surface closes.
        final above = scope.hasFocus ? null : FocusManager.instance.primaryFocus;
        widget.onFocusLost();
        above?.requestFocus();
      });
    }
    final mono = context.mono;
    final opacity = _opacity(entering: true);
    // A quick change back continues from what the user sees.
    _from = _leaving != null && _leaving!.id == next ? _opacity(entering: false) : 0;
    // Only a touch device can swipe. With no swipe, the panel does not slide.
    _slides = widget.onSwipe != null && mono.density == MonoDensity.touch && !reducedMotionOf(context);
    final from = widget.panels.indexWhere((panel) => panel.id == old);
    _way = from < 0 || widget.selected == null || widget.selected! > from ? 1 : -1;
    _leaving = from < 0 ? null : (id: old, opacity: opacity);
    _controller
      ..duration = _slides ? mono.duration.pageOut + mono.duration.pageIn : mono.duration.fast
      ..forward(from: 0);
  }

  /// The part of the slide in which the old panel goes out.
  double _outPart(MonoTokens mono) =>
      mono.duration.pageOut.inMicroseconds / (mono.duration.pageOut + mono.duration.pageIn).inMicroseconds;

  double _progress({required bool entering}) {
    final mono = context.mono;
    if (!_slides) return mono.easing.standard.transform(_controller.value);
    final out = _outPart(mono);
    return entering
        ? mono.easing.easeOut.transform(((_controller.value - out) / (1 - out)).clamp(0, 1))
        : mono.easing.easeIn.transform((_controller.value / out).clamp(0, 1));
  }

  double _opacity({required bool entering}) {
    final progress = _progress(entering: entering);
    return entering ? _from + (1 - _from) * progress : (1 - progress) * (_leaving?.opacity ?? 1);
  }

  /// The distance of a panel to its place. The next panel comes from the end side.
  double _shift({required bool entering}) {
    if (!_slides) return 0;
    final progress = _progress(entering: entering);
    final side = Directionality.of(context) == TextDirection.rtl ? -_way : _way;
    return side * TabsGeometry(context.mono).panelSwipeDistance * (entering ? 1 - progress : -progress);
  }

  void _endSwipe(DragEndDetails details) {
    if (_swiped.abs() < DatePickerGeometry(context.mono).swipeDistance) return;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    widget.onSwipe?.call(_swiped < 0 != isRtl ? 1 : -1);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isInForm = FormScope.isAround(context);
    final panels = Stack(
      // A panel gets the width of the tabs, and their height when it is limited.
      fit: StackFit.passthrough,
      alignment: AlignmentDirectional.topStart,
      children: [
        for (final (index, panel) in widget.panels.indexed)
          if (_seen.contains(panel.id) || (isInForm && panel.enabled))
            _panel(index, selected: index == widget.selected),
      ],
    );
    final media = MediaQuery.of(context);
    return RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      // The same widget with and with no swipe, thus the panels keep their state.
      gestures: {
        if (widget.onSwipe != null)
          _PanelDragRecognizer: GestureRecognizerFactoryWithHandlers<_PanelDragRecognizer>(
            _PanelDragRecognizer.new,
            (recognizer) => recognizer
              ..window = media.size.width
              ..gestureInsets = media.systemGestureInsets
              // A part of the panel that scrolls to the side, or a slider, starts first.
              ..gestureSettings = DeviceGestureSettings(
                touchSlop: math.max(kTouchSlop, media.gestureSettings.touchSlop ?? 0),
              )
              ..onStart = ((_) => _swiped = 0)
              ..onUpdate = ((details) => _swiped += details.primaryDelta ?? 0)
              ..onEnd = ((details) {
                if (!recognizer.hasTwoFingers) _endSwipe(details);
              }),
          ),
      },
      child: panels,
    );
  }

  Widget _panel(int index, {required bool selected}) {
    final panel = widget.panels[index];
    final leaves = !selected && _leaving != null && _leaving!.id == panel.id;
    return Visibility(
      key: ValueKey(panel.id),
      visible: selected || leaves,
      maintainState: true,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) => Opacity(
          opacity: _opacity(entering: selected).clamp(0, 1),
          child: Transform.translate(
            offset: Offset(selected || leaves ? _shift(entering: selected) : 0, 0),
            child: child,
          ),
        ),
        child: IgnorePointer(
          ignoring: !selected,
          child: ExcludeSemantics(
            excluding: !selected,
            child: ExcludeFocus(
              excluding: !selected,
              child: ClosedPart(
                onOpen: selected ? null : () => widget.onOpen(index),
                child: _PanelFocus(label: panel.label, id: panel.id, nodes: _nodes, child: panel.child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A panel is a Tab stop only when it has no control.
class _PanelNode extends FocusNode {
  @override
  bool get skipTraversal => traversalDescendants.isNotEmpty;
}

class _PanelFocus extends StatefulWidget {
  const _PanelFocus({required this.label, required this.id, required this.nodes, required this.child});

  final String label;
  final Object? id;
  final Map<Object?, FocusNode> nodes;
  final Widget child;

  @override
  State<_PanelFocus> createState() => _PanelFocusState();
}

class _PanelFocusState extends State<_PanelFocus> with FocusRingState<_PanelFocus> {
  final _PanelNode _node = _PanelNode();

  @override
  void initState() {
    super.initState();
    widget.nodes[widget.id] = _node;
    _node.addListener(_onFocus);
  }

  void _onFocus() => focusChanged(_node.hasPrimaryFocus);

  @override
  void dispose() {
    widget.nodes.remove(widget.id);
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    role: SemanticsRole.tabPanel,
    container: true,
    explicitChildNodes: true,
    label: widget.label,
    // Only a panel with no control takes the focus.
    focusable: isFocused ? true : null,
    focused: isFocused ? true : null,
    child: Focus(
      focusNode: _node,
      includeSemantics: false,
      child: FocusRing(show: showsRing, child: widget.child),
    ),
  );
}

class _PanelDragRecognizer extends SidewaysDragRecognizer {
  double window = double.infinity;
  EdgeInsets gestureInsets = EdgeInsets.zero;

  /// The edge that belongs to the gesture Back of the system.
  static const double _edge = 24;

  /// True after a second finger came down: a different gesture, for example a zoom.
  bool hasTwoFingers = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    hasTwoFingers = false;
    super.addAllowedPointer(event);
  }

  @override
  void handleNonAllowedPointer(PointerDownEvent event) {
    hasTwoFingers = hasTwoFingers || isBusy;
    super.handleNonAllowedPointer(event);
  }

  @override
  bool isPointerAllowed(PointerEvent event) {
    final isFinger = event.kind == PointerDeviceKind.touch || event.kind == PointerDeviceKind.stylus;
    final x = event.position.dx;
    return isFinger &&
        x >= math.max(_edge, gestureInsets.left) &&
        x <= window - math.max(_edge, gestureInsets.right) &&
        super.isPointerAllowed(event);
  }
}

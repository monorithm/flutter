import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../app/mono_window.dart';
import '../components/bottom_sheet/sheet_route.dart';
import 'anchored_surface.dart';
import 'focus_after.dart';
import 'kept_focus.dart';
import 'name_tip.dart';
import 'trigger_scope.dart';

/// The place where a menu or a popover opens.
enum MonoOverlayContainer {
  /// Next to its trigger.
  popover,

  /// In a bottom sheet.
  sheet,
}

/// A control that opens a surface: next to the control, or in a bottom sheet on a phone.
///
/// - The container follows the window at each open. It stays while the surface is open, thus a typed text and the focus stay.
/// - The control keeps its hover look while the surface is open, and a screen reader reads the state. A tooltip of the
///   control does not show then.
/// - The focus goes back to the control at the close. If the action then removes the control, the focus stays near it.
/// - A lazy list keeps the row of the control while the surface is open.
class PopupHost extends StatefulWidget {
  /// Makes the control with [builder].
  const PopupHost({
    super.key,
    this.controller,
    required this.source,
    required this.label,
    this.container,
    required this.surface,
    required this.sheet,
    this.align = SurfaceAlign.start,
    this.flipsAlign = false,
    this.gap = 4,
    this.minWidth = 0,
    this.maxWidth = double.infinity,
    this.consumesPressOutside = false,
    this.staysWhenHidden = false,
    this.initialFocusNode,
    this.sheetFocusNode,
    this.onOpenChanged,
    this.onTriggerKey,
    required this.builder,
  });

  /// The controller of the app, or null.
  final MonoOverlayController? controller;

  /// The id of the contract, for the moments.
  final String source;

  /// The name of the sheet.
  final String label;

  /// The container, or null for the container of the window.
  final MonoOverlayContainer? container;

  /// Builds the surface next to the control.
  final WidgetBuilder surface;

  /// Builds the parts of the sheet.
  final SheetParts Function(BuildContext context) sheet;

  /// The edge of the control that the surface aligns with.
  final SurfaceAlign align;

  /// True: the other edge of the control, when the surface does not fit at [align].
  final bool flipsAlign;

  /// The gap between the control and the surface.
  final double gap;

  /// The minimum width of the surface.
  final double minWidth;

  /// The maximum width of the surface.
  final double maxWidth;

  /// True: a press out of the surface only closes it.
  final bool consumesPressOutside;

  /// True: the surface stays when a parent hides the control. A sheet always stays.
  final bool staysWhenHidden;

  /// The part of the surface that gets the focus.
  final FocusNode? initialFocusNode;

  /// The part of the sheet that gets the focus.
  final FocusNode? sheetFocusNode;

  /// Tells that the surface opened or closed.
  final ValueChanged<bool>? onOpenChanged;

  /// Gets each key of the control before the control. `press` does what a press does.
  final KeyEventResult Function(KeyEvent event, VoidCallback press)? onTriggerKey;

  /// Builds the control. It opens the surface, for example with `onPressed: controller.toggle`.
  final Widget Function(BuildContext context, MonoOverlayController controller) builder;

  @override
  State<PopupHost> createState() => PopupHostState();
}

/// The state of a [PopupHost].
class PopupHostState extends State<PopupHost> with AutomaticKeepAliveClientMixin {
  MonoOverlayController? _own;
  final MonoOverlayController _anchored = MonoOverlayController();
  final MonoOverlayController _sheet = MonoOverlayController();
  final FocusNode _trigger = FocusNode(debugLabel: 'popup trigger', canRequestFocus: false, skipTraversal: true);
  VoidCallback? _endTip;
  List<State> _around = const [];
  bool _open = false;
  bool _hadControl = false;
  bool _inSheet = false;
  bool _wantsSheet = false;

  MonoOverlayController get _controller => widget.controller ?? (_own ??= MonoOverlayController());

  /// True while the surface is open.
  bool get isOpen => _open;

  /// The sheet closes when its control goes away. An on-screen keyboard makes the page lower, and a lazy list then removes the
  /// rows at its end.
  @override
  bool get wantKeepAlive => _open;

  @override
  void initState() {
    super.initState();
    _listen();
    _anchored.addListener(_closed);
    _sheet.addListener(_closed);
    if (_controller.isOpen) WidgetsBinding.instance.addPostFrameCallback((_) => _changed());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _wantsSheet = MonoWindow.of(context).opensSheets;
  }

  @override
  void didUpdateWidget(PopupHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    (oldWidget.controller ?? _own)?.removeListener(_changed);
    _own?.dispose();
    // With no controller of the app, an open surface stays open.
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
    if (_open) _around = _statesAround();
    super.deactivate();
  }

  /// The states that go out of the tree together with the component of this host. The nearest one is that of the component.
  List<State> _statesAround() {
    final states = <State>[];
    context.visitAncestorElements((element) {
      if (element is StatefulElement) states.add(element.state);
      return true;
    });
    return states.skip(1).toList();
  }

  @override
  void dispose() {
    _controller.removeListener(_changed);
    if (_open) _tellRemoval();
    _endTip?.call();
    _own?.dispose();
    _anchored.dispose();
    _sheet.dispose();
    _trigger.dispose();
    super.dispose();
  }

  /// The app removes the control while its surface is open. The app gets the close when it can change its state again.
  void _tellRemoval() => leaveSurface(
    _controller,
    this,
    onClose: () {
      try {
        widget.onOpenChanged?.call(false);
      } on Object {
        // The function can belong to a state that ended together with the control, for example to its row. Such a state cannot
        // change.
        if (_around.every((state) => state.mounted)) rethrow;
      }
    },
  );

  void _changed() {
    if (!mounted || _open == _controller.isOpen) return;
    // The app can give an open controller during a build. An overlay does not change then.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      return SchedulerBinding.instance.addPostFrameCallback((_) => _changed());
    }
    setState(() => _open = _controller.isOpen);
    updateKeepAlive();
    if (_open) {
      _hadControl = _trigger.descendants.any(isFocusable);
      _inSheet = switch (widget.container) {
        MonoOverlayContainer.popover => false,
        MonoOverlayContainer.sheet => true,
        null => _wantsSheet,
      };
      if (_inSheet) {
        _endTip = PopupTrigger.open(context, this);
        // The sheet gives the focus back to the control that has it at the open. A finger does not give it to the control.
        focusTrigger();
        _sheet.open();
      } else {
        _anchored.open();
      }
    } else {
      _anchored.close();
      _sheet.close();
      _endTip?.call();
      _endTip = null;
    }
    widget.onOpenChanged?.call(_open);
  }

  void _closed() {
    if (_open && !(_inSheet ? _sheet : _anchored).isOpen) _controller.close();
  }

  /// Gives the focus to the control now.
  void focusTrigger() {
    if (!_trigger.hasFocus) {
      final nodes = _trigger.descendants.where(isFocusable);
      (nodes.where((node) => !node.skipTraversal).firstOrNull ?? nodes.firstOrNull)?.requestFocus();
    }
    FocusManager.instance.applyFocusChangesIfNeeded();
  }

  /// Closes the surface. The focus is at the control when this returns, thus a dialog that opens next gives it back there.
  void close() {
    _controller.close();
    if (!_inSheet) FocusManager.instance.applyFocusChangesIfNeeded();
  }

  /// Closes the surface and moves the focus with Tab: to the control after the trigger, or to the trigger. When the trigger does not
  /// show, it is the control before it.
  void leaveByTab({required bool back}) {
    _controller.close();
    focusTrigger();
    final focused = FocusManager.instance.primaryFocus;
    // The control of the trigger went away or does not show. The close then gave the focus to the next control of the page.
    final isAfterTrigger = _hadControl && !_trigger.hasFocus;
    if (isAfterTrigger == back) back ? focused?.previousFocus() : focused?.nextFocus();
  }

  /// Closes the surface, gives the focus back, and then calls [action]. Thus the focus goes into a dialog that [action] opens,
  /// and back to the trigger after it.
  void closeThen(VoidCallback action) {
    final wasSheet = _inSheet;
    _controller.close();
    if (!wasSheet) {
      FocusManager.instance.applyFocusChangesIfNeeded();
      return action();
    }
    // The sheet gives the focus back after the frame.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        FocusManager.instance.applyFocusChangesIfNeeded();
        action();
      })
      ..ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AnchoredSurface(
      controller: _anchored,
      source: widget.source,
      surface: widget.surface,
      align: widget.align,
      flipsAlign: widget.flipsAlign,
      gap: widget.gap,
      minWidth: widget.minWidth,
      maxWidth: widget.maxWidth,
      consumesPressOutside: widget.consumesPressOutside,
      staysWhenHidden: widget.staysWhenHidden,
      initialFocusNode: widget.initialFocusNode,
      child: ControlledSheet(
        controller: _sheet,
        source: widget.source,
        label: widget.label,
        builder: widget.sheet,
        initialFocusNode: widget.sheetFocusNode,
        child: PopupTrigger(
          isOpen: _open,
          box: () => mounted ? context.findRenderObject() as RenderBox? : null,
          child: TriggerScope(
            isOpen: _open,
            onKey: widget.onTriggerKey,
            child: Focus(
              focusNode: _trigger,
              includeSemantics: false,
              child: FocusAfter(child: Builder(builder: (context) => widget.builder(context, _controller))),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ends a focus node that a [PopupHost] gave to its surface.
///
/// The surface is in an overlay or in a route, and it goes away after the control. A node that ends before its place gives the
/// focus to a control that also goes away.
void disposeAfterFrame(FocusNode node) => WidgetsBinding.instance.addPostFrameCallback((_) => node.dispose());

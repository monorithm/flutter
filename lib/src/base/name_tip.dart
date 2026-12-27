import 'dart:async';

import 'package:flutter/widgets.dart';

import '../app/tip_layer.dart';
import '../theme/mono_theme.dart';
import 'bar_text.dart';
import 'dismiss.dart';
import 'follow_opener.dart';
import 'tip_view.dart';

/// The tooltip of a control with only an icon: its name, or the cause of its disabled state.
///
/// It shows after 500 ms of hover, or at once when a key moves the focus to the control. A press, Escape, and the open popup
/// of the control hide it. A phone shows none, because it has no hover. It has no semantics, because the control has the
/// name. A `MonoTooltip` of the app takes its place.
///
/// It adds no render object to the control, because most tips never show.
class NameTip extends StatefulWidget {
  /// Shows [text] for the control [child].
  const NameTip({
    super.key,
    required this.text,
    this.keys,
    this.above = true,
    this.hovered = false,
    this.focused = false,
    this.byKey = false,
    this.suppressed = false,
    this.isTooltip = false,
    this.onOpenChanged,
    required this.child,
  });

  /// The name or the cause. An empty text shows no tip.
  final String text;

  /// The key of the control, for example "Ctrl B".
  final String? keys;

  /// True: the tip is above the control when there is space.
  final bool above;

  /// A mouse is over the control.
  final bool hovered;

  /// The control has the focus.
  final bool focused;

  /// The last input is a key. A focus that comes from a press shows no tip.
  final bool byKey;

  /// True while the control shows its own popup.
  final bool suppressed;

  /// True for a tooltip of the app. It takes the place of the tip of the control in it.
  final bool isTooltip;

  /// Tells that the tip shows, or that it goes away.
  final ValueChanged<bool>? onOpenChanged;

  /// The control.
  final Widget child;

  @override
  State<NameTip> createState() => _NameTipState();
}

enum _Cause { pointer, focus }

class _NameTipState extends State<NameTip> implements TipOwner {
  TipLayerState? _layer;
  Timer? _wait;
  _Cause? _cause;
  OpenerLink? _link;
  List<Object> _groups = const [];
  bool _isOnTip = false;

  /// False while the control is out of the tree, before Flutter removes it or puts it at a different place.
  bool _isActive = true;

  /// A tooltip of the app around this control, while the pointer or the focus is on the control in it.
  _NameTipState? _outer;

  /// The controls in this tooltip that the pointer is on.
  final Set<_NameTipState> _inner = {};

  /// The open popups of the control.
  final Set<Object> _popups = {};

  @override
  RenderBox? get tipBox => mounted && _isActive ? context.findRenderObject() as RenderBox? : null;

  @override
  bool get isTipFocused => widget.focused;

  @override
  void didUpdateWidget(NameTip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hovered != oldWidget.hovered) widget.hovered ? _arrive() : _leavePointer();
    if (widget.focused != oldWidget.focused) widget.focused ? _focus() : _leaveFocus();
    if (widget.suppressed && !oldWidget.suppressed || widget.text.isEmpty) dismissTip();
  }

  @override
  void activate() {
    super.activate();
    _isActive = true;
  }

  @override
  void deactivate() {
    _isActive = false;
    super.deactivate();
  }

  @override
  void dispose() {
    _wait?.cancel();
    _outer?._inner.remove(this);
    _layer?.remove(this);
    super.dispose();
  }

  /// The layer, or null when a tooltip of the app takes the place of this tip.
  TipLayerState? _find() {
    if (!widget.isTooltip) {
      final outer = context.getInheritedWidgetOfExactType<_TipScope>()?.tooltip;
      if (outer != null && outer.mounted && _isSameControl(outer.tipBox)) return null;
      _outer = outer;
    }
    return _layer = TipLayer.maybeOf(context);
  }

  /// True when this control is the content of [around], for example an icon button in a tooltip. The remove button at the
  /// end of a chip is not.
  bool _isSameControl(RenderBox? around) {
    final box = tipBox;
    if (box == null || around == null || !box.hasSize || !around.hasSize) return false;
    return MatrixUtils.transformRect(
      box.getTransformTo(around),
      Offset.zero & box.size,
    ).contains(around.size.center(Offset.zero));
  }

  void _arrive() {
    final layer = _find();
    // During a drag, the pointer only goes across.
    if (layer == null || layer.isPressed || _inner.isNotEmpty || _isOnTip) return;
    layer.visit(this);
    _outer?._innerArrives(this);
    _wait?.cancel();
    _wait = Timer(context.mono.duration.tooltipDelay, () => _show(_Cause.pointer));
  }

  void _leavePointer() {
    // The pointer can go onto the tip, and the tip stays.
    if (_isOnTip) return;
    _wait?.cancel();
    _outer?._innerLeaves(this);
    if (_cause == _Cause.pointer) _hide();
    if (!widget.focused) _layer?.leave(this);
  }

  void _innerArrives(_NameTipState control) {
    _inner.add(control);
    _wait?.cancel();
    if (_cause == _Cause.pointer) _hide();
  }

  void _innerLeaves(_NameTipState control) {
    if (_inner.remove(control) && mounted && widget.hovered) _arrive();
  }

  void _focus() {
    final layer = _find();
    if (layer == null) return;
    layer.visit(this);
    if (widget.byKey && layer.focusCameByKey && layer.hasHover) _show(_Cause.focus);
  }

  void _leaveFocus() {
    if (_cause == _Cause.focus) _hide();
    if (!widget.hovered) _layer?.leave(this);
  }

  void _show(_Cause cause) {
    if (!mounted || widget.text.isEmpty || _hasPopup) return;
    _wait?.cancel();
    // The tip of the focus stays when the pointer comes and goes.
    if (_cause != null) {
      if (cause == _Cause.focus) _cause = cause;
      return;
    }
    final layer = _layer;
    if (layer == null || !layer.mounted) return;
    _cause = cause;
    _link = OpenerLink.of(context, to: layer.context);
    _groups = OutsidePress.groupsOf(context);
    layer.show(this, _content());
    _tell(true);
    if (cause == _Cause.pointer) setState(() {});
  }

  bool get _hasPopup {
    if (widget.suppressed || _popups.isNotEmpty) return true;
    final popup = context.getInheritedWidgetOfExactType<PopupTrigger>();
    return popup != null && popup.isOpen && _isSameControl(popup.box());
  }

  void _hide() {
    _wait?.cancel();
    _isOnTip = false;
    if (_cause == null) return;
    _cause = null;
    _link = null;
    _layer?.hide(this);
    _tell(false);
  }

  /// An app can change its state in this callback, thus it does not come during a build.
  void _tell(bool isOpen) {
    if (widget.onOpenChanged == null) return;
    scheduleMicrotask(() {
      if (mounted) widget.onOpenChanged?.call(isOpen);
    });
  }

  @override
  void dismissTip() => _hide();

  @override
  void pressAt(Offset position) {
    final box = tipBox;
    if (_isOnTip || box == null || !box.hasSize) return;
    if ((Offset.zero & box.size).contains(box.globalToLocal(position))) dismissTip();
  }

  @override
  void pointerOnTip({required bool isOn}) {
    if (!mounted) return;
    if (isOn) {
      _isOnTip = true;
      return;
    }
    if (!_isOnTip) return;
    // The pointer can go back to the control: its hover comes in the next frame.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted || !_isOnTip) return;
        _isOnTip = false;
        if (!widget.hovered) _leavePointer();
      })
      ..ensureVisualUpdate();
  }

  void _setPopup(Object popup, {required bool isOpen}) {
    if (isOpen ? _popups.add(popup) : _popups.remove(popup)) {
      if (isOpen) dismissTip();
    }
  }

  TipContent _content() => TipContent(
    text: widget.text,
    keys: widget.keys,
    above: widget.above,
    link: _link!,
    // A control in a bar has a limit of the text size, and its tip does not.
    textScaler: BarText.fullScalerOf(context),
    groups: _groups,
  );

  @override
  Widget build(BuildContext context) {
    // The popup can open with a key while the pointer stays on the control.
    final popup = context.dependOnInheritedWidgetOfExactType<PopupTrigger>();
    if (_cause != null) {
      if (popup != null && _hasPopup) {
        _hide();
      } else {
        _layer?.update(this, _content());
      }
    }
    return widget.isTooltip ? _TipScope(tooltip: this, child: widget.child) : widget.child;
  }
}

/// Tells the controls in a tooltip of the app that this tooltip is there.
class _TipScope extends InheritedWidget {
  const _TipScope({required this.tooltip, required super.child});

  final _NameTipState? tooltip;

  @override
  bool updateShouldNotify(_TipScope oldWidget) => false;
}

/// Tells the control of a popup that the popup is open. No tip shows then.
class PopupTrigger extends InheritedWidget {
  /// Goes around the control.
  const PopupTrigger({super.key, required this.isOpen, required this.box, required super.child});

  /// True while the popup is open.
  final bool isOpen;

  /// The box of the control.
  final ValueGetter<RenderBox?> box;

  /// Tells a tooltip of the app around [context] that its control opened or closed [popup]. Call the result to close it, also
  /// when the control goes out of the tree.
  static VoidCallback open(BuildContext context, Object popup) {
    final tooltip = context.getInheritedWidgetOfExactType<_TipScope>()?.tooltip;
    tooltip?._setPopup(popup, isOpen: true);
    return () => tooltip?._setPopup(popup, isOpen: false);
  }

  /// Goes around the content of a popup, because a tooltip of its control is not for the content.
  static Widget content(Widget child) => _TipScope(tooltip: null, child: child);

  @override
  bool updateShouldNotify(PopupTrigger oldWidget) => isOpen != oldWidget.isOpen;
}

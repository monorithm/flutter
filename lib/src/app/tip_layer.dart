import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../base/tip_view.dart';
import '../base/written_text.dart';

/// A control that can show a tip.
abstract interface class TipOwner {
  /// The box of the control. The tip is next to it.
  RenderBox? get tipBox;

  /// True while the focus is on the control.
  bool get isTipFocused;

  /// The user hides the tip with a press or with Escape. It comes again only when the pointer or the focus comes again.
  void dismissTip();

  /// A press starts at [position] of the window. A press on the control hides its tip.
  void pressAt(Offset position);

  /// The pointer comes onto the tip, or it goes out of the tip.
  void pointerOnTip({required bool isOn});
}

/// The layer of the tooltips: above each page, each dialog, and each toast. `MonoApp` has one.
///
/// Only one tip shows at a time. Escape hides it before a different part of the app gets the key.
class TipLayer extends StatefulWidget {
  /// Adds the layer above [child].
  const TipLayer({super.key, required this.child});

  /// The app.
  final Widget child;

  /// The layer of [context], or null.
  static TipLayerState? maybeOf(BuildContext context) => context.findAncestorStateOfType<TipLayerState>();

  @override
  State<TipLayer> createState() => TipLayerState();
}

class _Tip {
  _Tip(this.owner, this.content);

  final TipOwner owner;
  TipContent content;
  bool leaves = false;
}

/// The state of a [TipLayer].
class TipLayerState extends State<TipLayer> {
  /// The tip that shows, and the tips that fade out.
  final List<_Tip> _tips = [];

  /// The controls that the pointer or the focus is on.
  final Set<TipOwner> _visited = {};
  final Set<int> _pressed = {};
  LogicalKeyboardKey? _moveKey;
  bool _focusByKey = false;

  /// The keys that move the focus. The app can also move it, for example after Enter or Escape closes a dialog.
  static final Set<LogicalKeyboardKey> _moveKeys = {
    LogicalKeyboardKey.tab,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.home,
    LogicalKeyboardKey.end,
    LogicalKeyboardKey.pageUp,
    LogicalKeyboardKey.pageDown,
    LogicalKeyboardKey.f6,
  };

  static final Set<LogicalKeyboardKey> _pressKeys = {
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.space,
    LogicalKeyboardKey.select,
    LogicalKeyboardKey.gameButtonA,
  };

  /// True when a key moved the focus to the control that has it now.
  bool get focusCameByKey => _focusByKey;

  /// True while a pointer is down, for example during a drag.
  bool get isPressed => _pressed.isNotEmpty;

  /// True on a device with hover: a computer, or a phone or a tablet with a mouse.
  bool get hasHover =>
      RendererBinding.instance.mouseTracker.mouseIsConnected ||
      switch (defaultTargetPlatform) {
        TargetPlatform.macOS || TargetPlatform.windows || TargetPlatform.linux => true,
        _ => false,
      };

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    FocusManager.instance
      ..addListener(_onFocus)
      ..addEarlyKeyEventHandler(_onEarlyKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    FocusManager.instance
      ..removeListener(_onFocus)
      ..removeEarlyKeyEventHandler(_onEarlyKey);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    final key = event.logicalKey;
    if (event is KeyUpEvent) {
      if (key == _moveKey) _moveKey = null;
    } else if (event is KeyDownEvent) {
      _moveKey = _moveKeys.contains(key) ? key : null;
      if (_pressKeys.contains(key)) {
        for (final owner in _visited.toList()) {
          if (owner.isTipFocused) owner.dismissTip();
        }
      }
    }
    return false;
  }

  void _onPointer(PointerEvent event) {
    if (event is PointerDownEvent) {
      _pressed.add(event.pointer);
      for (final owner in _visited.toList()) {
        owner.pressAt(event.position);
      }
    }
    if (event is PointerUpEvent || event is PointerCancelEvent) _pressed.remove(event.pointer);
  }

  void _onFocus() => _focusByKey = _moveKey != null;

  KeyEventResult _onEarlyKey(KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.escape) return KeyEventResult.ignored;
    final tip = _tips.where((tip) => !tip.leaves).firstOrNull;
    if (tip == null) return KeyEventResult.ignored;
    // With an input method, Escape stops the composition of the text.
    if (WrittenText.focused?.isComposing ?? false) return KeyEventResult.ignored;
    tip.owner.dismissTip();
    return KeyEventResult.handled;
  }

  /// The pointer or the focus comes to [owner].
  void visit(TipOwner owner) => _visited.add(owner);

  /// The pointer and the focus are not on [owner] now.
  void leave(TipOwner owner) => _visited.remove(owner);

  /// Shows the tip of [owner]. The tip of a different owner goes away.
  void show(TipOwner owner, TipContent content) {
    // The other owner must know it. Else it does not show its tip again.
    for (final tip in _tips.toList()) {
      if (!tip.leaves) tip.owner.dismissTip();
    }
    _change(() => _tips.add(_Tip(owner, content)));
  }

  /// Gives a new text or a new text size to the tip of [owner].
  void update(TipOwner owner, TipContent content) {
    final tip = _tips.where((tip) => tip.owner == owner && !tip.leaves).firstOrNull;
    if (tip != null && tip.content != content) _change(() => tip.content = content);
  }

  /// Fades the tip of [owner] out.
  void hide(TipOwner owner) => _change(() {
    for (final tip in _tips) {
      if (tip.owner == owner) tip.leaves = true;
    }
  });

  /// Removes the tip of [owner] at once, because the control is not in the tree now.
  void remove(TipOwner owner) {
    _visited.remove(owner);
    if (_tips.any((tip) => tip.owner == owner)) _change(() => _tips.removeWhere((tip) => tip.owner == owner));
  }

  /// A control can change its tip while Flutter builds the tree. The layer then changes after the frame.
  void _change(VoidCallback change) {
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler.addPostFrameCallback((_) {
        if (mounted) setState(change);
      });
    } else if (mounted) {
      setState(change);
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    textDirection: TextDirection.ltr,
    children: [
      widget.child,
      for (final tip in _tips)
        TipView(
          key: ObjectKey(tip),
          content: tip.content,
          leaves: tip.leaves,
          box: () => tip.owner.tipBox,
          onPointer: (isOn) {
            if (!tip.leaves) tip.owner.pointerOnTip(isOn: isOn);
          },
          onLost: () {
            tip.owner.dismissTip();
            if (mounted) setState(() => _tips.remove(tip));
          },
          onGone: () {
            if (mounted) setState(() => _tips.remove(tip));
          },
        ),
    ],
  );
}

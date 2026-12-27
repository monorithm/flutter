import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../feedback/feedback.g.dart';
import '../feedback/moments.dart';
import '../theme/mono_theme.dart';
import 'last_input.dart';
import 'name_tip.dart';
import 'touch_target.dart';

/// The state of a control that a press starts.
@immutable
final class PressState {
  /// Makes the state.
  const PressState({
    this.hovered = false,
    this.pressed = false,
    this.focused = false,
    this.ring = false,
    this.enabled = true,
    this.busy = false,
  });

  /// A mouse or a trackpad is over the control. Never true for a finger.
  final bool hovered;

  /// The pointer or a key is down on the control.
  final bool pressed;

  /// The control has the focus.
  final bool focused;

  /// The focus ring shows. The builder draws it with a `FocusRing` around the look of the control.
  final bool ring;

  /// False for a disabled control.
  final bool enabled;

  /// True while the action is in progress.
  final bool busy;
}

/// What a screen reader calls the control.
enum PressRole {
  /// A button.
  button,

  /// A link to a different screen.
  link,

  /// No role. The parent gives the semantics.
  none,
}

/// The base of each control that a press starts.
///
/// - The pressed look starts at pointer down. In a list that scrolls, it waits 100 ms, and a scroll cancels the press. After
///   a quick press, the look stays until its time ends, thus the user sees it.
/// - The action and the moment start at the release, or at Enter or Space. A key that the user holds down does nothing more.
/// - Hover shows only for a mouse or a trackpad.
/// - A disabled or a busy control keeps the focus, tells its state, and does not start its action. A press on it does not go
///   to a control around it.
/// - A press with a finger does not move the focus, thus the on-screen keyboard stays open. A press with a mouse does.
/// - The target is the minimum target of the density or more.
class Pressable extends StatefulWidget {
  /// Makes a control of the component [source].
  const Pressable({
    super.key,
    required this.source,
    required this.onPressed,
    required this.builder,
    this.enabled = true,
    this.busy = false,
    this.moment = MonoMoment.press,
    this.momentVariant,
    this.onLongPress,
    this.focusNode,
    this.autofocus = false,
    this.canRequestFocus = true,
    this.skipTraversal = false,
    this.focusOnPress = true,
    this.onFocusChange,
    this.onHoverChange,
    this.onKeyEvent,
    this.cursor,
    this.tip,
    this.target = true,
    this.targetAlignment = Alignment.center,
    this.role = PressRole.button,
    this.label,
    this.value,
    this.hint,
    this.selected,
    this.toggled,
    this.checked,
    this.mixed,
    this.expanded,
    this.inGroup,
    this.linkUrl,
    this.semanticsRole,
    this.sortKey,
  });

  /// The id of the contract of the component, for example `button`.
  final String source;

  /// The action. Null disables the control.
  final VoidCallback? onPressed;

  /// Builds the look for a state.
  final Widget Function(BuildContext context, PressState state) builder;

  /// False disables the control. It stays in the focus order.
  final bool enabled;

  /// True while the action is in progress: a press does nothing, and the look stays.
  final bool busy;

  /// The moment of the release. Null emits nothing, because the component emits its own moment.
  final MonoMoment? moment;

  /// The variant of [moment], for example `on`.
  final String? momentVariant;

  /// A long press. It is never the only way to an action.
  final VoidCallback? onLongPress;

  /// The focus node of the app or of a group.
  final FocusNode? focusNode;

  /// True takes the focus at the start.
  final bool autofocus;

  /// False for a control that a different control operates, for example an item of a list with one focus.
  final bool canRequestFocus;

  /// True takes the control out of the Tab order.
  final bool skipTraversal;

  /// False keeps the focus where it is at a press, for example in a toolbar of an editor.
  final bool focusOnPress;

  /// Tells a change of the focus.
  final ValueChanged<bool>? onFocusChange;

  /// Tells a change of the hover.
  final ValueChanged<bool>? onHoverChange;

  /// Gets each key before the control.
  final FocusOnKeyEventCallback? onKeyEvent;

  /// The pointer. The default is a hand, or a sign that the action is not possible.
  final MouseCursor? cursor;

  /// The text of the tooltip for a control with only an icon: its name, or the cause of its disabled state.
  final String? tip;

  /// False for a control whose look is always as large as the minimum target.
  final bool target;

  /// The place of the look in its target.
  final AlignmentGeometry targetAlignment;

  /// The role for a screen reader.
  final PressRole role;

  /// The name for a screen reader. With a name, a screen reader does not read the texts of the look.
  final String? label;

  /// The value for a screen reader, for example a state in words.
  final String? value;

  /// The description for a screen reader, for example the cause of the disabled state.
  final String? hint;

  /// The state of an item that can be selected.
  final bool? selected;

  /// The state of a control with on and off.
  final bool? toggled;

  /// The state of a control with a check mark.
  final bool? checked;

  /// True for a check mark between on and off.
  final bool? mixed;

  /// The state of a control that opens a part of the screen. iOS does not read it: also give the words in [value].
  final bool? expanded;

  /// True for one of a group, for example a radio button.
  final bool? inGroup;

  /// The address of a link.
  final Uri? linkUrl;

  /// A more exact role, for example a tab or a menu item.
  final SemanticsRole? semanticsRole;

  /// The place in the reading order.
  final SemanticsSortKey? sortKey;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> with FocusRingState<Pressable> {
  FocusNode? _ownNode;
  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: widget.source));
  bool _hovered = false;
  bool _down = false;
  LogicalKeyboardKey? _key;
  Timer? _shortest;
  bool _released = false;

  bool get _enabled => widget.enabled && widget.onPressed != null;
  bool get _acts => _enabled && !widget.busy;

  @override
  void didUpdateWidget(Pressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_acts) {
      _shortest?.cancel();
      _down = false;
      _key = null;
    }
  }

  @override
  void dispose() {
    _shortest?.cancel();
    _ownNode?.dispose();
    super.dispose();
  }

  void _press() {
    if (!_acts) return;
    if (widget.moment case final moment?) {
      emitMoment(context, moment, variant: widget.momentVariant, source: widget.source);
    }
    widget.onPressed!();
  }

  void _setDown(bool down) {
    if (_down != down && mounted) setState(() => _down = down);
  }

  void _onTapDown(TapDownDetails details) {
    if (_acts) {
      _released = false;
      _shortest?.cancel();
      _shortest = Timer(context.mono.duration.press, () {
        _shortest = null;
        if (_released) _setDown(false);
      });
      _setDown(true);
    }
    final byFinger = (details.kind ?? PointerDeviceKind.touch) == PointerDeviceKind.touch;
    if (widget.focusOnPress && widget.canRequestFocus && !byFinger) _node.requestFocus();
  }

  void _onTapUp(TapUpDetails details) {
    _released = true;
    if (_shortest == null) _setDown(false);
    _press();
  }

  void _onTapCancel() {
    _shortest?.cancel();
    _shortest = null;
    _setDown(false);
  }

  static final Set<LogicalKeyboardKey> _pressKeys = {
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.space,
    LogicalKeyboardKey.select,
    LogicalKeyboardKey.gameButtonA,
  };

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final above = widget.onKeyEvent?.call(node, event) ?? KeyEventResult.ignored;
    if (above != KeyEventResult.ignored) return above;
    // Only the control itself, not a control in it.
    if (!node.hasPrimaryFocus) return KeyEventResult.ignored;
    // A link operates only with Enter, and Space scrolls the page.
    if (!_pressKeys.contains(event.logicalKey) ||
        (widget.role == PressRole.link && event.logicalKey == LogicalKeyboardKey.space)) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isAltPressed) return KeyEventResult.ignored;
    switch (event) {
      case KeyDownEvent():
        if (_acts) setState(() => _key = event.logicalKey);
        _press();
      case KeyUpEvent():
        if (_key == event.logicalKey) setState(() => _key = null);
      case _:
        break;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final state = PressState(
      hovered: _hovered && _acts,
      pressed: (_down || _key != null) && _acts,
      focused: isFocused,
      ring: showsRing,
      enabled: _enabled,
      busy: widget.busy,
    );
    Widget look = widget.builder(context, state);
    if (widget.target) look = TouchTarget(alignment: widget.targetAlignment, child: look);
    Widget control = Semantics(
      container: true,
      button: widget.role == PressRole.button ? true : null,
      link: widget.role == PressRole.link ? true : null,
      linkUrl: widget.linkUrl,
      role: widget.semanticsRole,
      enabled: _enabled,
      label: widget.label,
      value: widget.value,
      hint: widget.hint,
      selected: widget.selected,
      toggled: widget.toggled,
      checked: widget.checked,
      mixed: widget.mixed,
      expanded: widget.expanded,
      inMutuallyExclusiveGroup: widget.inGroup,
      sortKey: widget.sortKey,
      excludeSemantics: widget.label != null,
      focusable: widget.canRequestFocus,
      focused: isFocused,
      onTap: _acts ? _press : null,
      onLongPress: _acts ? widget.onLongPress : null,
      child: MouseRegion(
        cursor:
            widget.cursor ??
            (widget.busy
                ? SystemMouseCursors.basic
                : _enabled
                ? SystemMouseCursors.click
                : SystemMouseCursors.forbidden),
        onEnter: (_) => _hover(true),
        onExit: (_) => _hover(false),
        child: Focus(
          focusNode: _node,
          autofocus: widget.autofocus,
          canRequestFocus: widget.canRequestFocus,
          skipTraversal: widget.skipTraversal,
          includeSemantics: false,
          onFocusChange: (focused) {
            focusChanged(focused);
            if (!focused) _key = null;
            widget.onFocusChange?.call(focused);
          },
          onKeyEvent: _onKey,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapDown: _onTapDown,
            onTapUp: _onTapUp,
            onTapCancel: _onTapCancel,
            onLongPress: _acts ? widget.onLongPress : null,
            child: look,
          ),
        ),
      ),
    );
    if (widget.tip case final tip?) {
      control = NameTip(text: tip, focused: isFocused, byKey: showsRing, hovered: _hovered, child: control);
    }
    return control;
  }

  void _hover(bool hovered) {
    if (_hovered == hovered) return;
    setState(() => _hovered = hovered);
    widget.onHoverChange?.call(hovered);
  }
}

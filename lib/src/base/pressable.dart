import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../l10n/localizations.dart';
import '../feedback/feedback.g.dart';
import '../feedback/moments.dart';
import '../theme/mono_theme.dart';
import 'last_input.dart';
import 'name_tip.dart';
import 'press_keys.dart';
import 'spoken.dart';
import 'touch_target.dart';
import 'trigger_scope.dart';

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
/// - The action and the moment start at a release on the control, or at Enter or Space. A pointer can move on the control
///   before the release. A key that the user holds down does nothing more.
/// - A press on a control in a different control goes only to the inner one, also a long press.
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
    this.longPressHint,
    this.focusNode,
    this.autofocus = false,
    this.canRequestFocus = true,
    this.skipTraversal = false,
    this.focusOnPress = true,
    this.onFocusChange,
    this.onKeyEvent,
    this.cursor,
    this.tip,
    this.target = true,
    this.targetAlignment = Alignment.center,
    this.role = PressRole.button,
    this.label,
    this.labelLocale,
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

  /// What the long press does, for TalkBack.
  final String? longPressHint;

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

  /// The language of [label], when it is not the language of the page. A screen reader then has the voice of this language.
  final Locale? labelLocale;

  /// The value for a screen reader, for example a state in words.
  final String? value;

  /// The description for a screen reader, for example the cause of the disabled state. The default tells what a trigger opens.
  final String? hint;

  /// The state of an item that can be selected. An option with [inGroup] and [checked] gets it from [checked] on iOS and
  /// macOS, because they do not read [checked] of an option.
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
  Offset _start = Offset.zero;
  bool _byFinger = false;
  Timer? _shortest;
  // True from the press to its release or its cancel.
  bool _isHeld = false;
  bool _isOver = true;
  // The last movement before the press. In a list, the press starts after 100 ms.
  TapMoveDetails? _early;
  TriggerScope? _trigger;

  bool get _enabled => widget.enabled && widget.onPressed != null;
  bool get _acts => _enabled && !widget.busy;

  @override
  void initState() {
    super.initState();
    // The node of the app or of a group can have the focus already. Flutter tells only a change.
    if (widget.focusNode?.hasFocus ?? false) focusChanged(true);
  }

  @override
  void didUpdateWidget(Pressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode && (oldWidget.focusNode ?? _ownNode)?.hasPrimaryFocus == true) {
      _keepFocus();
    }
    if (!_acts) {
      _shortest?.cancel();
      _shortest = null;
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

  /// The control keeps the focus when it gets a different node. Flutter does not tell the change of the node.
  void _keepFocus() {
    _node.requestFocus();
    // The manager of the focus gives the focus in a microtask, thus this one comes after it.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => scheduleMicrotask(() {
        if (mounted) _onFocusChange(_node.hasFocus);
      }),
    );
  }

  void _onFocusChange(bool focused) {
    // Flutter also calls it when the focus moves to a control in this one.
    if (focused == isFocused) return;
    focusChanged(focused);
    if (!focused) _key = null;
    widget.onFocusChange?.call(focused);
  }

  void _press() {
    if (!_acts) return;
    // A control that opens a menu or a popover: the surface emits the moment open.
    if (widget.moment case final moment? when _trigger == null || moment != MonoMoment.press) {
      emitMoment(context, moment, variant: widget.momentVariant, source: widget.source);
    }
    widget.onPressed!();
  }

  void _setDown(bool down) {
    if (_down != down && mounted) setState(() => _down = down);
  }

  void _onTapDown(TapDownDetails details) {
    _start = details.globalPosition;
    _byFinger = (details.kind ?? PointerDeviceKind.touch) == PointerDeviceKind.touch;
    _isHeld = true;
    _isOver = switch (_early) {
      final early? => _isOn(early.localPosition, early.globalPosition),
      null => true,
    };
    if (_acts && _isOver) {
      _shortest?.cancel();
      _shortest = Timer(context.mono.duration.press, () {
        _shortest = null;
        if (!_isHeld || !_isOver) _setDown(false);
      });
      _setDown(true);
    }
    if (widget.focusOnPress && widget.canRequestFocus && !_byFinger) _node.requestFocus();
  }

  // A finger is not exact: a small movement at the edge is still a press.
  bool _isOn(Offset local, Offset global) {
    final box = _node.context?.findRenderObject();
    return box is! RenderBox || box.size.contains(local) || (_byFinger && (global - _start).distance <= kTouchSlop);
  }

  void _onTapMove(TapMoveDetails details) {
    // Flutter tells a movement also before the press. When it becomes a scroll, there is no press and no cancel.
    if (!_isHeld) _early = details;
    if (!_isHeld || !_acts) return;
    _isOver = _isOn(details.localPosition, details.globalPosition);
    if (_shortest == null) _setDown(_isOver);
  }

  void _onTapUp(TapUpDetails details) {
    if (!_isOn(details.localPosition, details.globalPosition)) return _onTapCancel();
    _isHeld = false;
    if (_shortest == null) _setDown(false);
    _press();
  }

  void _onTapCancel() {
    _isHeld = false;
    _shortest?.cancel();
    _shortest = null;
    _setDown(false);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    // The end of a press comes first: a second key or a new place of the focus must not hide it.
    if (event is KeyUpEvent && event.logicalKey == _key) setState(() => _key = null);
    final above = widget.onKeyEvent?.call(node, event) ?? KeyEventResult.ignored;
    if (above != KeyEventResult.ignored) return above;
    // Only the control itself, not a control in it.
    if (!node.hasPrimaryFocus) return KeyEventResult.ignored;
    final trigger = _trigger?.onKey?.call(event, _press) ?? KeyEventResult.ignored;
    if (trigger != KeyEventResult.ignored) return trigger;
    // A link operates only with Enter, and Space scrolls the page.
    if (!pressKeys.contains(event.logicalKey) ||
        (widget.role == PressRole.link && event.logicalKey == LogicalKeyboardKey.space)) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isAltPressed) return KeyEventResult.ignored;
    switch (event) {
      case KeyDownEvent():
        if (_acts) setState(() => _key = event.logicalKey);
        _press();
      case _:
        break;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final trigger = _trigger = TriggerScope.maybeOf(context);
    final words = trigger == null ? null : MonoLocalizations.of(context);
    final state = PressState(
      hovered: (_hovered || (trigger?.isOpen ?? false)) && _acts,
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
      label: widget.labelLocale == null ? widget.label : null,
      attributedLabel: switch ((widget.label, widget.labelLocale)) {
        (final label?, final locale?) => voiced(label, part: label, locale: locale),
        _ => null,
      },
      // iOS does not read the expanded state.
      value: widget.value ?? (trigger == null ? null : (trigger.isOpen ? words!.commonOpen : words!.commonClosed)),
      hint:
          widget.hint ??
          (trigger == null ? null : (trigger.isMenu ? words!.commonOpensMenu : words!.commonOpensDialog)),
      selected: widget.selected ?? _selectedForApple,
      toggled: widget.toggled,
      checked: widget.checked,
      mixed: widget.mixed,
      expanded: trigger?.isOpen ?? widget.expanded,
      inMutuallyExclusiveGroup: widget.inGroup,
      sortKey: widget.sortKey,
      excludeSemantics: widget.label != null,
      focusable: widget.canRequestFocus,
      focused: isFocused,
      onTap: _acts ? _press : null,
      onLongPress: _acts ? widget.onLongPress : null,
      onLongPressHint: _acts && widget.onLongPress != null ? widget.longPressHint : null,
      // The same rule as the Focus widget of Flutter: iOS sends this action also for the focus of VoiceOver.
      onFocus: widget.canRequestFocus && defaultTargetPlatform != TargetPlatform.iOS ? _node.requestFocus : null,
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
          onFocusChange: _onFocusChange,
          onKeyEvent: _onKey,
          child: RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            gestures: {
              _Press: GestureRecognizerFactoryWithHandlers<_Press>(
                () => _Press(debugOwner: this),
                (press) => press
                  ..onStart = (() => _early = null)
                  ..onTapDown = _onTapDown
                  ..onTapMove = _onTapMove
                  ..onTapUp = _onTapUp
                  ..onTapCancel = _onTapCancel,
              ),
              if (_acts && widget.onLongPress != null)
                _LongPress: GestureRecognizerFactoryWithHandlers<_LongPress>(
                  () => _LongPress(debugOwner: this),
                  (press) => press
                    ..onLongPress = widget.onLongPress
                    ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context),
                ),
            },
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

  // The other platforms read the two flags, thus they get only one.
  bool? get _selectedForApple => switch (defaultTargetPlatform) {
    TargetPlatform.iOS || TargetPlatform.macOS when widget.inGroup ?? false => widget.checked,
    _ => null,
  };

  void _hover(bool hovered) {
    if (_hovered != hovered) setState(() => _hovered = hovered);
  }
}

/// The control that has a pointer. The innermost control gets the pointer first, and the controls around it do not get it.
/// Without this rule, each control around it also shows the pressed look when the user holds the pointer down.
abstract final class _Pointers {
  static PointerEvent? _event;
  static Object? _control;

  static bool isFree(PointerDownEvent event, Object? control) =>
      !identical(_event, event.original ?? event) || identical(_control, control);

  static void take(PointerDownEvent event, Object? control) {
    _event = event.original ?? event;
    _control = control;
  }
}

/// A press that ends at the release and not after a movement of 18 px. A scroll or a drag around it cancels it.
class _Press extends TapGestureRecognizer {
  _Press({super.debugOwner}) : super(preAcceptSlopTolerance: null, postAcceptSlopTolerance: null);

  /// Called when the first pointer goes down, before the press.
  VoidCallback? onStart;

  @override
  bool isPointerAllowed(PointerDownEvent event) => _Pointers.isFree(event, debugOwner) && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _Pointers.take(event, debugOwner);
    if (state == GestureRecognizerState.ready) onStart?.call();
    super.addAllowedPointer(event);
  }
}

class _LongPress extends LongPressGestureRecognizer {
  _LongPress({super.debugOwner});

  @override
  bool isPointerAllowed(PointerDownEvent event) => _Pointers.isFree(event, debugOwner) && super.isPointerAllowed(event);
}

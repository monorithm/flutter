import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The keys that open the command menu from each place of the page: Control K, Command K, and "/".
///
/// The control with the focus gets each key first. Thus Control K stays a command of a text on a Mac, and it stays the command
/// for a link in a text editor.
class CommandKeys {
  /// Calls [onToggle] for a press of the keys. True: the key has no other effect.
  CommandKeys({required this.onToggle});

  /// Opens or closes the menu.
  final bool Function({required bool isSlash}) onToggle;

  /// True for a keyboard with the command key.
  static bool get isApple =>
      defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.iOS;

  /// Starts to read the keys.
  void connect() => FocusManager.instance.addLateKeyEventHandler(_onKey);

  /// Stops to read the keys.
  void disconnect() => FocusManager.instance.removeLateKeyEventHandler(_onKey);

  bool _isHeld = false;

  KeyEventResult _onKey(KeyEvent event) {
    if (event is KeyUpEvent) {
      if (isK(event)) _isHeld = false;
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isAltPressed) return KeyEventResult.ignored;
    if (keyboard.isControlPressed || keyboard.isMetaPressed) {
      if (!isK(event) || keyboard.isShiftPressed) return KeyEventResult.ignored;
      // A key that the user holds does not close the menu again.
      if (event is KeyRepeatEvent) return _isHeld ? KeyEventResult.handled : KeyEventResult.ignored;
      _isHeld = onToggle(isSlash: false);
      return _isHeld ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    if (event is! KeyDownEvent || event.character != '/' || _isInText) return KeyEventResult.ignored;
    return onToggle(isSlash: true) ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  /// True for the key K. On a keyboard with a different alphabet, the place of the key counts.
  @visibleForTesting
  static bool isK(KeyEvent event) {
    if (event.logicalKey == LogicalKeyboardKey.keyK) return true;
    final isLatin = RegExp(r'^[a-z]$', caseSensitive: false).hasMatch(event.logicalKey.keyLabel);
    return event.physicalKey == PhysicalKeyboardKey.keyK && !isLatin;
  }

  /// True while the user can type a text. Each text of the package is in a [TextFieldTapRegion], also the text editor.
  static bool get _isInText {
    final place = FocusManager.instance.primaryFocus?.context;
    if (place == null) return false;
    return place.findAncestorStateOfType<EditableTextState>() != null ||
        place.findAncestorWidgetOfExactType<TextFieldTapRegion>() != null;
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'document.dart';

/// The key of a format: Command on Apple devices, and Control on all others, with a letter or a digit.
@immutable
final class EditorShortcut {
  const EditorShortcut._(this.key, this.place, {this.shift = false, this.alt = false});

  /// The shortcut of [format].
  factory EditorShortcut.of(EditorFormat format) => switch (format) {
    EditorFormat.bold => const EditorShortcut._('B', PhysicalKeyboardKey.keyB),
    EditorFormat.italic => const EditorShortcut._('I', PhysicalKeyboardKey.keyI),
    EditorFormat.code => const EditorShortcut._('E', PhysicalKeyboardKey.keyE),
    EditorFormat.strike => const EditorShortcut._('S', PhysicalKeyboardKey.keyS, shift: true),
    EditorFormat.bullets => const EditorShortcut._('8', PhysicalKeyboardKey.digit8, shift: true),
    EditorFormat.numbers => const EditorShortcut._('7', PhysicalKeyboardKey.digit7, shift: true),
    EditorFormat.quote => const EditorShortcut._('B', PhysicalKeyboardKey.keyB, shift: true),
    EditorFormat.codeBlock => const EditorShortcut._('C', PhysicalKeyboardKey.keyC, alt: true),
  };

  /// The shortcut of undo.
  static const EditorShortcut undo = EditorShortcut._('Z', PhysicalKeyboardKey.keyZ);

  /// The shortcut of redo.
  static EditorShortcut get redo => isApple
      ? const EditorShortcut._('Z', PhysicalKeyboardKey.keyZ, shift: true)
      : const EditorShortcut._('Y', PhysicalKeyboardKey.keyY);

  /// The shortcut of a paste with no formats.
  static const EditorShortcut pastePlain = EditorShortcut._('V', PhysicalKeyboardKey.keyV, shift: true);

  /// The letter or the digit.
  final String key;

  /// The place of the key on the keyboard. A digit with Shift gives a sign, and a letter with Option gives a different letter.
  final PhysicalKeyboardKey place;

  /// The other keys.
  final bool shift, alt;

  /// True on a device of Apple.
  static bool get isApple =>
      defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.iOS;

  /// The keys as the user sees them.
  String get text => isApple
      ? '${alt ? '\u2325' : ''}${shift ? '\u21e7' : ''}\u2318$key'
      : ['Ctrl', if (alt) 'Alt', if (shift) 'Shift', key].join('+');

  /// True when [event] is the press of this shortcut.
  bool accepts(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    final keyboard = HardwareKeyboard.instance;
    final hasMain = isApple
        ? keyboard.isMetaPressed && !keyboard.isControlPressed
        : keyboard.isControlPressed && !keyboard.isMetaPressed;
    // The key AltGr types signs, and some systems also tell it as Control and Alt.
    if (keyboard.logicalKeysPressed.contains(LogicalKeyboardKey.altGraph)) return false;
    if (!hasMain || keyboard.isShiftPressed != shift || keyboard.isAltPressed != alt) return false;
    final label = event.logicalKey.keyLabel.toUpperCase();
    // The letter of the keyboard of the user comes first. The place is for a key that gives no Latin letter.
    final isLatin = label.length == 1 && RegExp('[A-Z0-9]').hasMatch(label);
    return isLatin ? label == key : event.physicalKey == place;
  }
}

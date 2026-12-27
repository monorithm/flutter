import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/pressable.dart';
import '../../base/written_text.dart';

/// The keys that open the command menu from each place of the page: Control K, Command K, and "/".
///
/// The control with the focus gets each key first. Thus Control K stays a command of a text on a Mac, and it stays the command
/// for a link in a text editor.
///
/// There can be more than one menu, for example one in the app shell and one in a page. One press goes to one menu only: to the
/// open menu, else to the last menu that can open.
class CommandKeys {
  /// Asks [isOpen], and calls [onToggle] for a press of the keys.
  CommandKeys({required this.isOpen, required this.onToggle});

  /// True while the menu is open.
  final bool Function() isOpen;

  /// Opens or closes the menu. True: the key has no other effect. False: the menu cannot open or close now.
  final bool Function({required bool isSlash}) onToggle;

  /// True for a keyboard with the command key.
  static bool get isApple =>
      defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.iOS;

  /// The menus of the app. The newest one is the last one.
  static final List<CommandKeys> _menus = [];

  static bool _isHeld = false;

  /// Starts to read the keys.
  void connect() {
    if (_menus.isEmpty) FocusManager.instance.addLateKeyEventHandler(_onKey);
    _menus.add(this);
  }

  /// Stops to read the keys.
  void disconnect() {
    _menus.remove(this);
    if (_menus.isEmpty) FocusManager.instance.removeLateKeyEventHandler(_onKey);
  }

  static bool _toggle({required bool isSlash}) {
    final open = _menus.where((menu) => menu.isOpen());
    final asked = (open.isEmpty ? _menus.reversed : open).toList();
    return asked.any((menu) => menu.onToggle(isSlash: isSlash));
  }

  static KeyEventResult _onKey(KeyEvent event) {
    if (event is KeyUpEvent) {
      if (isK(event)) _isHeld = false;
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isAltPressed || _isComposing) return KeyEventResult.ignored;
    if (keyboard.isControlPressed || keyboard.isMetaPressed) {
      if (!isK(event) || keyboard.isShiftPressed) return KeyEventResult.ignored;
      // A key that the user holds does not close the menu again.
      if (event is KeyRepeatEvent) return _isHeld ? KeyEventResult.handled : KeyEventResult.ignored;
      _isHeld = _toggle(isSlash: false);
      return _isHeld ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    if (event is! KeyDownEvent || event.character != '/' || _isInText) return KeyEventResult.ignored;
    return _toggle(isSlash: true) ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  /// True for the key K. On a keyboard with a different alphabet, the place of the key counts.
  @visibleForTesting
  static bool isK(KeyEvent event) {
    if (event.logicalKey == LogicalKeyboardKey.keyK) return true;
    final isLatin = RegExp(r'^[a-z]$', caseSensitive: false).hasMatch(event.logicalKey.keyLabel);
    return event.physicalKey == PhysicalKeyboardKey.keyK && !isLatin;
  }

  /// True while an input method composes a word: it can use Control K itself. On Android, a keyboard composes each word, also a
  /// Latin one, thus the keys open the menu there.
  static bool get _isComposing =>
      defaultTargetPlatform != TargetPlatform.android && (WrittenText.focused?.isComposing ?? false);

  /// True while the user can type a text. Each text is in a [TextFieldTapRegion], also a text editor of a different package that
  /// is not a [WrittenText]. A button in this region is not a text, for example in a toolbar.
  static bool get _isInText {
    var isText = false;
    FocusManager.instance.primaryFocus?.context?.visitAncestorElements((element) {
      isText = element.widget is TextFieldTapRegion;
      return !isText && element.widget is! Pressable;
    });
    return isText;
  }
}

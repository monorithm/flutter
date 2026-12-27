import 'package:flutter/services.dart';

/// The keys that press a control: Enter, Space, the center of a directional pad, and the button A of a game controller.
final Set<LogicalKeyboardKey> pressKeys = {
  LogicalKeyboardKey.enter,
  LogicalKeyboardKey.numpadEnter,
  LogicalKeyboardKey.space,
  LogicalKeyboardKey.select,
  LogicalKeyboardKey.gameButtonA,
};

/// The keys that press while the focus is in a text, for example for the active option of a search. There, Space is a
/// character.
final Set<LogicalKeyboardKey> pressKeysInText = pressKeys.difference({LogicalKeyboardKey.space});

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The last input of the user.
enum InputKind {
  /// A key of a keyboard, a remote, or a game controller.
  key,

  /// A finger.
  touch,

  /// A mouse or a trackpad.
  mouse,

  /// A pen.
  pen,
}

/// Tells the last input of the user. It decides if a focus ring shows, and if an overlay gives the focus back.
///
/// `FocusManager.highlightMode` is not sufficient: a press with a mouse does not change it.
final class LastInput extends ChangeNotifier implements ValueListenable<InputKind> {
  LastInput._();

  /// The one instance. It listens to the input only while a widget holds it.
  static final LastInput instance = LastInput._();

  int _holds = 0;
  InputKind _value = InputKind.touch;

  @override
  InputKind get value => _value;

  /// True when the last input is a key.
  static bool get isKey => instance._value == InputKind.key;

  /// True on a computer, and on a phone or a tablet when the last input is a key. Then a text about the keys helps the user.
  static bool get hasKeyboard => switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.fuchsia => isKey,
    _ => true,
  };

  /// Starts to listen. Call it in initState, and call [release] in dispose.
  void hold() {
    if (_holds++ > 0) return;
    _value = switch (defaultTargetPlatform) {
      TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.fuchsia => InputKind.touch,
      _ => InputKind.mouse,
    };
    HardwareKeyboard.instance.addHandler(_onKey);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
  }

  /// Ends one [hold].
  void release() {
    if (--_holds > 0) return;
    HardwareKeyboard.instance.removeHandler(_onKey);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
  }

  // Android also sends the Back button and the buttons on the side of the phone as keys. They do not operate the page, thus
  // they must not show a focus ring.
  static final Set<LogicalKeyboardKey> _others = {
    LogicalKeyboardKey.goBack,
    LogicalKeyboardKey.goHome,
    LogicalKeyboardKey.appSwitch,
    LogicalKeyboardKey.audioVolumeUp,
    LogicalKeyboardKey.audioVolumeDown,
    LogicalKeyboardKey.audioVolumeMute,
    LogicalKeyboardKey.power,
    LogicalKeyboardKey.sleep,
    LogicalKeyboardKey.wakeUp,
    LogicalKeyboardKey.camera,
    LogicalKeyboardKey.headsetHook,
    LogicalKeyboardKey.mediaPlay,
    LogicalKeyboardKey.mediaPause,
    LogicalKeyboardKey.mediaPlayPause,
    LogicalKeyboardKey.mediaStop,
    LogicalKeyboardKey.mediaTrackNext,
    LogicalKeyboardKey.mediaTrackPrevious,
    LogicalKeyboardKey.fn,
    LogicalKeyboardKey.capsLock,
    LogicalKeyboardKey.shiftLeft,
    LogicalKeyboardKey.shiftRight,
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.controlRight,
    LogicalKeyboardKey.altLeft,
    LogicalKeyboardKey.altRight,
    LogicalKeyboardKey.metaLeft,
    LogicalKeyboardKey.metaRight,
  };

  bool _onKey(KeyEvent event) {
    if (event is KeyDownEvent && !_others.contains(event.logicalKey)) _set(InputKind.key);
    return false;
  }

  void _onPointer(PointerEvent event) {
    if (event is! PointerDownEvent) return;
    _set(switch (event.kind) {
      PointerDeviceKind.touch => InputKind.touch,
      PointerDeviceKind.stylus || PointerDeviceKind.invertedStylus => InputKind.pen,
      _ => InputKind.mouse,
    });
  }

  void _set(InputKind value) {
    if (_value == value) return;
    _value = value;
    notifyListeners();
  }
}

/// Tells if a focus ring shows. The ring shows when a key moved the focus, or when the user presses a key while the
/// control has the focus. A press never shows it, and a press does not remove it.
mixin FocusRingState<W extends StatefulWidget> on State<W> {
  bool _focused = false;
  bool _ring = false;

  /// True when the control has the focus.
  bool get isFocused => _focused;

  /// True when the ring shows.
  bool get showsRing => _ring;

  @override
  void initState() {
    super.initState();
    LastInput.instance
      ..hold()
      ..addListener(_onInput);
  }

  @override
  void dispose() {
    LastInput.instance
      ..removeListener(_onInput)
      ..release();
    super.dispose();
  }

  void _onInput() {
    if (_focused && !_ring && LastInput.isKey) setState(() => _ring = true);
  }

  /// Call it from `Focus.onFocusChange`.
  @mustCallSuper
  void focusChanged(bool focused) {
    if (_focused == focused) return;
    setState(() {
      _focused = focused;
      _ring = focused && LastInput.isKey;
    });
  }
}

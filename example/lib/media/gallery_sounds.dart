import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

/// The sound player of the gallery on iOS and Android. The package has no player, and the gallery has no audio plugin, thus some
/// lines in `ios/Runner/AppDelegate.swift` and in `MainActivity.kt` play the files. An app can use its audio plugin here.
final class GallerySounds implements MonoSoundPlayer {
  const GallerySounds._();

  /// The player of this device. Null: this device has none, for example a browser.
  static MonoSoundPlayer? ofDevice() => switch (defaultTargetPlatform) {
    TargetPlatform.iOS || TargetPlatform.android when !kIsWeb => const GallerySounds._(),
    _ => null,
  };

  /// The number of the last start. A sound that fades must not stop a newer start of the same sound.
  static int _starts = 0;

  @override
  Future<void> load(String name, Uint8List file) => _channel.invokeMethod('load', {'name': name, 'file': file});

  @override
  MonoPlayingSound play(String name, {bool loops = false}) {
    final start = ++_starts;
    _call('play', {'name': name, 'start': start, 'loops': loops});
    return _Playing(name, start);
  }
}

const _channel = MethodChannel('monorithm_gallery/sounds');

/// A sound that does not play is not a defect of the page that shows.
void _call(String method, Map<String, Object> values) => unawaited(
  _channel.invokeMethod<void>(method, values).catchError((Object _) {}, test: (error) => error is PlatformException),
);

class _Playing implements MonoPlayingSound {
  const _Playing(this.name, this.start);

  final String name;
  final int start;

  @override
  void stop(Duration fade) => _call('stop', {'name': name, 'start': start, 'fade': fade.inMilliseconds});
}

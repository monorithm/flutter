import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/src/base/scrubber.dart';

import '../../base/fake_playback.dart';

/// The parts of a player.
Finder get play => find.bySemanticsLabel('Play audio');
Finder get pause => find.bySemanticsLabel('Pause audio');
Finder get retry => find.bySemanticsLabel('Try again');
Finder get wave => find.byType(Scrubber);
Finder speed([String text = '1\u00d7']) => find.bySemanticsLabel('Playback speed $text');

extension AudioTester on WidgetTester {
  /// The item told its state, and the next frame shows it.
  Future<void> next() async {
    await idle();
    await pump();
  }

  /// A press with a finger, and the next frame.
  Future<void> touch(Finder finder) async {
    await tap(finder);
    await next();
  }
}

/// One player and what the app gets from it.
class AudioItem {
  AudioItem([FakeSound? sound]) : sound = sound ?? FakeSound() {
    addTearDown(() {
      if (!this.sound.isDisposed) this.sound.dispose();
    });
  }

  final FakeSound sound;
  final List<String> events = [];

  Widget call({
    String label = 'Voice note',
    MonoPlayback? playback,
    bool hasSource = true,
    List<double>? peaks,
    Duration? duration,
  }) => MonoAudioPlayer(
    key: ValueKey(label),
    label: label,
    playback: hasSource ? playback ?? sound : null,
    peaks: peaks,
    duration: duration,
    onPlay: () => events.add('play'),
    onPause: () => events.add('pause'),
    onEnded: () => events.add('ended'),
    onError: () => events.add('error'),
  );
}

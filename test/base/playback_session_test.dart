import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/playback_session.dart';
import 'package:monorithm_ui/src/feedback/feedback_output.dart';

import 'fake_playback.dart';

/// A video of a library that tells a play and a move later than the action.
class _LateVideo extends FakeVideo {
  static const Duration _late = Duration(milliseconds: 80);

  @override
  void play() => Timer(_late, super.play);

  @override
  Future<void> seek(Duration position) async {
    await Future<void>.delayed(_late);
    await super.seek(position);
  }
}

/// A video that cannot leave its end.
class _StuckVideo extends FakeVideo {
  @override
  void play() => send(state.copyWith(isPlaying: true));

  @override
  Future<void> seek(Duration position) {
    calls.add('seek $position');
    return Future.error(StateError('no move'));
  }
}

void main() {
  (PlaybackSession, List<PlaybackEvent>) session(FakeVideo video, {bool loops = false, bool hasSound = true}) {
    final events = <PlaybackEvent>[];
    final session = PlaybackSession(onEvent: events.add, loops: loops, hasSound: hasSound)..playback = video;
    addTearDown(video.dispose);
    addTearDown(session.dispose);
    return (session, events);
  }

  Future<void> wait(WidgetTester tester) => tester.pump(const Duration(milliseconds: 100));

  testWidgets('a loop tells no pause, also when the library tells the new start later', (tester) async {
    for (final video in [FakeVideo(), _LateVideo()]) {
      final (item, events) = session(video, loops: true, hasSound: false);
      item.play();
      await wait(tester);
      for (var i = 0; i < 3; i++) {
        video.end();
        await wait(tester);
        await wait(tester);
        expect(video.state.isPlaying, isTrue);
        expect(item.position, Duration.zero);
      }
      expect(events, [PlaybackEvent.play]);
      // A pause between the end and the new start is a pause.
      video.end();
      await tester.idle();
      item.pause();
      await wait(tester);
      await wait(tester);
      expect(video.state.isPlaying, isFalse);
      expect(item.isOn, isFalse);
      expect(events, [PlaybackEvent.play, PlaybackEvent.pause]);
    }
  });

  testWidgets('a loop stops at the end when the library cannot go to the start', (tester) async {
    final video = _StuckVideo();
    final (item, events) = session(video, loops: true, hasSound: false);
    item.play();
    await tester.idle();
    video.end();
    await tester.idle();
    expect(video.count('seek'), 1);
    expect(video.state.isPlaying, isFalse);
    expect(events, [PlaybackEvent.play, PlaybackEvent.pause]);
  });

  testWidgets('the short sounds of the app are quiet only while an item plays with sound', (tester) async {
    bool isQuiet() => FeedbackQuiet.instance.stopsSounds;
    final (item, _) = session(FakeVideo(), hasSound: false);
    item.play();
    await tester.idle();
    expect(isQuiet(), isFalse);
    item.hasSound = true;
    expect(isQuiet(), isTrue);
    item.hasSound = false;
    expect(isQuiet(), isFalse);
    item.hasSound = true;
    final (other, _) = session(FakeVideo());
    other.play();
    await tester.idle();
    expect(item.isOn, isFalse);
    expect(isQuiet(), isTrue);
    other.playback = null;
    expect(isQuiet(), isFalse);
  });
}

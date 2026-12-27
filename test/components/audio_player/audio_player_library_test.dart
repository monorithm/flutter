import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/feedback/feedback_output.dart';

import '../../base/fake_playback.dart';
import '../../common/common_tests.dart';
import 'audio_tester.dart';
import 'voice_note.dart';

/// A sound that waits for its data before it starts. A pause does not stop this wait.
class _WaitingSound extends FakeSound {
  _WaitingSound() : super(null);

  final Completer<void> data = Completer();

  @override
  void play() {
    calls.add('play');
    unawaited(data.future.then((_) => send(state.copyWith(isPlaying: true, isWaiting: false))));
  }
}

/// A sound that refuses each move.
class _FixedSound extends FakeSound {
  bool isDirect = false;

  @override
  Future<void> seek(Duration position) =>
      isDirect ? throw StateError('no move') : Future.error(TimeoutException('no move'));
}

void main() {
  const late = Duration(milliseconds: 80);

  /// A voice note of a library, and what the app gets from its player.
  (Player, VoiceNote, AudioItem) note({Duration answersAfter = Duration.zero}) {
    final library = Player(answersAfter: answersAfter);
    final sound = VoiceNote(library);
    addTearDown(sound.dispose);
    return (library, sound, AudioItem());
  }

  /// All the answers of the library come.
  Future<void> wait(WidgetTester tester, [int milliseconds = 800]) async {
    for (var i = 0; i < milliseconds; i += 20) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  test('the example in the comment of MonoPlayback is real code', () {
    String plain(String code) => code.replaceAll(RegExp(r'\s+'), '');
    final comment = File('lib/src/base/playback.dart')
        .readAsLinesSync()
        .where((line) => line.startsWith('///'))
        .map((line) => line.replaceFirst(RegExp('^/// ?'), ''))
        .join('\n');
    final example = RegExp(r'```dart\n(.*?)```', dotAll: true).firstMatch(comment)![1]!;
    expect(plain(File('test/components/audio_player/voice_note.dart').readAsStringSync()), contains(plain(example)));
  });

  group('audio-player/end', () {
    testWidgets('audio-player/end: an item stops at its start also with a library that still plays at the end', (
      tester,
    ) async {
      final (library, sound, item) = note();
      await tester.pumpMono(item(playback: sound));
      await tester.touch(play);
      library.complete();
      await tester.pumpAndSettle();
      expect(item.events, ['play', 'ended']);
      expect((library.isHeard, library.position), (false, Duration.zero));
      expect(play, findsOneWidget);
    });
  });

  group('audio-player/one-item', () {
    testWidgets('audio-player/one-item: after two quick presses, only the last item plays with a late library', (
      tester,
    ) async {
      for (final presses in [
        ['A', 'B'],
        ['A', 'B', 'A'],
      ]) {
        final (firstLibrary, first, item) = note(answersAfter: late);
        final (secondLibrary, second, other) = note(answersAfter: late);
        await tester.pumpMono(
          Column(
            children: [
              item(label: 'A', playback: first),
              other(label: 'B', playback: second),
            ],
          ),
        );
        for (final label in presses) {
          await tester.tap(find.descendant(of: find.byKey(ValueKey(label)), matching: play));
          await tester.pump(const Duration(milliseconds: 40));
        }
        await wait(tester);
        expect([firstLibrary.isHeard, secondLibrary.isHeard], [presses.last == 'A', presses.last == 'B']);
        expect([
          item.events.lastOrNull,
          other.events.lastOrNull,
        ], presses.last == 'A' ? ['play', null] : [null, 'play']);
        await tester.pumpMono(const SizedBox());
        await wait(tester);
      }
    });

    testWidgets('audio-player/one-item: a pause before the start stops an item that starts later', (tester) async {
      final item = AudioItem(_WaitingSound()), other = AudioItem();
      await tester.pumpMono(
        Column(
          children: [
            item(label: 'A'),
            other(label: 'B'),
          ],
        ),
        settle: false,
      );
      await tester.touch(play.first);
      await tester.touch(play);
      (item.sound as _WaitingSound).data.complete();
      await tester.pumpAndSettle();
      expect(item.sound.calls, ['play', 'pause', 'pause']);
      expect([item.sound.state.isPlaying, other.sound.state.isPlaying], [false, true]);
      expect(
        [item.events, other.events],
        [
          isEmpty,
          ['play'],
        ],
      );
      // The controls on the lock screen can start it again.
      item.sound.send(item.sound.state.copyWith(isPlaying: true));
      await tester.pumpAndSettle();
      expect([item.events.last, other.events.last], ['play', 'pause']);
    });

    testWidgets('audio-player/one-item: Try again does not stop an item that the user starts after it', (tester) async {
      final first = AudioItem(), second = AudioItem();
      await tester.pumpMono(
        Column(
          children: [
            first(label: 'A'),
            second(label: 'B'),
          ],
        ),
      );
      await tester.touch(play.first);
      first.sound
        ..loads = Completer()
        ..fail();
      await tester.next();
      await tester.touch(retry);
      await tester.touch(play);
      first.sound.loads!.complete();
      await tester.pumpAndSettle();
      expect([first.sound.state.isPlaying, second.sound.state.isPlaying], [false, true]);
      expect(first.events, ['play', 'error']);
      expect(play, findsOneWidget);
    });

    testWidgets('audio-player/one-item: an item in two players plays, stops, and ends in the two', (tester) async {
      final list = AudioItem(), page = AudioItem(list.sound), other = AudioItem();
      Widget all({bool hasList = true}) => Column(
        children: [
          if (hasList) list(label: 'List'),
          page(label: 'Page'),
          other(label: 'Other'),
        ],
      );
      await tester.pumpMono(all());
      await tester.tap(play.first);
      await tester.pumpAndSettle();
      expect(list.sound.calls, ['play']);
      expect(pause, findsNWidgets(2));
      await tester.touch(pause.last);
      expect(list.sound.calls, ['play', 'pause']);
      expect(play, findsNWidgets(3));
      await tester.touch(play.at(1));
      list.sound.end();
      await tester.pumpAndSettle();
      expect(play, findsNWidgets(3));
      expect(list.sound.calls, ['play', 'pause', 'play', 'pause', 'seek 0:00:00.000000']);
      const events = ['play', 'pause', 'play', 'ended'];
      expect([list.events, page.events], [events, events]);

      // The list goes away, and the item continues in the page.
      await tester.touch(play.first);
      list.sound.calls.clear();
      await tester.pumpMono(all(hasList: false));
      await tester.pumpAndSettle();
      expect(list.sound.calls, isEmpty);
      expect(pause, findsOneWidget);
      await tester.touch(play);
      expect(list.sound.calls, ['pause']);
      expect([page.events.last, other.events.last], ['pause', 'play']);
      await tester.touch(play);
      await tester.pumpMono(const SizedBox());
      expect(list.sound.state.isPlaying, isFalse, reason: 'No player shows the item');
    });

    testWidgets('audio-player/one-item: an item continues when its player goes to a different place', (tester) async {
      final item = AudioItem();
      await tester.pumpMono(item());
      await tester.touch(play);
      await tester.pumpMono(Padding(padding: EdgeInsets.zero, child: item()));
      await tester.pumpAndSettle();
      expect(item.sound.state.isPlaying, isTrue);
      expect(pause, findsOneWidget);
    });
  });

  group('audio-player/speed', () {
    testWidgets('audio-player/speed: an item keeps its speed when its player goes away and comes back', (tester) async {
      final (library, sound, item) = note();
      await tester.pumpMono(item(playback: sound));
      await tester.touch(speed());
      expect(library.speed, 1.5);
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(item(playback: sound));
      expect(speed('1.5\u00d7'), findsOneWidget);
      expect(library.speed, 1.5);
      // The app can also set it.
      sound.speed = 2;
      await tester.next();
      expect(speed('2\u00d7'), findsOneWidget);
      expect(library.speed, 2);
      await tester.touch(speed('2\u00d7'));
      expect(library.speed, 1);
    });

    testWidgets('audio-player/speed: the library gets the speed again after Try again', (tester) async {
      final item = AudioItem();
      await tester.pumpMono(item());
      await tester.touch(speed());
      item.sound.fail();
      await tester.next();
      item.sound.calls.clear();
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(item.sound.calls, ['load', 'speed 1.5']);
    });
  });

  testWidgets('audio-player/seek: after a move that the library refuses, the time of the item shows again', (
    tester,
  ) async {
    for (final isDirect in [false, true]) {
      final sound = _FixedSound()..isDirect = isDirect;
      await tester.pumpMono(AudioItem(sound)());
      sound.playTo(3);
      await tester.next();
      await tester.tap(wave);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('0:03').hitTestable(), findsOneWidget);
      await tester.pumpMono(const SizedBox());
    }
  });

  testWidgets('audio-player/loading: an item that the system starts again shows its wait', (tester) async {
    final item = AudioItem();
    await tester.pumpMono(item());
    await tester.touch(play);
    await tester.touch(pause);
    item.sound.send(item.sound.state.copyWith(isPlaying: true, isWaiting: true));
    await tester.next();
    await tester.pump(const Duration(seconds: 1));
    expect(pause, findsOneWidget);
    expect(find.byType(Spinner), findsOneWidget);
  });

  group('audio-player/failed', () {
    testWidgets('audio-player/failed: an item that the library loads again with no press shows Play', (tester) async {
      final item = AudioItem();
      await tester.pumpMono(item());
      await tester.touch(play);
      item.sound.fail();
      await tester.next();
      item.sound.send(const MonoPlaybackState(duration: Duration(seconds: 42)));
      await tester.pumpAndSettle();
      expect(play, findsOneWidget);
      await tester.touch(play);
      expect(item.events, ['play', 'error', 'play']);
    });

    testWidgets('audio-player/failed: an item that the library starts again does not stop the item of the user', (
      tester,
    ) async {
      for (final hasOther in [false, true]) {
        final item = AudioItem(), other = AudioItem();
        await tester.pumpMono(
          Column(
            children: [
              item(label: 'A'),
              other(label: 'B'),
            ],
          ),
        );
        await tester.touch(play.first);
        item.sound.fail();
        await tester.next();
        if (hasOther) await tester.touch(play);
        item.sound.send(item.sound.state.copyWith(isFailed: false));
        await tester.pumpAndSettle();
        expect([item.sound.state.isPlaying, other.sound.state.isPlaying], [!hasOther, hasOther]);
        expect(item.events, ['play', 'error', if (!hasOther) 'play']);
        expect(pause, findsOneWidget);
        await tester.pumpMono(const SizedBox());
      }
    });
  });

  testWidgets('an item that the app disposed gets no more actions', (tester) async {
    final item = AudioItem();
    await tester.pumpMono(item());
    item.sound.dispose();
    await tester.tap(play);
    await tester.tap(speed());
    await tester.tap(wave);
    await tester.next();
    expect(item.sound.calls, isEmpty);
    expect(play, findsOneWidget);
    expect(speed(), findsOneWidget);
  });

  testWidgets('the short sounds of the app do not play over an item', (tester) async {
    final item = AudioItem();
    void isQuiet(bool isQuiet) => expect(FeedbackQuiet.instance.stopsSounds, isQuiet);
    await tester.pumpMono(item());
    isQuiet(false);
    await tester.touch(play);
    isQuiet(true);
    expect(FeedbackQuiet.instance.stopsHaptics, isFalse);
    await tester.touch(pause);
    isQuiet(false);
    await tester.touch(play);
    item.sound.end();
    await tester.next();
    isQuiet(false);
    await tester.touch(play);
    item.sound.fail();
    await tester.next();
    isQuiet(false);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    isQuiet(true);
    final next = AudioItem();
    await tester.pumpMono(item(playback: next.sound));
    isQuiet(false);
    await tester.touch(play);
    isQuiet(true);
    await tester.pumpMono(const SizedBox());
    isQuiet(false);
  });
}

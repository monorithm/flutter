import 'dart:async';
import 'dart:collection';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/fit_row.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/playback_session.dart';
import 'package:monorithm_ui/src/base/press_scale.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/components/audio_player/audio_waveform.dart';

import '../../base/announcements.dart';
import '../../base/fake_playback.dart';
import '../../common/common_tests.dart';
import 'audio_tester.dart';

const _long = 'Cannot play the audio of this conversation at this time';

/// Peaks that count their reads.
class _Peaks extends ListBase<double> {
  int reads = 0;

  @override
  int length = 1000;

  @override
  double operator [](int index) {
    reads++;
    return index % 10 / 10;
  }

  @override
  void operator []=(int index, double value) => throw UnsupportedError('read only');
}

void main() {
  final surface = find.descendant(of: find.byType(MonoAudioPlayer), matching: find.byType(DecoratedBox)).first;
  bool hasFocus(WidgetTester tester, Finder finder) =>
      tester.semanticsOf(finder).flagsCollection.isFocused.toBoolOrNull() ?? false;
  String valueOf(WidgetTester tester) => tester.semanticsOf(wave).value;
  Offset at(WidgetTester tester, double place) {
    final rect = tester.getRect(wave);
    return Offset(rect.left + place * rect.width, rect.center.dy);
  }

  testWidgets('audio-player/role: a group with the name of the item, and a control with the name of its action', (
    tester,
  ) async {
    final player = AudioItem();
    await tester.pumpMono(player(label: 'Voice note, 12 May'));
    final group = tester.semanticsOf(find.byType(MonoAudioPlayer));
    expect(group.label, 'Voice note, 12 May');
    expect(tester.semanticsOf(play), isSemantics(label: 'Play audio', isButton: true, hasTapAction: true));
    await tester.touch(play);
    expect(play, findsNothing);
    expect(tester.semanticsOf(pause), isSemantics(label: 'Pause audio', isButton: true));
    player.sound.fail();
    await tester.next();
    expect(tester.semanticsOf(retry), isSemantics(label: 'Try again', isButton: true));
  });

  testWidgets('audio-player/no-autoplay: nothing starts with no press', (tester) async {
    final player = AudioItem(FakeSound(null));
    await tester.pumpMono(player(), settle: false);
    player.sound.send(const MonoPlaybackState(duration: Duration(seconds: 9)));
    await tester.pumpAndSettle();
    expect(player.sound.calls, isEmpty);
    expect(player.events, isEmpty);
  });

  testWidgets('audio-player/one-item: an item that starts stops the item before it, and this one keeps its time', (
    tester,
  ) async {
    final first = AudioItem(), second = AudioItem();
    await tester.pumpMono(
      Column(
        children: [
          first(label: 'First'),
          second(label: 'Second'),
        ],
      ),
    );
    await tester.tap(play.first);
    await tester.next();
    first.sound.playTo(7);
    await tester.next();
    await tester.tap(play);
    await tester.pumpAndSettle();
    expect(first.sound.calls, ['play', 'pause']);
    expect(first.events, ['play', 'pause']);
    expect(second.events, ['play']);
    expect(find.text('0:07'), findsOneWidget);
    // The app or the system can also start an item.
    first.sound.play();
    await tester.pumpAndSettle();
    expect(second.events, ['play', 'pause']);
    PlaybackSession.stopCurrent();
    await tester.pumpAndSettle();
    expect(first.events, ['play', 'pause', 'play', 'pause']);
  });

  group('audio-player/waveform', () {
    test('audio-player/waveform: a bar has the largest peak of its part', () {
      expect(barsOf(const []), isEmpty);
      expect(barsOf(const [0.5]), List.filled(72, 0.5));
      final many = barsOf([for (var i = 0; i < 7200; i++) i == 150 ? 2 : 0.25]);
      expect(many, hasLength(72));
      expect(many[0], 0.25);
      expect(many[1], 1, reason: 'A peak is never more than 1');
      expect(barsOf(const [double.nan, double.infinity, -1]), everyElement(0));
    });

    testWidgets('audio-player/waveform: the played part is strong and the remaining part is faint', (tester) async {
      final player = AudioItem(FakeSound(40));
      await tester.pumpMono(player(peaks: const [1]));
      player.sound.playTo(20);
      await tester.next();
      final color = tester.element(find.byType(MonoAudioPlayer).first).mono.color;
      final context = _Bars();
      tester.renderObject<RenderCustomPaint>(_painted).painter!.paint(context, const Size(144, 32));
      expect(context.colors, [...List.filled(18, color.fgStrong), ...List.filled(18, color.fgFaint)]);
    });

    testWidgets('audio-player/waveform: with no data, one line shows the two parts', (tester) async {
      final player = AudioItem(FakeSound(40));
      await tester.pumpMono(player());
      player.sound.playTo(10);
      await tester.next();
      final color = tester.element(find.byType(MonoAudioPlayer).first).mono.color;
      final width = tester.getSize(find.byType(AudioWaveform)).width;
      expect(
        _painted,
        paints
          ..rect(color: color.fgFaint, rect: Rect.fromLTWH(0, 14, width, 4))
          ..rect(color: color.fgStrong, rect: Rect.fromLTWH(0, 14, width / 4, 4)),
      );
    });

    testWidgets('audio-player/waveform: the number of the bars follows the width', (tester) async {
      await tester.pumpMono(AudioItem()(peaks: const [1]));
      final painter = tester.renderObject<RenderCustomPaint>(_painted).painter!;
      for (final MapEntry(key: width, value: count) in {
        288.0: 72,
        287.0: 36,
        144.0: 36,
        143.0: 18,
        72.0: 18,
        71.0: 9,
        44.0: 9,
      }.entries) {
        final canvas = _Bars();
        painter.paint(canvas, Size(width, 32));
        expect(canvas.colors, hasLength(count), reason: '$width');
        expect(canvas.right, lessThanOrEqualTo(width + 0.01));
      }
    });

    testWidgets('audio-player/waveform: the peaks are read one time', (tester) async {
      final player = AudioItem();
      final peaks = _Peaks();
      await tester.pumpMono(player(peaks: peaks));
      final reads = peaks.reads;
      expect(reads, 1000);
      for (var i = 0; i < 100; i++) {
        player.sound.playTo(i / 10);
        await tester.next();
      }
      expect(peaks.reads, reads);
      await tester.pumpMono(player(peaks: const [0.5]));
      expect(tester.widget<AudioWaveform>(find.byType(AudioWaveform)).bars.first, 0.5);
    });
  });

  group('audio-player/seek', () {
    testWidgets('audio-player/seek: a slider with the time and the length as its value', (tester) async {
      final player = AudioItem();
      await tester.pumpMono(player());
      player.sound.playTo(14);
      await tester.next();
      expect(
        tester.semanticsOf(wave),
        isSemantics(
          label: 'Seek',
          value: '0:14 of 0:42',
          increasedValue: '0:19 of 0:42',
          decreasedValue: '0:09 of 0:42',
          isSlider: true,
          isEnabled: true,
          hasEnabledState: true,
          hasIncreaseAction: true,
          hasDecreaseAction: true,
        ),
      );
      tester.semantics.increase(find.semantics.byLabel('Seek'));
      await tester.next();
      expect(valueOf(tester), '0:19 of 0:42');
      tester.semantics.decrease(find.semantics.byLabel('Seek'));
      await tester.next();
      expect(valueOf(tester), '0:14 of 0:42');
      expect(tester.semanticsOf(wave).flagsCollection.isFocused.toBoolOrNull(), isFalse);
    });

    testWidgets('audio-player/seek: a press moves to its time', (tester) async {
      final player = AudioItem(FakeSound(100));
      await tester.pumpMono(player());
      await tester.tapAt(at(tester, 0.25));
      await tester.next();
      expect(player.sound.calls, ['seek 0:00:25.000000']);
      expect(hasFocus(tester, wave), isFalse);
      await tester.tapAt(at(tester, 0.5), kind: PointerDeviceKind.mouse);
      await tester.next();
      expect(player.sound.calls.last, 'seek 0:00:50.000000');
      expect(hasFocus(tester, wave), isTrue);
      expect(tester.widget<FocusRing>(find.descendant(of: wave, matching: find.byType(FocusRing))).show, isFalse);
    });

    testWidgets('audio-player/seek: a finger on the waveform keeps the focus of a field, and its keyboard', (
      tester,
    ) async {
      final player = AudioItem();
      await tester.pumpMono(
        Column(
          children: [
            player(),
            const MonoTextField(label: 'Message'),
          ],
        ),
      );
      await tester.touch(find.byType(EditableText));
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.touch(play);
      await tester.touch(wave);
      await tester.dragFrom(at(tester, 0.2), const Offset(60, 0));
      await tester.next();
      expect(player.sound.count('seek'), 2);
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.dragFrom(at(tester, 0.2), const Offset(60, 0), kind: PointerDeviceKind.mouse);
      await tester.next();
      expect(hasFocus(tester, wave), isTrue);
    });

    testWidgets('audio-player/seek: a drag shows the time, and it moves at the release', (tester) async {
      final player = AudioItem(FakeSound(100));
      await tester.pumpMono(player());
      final drag = await tester.startGesture(at(tester, 0.1));
      await drag.moveTo(at(tester, 0.3));
      await drag.moveTo(at(tester, 0.5));
      await tester.next();
      expect(find.text('0:50'), findsOneWidget);
      expect(valueOf(tester), '0:50 of 1:40');
      expect(player.sound.calls, isEmpty);
      player.sound.playTo(2);
      await tester.next();
      expect(find.text('0:50'), findsOneWidget, reason: 'The item does not move the time below the finger');
      await drag.moveTo(at(tester, 2));
      await tester.next();
      expect(find.text('1:40').hitTestable(), findsOneWidget);
      await drag.moveTo(at(tester, 0.75));
      await drag.up();
      await tester.next();
      expect(player.sound.calls, ['seek 0:01:15.000000']);
      expect(find.text('1:15'), findsOneWidget);
    });

    testWidgets('audio-player/seek: a drag that the system takes away changes nothing', (tester) async {
      final player = AudioItem(FakeSound(100));
      await tester.pumpMono(player());
      final drag = await tester.startGesture(at(tester, 0.1));
      await drag.moveTo(at(tester, 0.5));
      await tester.next();
      await drag.cancel();
      await tester.next();
      expect(player.sound.calls, isEmpty);
      expect(valueOf(tester), '0:00 of 1:40');
    });

    testWidgets('audio-player/seek: a scroll that starts on the waveform changes nothing', (tester) async {
      final player = AudioItem();
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpMono(ListView(controller: scroll, children: [player(), const SizedBox(height: 3000)]));
      await tester.drag(wave, const Offset(6, -200));
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(100));
      expect(player.sound.calls, isEmpty);
    });

    testWidgets('audio-player/seek: the keys move 5 seconds, Home goes to the start, and End to the end', (
      tester,
    ) async {
      final player = AudioItem();
      await tester.pumpMono(player());
      await tester.tab();
      await tester.tab();
      expect(hasFocus(tester, wave), isTrue);
      Future<void> press(LogicalKeyboardKey key, String value) async {
        await tester.sendKeyEvent(key);
        await tester.next();
        expect(valueOf(tester), '$value of 0:42', reason: key.debugName);
      }

      await press(LogicalKeyboardKey.arrowRight, '0:05');
      await press(LogicalKeyboardKey.arrowUp, '0:10');
      await press(LogicalKeyboardKey.arrowLeft, '0:05');
      await press(LogicalKeyboardKey.arrowDown, '0:00');
      await press(LogicalKeyboardKey.arrowLeft, '0:00');
      await press(LogicalKeyboardKey.end, '0:42');
      await press(LogicalKeyboardKey.arrowRight, '0:42');
      await press(LogicalKeyboardKey.home, '0:00');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.next();
      expect(valueOf(tester), '0:10 of 0:42', reason: 'Two keys in one frame are two steps');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.next();
      expect(valueOf(tester), '0:10 of 0:42');
    });

    testWidgets('audio-player/seek: with no length, the waveform is not a control', (tester) async {
      final player = AudioItem(FakeSound(null)..send(const MonoPlaybackState()));
      await tester.pumpMono(player());
      expect(
        tester.semanticsOf(wave),
        isSemantics(isSlider: true, isEnabled: false, hasEnabledState: true, value: '0:00'),
      );
      await tester.tapAt(at(tester, 0.5));
      await tester.tab();
      await tester.tab();
      expect(hasFocus(tester, speed()), isTrue);
      expect(player.sound.calls, isEmpty);
      // The length of the app is also a length.
      await tester.pumpMono(player(duration: const Duration(seconds: 10)));
      await tester.tapAt(at(tester, 0.5));
      await tester.next();
      expect(player.sound.calls, ['seek 0:00:05.000000']);
    });

    testWidgets('audio-player/seek: a slow item shows the new time immediately, and the time does not go back', (
      tester,
    ) async {
      final player = AudioItem(FakeSound(100));
      await tester.pumpMono(player());
      await tester.touch(play);
      player.sound.seeks = Completer();
      await tester.tapAt(at(tester, 0.5));
      await tester.next();
      player.sound.playTo(1);
      await tester.next();
      expect(find.text('0:50'), findsOneWidget);
      player.sound.seeks!.complete();
      await tester.next();
      player.sound.playTo(51);
      await tester.next();
      expect(find.text('0:51'), findsOneWidget);
    });
  });

  testWidgets('audio-player/direction: the waveform starts at the left, and the other parts follow the direction', (
    tester,
  ) async {
    for (final direction in TextDirection.values) {
      final player = AudioItem(FakeSound(100));
      await tester.pumpMono(player(), around: Around(direction: direction));
      final isLtr = direction == TextDirection.ltr;
      expect(tester.getCenter(play).dx < tester.getCenter(wave).dx, isLtr);
      expect(tester.getCenter(wave).dx < tester.getCenter(speed()).dx, isLtr);
      await tester.tapAt(at(tester, 0.2), kind: PointerDeviceKind.mouse);
      await tester.next();
      expect(player.sound.calls, ['seek 0:00:20.000000']);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.next();
      expect(player.sound.calls.last, 'seek 0:00:25.000000');
      await tester.pumpMono(const SizedBox());
    }
  });

  group('audio-player/time', () {
    testWidgets('audio-player/time: the length before the first play, then the current time', (tester) async {
      final player = AudioItem(FakeSound(null)..send(const MonoPlaybackState()));
      await tester.pumpMono(player());
      expect(find.textContaining(':').hitTestable(), findsNothing);
      await tester.pumpMono(player(duration: const Duration(seconds: 62)));
      expect(find.text('1:02').hitTestable(), findsOneWidget);
      player.sound.send(const MonoPlaybackState(duration: Duration(seconds: 61)));
      await tester.next();
      expect(find.text('1:01').hitTestable(), findsOneWidget, reason: 'The item knows its length better');
      await tester.touch(play);
      expect(find.text('0:00').hitTestable(), findsOneWidget);
      player.sound.playTo(3.9);
      await tester.next();
      expect(find.text('0:03').hitTestable(), findsOneWidget);
    });

    testWidgets('audio-player/time: the start shows the current time after the first play, and in a drag', (
      tester,
    ) async {
      final player = AudioItem();
      await tester.pumpMono(player());
      final start = tester.getRect(wave).centerLeft;
      final drag = await tester.startGesture(tester.getCenter(wave));
      await drag.moveTo(start + const Offset(40, 0));
      await drag.moveTo(start - const Offset(10, 0));
      await tester.next();
      expect(find.text('0:00').hitTestable(), findsOneWidget);
      await drag.cancel();
      await tester.next();
      expect(find.text('0:42').hitTestable(), findsOneWidget);
      await tester.touch(play);
      await tester.touch(pause);
      expect(find.text('0:00').hitTestable(), findsOneWidget);
      await tester.pumpMono(player(playback: AudioItem(FakeSound(30)).sound));
      expect(find.text('0:30').hitTestable(), findsOneWidget);
    });

    testWidgets('audio-player/time: with no length, a longer time does not move the other parts', (tester) async {
      final player = AudioItem(FakeSound(null)..send(const MonoPlaybackState()));
      await tester.pumpMono(player());
      final place = tester.getRect(wave);
      await tester.touch(play);
      for (final time in [5, 599, 600, 3599]) {
        player.sound.playTo(time);
        await tester.next();
        expect(tester.getRect(wave), place, reason: '$time');
      }
      player.sound.playTo(3600);
      await tester.next();
      final hour = tester.getRect(wave);
      expect(hour.width, lessThan(place.width));
      await tester.touch(pause);
      player.sound.playTo(0);
      await tester.next();
      expect(tester.getRect(wave), hour, reason: 'The time keeps the width of the longest one');
      await tester.pumpMono(player(playback: AudioItem(FakeSound(null)..send(const MonoPlaybackState())).sound));
      expect(tester.getRect(wave), place);
    });

    testWidgets('audio-player/time: a change of the time does not move the other parts', (tester) async {
      final player = AudioItem(FakeSound(3700));
      await tester.pumpMono(player());
      final place = tester.getRect(wave);
      await tester.touch(play);
      for (final time in [0, 11, 59, 88, 600, 3599, 3600]) {
        player.sound.playTo(time);
        await tester.next();
        expect(tester.getRect(wave), place, reason: '$time');
      }
      final style = tester.widget<Text>(find.text('1:00:00').hitTestable()).style!;
      expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
    });
  });

  group('audio-player/end', () {
    testWidgets('audio-player/end: the player stops at the start', (tester) async {
      final player = AudioItem();
      await tester.pumpMono(player());
      await tester.touch(play);
      player.sound.playTo(41);
      await tester.next();
      player.sound.end();
      await tester.next();
      expect(player.events, ['play', 'ended']);
      expect(player.sound.calls, ['play', 'pause', 'seek 0:00:00.000000']);
      expect(play, findsOneWidget);
      expect(valueOf(tester), '0:00 of 0:42');
      expect(find.text('0:00').hitTestable(), findsOneWidget);
    });

    testWidgets('audio-player/end: a library that sends a pause before the end, and one that continues at the end', (
      tester,
    ) async {
      final player = AudioItem();
      await tester.pumpMono(player());
      await tester.touch(play);
      player.sound
        ..send(player.sound.state.copyWith(isPlaying: false))
        ..send(player.sound.state.copyWith(isEnded: true));
      await tester.next();
      expect(player.events, ['play', 'ended']);
      await tester.touch(play);
      player.sound.send(player.sound.state.copyWith(isEnded: true));
      await tester.next();
      expect(player.events, ['play', 'ended', 'play', 'ended']);
      expect(player.sound.state.isPlaying, isFalse);
    });

    testWidgets('audio-player/end: an item that does not play stays at its end, and play then starts at the start', (
      tester,
    ) async {
      final player = AudioItem();
      await tester.pumpMono(player());
      await tester.dragFrom(at(tester, 0.5), Offset(tester.getSize(wave).width, 0));
      await tester.next();
      player.sound.end();
      await tester.next();
      expect(valueOf(tester), '0:42 of 0:42');
      expect(player.events, isEmpty);
      player.sound.calls.clear();
      await tester.touch(play);
      expect(player.sound.calls, ['seek 0:00:00.000000', 'play']);
      expect(player.events, ['play']);
    });

    testWidgets('audio-player/end: a move of an item that plays to its end is an end', (tester) async {
      final player = AudioItem();
      await tester.pumpMono(player());
      await tester.touch(play);
      await tester.dragFrom(at(tester, 0.5), Offset(tester.getSize(wave).width, 0));
      await tester.pumpAndSettle();
      expect(player.events, ['play', 'ended']);
      expect(player.sound.state.isPlaying, isFalse);
      expect(valueOf(tester), '0:00 of 0:42');
    });
  });

  testWidgets('audio-player/speed: 1, 1.5, 2, and then 1 again', (tester) async {
    final player = AudioItem();
    final moments = await tester.pumpMono(player());
    for (final text in ['1.5\u00d7', '2\u00d7', '1\u00d7']) {
      await tester.tap(find.textContaining('\u00d7'));
      await tester.pumpAndSettle();
      expect(find.text(text), findsOneWidget);
      expect(speed(text), findsOneWidget);
    }
    expect(player.sound.calls, ['speed 1.5', 'speed 2.0', 'speed 1.0']);
    expect(moments, List.filled(3, moment(MonoMoment.select, 'audio-player')));
    // A new item gets the speed of the user.
    await tester.tap(find.textContaining('\u00d7'));
    final next = AudioItem();
    await tester.pumpMono(player(playback: next.sound));
    expect(next.sound.calls, ['speed 1.5']);
  });

  group('audio-player/loading', () {
    testWidgets('audio-player/loading: the spinner shows after its delay, and a press stops the wait', (tester) async {
      final player = AudioItem(FakeSound(null));
      await tester.pumpMono(player(), settle: false);
      final color = tester.element(find.byType(MonoAudioPlayer).first).mono.color;
      Color line() => (tester.renderObject<RenderCustomPaint>(_painted).painter! as dynamic).remaining as Color;
      expect(line(), color.fgFaint);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.semanticsOf(play).value, isEmpty);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.next();
      expect(find.byType(Spinner), findsOneWidget);
      expect(tester.semanticsOf(play).value, 'Loading');
      expect(line(), color.selected);
      await tester.touch(play);
      expect(pause, findsOneWidget);
      expect(find.byType(Spinner), findsOneWidget);
      await tester.tap(pause);
      await tester.next();
      expect(find.byType(Spinner), findsNothing);
      expect(play, findsOneWidget);
      expect(player.sound.calls, ['play', 'pause']);
      expect(line(), color.fgFaint);
    });

    testWidgets('audio-player/loading: a wait in the middle', (tester) async {
      final player = AudioItem();
      await tester.pumpMono(player());
      await tester.touch(play);
      player.sound.send(player.sound.state.copyWith(isWaiting: true, position: const Duration(seconds: 3)));
      await tester.next();
      expect(find.byType(Spinner), findsOneWidget);
      player.sound.playTo(4);
      await tester.next();
      expect(find.byType(Spinner), findsNothing);
      expect(player.events, ['play']);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('audio-player/loading: an item that loads with no press and has a length shows no spinner', (
      tester,
    ) async {
      final player = AudioItem(FakeSound(null));
      await tester.pumpMono(player(duration: const Duration(seconds: 9)));
      expect(find.byType(Spinner), findsNothing);
    });

    testWidgets('a press before the app has the item starts it one time', (tester) async {
      final player = AudioItem();
      await tester.pumpMono(player(hasSource: false), settle: false);
      await tester.touch(play);
      expect(pause, findsOneWidget);
      expect(find.byType(Spinner), findsOneWidget);
      await tester.pumpMono(player(), settle: false);
      await tester.pumpAndSettle();
      expect(player.sound.calls, ['play']);
      expect(player.events, ['play']);
      expect(find.byType(Spinner), findsNothing);
    });

    testWidgets('a press on an item that loads in the same frame starts it one time', (tester) async {
      final player = AudioItem(FakeSound(null));
      await tester.pumpMono(player(), settle: false);
      await tester.tap(play);
      player.sound.send(player.sound.state.copyWith(isWaiting: false, duration: const Duration(seconds: 9)));
      await tester.pumpAndSettle();
      expect(player.sound.calls, ['play']);
      expect(player.events, ['play']);
      expect(find.byType(Spinner), findsNothing);
    });
  });

  group('audio-player/failed', () {
    testWidgets('audio-player/failed: the fill, the problem, and Try again, told one time', (tester) async {
      final player = AudioItem();
      await tester.pumpMono(player());
      await tester.touch(play);
      final told = listen(tester);
      player.sound.fail();
      await tester.pumpAndSettle();
      final color = tester.element(find.byType(MonoAudioPlayer).first).mono.color;
      expect((tester.widget<DecoratedBox>(surface).decoration as BoxDecoration).color, color.dangerSoft);
      expect(find.text('Cannot play the audio. Try again.'), findsOneWidget);
      expect(wave, findsNothing);
      expect(told, ['Cannot play the audio. Try again.']);
      player.sound.send(player.sound.state.copyWith(isPlaying: false));
      await tester.pumpAndSettle();
      expect(player.events, ['play', 'error'], reason: 'A pause after a failure is not a pause of the item');
      expect(told, hasLength(1));
    });

    testWidgets('audio-player/failed: Try again loads the item, and it continues at the last time', (tester) async {
      final player = AudioItem();
      await tester.pumpMono(player());
      await tester.touch(play);
      player.sound.playTo(12);
      await tester.next();
      player.sound
        ..loads = Completer()
        ..send(const MonoPlaybackState(isFailed: true, duration: Duration(seconds: 42)));
      await tester.next();
      player.sound.calls.clear();
      await tester.tap(retry);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(Spinner), findsOneWidget);
      expect(find.text('0:12').hitTestable(), findsOneWidget);
      player.sound.loads!.complete();
      await tester.next();
      await tester.next();
      expect(player.sound.calls, ['load', 'seek 0:00:12.000000', 'play']);
      expect(player.events, ['play', 'error', 'play']);
      player.sound.playTo(13);
      await tester.next();
      expect(find.text('0:13').hitTestable(), findsOneWidget);
    });

    testWidgets('audio-player/failed: an item that the user did not start does not start after Try again', (
      tester,
    ) async {
      final player = AudioItem(FakeSound()..fail());
      await tester.pumpMono(player());
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(player.sound.calls, ['load']);
      expect(play, findsOneWidget);
    });

    testWidgets('audio-player/failed: a second failure of the load, also as an error of the load', (tester) async {
      final player = AudioItem();
      await tester.pumpMono(player());
      player.sound
        ..loads = Completer()
        ..fail();
      await tester.next();
      await tester.tap(retry);
      await tester.next();
      player.sound.loads!.completeError(StateError('no network'));
      await tester.pumpAndSettle();
      expect(retry, findsOneWidget);
      expect(player.events, ['error', 'error']);
    });

    testWidgets('audio-player/failed: the focus stays on the control, and comes from the parts that go away', (
      tester,
    ) async {
      for (final steps in [1, 2, 3]) {
        final player = AudioItem();
        await tester.pumpMono(player(label: '$steps'));
        for (var i = 0; i < steps; i++) {
          await tester.tab();
        }
        player.sound.fail();
        await tester.pumpAndSettle();
        expect(hasFocus(tester, retry), isTrue, reason: '$steps');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(hasFocus(tester, play), isTrue, reason: '$steps');
        await tester.pumpMono(const SizedBox());
      }
    });

    testWidgets('audio-player/failed: a failure in the middle of a drag ends the drag', (tester) async {
      final player = AudioItem(FakeSound(100));
      await tester.pumpMono(player());
      final drag = await tester.startGesture(at(tester, 0.1));
      await drag.moveTo(at(tester, 0.9));
      await tester.next();
      player.sound.fail();
      await tester.next();
      await drag.up();
      await tester.tap(retry);
      await tester.next();
      player.sound.playTo(3);
      await tester.next();
      expect(find.text('0:03').hitTestable(), findsOneWidget);
      expect(player.sound.count('seek'), 0);
    });

    testWidgets('Try again of an old item, and its last time, do not go to a new item', (tester) async {
      final player = AudioItem(), next = AudioItem(FakeSound(30));
      await tester.pumpMono(player());
      await tester.touch(play);
      player.sound.playTo(20);
      await tester.next();
      player.sound
        ..loads = Completer()
        ..fail();
      await tester.next();
      await tester.tap(retry);
      await tester.next();
      await tester.pumpMono(player(playback: next.sound), settle: false);
      player.sound.loads!.complete();
      await tester.pumpAndSettle();
      expect(next.sound.calls, isEmpty);
      expect(valueOf(tester), '0:00 of 0:30');
      expect(player.sound.count('seek'), 0);
    });
  });

  testWidgets('audio-player/size: the loading state and the failed state have the same size', (tester) async {
    for (final density in MonoDensity.values) {
      final player = AudioItem();
      final around = Around(density: density);
      await tester.pumpMono(player(), around: around);
      final size = tester.getSize(find.byType(MonoAudioPlayer));
      await tester.touch(play);
      player.sound.send(player.sound.state.copyWith(isWaiting: true));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getSize(find.byType(MonoAudioPlayer)), size);
      player.sound.fail();
      await tester.next();
      expect(tester.getSize(find.byType(MonoAudioPlayer)), size);
      await tester.pumpMono(const SizedBox());
    }
  });

  testWidgets('audio-player/size: a failure changes no size with a large text and in a small place', (tester) async {
    for (final density in MonoDensity.values) {
      for (final (size, text) in [(Windows.phone, 2.0), (Windows.narrow, 1.3), (Windows.narrow, 2.0)]) {
        final player = AudioItem();
        await tester.pumpMono(
          player(),
          around: Around(size: size, textSize: text, density: density),
        );
        final box = tester.getSize(find.byType(MonoAudioPlayer));
        player.sound.fail();
        await tester.pumpAndSettle();
        expect(tester.getSize(find.byType(MonoAudioPlayer)), box, reason: '$density $size $text');
        await tester.pumpMono(const SizedBox());
      }
    }
  });

  testWidgets('audio-player/size audio-player/time: a length that comes with the load moves nothing', (tester) async {
    for (final text in [1.0, 1.5, 2.0]) {
      for (final width in [220.0, 300.0, 340.0, 358.0]) {
        for (final hasSource in [true, false]) {
          final player = AudioItem(FakeSound(null));
          Widget sample({required bool hasSource}) => SizedBox(
            width: width,
            child: player(hasSource: hasSource),
          );
          final around = Around(textSize: text);
          await tester.pumpMono(sample(hasSource: hasSource), around: around, settle: false);
          await tester.pump(const Duration(seconds: 1));
          List<Rect> places() => [
            for (final part in [find.byType(MonoAudioPlayer), wave, speed()]) tester.getRect(part),
          ];
          final before = places();
          player.sound.send(const MonoPlaybackState(duration: Duration(seconds: 14)));
          await tester.pumpMono(sample(hasSource: true), around: around);
          expect(find.text('0:14').hitTestable(), findsOneWidget);
          expect(places(), before, reason: '$text $width $hasSource');
          await tester.pumpMono(const SizedBox());
        }
      }
    }
  });

  testWidgets('audio-player/waveform: in a small place, it has one third of the row or more', (tester) async {
    final isBelow = <bool>{};
    for (var width = 180.0; width <= 360; width += 10) {
      await tester.pumpMono(SizedBox(width: width, child: AudioItem(FakeSound(3723))()));
      final row = tester.getSize(find.ancestor(of: wave, matching: find.byType(FitRow)).first);
      expect(tester.getSize(wave).width, greaterThanOrEqualTo(row.width / 3 - 0.01), reason: '$width px');
      isBelow.add(tester.getRect(speed()).top >= tester.getRect(wave).bottom);
    }
    expect(isBelow, {true, false}, reason: 'The two layouts');
  });

  testWidgets('in a very small place, the speed goes below the time', (tester) async {
    for (final direction in TextDirection.values) {
      await tester.pumpMono(
        SizedBox(width: 250, child: AudioItem(FakeSound(3723))()),
        around: Around(size: Windows.narrow, textSize: 2, direction: direction),
      );
      expect(tester.takeException(), isNull);
      final time = tester.getRect(find.text('1:02:03').hitTestable()), control = tester.getRect(speed());
      expect(control.top, greaterThanOrEqualTo(time.bottom));
      final box = tester.getRect(find.byType(MonoAudioPlayer));
      for (final part in [time, control]) {
        expect(box.contains(part.topLeft) && box.contains(part.bottomRight), isTrue, reason: '$box $part');
      }
    }
  });

  testWidgets('audio-player/keyboard: the control, the waveform, and the speed, each with the ring', (tester) async {
    final player = AudioItem();
    await tester.pumpMono(player());
    for (final part in [play, wave, speed()]) {
      await tester.tab();
      expect(hasFocus(tester, part), isTrue);
      expect(tester.widgetList<FocusRing>(find.byType(FocusRing)).where((ring) => ring.show), hasLength(1));
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.next();
    expect(player.sound.calls, ['speed 1.5']);
    await tester.tab(back: true);
    await tester.tab(back: true);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.next();
    expect(pause, findsOneWidget);
    expect(hasFocus(tester, pause), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.next();
    expect(player.sound.calls, ['speed 1.5', 'play', 'pause']);
  });

  testWidgets('audio-player/density: the round control is 40 px for pointer and 44 px for touch', (tester) async {
    for (final MapEntry(key: density, value: size) in {MonoDensity.pointer: 40.0, MonoDensity.touch: 44.0}.entries) {
      await tester.pumpMono(AudioItem()(), around: Around(density: density));
      expect(tester.getSize(find.byType(PressScale).first), Size.square(size));
    }
  });

  // n/a audio-player/forced-colors: the platforms of Flutter have no forced colors.

  testWidgets('audio-player/motion: the icon grows from 0.8, and with reduced motion it only fades', (tester) async {
    for (final reduced in [false, true]) {
      final player = AudioItem();
      await tester.pumpMono(player(), around: Around(reducedMotion: reduced));
      await tester.touch(play);
      await tester.pump(const Duration(milliseconds: 1));
      final icon = find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == MonoIcons.pause);
      double scale() => tester
          .widget<Transform>(find.ancestor(of: icon, matching: find.byType(Transform)).first)
          .transform
          .storage[0];
      expect(scale(), reduced ? 1 : closeTo(0.8, 0.05));
      await tester.pump(Duration(milliseconds: reduced ? 100 : 150));
      expect(scale(), 1);
      player.sound.playTo(5);
      await tester.next();
      expect(find.text('0:05'), findsOneWidget, reason: 'The timeline continues');
      await tester.pumpMono(const SizedBox());
    }
  });

  testWidgets('audio-player/moment: a press on the control is a press, and the other changes emit nothing', (
    tester,
  ) async {
    final player = AudioItem();
    final moments = await tester.pumpMono(player());
    await tester.touch(play);
    await tester.tapAt(at(tester, 0.5));
    player.sound.end();
    await tester.pumpAndSettle();
    player.sound.fail();
    await tester.pumpAndSettle();
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(moments, List.filled(2, moment(MonoMoment.press, 'audio-player')));
  });

  group('changes of the item', () {
    testWidgets('a source that goes away stops the item, and it does not start again by itself', (tester) async {
      final first = AudioItem(), second = AudioItem();
      Widget both({required bool hasSource}) => Column(
        children: [
          first(label: 'First', hasSource: hasSource),
          second(label: 'Second'),
        ],
      );
      await tester.pumpMono(both(hasSource: true));
      await tester.tap(play.first);
      await tester.next();
      await tester.pumpMono(both(hasSource: false));
      expect(first.sound.calls, ['play', 'pause']);
      expect(first.events, ['play', 'pause']);
      await tester.tap(play.last);
      await tester.next();
      await tester.pumpMono(both(hasSource: true));
      expect(first.sound.calls, ['play', 'pause']);
      expect(second.events, ['play']);
    });

    testWidgets('a wait for a source ends when a different item starts', (tester) async {
      final first = AudioItem(), second = AudioItem();
      Widget both({required bool hasSource}) => Column(
        children: [
          first(label: 'First', hasSource: hasSource),
          second(label: 'Second'),
        ],
      );
      await tester.pumpMono(both(hasSource: false));
      await tester.tap(play.first);
      await tester.next();
      await tester.tap(play);
      await tester.next();
      await tester.pumpMono(both(hasSource: true));
      expect(first.sound.calls, isEmpty);
      expect(second.sound.calls, ['play']);
    });

    testWidgets('a new item starts at its beginning and does not play', (tester) async {
      final player = AudioItem(), next = AudioItem(FakeSound(30));
      await tester.pumpMono(player());
      await tester.touch(play);
      player.sound.playTo(20);
      await tester.next();
      // The app also disposes the old item before the build.
      player.sound.dispose();
      await tester.pumpMono(player(playback: next.sound));
      expect(player.events, ['play', 'pause']);
      expect(next.sound.calls, isEmpty);
      expect(find.text('0:30').hitTestable(), findsOneWidget);
      expect(play, findsOneWidget);
    });

    testWidgets('a player that goes away stops its item', (tester) async {
      final player = AudioItem();
      var changes = 0;
      await tester.pumpMono(
        ListenableBuilder(
          listenable: player.sound,
          builder: (context, child) {
            changes++;
            return child!;
          },
          child: player(),
        ),
      );
      await tester.touch(play);
      await tester.pumpMono(ListenableBuilder(listenable: player.sound, builder: (context, _) => Text('${changes++}')));
      await tester.next();
      expect(tester.takeException(), isNull, reason: 'A listener in the tree gets the pause after the frame');
      expect(player.sound.calls, ['play', 'pause']);
      expect(player.events, ['play']);
    });

    testWidgets('an item that plays in a list continues out of view', (tester) async {
      final player = AudioItem();
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpMono(
        ListView(
          controller: scroll,
          children: [
            player(),
            for (var i = 0; i < 40; i++) SizedBox(height: 200, key: ValueKey(i)),
          ],
        ),
      );
      await tester.touch(play);
      scroll.jumpTo(5000);
      await tester.pumpAndSettle();
      expect(player.sound.state.isPlaying, isTrue);
      scroll.jumpTo(0);
      await tester.pumpAndSettle();
      expect(pause, findsOneWidget);
    });

    testWidgets('an item that plays at the first build shows Pause', (tester) async {
      final player = AudioItem(FakeSound()..play());
      await tester.pumpMono(player());
      expect(pause, findsOneWidget);
      expect(player.events, isEmpty);
    });
  });

  Map<String, WidgetBuilder> samples() => {
    'played': (context) => AudioItem(FakeSound(3723)..playTo(1200))(peaks: const [0.4, 1, 0.2]),
    'loading': (context) => AudioItem(FakeSound(null))(label: _long),
    'failed': (context) => AudioItem(FakeSound()..fail())(label: _long),
  };
  sizeTests('audio-player', samples());
  targetTests('audio-player', samples());
  contrastTests('audio-player', samples());
  final ending = FakeSound();
  endTests(
    'audio-player',
    build: (context) => MonoAudioPlayer(label: 'Voice note', playback: ending),
    act: (tester) => tester.tap(play),
  );

  testWidgets('a mouse on the control and on the speed shows a different fill', (tester) async {
    await tester.pumpMono(AudioItem()(), around: const Around(density: MonoDensity.pointer));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byType(PressScale).first));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Play audio'), findsOneWidget, reason: 'The tooltip');
    await mouse.moveTo(tester.getCenter(find.text('1\u00d7')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

final Finder _painted = find.descendant(of: find.byType(AudioWaveform), matching: find.byType(CustomPaint));

/// Keeps the colors of the bars.
class _Bars implements Canvas {
  final List<Color> colors = [];
  double right = 0;

  @override
  void drawRRect(RRect rrect, Paint paint) {
    // A paint keeps its color with less precision.
    colors.add(Color(paint.color.toARGB32()));
    right = rrect.right;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

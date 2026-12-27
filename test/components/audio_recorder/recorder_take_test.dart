// The steps of a recording: a library that answers late or not at all, and a user who does not wait for it.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/feedback/feedback_output.dart';

import '../../base/announcements.dart';
import '../../base/fake_microphone.dart';
import '../../base/fake_playback.dart';
import '../../common/mono_tester.dart';
import 'recorder_tester.dart';

const _toggle = MonoAudioRecorderForm.toggle;

/// The microphone goes off in the same moment in which the start of the library ends.
class _Early extends FakeMicrophone {
  @override
  Future<void> start() async {
    await super.start();
    isOn = false;
    tellStopped();
  }
}

/// The library never tells the end of a cancel.
class _NoAnswer extends FakeMicrophone {
  @override
  Future<void> cancel() async {
    await super.cancel();
    await Completer<void>().future;
  }
}

void main() {
  late RecorderApp app;

  setUp(() {
    app = RecorderApp();
    useTestClock();
  });

  group('audio-recorder/permission:', () {
    testWidgets('the finger leaves at the question: the text waits for the answer, and then it tells to hold again', (
      tester,
    ) async {
      final answer = app.device.answer = Completer();
      await tester.pumpMono(app());
      final messages = listen(tester);
      await (await tester.hold()).up();
      await tester.next();
      await tester.pump(const Duration(seconds: 10));
      expect(find.text(hintText), findsOneWidget, reason: 'The hint stays below the question');
      answer.complete();
      await tester.next();
      expect(app.device.isOn, isFalse);
      expect(find.text(againText), findsOneWidget);
      expect(messages, [hintText, againText]);
      await tester.pump(tester.monoAt(microphone).duration.toast);
      await tester.pump();
      expect(find.text(againText), findsNothing);
    });

    testWidgets('a second press ends the wait', (tester) async {
      final answer = app.device.answer = Completer();
      await tester.pumpMono(app(form: _toggle));
      await tester.start();
      await tester.pump(second);
      expect(find.byType(Spinner), findsOneWidget);
      await tester.start();
      expect(find.byType(Spinner), findsNothing);
      answer.complete();
      await tester.next();
      expect(app.device.calls, ['start', 'cancel']);
      expect(dot, findsNothing);
      expect(app.events, isEmpty);
    });

    testWidgets('a finger ends the wait of a key', (tester) async {
      final answer = app.device.answer = Completer();
      await tester.pumpMono(app());
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(second);
      final finger = await tester.hold();
      answer.complete();
      await tester.next();
      expect(dot, findsNothing);
      await finger.up();
      await tester.next();
      expect(app.device.calls, ['start', 'cancel']);
      expect(app.events, isEmpty);
    });
  });

  group('audio-recorder/hold:', () {
    testWidgets('after the release, the row is at rest while the library makes the recording', (tester) async {
      final end = app.device.end = Completer();
      final moments = await tester.pumpMono(app());
      final finger = await tester.hold();
      await tester.pump(second);
      await finger.up();
      await tester.next();
      expect(app.device.isOn, isFalse);
      expect(dot, findsNothing);
      expect(slideText, findsNothing);
      expect(app.events, ['start'], reason: 'The recording is not there');
      expect(moments, hasLength(1));
      end.complete();
      await tester.next();
      expect(app.events, ['start', 'send sound 1']);
      expect(app.lengths, [second]);
      expect(moments.last, moment(MonoMoment.send, 'audio-recorder'));
    });

    testWidgets('a hold directly after a release records', (tester) async {
      final end = app.device.end = Completer();
      await tester.pumpMono(app());
      final first = await tester.hold();
      await tester.pump(second);
      await first.up();
      await tester.next();
      final next = await tester.hold();
      await tester.pump(const Duration(milliseconds: 300));
      expect(app.device.calls, ['start', 'stop'], reason: 'The library does one thing at a time');
      expect(dot, findsNothing, reason: 'The microphone is not on');
      end.complete();
      app.device.end = null;
      await tester.next();
      expect(dot, findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await next.up();
      await tester.next();
      expect(app.events, ['start', 'send sound 1', 'start', 'send sound 2']);
      expect(app.lengths, [second, const Duration(seconds: 3)]);
    });

    testWidgets('a recording that the user sent goes out when the page closes', (tester) async {
      final end = app.device.end = Completer();
      final moments = await tester.pumpMono(app());
      final finger = await tester.hold();
      await tester.pump(second);
      await finger.up();
      await tester.next();
      await tester.pumpMono(const SizedBox());
      end.complete();
      await tester.next();
      expect(app.events, ['start', 'send sound 1']);
      expect(app.device.calls, ['start', 'stop']);
      expect(moments, hasLength(1), reason: 'There is no page for a moment');
      expect(FeedbackQuiet.instance.stopsSounds, isFalse);
    });

    testWidgets('a recording that the user sent goes out when the app gives a new device', (tester) async {
      final end = app.device.end = Completer();
      await tester.pumpMono(app());
      final finger = await tester.hold();
      await tester.pump(second);
      await finger.up();
      await tester.pumpMono(app(device: FakeMicrophone()));
      end.complete();
      await tester.next();
      expect(app.events, ['start', 'send sound 1']);
    });
  });

  group('audio-recorder/short:', () {
    testWidgets('a double press starts one recording', (tester) async {
      final answer = app.device.answer = Completer();
      await tester.pumpMono(app(form: _toggle));
      await tester.start();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.start();
      answer.complete();
      await tester.next();
      expect(app.device.calls, ['start']);
      expect(app.events, ['start']);
      expect(app.device.isOn, isTrue);
    });

    for (final (name, control) in [('Stop and send', sendButton), ('Cancel', cancelButton)]) {
      testWidgets('a double press on $name starts no recording', (tester) async {
        await tester.pumpMono(app(form: _toggle));
        await tester.start();
        await tester.pump(second);
        await tester.choose(control);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.start();
        expect(app.device.isOn, isFalse);
        expect(app.events, hasLength(2));
        await tester.pump(doublePress);
        await tester.start();
        expect(app.device.isOn, isTrue);
      });
    }
  });

  group('audio-recorder/limit:', () {
    testWidgets('a recorder at a new place in the tree hears its microphone', (tester) async {
      await tester.pumpMono(app(key: const ValueKey(1), form: _toggle));
      await tester.pumpMono(app(key: const ValueKey(2), form: _toggle));
      await tester.start();
      await tester.pump(second);
      app.device.tellStopped();
      await tester.next();
      expect(find.text(stoppedText), findsOneWidget);
    });

    testWidgets('after a page with the same microphone, the recorder hears it', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpMono(app(form: _toggle), navigatorKey: navigator);
      unawaited(navigator.currentState!.push(routeOf(Center(child: app(form: _toggle)))));
      await tester.pumpAndSettle();
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      await tester.start();
      app.device.tellFailed();
      await tester.next();
      expect(app.events, ['start', 'error failed']);
    });

    testWidgets('the microphone goes off in the moment in which the start ends', (tester) async {
      await tester.pumpMono(app(form: _toggle, device: _Early()));
      await tester.start();
      await tester.pump(second);
      expect(dot, findsNothing);
      expect(find.text(stoppedText), findsOneWidget);
      expect(find.text('0:00'), findsOneWidget);
      expect(app.events, ['start']);
    });

    testWidgets('the app gives a maximum length during the recording', (tester) async {
      Widget row(Duration max) => app(form: _toggle, maxDuration: max);
      await tester.pumpMono(app(form: _toggle));
      await tester.start();
      await tester.pump(second);
      await tester.pumpMono(row(const Duration(seconds: 3)), settle: false);
      await tester.pump(second);
      expect(app.device.isOn, isTrue);
      await tester.pump(second);
      await tester.next();
      expect(app.device.isOn, isFalse);
      await tester.choose(sendButton);
      expect(app.lengths, [const Duration(seconds: 3)]);
    });

    testWidgets('a new maximum length that is over stops the recording at once', (tester) async {
      await tester.pumpMono(app(form: _toggle, maxDuration: const Duration(minutes: 1)));
      await tester.start();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpMono(app(form: _toggle, maxDuration: second), settle: false);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.next();
      expect(app.device.isOn, isFalse);
      expect(find.text(stoppedText), findsOneWidget);
    });

    testWidgets('the user decides about a recording that stopped before the library made it', (tester) async {
      for (final sends in [true, false]) {
        app = RecorderApp();
        final end = app.device.end = Completer();
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(app(form: _toggle, maxDuration: second));
        await tester.start();
        await tester.pump(second);
        await tester.next();
        expect(app.device.calls, ['start', 'stop']);
        await tester.choose(sends ? sendButton : cancelButton);
        expect(microphone, findsOneWidget, reason: 'The row is at rest');
        end.complete();
        await tester.next();
        expect(app.events, ['start', sends ? 'send sound 1' : 'cancel']);
        expect(app.device.calls, ['start', 'stop', if (!sends) 'cancel']);
      }
    });
  });

  group('audio-recorder/error:', () {
    testWidgets('the finger leaves at the question, and the user refuses the microphone', (tester) async {
      final answer = app.device.answer = Completer();
      app.device.problem = const MonoAudioRecorderException(MonoAudioRecorderProblem.denied);
      await tester.pumpMono(app());
      await (await tester.hold()).up();
      await tester.pump(const Duration(seconds: 10));
      answer.complete();
      await tester.next();
      expect(find.text(deniedText), findsOneWidget);
      expect(app.events, ['error denied']);
    });

    testWidgets('after a start that failed, the library removes what is there', (tester) async {
      for (final (problem, calls) in [
        (StateError('No space'), ['start', 'cancel']),
        // The library did not start. A cancel can remove the file of the recording before this one.
        (const MonoAudioRecorderException(MonoAudioRecorderProblem.denied), ['start']),
      ]) {
        app = RecorderApp();
        app.device.problem = problem;
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(app(form: _toggle));
        await tester.start();
        expect(app.events, [startsWith('error')]);
        expect(app.device.calls, calls);
      }
    });

    testWidgets('after a start that never answers, a new device starts', (tester) async {
      app.device.answer = Completer();
      await tester.pumpMono(app());
      await (await tester.hold()).up();
      await tester.next();
      final next = FakeMicrophone();
      await tester.pumpMono(app(device: next), settle: false);
      expect(find.text(hintText), findsOneWidget);
      await tester.pump(tester.monoAt(microphone).duration.toast);
      await tester.pump();
      expect(find.text(hintText), findsNothing, reason: 'No answer comes for it');
      final finger = await tester.hold();
      expect(next.calls, ['start']);
      await finger.up();
    });

    testWidgets('a stop that never answers is a problem after 30 s, and the next recording starts', (tester) async {
      app.device.end = Completer();
      await tester.pumpMono(app());
      final finger = await tester.hold();
      await tester.pump(second);
      await finger.up();
      await tester.next();
      await tester.pump(const Duration(seconds: 30));
      await tester.next();
      expect(find.text(failedText), findsOneWidget);
      expect(app.events, ['start', 'error failed']);
      expect(app.device.calls, ['start', 'stop', 'cancel']);
      final next = await tester.hold();
      expect(app.device.isOn, isTrue);
      await next.up();
    });

    testWidgets('a cancel that never answers stops the next recording for 30 s and not longer', (tester) async {
      final device = _NoAnswer();
      await tester.pumpMono(app(form: _toggle, device: device));
      await tester.start();
      await tester.choose(cancelButton);
      await tester.pump(second);
      await tester.start();
      expect(device.calls, ['start', 'cancel']);
      await tester.pump(const Duration(seconds: 30));
      await tester.next();
      expect(device.calls, ['start', 'cancel', 'start']);
      expect(dot, findsOneWidget);
      await tester.choose(cancelButton);
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('the library loses a recording during the next one: its text shows after it', (tester) async {
      final end = app.device.end = Completer();
      app.device.lost = StateError('No file');
      await tester.pumpMono(app());
      final first = await tester.hold();
      await tester.pump(second);
      await first.up();
      await tester.next();
      final next = await tester.hold();
      end.complete();
      await tester.next();
      expect(app.events, ['start', 'error failed', 'start']);
      expect(find.text(failedText), findsNothing);
      app.device
        ..end = null
        ..lost = null;
      await tester.pump(second);
      await next.up();
      await tester.next();
      expect(app.events, ['start', 'error failed', 'start', 'send sound 1']);
      expect(find.text(failedText), findsOneWidget);
    });

    testWidgets('the library loses the recording of a page that closed', (tester) async {
      final end = app.device.end = Completer();
      app.device.lost = StateError('No file');
      final moments = await tester.pumpMono(app());
      final finger = await tester.hold();
      await tester.pump(second);
      await finger.up();
      await tester.pumpMono(const SizedBox());
      end.complete();
      await tester.next();
      expect(app.events, ['start', 'error failed']);
      expect(moments, hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a late message of the library does not remove a recording that is there', (tester) async {
      await tester.pumpMono(app(form: _toggle, maxDuration: second));
      await tester.start();
      await tester.pump(second);
      await tester.next();
      app.device.tellFailed();
      await tester.next();
      expect(find.text(stoppedText), findsOneWidget);
      await tester.choose(sendButton);
      expect(app.events, ['start', 'send sound 1']);
    });

    testWidgets('the library tells a problem during the wait', (tester) async {
      final answer = app.device.answer = Completer();
      await tester.pumpMono(app(form: _toggle));
      await tester.start();
      app.device.tellFailed();
      await tester.next();
      expect(app.events, ['error failed']);
      answer.complete();
      await tester.next();
      expect(app.device.calls, ['start', 'cancel']);
      expect(app.events, ['error failed']);
    });
  });

  testWidgets('audio-recorder/playback: an item that starts during the wait stops when the recording starts', (
    tester,
  ) async {
    final sound = FakeSound();
    addTearDown(sound.dispose);
    final answer = app.device.answer = Completer();
    await tester.pumpMono(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MonoAudioPlayer(label: 'Voice note', playback: sound),
          app(form: _toggle),
        ],
      ),
    );
    await tester.start();
    await tester.choose(find.bySemanticsLabel('Play audio'));
    expect(sound.state.isPlaying, isTrue);
    answer.complete();
    await tester.next();
    expect(app.device.isOn, isTrue);
    expect(sound.state.isPlaying, isFalse);
  });

  group('audio-recorder/microphone-off: two recorders with one microphone:', () {
    Widget page() => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        app(key: const ValueKey(1), form: _toggle),
        app(key: const ValueKey(2), form: _toggle),
      ],
    );

    testWidgets('the first one stops and waits for its user when the second one starts', (tester) async {
      await tester.pumpMono(page());
      await tester.click(microphone.first);
      await tester.next();
      await tester.pump(second);
      // The first row has the two controls in place of its microphone.
      await tester.start();
      expect(app.device.calls, ['start', 'stop', 'start']);
      expect(find.text(stoppedText), findsOneWidget);
      expect(dot, findsOneWidget);
      await tester.pump(second);
      await tester.choose(sendButton.first);
      await tester.choose(sendButton);
      expect(app.events, ['start', 'start', 'send sound 1', 'send sound 2']);
      expect(app.lengths, [second, second]);
    });

    testWidgets('the first one stops at its start while the second one waits', (tester) async {
      final device = _Early()..answer = Completer();
      await tester.pumpMono(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            app(key: const ValueKey(1), form: _toggle, device: device),
            app(key: const ValueKey(2), form: _toggle, device: device),
          ],
        ),
      );
      for (final place in [microphone.first, microphone.last]) {
        await tester.click(place);
        await tester.next();
      }
      device.answer!.complete();
      await tester.next();
      expect(device.calls, ['start', 'stop', 'start', 'stop'], reason: 'Each recording ends before the next start');
      expect(find.text(stoppedText), findsNWidgets(2));
    });

    testWidgets('only the one that records gets the messages of the library', (tester) async {
      await tester.pumpMono(page());
      await tester.click(microphone.first);
      await tester.next();
      await tester.start();
      app.device.tellFailed();
      await tester.next();
      expect(app.events, ['start', 'start', 'error failed']);
      expect(find.text(stoppedText), findsOneWidget, reason: 'The first recording is not lost');
      expect(find.text(failedText), findsOneWidget);
    });
  });

  testWidgets('audio-recorder: after onStart, the app gets one answer also when the recorder goes away', (
    tester,
  ) async {
    await tester.pumpMono(app(form: _toggle));
    await tester.start();
    await tester.pumpMono(const SizedBox());
    await tester.next();
    expect(app.events, ['start', 'cancel']);
  });

  testWidgets('audio-recorder: an error in a function of the app does not stop the recorder', (tester) async {
    var fails = true;
    await tester.pumpMono(app(form: _toggle, onStart: () => fails ? throw StateError('An error of the app') : null));
    await tester.start();
    expect(tester.takeException(), isStateError);
    fails = false;
    await tester.pump(second);
    await tester.choose(sendButton);
    await tester.pump(doublePress);
    await tester.start();
    expect(app.events, ['start', 'send sound 1', 'start']);
    expect(app.device.isOn, isTrue);
  });

  testWidgets('audio-recorder: many recordings leave nothing', (tester) async {
    await tester.pumpMono(app());
    for (var i = 0; i < 20; i++) {
      final finger = await tester.hold();
      await tester.pump(second);
      await finger.up();
      await tester.next();
    }
    expect(app.events, hasLength(40));
    expect(FeedbackQuiet.instance.stopsSounds, isFalse);
  });
}

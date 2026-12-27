import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/feedback/feedback_output.dart';
import 'package:monorithm_ui/src/feedback/moments.dart';
import 'package:monorithm_ui/src/feedback/sound_output.dart';

/// A player that writes down what it gets.
class _Player implements MonoSoundPlayer {
  final List<String> loaded = [];
  final List<String> log = [];

  /// The files that do not load.
  Set<String> bad = {};

  @override
  Future<void> load(String name, Uint8List file) async {
    if (bad.contains(name)) throw StateError('The file does not load.');
    loaded.add(name);
  }

  @override
  MonoPlayingSound play(String name, {bool loops = false}) {
    log.add(loops ? '$name loops' : name);
    return _Playing(name, log);
  }
}

class _Playing implements MonoPlayingSound {
  _Playing(this.name, this.log);

  final String name;
  final List<String> log;

  @override
  void stop(Duration fade) => log.add('$name stops in ${fade.inMilliseconds}');
}

const _iOS = TargetPlatformVariant({TargetPlatform.iOS});
const _android = TargetPlatformVariant({TargetPlatform.android});

void main() {
  late BuildContext context;
  late List<String> haptics;
  late _Player player;

  setUp(() {
    player = _Player();
    haptics = [];
    makeSoundFile = (sound) async => Uint8List(4);
    resetSoundSession();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add('${call.arguments ?? 'vibrate'}'.replaceFirst('HapticFeedbackType.', ''));
        }
        return null;
      },
    );
  });
  tearDown(() {
    resetFeedbackClock();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    );
  });

  Future<void> show(
    WidgetTester tester, {
    bool haptics = true,
    MonoSoundLevel sound = MonoSoundLevel.all,
    bool isRecording = false,
    bool hasPlayer = true,
    Widget Function(Widget child)? around,
  }) async {
    feedbackClock = () => tester.binding.clock.now().difference(DateTime(2020));
    final page = Builder(
      builder: (inner) {
        context = inner;
        return const SizedBox();
      },
    );
    await tester.pumpWidget(
      MonoFeedbackOutput(
        haptics: haptics,
        sound: sound,
        soundPlayer: hasPlayer ? player : null,
        isRecording: isRecording,
        child: around?.call(page) ?? page,
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  void emit(MonoMoment moment, [String? variant]) => MonoFeedback.emit(context, moment, variant: variant);

  void lifecycle(WidgetTester tester, List<AppLifecycleState> states) =>
      states.forEach(tester.binding.handleAppLifecycleStateChanged);

  group('the haptics', () {
    const all = [
      (MonoMoment.select, null),
      (MonoMoment.toggle, 'on'),
      (MonoMoment.toggle, 'off'),
      (MonoMoment.dragStart, null),
      (MonoMoment.threshold, 'on'),
      (MonoMoment.threshold, 'off'),
      (MonoMoment.success, null),
      (MonoMoment.warning, null),
      (MonoMoment.error, null),
    ];
    Future<void> emitAll(WidgetTester tester) async {
      for (final (moment, variant) in all) {
        emit(moment, variant);
        await tester.pump(const Duration(seconds: 1));
      }
    }

    testWidgets('on iOS, each pattern has its generator', variant: _iOS, (tester) async {
      await show(tester);
      await emitAll(tester);
      expect(haptics, [
        'selectionClick',
        'lightImpact',
        'lightImpact',
        'mediumImpact',
        'mediumImpact',
        'lightImpact',
        'successNotification',
        'warningNotification',
        'errorNotification',
      ]);
    });

    testWidgets('on Android, each pattern has its constant, and a warning has none', variant: _android, (tester) async {
      await show(tester);
      await emitAll(tester);
      expect(haptics, [
        'heavyImpact',
        'heavyImpact',
        'selectionClick',
        'vibrate',
        'heavyImpact',
        'selectionClick',
        'successNotification',
        'errorNotification',
      ]);
    });

    testWidgets(
      'a desktop has none',
      variant: const TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.windows, TargetPlatform.linux}),
      (tester) async {
        await show(tester);
        await emitAll(tester);
        expect(haptics, isEmpty);
      },
    );

    testWidgets('the moments with no haptic start none', variant: _iOS, (tester) async {
      await show(tester);
      for (final moment in [
        MonoMoment.press,
        MonoMoment.snap,
        MonoMoment.open,
        MonoMoment.close,
        MonoMoment.notify,
        MonoMoment.send,
        MonoMoment.launch,
      ]) {
        emit(moment);
        await tester.pump(const Duration(seconds: 1));
      }
      expect(haptics, isEmpty);
    });

    testWidgets('the same pattern has a minimum time, and it does not come later', variant: _iOS, (tester) async {
      await show(tester);
      for (var ticks = 0; ticks < 20; ticks++) {
        emit(MonoMoment.select);
        await tester.pump(const Duration(milliseconds: 16));
      }
      // 320 ms with one haptic each 112 ms, because a tick waits for 100 ms.
      expect(haptics, hasLength(3));
      await tester.pump(const Duration(seconds: 1));
      expect(haptics, hasLength(3));
    });

    testWidgets('in 50 ms after a haptic, only a more important one starts', variant: _iOS, (tester) async {
      await show(tester);
      emit(MonoMoment.toggle, 'on');
      emit(MonoMoment.select);
      emit(MonoMoment.toggle, 'off');
      emit(MonoMoment.error);
      expect(haptics, ['lightImpact', 'errorNotification']);
    });

    testWidgets('the ring has one at each accent for 30 s, or until its end', variant: _iOS, (tester) async {
      await show(tester);
      emit(MonoMoment.ring);
      await tester.pump(const Duration(milliseconds: 99));
      expect(haptics, isEmpty);
      final times = <int>[];
      for (var ms = 100; ms < 6100; ms += 50) {
        final before = haptics.length;
        await tester.pump(Duration(milliseconds: ms == 100 ? 1 : 50));
        if (haptics.length > before) times.add(ms);
      }
      expect(times, [100, 500, 3100, 3500]);
      // The ring keeps its priority.
      emit(MonoMoment.error);
      expect(haptics.toSet(), {'heavyImpact'});
      for (var steps = 0; steps < 400; steps++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(haptics, hasLength(20));
      emit(MonoMoment.error);
      expect(haptics.last, 'errorNotification');

      emit(MonoMoment.ring);
      await tester.pump(const Duration(milliseconds: 150));
      expect(haptics, hasLength(22));
      emit(MonoMoment.ring, 'off');
      await tester.pump(const Duration(seconds: 10));
      expect(haptics, hasLength(22));
    });

    testWidgets('on Android, the ring has none', variant: _android, (tester) async {
      await show(tester);
      emit(MonoMoment.ring);
      await tester.pump(const Duration(seconds: 7));
      expect(haptics, isEmpty);
      emit(MonoMoment.ring, 'off');
    });

    testWidgets('no haptic with the option of the user, in a recording, or behind a different app', variant: _iOS, (
      tester,
    ) async {
      await show(tester, haptics: false);
      emit(MonoMoment.error);
      await show(tester, isRecording: true);
      emit(MonoMoment.error);
      await show(tester);
      FeedbackQuiet.instance.hold(player, haptics: true);
      emit(MonoMoment.error);
      FeedbackQuiet.instance.release(player);
      lifecycle(tester, [AppLifecycleState.inactive]);
      emit(MonoMoment.error);
      expect(haptics, isEmpty);
      lifecycle(tester, [AppLifecycleState.resumed]);
      emit(MonoMoment.error);
      expect(haptics, ['errorNotification']);
    });

    testWidgets('a device with no motor gives no error', variant: _iOS, (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => throw PlatformException(code: 'none'),
      );
      await show(tester);
      emit(MonoMoment.error);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('the sounds', () {
    testWidgets('each level has its sounds, and the answers to the user are ready first', (tester) async {
      await show(tester, sound: MonoSoundLevel.off);
      expect(player.loaded, isEmpty);
      await show(tester, sound: MonoSoundLevel.alerts);
      expect(player.loaded, ['signature', 'success', 'error', 'ring', 'send', 'warning', 'notify']);
      await show(tester);
      expect(player.loaded.skip(7), ['select', 'toggle']);
      for (final (level, sounds) in [
        (MonoSoundLevel.off, <String>[]),
        (MonoSoundLevel.alerts, ['send']),
        (MonoSoundLevel.all, ['toggle', 'send']),
      ]) {
        await show(tester, sound: level);
        player.log.clear();
        emit(MonoMoment.toggle, 'on');
        await tester.pump(const Duration(seconds: 1));
        emit(MonoMoment.send);
        await tester.pump(const Duration(seconds: 1));
        expect(player.log.where((line) => !line.contains('stops')), sounds, reason: level.name);
      }
    });

    testWidgets('a sound that is not ready does not play later', (tester) async {
      final wait = Completer<Uint8List>();
      makeSoundFile = (sound) => wait.future;
      await show(tester);
      emit(MonoMoment.success);
      wait.complete(Uint8List(4));
      await tester.pump(const Duration(seconds: 1));
      expect(player.log, isEmpty);
      emit(MonoMoment.success);
      expect(player.log, ['success']);
    });

    testWidgets('a more important sound stops one that is less important, and not the opposite', (tester) async {
      await show(tester);
      emit(MonoMoment.success);
      await tester.pump(const Duration(milliseconds: 100));
      emit(MonoMoment.notify);
      expect(player.log, ['success']);
      emit(MonoMoment.error);
      expect(player.log, ['success', 'success stops in 40', 'error']);
      // After the last note, a sound does not keep its priority.
      await tester.pump(const Duration(milliseconds: 401));
      emit(MonoMoment.notify);
      expect(player.log.last, 'notify');
    });

    testWidgets('the same sound has a minimum time', (tester) async {
      await show(tester);
      for (var times = 0; times < 5; times++) {
        emit(MonoMoment.notify);
        await tester.pump(const Duration(milliseconds: 700));
      }
      expect(player.log.where((line) => line == 'notify'), hasLength(2));
    });

    testWidgets('the sound of the start plays one time in a session', (tester) async {
      await show(tester);
      emit(MonoMoment.launch);
      await tester.pump(const Duration(seconds: 5));
      emit(MonoMoment.launch);
      expect(player.log, ['signature']);
    });

    testWidgets('the ring loops after its lead for 30 s, or until its end', (tester) async {
      await show(tester);
      emit(MonoMoment.ring);
      await tester.pump(const Duration(milliseconds: 99));
      expect(player.log, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      expect(player.log, ['ring loops']);
      emit(MonoMoment.error);
      emit(MonoMoment.ring);
      expect(player.log, ['ring loops']);
      await tester.pump(const Duration(seconds: 30));
      expect(player.log, ['ring loops', 'ring stops in 40']);
      emit(MonoMoment.ring);
      await tester.pump(const Duration(milliseconds: 200));
      emit(MonoMoment.ring, 'off');
      expect(player.log.skip(2), ['ring loops', 'ring stops in 40']);
      emit(MonoMoment.ring);
      emit(MonoMoment.ring, 'off');
      await tester.pump(const Duration(seconds: 1));
      expect(player.log, hasLength(4));
    });

    testWidgets('a recording, a video with sound, and a lower level stop the sound', (tester) async {
      await show(tester);
      emit(MonoMoment.success);
      await show(tester, isRecording: true);
      expect(player.log, ['success', 'success stops in 40']);
      emit(MonoMoment.success);
      await show(tester);
      FeedbackQuiet.instance.hold(player);
      emit(MonoMoment.success);
      FeedbackQuiet.instance.release(player);
      expect(player.log, hasLength(2));
      emit(MonoMoment.toggle, 'on');
      expect(player.log.last, 'toggle');
      await show(tester, sound: MonoSoundLevel.alerts);
      expect(player.log.last, 'toggle stops in 40');
    });

    testWidgets(
      'behind a different app, a phone has no sound, and a desktop has one',
      variant: const TargetPlatformVariant({TargetPlatform.iOS, TargetPlatform.macOS}),
      (tester) async {
        await show(tester);
        lifecycle(tester, [AppLifecycleState.inactive, AppLifecycleState.hidden]);
        emit(MonoMoment.notify);
        expect(player.log, defaultTargetPlatform == TargetPlatform.iOS ? isEmpty : ['notify']);
        lifecycle(tester, [AppLifecycleState.inactive, AppLifecycleState.resumed]);
      },
    );

    testWidgets('a sound that does not load does not stop the others', (tester) async {
      player.bad = {'success'};
      await show(tester);
      expect(tester.takeException(), isStateError);
      expect(player.loaded, hasLength(8));
      emit(MonoMoment.success);
      expect(player.log, isEmpty);
    });

    testWidgets('with no player, no file is made', (tester) async {
      var files = 0;
      makeSoundFile = (sound) async {
        files++;
        return Uint8List(4);
      };
      await show(tester, hasPlayer: false);
      emit(MonoMoment.success);
      expect(files, 0);
    });

    testWidgets('a different player gets the sounds again, and the end of the widget stops the sound', (tester) async {
      await show(tester);
      final old = player;
      player = _Player();
      await show(tester);
      expect(player.loaded, hasLength(9));
      emit(MonoMoment.error);
      expect(old.log, isEmpty);
      await tester.pumpWidget(const SizedBox());
      expect(player.log, ['error', 'error stops in 40']);
    });
  });

  testWidgets('of two widgets, only the inner one starts the haptic and the sound', variant: _iOS, (tester) async {
    final inner = _Player();
    await show(
      tester,
      around: (child) => MonoFeedbackOutput(sound: MonoSoundLevel.all, soundPlayer: inner, child: child),
    );
    emit(MonoMoment.error);
    expect(haptics, ['errorNotification']);
    expect(inner.log, ['error']);
    expect(player.log, isEmpty);
  });

  testWidgets('a silent part starts no haptic and no sound', variant: _iOS, (tester) async {
    await show(tester, around: (child) => MonoFeedback(silent: true, child: child));
    emit(MonoMoment.error);
    expect(haptics, isEmpty);
    expect(player.log, isEmpty);
  });
}

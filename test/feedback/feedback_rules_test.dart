import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/feedback/feedback_output.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/feedback/sound_output.dart';
import 'package:monorithm_ui/src/feedback/synth.dart';

class _Player implements MonoSoundPlayer {
  _Player({this.isStuck = false, this.stuck});

  /// True: no load has an end.
  final bool isStuck;

  /// The load of this sound has no end.
  final String? stuck;
  final List<String> loaded = [];
  final List<String> log = [];

  @override
  Future<void> load(String name, Uint8List file) {
    if (isStuck || name == stuck) return Completer<void>().future;
    loaded.add(name);
    return Future.value();
  }

  @override
  MonoPlayingSound play(String name, {bool loops = false}) {
    log.add(name);
    return const _Playing();
  }
}

class _Playing implements MonoPlayingSound {
  const _Playing();

  @override
  void stop(Duration fade) {}
}

const _iOS = TargetPlatformVariant({TargetPlatform.iOS});

void main() {
  final original = makeSoundFile;
  late BuildContext page;
  late List<Object?> haptics;
  late int files;

  setUp(() {
    haptics = [];
    files = 0;
    makeSoundFile = (sound) async {
      files++;
      return Uint8List(4);
    };
    resetSoundSession();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
        return null;
      },
    );
  });

  tearDown(() {
    hasOneThread = false;
    makeSoundFile = original;
    resetFeedbackClock();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    );
  });

  void useTestClock(WidgetTester tester) => feedbackClock = () => tester.binding.clock.now().difference(DateTime(2020));

  final home = Builder(
    builder: (context) {
      page = context;
      return const SizedBox.expand();
    },
  );

  testWidgets('the sound of the start plays when the app emits launch at its first frame', (tester) async {
    useTestClock(tester);
    // On a fast computer, the file of this sound needs approximately 0.25 s.
    makeSoundFile = (sound) => Future.delayed(const Duration(milliseconds: 250), () => Uint8List(4));
    final player = _Player();
    await tester.pumpWidget(MonoApp(soundPlayer: player, home: home));
    MonoFeedback.emit(page, MonoMoment.launch);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 5));
    MonoFeedback.emit(page, MonoMoment.launch);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    expect(player.log, ['signature']);
  });

  testWidgets('a new build of the app with an equal player does not make the sounds again', (tester) async {
    for (var builds = 0; builds < 3; builds++) {
      // As in the build method of an app: `MonoApp(soundPlayer: MyPlayer(), ...)`.
      await tester.pumpWidget(MonoApp(soundPlayer: _Player(), home: home));
      await tester.pump(const Duration(seconds: 1));
    }
    expect(files, 7);
  });

  for (final (seconds, errors) in [(5, 0), (30, 3)]) {
    testWidgets('a player that never answers for $seconds s does not stop the sounds of the player after it', (
      tester,
    ) async {
      useTestClock(tester);
      await tester.pumpWidget(MonoApp(soundPlayer: _Player(isStuck: true), home: home));
      var heard = 0;
      for (var second = 0; second < seconds; second++) {
        await tester.pump(const Duration(seconds: 1));
        // Each sound has 10 s for its load. The app gets the error of a sound that is too late.
        if (tester.takeException() case final error?) {
          expect(error, isA<TimeoutException>());
          heard++;
        }
      }
      expect(heard, errors);
      final player = _Player();
      await tester.pumpWidget(MonoApp(soundPlayer: player, home: home));
      await tester.pump(const Duration(seconds: 1));
      MonoFeedback.emit(page, MonoMoment.success);
      expect(player.log, ['success']);
      // The first player gives no error after this.
      await tester.pump(const Duration(seconds: 30));
    });
  }

  testWidgets('an app in an app keeps the option of the user for no haptics', variant: _iOS, (tester) async {
    await tester.pumpWidget(MonoApp(haptics: false, home: MonoRoot(child: home)));
    MonoFeedback.emit(page, MonoMoment.success);
    await tester.pump(const Duration(seconds: 1));
    expect(haptics, isEmpty);
  });

  testWidgets('an app in an app starts no haptic while the outer one records', variant: _iOS, (tester) async {
    await tester.pumpWidget(MonoApp(isRecording: true, home: MonoRoot(child: home)));
    MonoFeedback.emit(page, MonoMoment.success);
    await tester.pump(const Duration(seconds: 1));
    expect(haptics, isEmpty);
  });

  testWidgets('a MonoFeedback around a part gets the close of the dialog that it saw open', (tester) async {
    final log = <MonoMoment>[];
    await tester.pumpWidget(
      MonoApp(
        home: MonoFeedback(onMoment: (event) => log.add(event.moment), child: home),
      ),
    );
    unawaited(
      showMonoDialog(
        context: page,
        title: 'Delete the photo?',
        description: 'It goes away.',
        confirmLabel: 'Delete',
        cancelLabel: 'Cancel',
      ),
    );
    await tester.pumpAndSettle();
    expect(log, [MonoMoment.open]);
    Navigator.of(page).pop();
    await tester.pumpAndSettle();
    expect(log, [MonoMoment.open, MonoMoment.close]);
  });

  testWidgets('an error in onMoment does not stop the action of a button', (tester) async {
    var presses = 0;
    await tester.pumpWidget(
      MonoApp(
        onMoment: (event) => throw StateError('The counter is closed.'),
        home: Center(
          child: MonoButton(onPressed: () => presses++, child: const Text('Save')),
        ),
      ),
    );
    await tester.tap(find.text('Save'));
    await tester.pump();
    tester.takeException();
    expect(presses, 1);
  });

  testWidgets('MonoFeedback.emit above the app tells the developer that nothing hears it', (tester) async {
    late BuildContext above;
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          above = context;
          return MonoApp(home: home);
        },
      ),
    );
    expect(() => MonoFeedback.emit(above, MonoMoment.ring), throwsAssertionError);
  });

  testWidgets('the haptic of a ring continues after a panel of the system', variant: _iOS, (tester) async {
    useTestClock(tester);
    final player = _Player();
    await tester.pumpWidget(MonoApp(soundPlayer: player, home: home));
    await tester.pump(const Duration(seconds: 1));
    MonoFeedback.emit(page, MonoMoment.ring);
    await tester.pump(const Duration(seconds: 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(seconds: 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    haptics.clear();
    for (var i = 0; i < 70; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final heard = haptics.length;
    MonoFeedback.emit(page, MonoMoment.ring, variant: 'off');
    await tester.pump(const Duration(seconds: 40));
    expect(player.log, ['ring']);
    expect(heard, greaterThan(0));
  });

  testWidgets('a second call in 6 s has the sound and the haptic', variant: _iOS, (tester) async {
    useTestClock(tester);
    final player = _Player();
    await tester.pumpWidget(MonoApp(soundPlayer: player, home: home));
    await tester.pump(const Duration(seconds: 1));
    MonoFeedback.emit(page, MonoMoment.ring);
    await tester.pump(const Duration(seconds: 2));
    MonoFeedback.emit(page, MonoMoment.ring, variant: 'off');
    haptics.clear();
    await tester.pump(const Duration(seconds: 1));
    MonoFeedback.emit(page, MonoMoment.ring);
    for (var i = 0; i < 70; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final felt = haptics.length;
    MonoFeedback.emit(page, MonoMoment.ring, variant: 'off');
    await tester.pump(const Duration(seconds: 40));
    expect(player.log, ['ring', 'ring']);
    expect(felt, greaterThan(0));
  });

  testWidgets('a sound that the player does not load stops no other sound, and the app gets the error', (tester) async {
    final player = _Player(stuck: 'signature');
    await tester.pumpWidget(MonoApp(soundPlayer: player, home: home));
    await tester.pump(const Duration(seconds: 1));
    expect(player.loaded, isEmpty);
    await tester.pump(const Duration(seconds: 10));
    expect(tester.takeException(), isA<TimeoutException>());
    expect(player.loaded, contains('success'));
  });

  testWidgets('the sound of the start does not play when its file comes too late', (tester) async {
    useTestClock(tester);
    makeSoundFile = (sound) => Future.delayed(const Duration(milliseconds: 1500), () => Uint8List(4));
    final player = _Player();
    await tester.pumpWidget(MonoApp(soundPlayer: player, home: home));
    MonoFeedback.emit(page, MonoMoment.launch);
    await tester.pump(const Duration(seconds: 2));
    expect(player.log, isEmpty);
    await tester.pump(const Duration(seconds: 20));
  });

  testWidgets('an app in an app has the player of the outer one, and the lower of the two sound levels', (
    tester,
  ) async {
    useTestClock(tester);
    final player = _Player();
    Future<void> show(MonoSoundLevel outer, MonoSoundLevel inner) => tester.pumpWidget(
      MonoApp(
        soundPlayer: player,
        sound: outer,
        home: MonoRoot(sound: inner, child: home),
      ),
    );
    await show(MonoSoundLevel.all, MonoSoundLevel.all);
    await tester.pump(const Duration(seconds: 1));
    MonoFeedback.emit(page, MonoMoment.success);
    expect(player.log, ['success']);
    for (final (outer, inner) in [(MonoSoundLevel.off, MonoSoundLevel.all), (MonoSoundLevel.all, MonoSoundLevel.off)]) {
      await show(outer, inner);
      await tester.pump(const Duration(seconds: 5));
      MonoFeedback.emit(page, MonoMoment.success);
      expect(player.log, ['success'], reason: '$outer around $inner');
    }
  });

  testWidgets('with one thread, the ring gets ready at the first call, and it starts with a cycle', (tester) async {
    useTestClock(tester);
    hasOneThread = true;
    final asked = <FeedbackSound>[];
    makeSoundFile = (sound) {
      asked.add(sound);
      return Future.delayed(const Duration(milliseconds: 700), () => Uint8List(4));
    };
    final player = _Player();
    await tester.pumpWidget(MonoApp(soundPlayer: player, home: home));
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(asked, isNot(contains(FeedbackSound.ring)));
    MonoFeedback.emit(page, MonoMoment.ring);
    await tester.pump(RingTimes.lead);
    await tester.pump(const Duration(milliseconds: 700));
    expect(asked, contains(FeedbackSound.ring));
    expect(player.log, isEmpty);
    await tester.pump(RingTimes.cycle - const Duration(milliseconds: 750));
    expect(player.log, isEmpty);
    await tester.pump(const Duration(milliseconds: 60));
    expect(player.log, ['ring']);
    MonoFeedback.emit(page, MonoMoment.ring, variant: 'off');
    await tester.pump(const Duration(seconds: 40));
  });

  testWidgets('a call that ends before its sound is ready plays nothing', (tester) async {
    useTestClock(tester);
    hasOneThread = true;
    makeSoundFile = (sound) => Future.delayed(const Duration(milliseconds: 100), () => Uint8List(4));
    final player = _Player();
    await tester.pumpWidget(MonoApp(soundPlayer: player, home: home));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    MonoFeedback.emit(page, MonoMoment.ring);
    await tester.pump(const Duration(milliseconds: 50));
    MonoFeedback.emit(page, MonoMoment.ring, variant: 'off');
    await tester.pump(const Duration(seconds: 40));
    expect(player.log, isEmpty);
  });

  test('the synthesis in parts gives the same file, and it waits between the parts', () async {
    var waits = 0;
    final file = await renderSoundFileInParts(FeedbackSound.success, budget: Duration.zero, pause: () async => waits++);
    expect(file, renderSoundFile(FeedbackSound.success));
    expect(waits, greaterThan(50));
  });

  testWidgets('onMoment can call setState, also when the app gives an error to a field', (tester) async {
    var count = 0;
    String? error;
    late StateSetter change;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => MonoApp(
          onMoment: (event) => setState(() => count++),
          home: StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return Center(
                child: MonoSwitch(label: 'Alerts', value: false, onChanged: (_) {}, error: error),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    change(() => error = 'Turn on the alerts.');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(count, 1);
  });

  group('outputOf', () {
    const phones = {TargetPlatform.iOS, TargetPlatform.android};
    const nothing = (haptic: null, sound: null);
    ({String? haptic, String? sound}) of(MonoMoment moment, [String? variant]) =>
        MonoFeedback.outputOf(page, moment, variant: variant);

    testWidgets('it tells what this device plays', variant: TargetPlatformVariant.all(), (tester) async {
      final player = _Player();
      await tester.pumpWidget(MonoApp(soundPlayer: player, sound: MonoSoundLevel.all, home: home));
      final isPhone = phones.contains(defaultTargetPlatform);
      expect(of(MonoMoment.success), (haptic: isPhone ? 'success' : null, sound: 'success'));
      expect(of(MonoMoment.toggle, 'on').haptic, isPhone ? 'toggleOn' : null);
      expect(of(MonoMoment.toggle, 'off').haptic, isPhone ? 'toggleOff' : null);
      expect(of(MonoMoment.success, 'off').haptic, isPhone ? 'success' : null, reason: 'This moment has no state');
      expect(of(MonoMoment.open), nothing);
    });

    testWidgets('its answer is what the moment really plays', variant: const TargetPlatformVariant(phones), (
      tester,
    ) async {
      useTestClock(tester);
      final player = _Player();
      await tester.pumpWidget(MonoApp(soundPlayer: player, sound: MonoSoundLevel.all, home: home));
      await tester.pump(const Duration(seconds: 1));
      for (final moment in MonoMoment.values) {
        haptics.clear();
        player.log.clear();
        final (:haptic, :sound) = of(moment);
        MonoFeedback.emit(page, moment);
        await tester.pump(const Duration(seconds: 1));
        expect(haptics.isNotEmpty, haptic != null, reason: moment.name);
        expect(player.log.firstOrNull, sound, reason: moment.name);
        MonoFeedback.emit(page, MonoMoment.ring, variant: 'off');
        await tester.pump(const Duration(seconds: 5));
      }
    });

    testWidgets('an option that stops the output gives no name', variant: _iOS, (tester) async {
      final player = _Player();
      Future<({String? haptic, String? sound})> success(Widget app) async {
        await tester.pumpWidget(KeyedSubtree(key: UniqueKey(), child: app));
        return of(MonoMoment.success);
      }

      expect(await success(MonoApp(home: home)), (haptic: 'success', sound: null), reason: 'No player');
      expect(await success(MonoApp(soundPlayer: player, haptics: false, home: home)), (haptic: null, sound: 'success'));
      expect(await success(MonoApp(soundPlayer: player, sound: MonoSoundLevel.off, home: home)), (
        haptic: 'success',
        sound: null,
      ));
      expect(await success(MonoApp(soundPlayer: player, isRecording: true, home: home)), nothing);
      expect(await success(MonoApp(haptics: false, home: MonoRoot(child: home))), nothing);
      expect(
        await success(
          MonoApp(
            soundPlayer: player,
            home: MonoFeedback(silent: true, child: home),
          ),
        ),
        nothing,
        reason: 'The moments do not come to the output',
      );
      expect(
        await success(
          MonoFeedback(
            silent: true,
            child: MonoApp(soundPlayer: player, home: home),
          ),
        ),
        (haptic: 'success', sound: 'success'),
        reason: 'The output is below this widget',
      );
      expect(await success(home), nothing);
      await tester.pumpWidget(MonoApp(soundPlayer: player, home: home));
      expect(of(MonoMoment.select).sound, isNull, reason: 'A sound of a control needs the level with all sounds');
    });

    testWidgets('the widget builds again after a change of an option', variant: _iOS, (tester) async {
      final app = Builder(
        builder: (context) =>
            Text('${MonoFeedback.outputOf(context, MonoMoment.success).haptic}', textDirection: TextDirection.ltr),
      );
      await tester.pumpWidget(MonoApp(home: app));
      expect(find.text('success'), findsOneWidget);
      await tester.pumpWidget(MonoApp(haptics: false, home: app));
      expect(find.text('null'), findsOneWidget);
    });
  });
}

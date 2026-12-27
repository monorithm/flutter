import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_gallery/main.dart';
import 'package:monorithm_gallery/media/gallery_sounds.dart';
import 'package:monorithm_gallery/pages/haptics_and_sound.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
// The synthesis of the sounds is not a part of these tests, and the clock of the haptics is the clock of the test.
// ignore: implementation_imports
import 'package:monorithm_ui/src/feedback/feedback_output.dart' show feedbackClock, resetFeedbackClock;
// ignore: implementation_imports
import 'package:monorithm_ui/src/feedback/sound_output.dart' show makeSoundFile, resetSoundSession;

class _Player implements MonoSoundPlayer {
  final List<String> log = [];

  @override
  Future<void> load(String name, Uint8List file) async {}

  @override
  MonoPlayingSound play(String name, {bool loops = false}) {
    log.add(name);
    return _Playing(() => log.add('$name stops'));
  }
}

class _Playing implements MonoPlayingSound {
  _Playing(this.onStop);

  final VoidCallback onStop;

  @override
  void stop(Duration fade) => onStop();
}

void main() {
  late _Player player;
  late List<Object?> haptics;

  setUp(() {
    player = _Player();
    haptics = [];
    var time = Duration.zero;
    // Each press is a long time after the one before it.
    feedbackClock = () => time += const Duration(seconds: 3);
    addTearDown(resetFeedbackClock);
    final make = makeSoundFile;
    makeSoundFile = (_) async => Uint8List(44);
    resetSoundSession();
    addTearDown(() => makeSoundFile = make);
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  });

  Future<void> start(WidgetTester tester, {bool hasPlayer = true}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 2400);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.defaultRouteNameTestValue = page.route;
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    await tester.pumpWidget(GalleryApp(soundPlayer: hasPlayer ? player : null));
    await tester.pumpAndSettle();
  }

  Finder row(MonoMoment moment) => find.byKey(ValueKey(moment));
  Finder textIn(MonoMoment moment, String text) =>
      find.descendant(of: row(moment), matching: find.textContaining(text));

  Future<void> press(WidgetTester tester, MonoMoment moment) async {
    await tester.tap(row(moment));
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('each moment of the design has a row with a sentence', (tester) async {
    await start(tester);
    for (final moment in MonoMoment.values) {
      expect(row(moment), findsOneWidget);
      expect(momentUses[moment], isNotNull, reason: 'Write one sentence for ${moment.name}');
    }
  });

  testWidgets('a press plays the haptic and the sound of the moment', (tester) async {
    await start(tester);
    await press(tester, MonoMoment.success);
    expect(haptics, ['HapticFeedbackType.successNotification']);
    expect(player.log, ['success']);
    haptics.clear();
    // The haptic for on and the one for off are different.
    await press(tester, MonoMoment.threshold);
    expect(textIn(MonoMoment.threshold, 'On'), findsOneWidget);
    await press(tester, MonoMoment.threshold);
    expect(textIn(MonoMoment.threshold, 'On'), findsNothing);
    expect(haptics.toSet(), hasLength(2));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a second press stops the ring, and also the way to a different page', (tester) async {
    await start(tester);
    await press(tester, MonoMoment.ring);
    expect(player.log, ['ring']);
    expect(find.text('Press to stop'), findsOneWidget);
    await press(tester, MonoMoment.ring);
    expect(player.log, ['ring', 'ring stops']);
    expect(find.text('Press to stop'), findsNothing);
    await press(tester, MonoMoment.ring);
    await tester.tap(find.bySemanticsLabel('Back to Gallery'));
    await tester.pumpAndSettle();
    expect(player.log, ['ring', 'ring stops', 'ring', 'ring stops']);
  });

  testWidgets('the two options are the same as in the settings of the app', (tester) async {
    await start(tester);
    expect(textIn(MonoMoment.toggle, 'only with All'), findsOneWidget);
    await press(tester, MonoMoment.toggle);
    expect(player.log, isEmpty);
    await tester.tap(find.bySemanticsLabel('Settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('All').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('All').last);
    await tester.tap(find.widgetWithText(MonoSwitch, 'Haptics').last);
    await tester.pumpAndSettle();
    expect(tester.widget<MonoSwitch>(find.widgetWithText(MonoSwitch, 'Haptics').first).value, isFalse);
    expect(textIn(MonoMoment.toggle, 'only with All'), findsNothing);
    expect(textIn(MonoMoment.toggle, 'Haptic: toggle on, toggle off (off)'), findsOneWidget);
    haptics.clear();
    player.log.clear();
    await tester.tap(find.bySemanticsLabel('Close the settings'));
    await tester.pumpAndSettle();
    await press(tester, MonoMoment.toggle);
    expect(player.log, ['toggle']);
    expect(haptics, isEmpty);
  });

  testWidgets('each choice for the sounds on the page has its effect', (tester) async {
    await start(tester);
    for (final (choice, sounds) in [
      ('Off', <String>[]),
      ('All', ['success', 'toggle']),
      ('Alerts', ['success']),
    ]) {
      await tester.tap(find.text(choice).first);
      await tester.pumpAndSettle();
      player.log.clear();
      await press(tester, MonoMoment.success);
      await press(tester, MonoMoment.toggle);
      expect(player.log.where((name) => !name.endsWith('stops')), sounds, reason: choice);
    }
  });

  testWidgets('a moment that plays nothing on this device tells it', (tester) async {
    await start(tester, hasPlayer: false);
    expect(textIn(MonoMoment.press, 'Plays nothing. The motion shows it.'), findsOneWidget);
    final isPhone = defaultTargetPlatform == TargetPlatform.iOS;
    expect(
      textIn(MonoMoment.success, 'Haptic: success. No sound on this device.'),
      isPhone ? findsOneWidget : findsNothing,
    );
    expect(textIn(MonoMoment.success, 'Plays nothing on this device.'), isPhone ? findsNothing : findsOneWidget);
    expect(textIn(MonoMoment.send, 'Plays nothing on this device. The design has the sound send.'), findsOneWidget);
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS, TargetPlatform.macOS}));

  testWidgets('no haptic and no sound starts while the microphone records, and the ring stops', (tester) async {
    // The ring on iOS reads the clock many times.
    feedbackClock = () => tester.binding.clock.now().difference(DateTime(2000));
    await start(tester);
    await press(tester, MonoMoment.ring);
    expect(player.log, ['ring']);
    await tester.tap(find.text('The microphone records'));
    await tester.pumpAndSettle();
    expect(player.log, ['ring', 'ring stops']);
    expect(find.text('Press to stop'), findsNothing);
    haptics.clear();
    player.log.clear();
    await press(tester, MonoMoment.success);
    await press(tester, MonoMoment.ring);
    expect(find.text('Press to stop'), findsNothing);
    expect([...haptics, ...player.log], isEmpty);
    await tester.tap(find.text('The microphone records'));
    await tester.pumpAndSettle();
    haptics.clear();
    await press(tester, MonoMoment.success);
    expect([...haptics, ...player.log], ['HapticFeedbackType.successNotification', 'success']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('the log has the last five moments, also those of a component', (tester) async {
    await start(tester);
    expect(find.text('No moment'), findsOneWidget);
    await press(tester, MonoMoment.success);
    expect(find.textContaining('gallery success'), findsOneWidget);
    await tester.tap(find.text('Wi-Fi'));
    await tester.pumpAndSettle();
    expect(find.textContaining('switch toggle'), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      await press(tester, MonoMoment.error);
    }
    expect(find.textContaining('switch toggle'), findsNothing);
  });

  testWidgets('a device with no sound player tells it in one sentence', (tester) async {
    const sentence = 'This device has no sound player, thus you hear no sound here.';
    await start(tester, hasPlayer: false);
    expect(find.text(sentence), findsOneWidget);
    expect(find.textContaining('silent switch'), findsNothing);
    await start(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('only a phone and a tablet have a sound player', (tester) async {
    final isPhone = defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android;
    expect(GallerySounds.ofDevice(), isPhone ? isNotNull : isNull);
  }, variant: TargetPlatformVariant.all());
}

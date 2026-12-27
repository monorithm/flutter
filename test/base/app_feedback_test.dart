import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/feedback/feedback_output.dart';
import 'package:monorithm_ui/src/feedback/sound_output.dart';

class _Player implements MonoSoundPlayer {
  final List<String> played = [];

  @override
  Future<void> load(String name, Uint8List file) async {}

  @override
  MonoPlayingSound play(String name, {bool loops = false}) {
    played.add(name);
    return const _Playing();
  }
}

class _Playing implements MonoPlayingSound {
  const _Playing();

  @override
  void stop(Duration fade) {}
}

void main() {
  late BuildContext page;
  late List<Object?> haptics;
  late _Player player;
  late Duration now;

  setUp(() {
    haptics = [];
    player = _Player();
    now = Duration.zero;
    makeSoundFile = (sound) async => Uint8List(4);
    resetSoundSession();
    feedbackClock = () => now;
    addTearDown(resetFeedbackClock);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
        return null;
      },
    );
  });

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );

  final home = Builder(
    builder: (context) {
      page = context;
      return const SizedBox();
    },
  );

  Future<void> emit(WidgetTester tester) async {
    now += const Duration(seconds: 10);
    MonoFeedback.emit(page, MonoMoment.success);
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('an app starts the haptic and the sound of a moment', (tester) async {
    final moments = <MonoMomentEvent>[];
    await tester.pumpWidget(MonoApp(soundPlayer: player, onMoment: moments.add, home: home));
    await tester.pumpAndSettle();
    await emit(tester);
    expect(moments, hasLength(1));
    expect(haptics, isNotEmpty);
    expect(player.played, hasLength(1));
  });

  testWidgets('each setting of the app stops its output', (tester) async {
    Future<void> app({bool haptics = true, MonoSoundLevel sound = MonoSoundLevel.alerts, bool isRecording = false}) =>
        tester.pumpWidget(
          MonoApp(haptics: haptics, sound: sound, soundPlayer: player, isRecording: isRecording, home: home),
        );

    await app(haptics: false);
    await tester.pumpAndSettle();
    await emit(tester);
    expect(haptics, isEmpty);
    expect(player.played, hasLength(1));

    await app(sound: MonoSoundLevel.off);
    await emit(tester);
    expect(haptics, isNotEmpty);
    expect(player.played, hasLength(1));

    haptics.clear();
    await app(isRecording: true);
    await emit(tester);
    expect(haptics, isEmpty);
    expect(player.played, hasLength(1));
  });

  testWidgets('an app in a different app starts each output one time', (tester) async {
    await tester.pumpWidget(MonoApp(soundPlayer: player, home: home));
    await tester.pumpAndSettle();
    await emit(tester);
    final one = haptics.length;
    haptics.clear();
    player.played.clear();
    resetSoundSession();
    await tester.pumpWidget(
      MonoApp(
        key: UniqueKey(),
        soundPlayer: player,
        home: MonoRoot(soundPlayer: player, child: home),
      ),
    );
    await tester.pumpAndSettle();
    await emit(tester);
    expect(haptics, hasLength(one));
    expect(player.played, hasLength(1));
  });
}

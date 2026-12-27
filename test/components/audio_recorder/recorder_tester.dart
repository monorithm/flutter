import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/components/audio_recorder/recorder_microphone.dart';
import 'package:monorithm_ui/src/components/audio_recorder/recorder_session.dart';

import '../../base/fake_microphone.dart';
import '../../common/mono_tester.dart';

/// The texts of a recorder.
const hintText = 'Hold to record. Release to send.';
const againText = 'You can use the microphone now. Hold to record.';
const deniedText = 'The microphone is blocked. Allow it in the settings of the device, then try again.';
const failedText = 'Cannot record the audio. Try again.';
const stoppedText = 'Recording stopped';
const releaseText = 'Release to cancel';

/// A usual time of a recording.
const second = Duration(seconds: 1);

/// The time after a press in which the next press has no effect.
const doublePress = Duration(milliseconds: 500);

/// The parts of a recorder.
Finder get microphone => find.byType(RecorderMicrophone);
Finder get dot => find.bySemanticsLabel('Recording');
Finder get slideText => find.text('Slide to cancel');
Finder get cancelButton => find.text('Cancel');
Finder get sendButton => find.text('Stop and send');

/// A recorder in an app, and what the app got.
class RecorderApp {
  /// Each recorder of the app has this microphone.
  final FakeMicrophone device = FakeMicrophone();
  final List<String> events = [];
  final List<Duration> lengths = [];

  MonoAudioRecorder<String> call({
    Key? key,
    MonoAudioRecorderForm? form = MonoAudioRecorderForm.hold,
    MonoAudioRecorderDevice<String>? device,
    Duration? maxDuration,
    Widget? field,
    String? label,
    VoidCallback? onStart,
    VoidCallback? onOpenSettings,
  }) => MonoAudioRecorder(
    key: key,
    device: device ?? this.device,
    form: form,
    maxDuration: maxDuration,
    field: field,
    label: label,
    onOpenSettings: onOpenSettings,
    onStart: () {
      events.add('start');
      onStart?.call();
    },
    onSend: (recording) {
      events.add('send ${recording.content}');
      lengths.add(recording.duration);
    },
    onCancel: () => events.add('cancel'),
    onError: (problem) => events.add('error ${problem.name}'),
  );
}

/// The clock of the recorder is the clock of the test. Call it in `setUp`.
void useTestClock() {
  final real = recorderClock;
  recorderClock = () => Duration(
    microseconds: (TestWidgetsFlutterBinding.instance as AutomatedTestWidgetsFlutterBinding).clock
        .now()
        .microsecondsSinceEpoch,
  );
  addTearDown(() => recorderClock = real);
}

/// A route with no look. It is not opaque with [isDialog].
Route<void> routeOf(Widget child, {bool isDialog = false}) =>
    PageRouteBuilder<void>(opaque: !isDialog, pageBuilder: (_, _, _) => child);

/// The functions of a test of a recorder.
extension RecorderTester on WidgetTester {
  /// The device answered, and the next frame shows it. Two frames, because a focus moves after the first one.
  Future<void> next() async {
    await idle();
    await pump();
    await idle();
    await pump();
  }

  /// A finger comes on the microphone and stays there.
  Future<TestGesture> hold() async {
    final finger = await startGesture(getCenter(microphone));
    await next();
    return finger;
  }

  /// A press of a mouse on the microphone.
  Future<void> start() async {
    await click(microphone);
    await next();
  }

  Future<void> choose(Finder finder) async {
    await tap(finder);
    await next();
  }

  /// The system tells these states of the app, one after the other. The app is in front again at the end of the test.
  void tellApp(List<AppLifecycleState> states) {
    addTearDown(() => binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
    states.forEach(binding.handleAppLifecycleStateChanged);
  }

  FocusNode get focused => FocusManager.instance.primaryFocus!;

  bool isFocusIn(Finder finder) {
    final focus = focused.context;
    if (focus == null) return false;
    var found = false;
    void visit(Element element) {
      if (element == focus) found = true;
      if (!found) element.visitChildren(visit);
    }

    visit(element(finder));
    return found;
  }

  bool isOnButton(Finder text) => isFocusIn(find.ancestor(of: text, matching: find.byType(MonoButton)));
}

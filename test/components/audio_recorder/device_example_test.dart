// The example in the documentation of MonoAudioRecorderDevice, with a pretend library in place of the package `record`.
import 'dart:async';
import 'dart:io' as io;

import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/media.dart';

import '../../common/mono_tester.dart';
import 'recorder_tester.dart';

/// The library of the last [Microphone].
late AudioRecorder _library;

/// The files on the device.
final Set<String> _files = {};
int _count = 0;

Future<String> newPath() async => 'file ${++_count}';

class File {
  File(this.path);

  final String path;

  Future<void> delete() async {
    if (!_files.remove(path)) throw StateError('No file $path');
  }
}

class RecordConfig {
  const RecordConfig();
}

enum RecordState { pause, record, stop }

/// It has the functions of `record`, and what they do on a phone: it tells each state after the answer of the function, and on an
/// iPhone, a stop gives no path when nothing records.
class AudioRecorder {
  AudioRecorder() {
    _library = this;
  }

  final StreamController<RecordState> _states = StreamController.broadcast();
  RecordState _state = RecordState.stop;
  bool isPermitted = true;

  /// The error of the question for the microphone.
  Object? problem;
  String? _path;

  /// It runs in the middle of a start.
  void Function()? duringStart;

  void _tell(RecordState state) {
    if (_state == state) return;
    _state = state;
    unawaited(Future(() => _states.add(state)));
  }

  Stream<RecordState> onStateChanged() => _states.stream;

  Future<bool> hasPermission() => Future(() => problem == null ? isPermitted : throw problem!);

  Future<void> start(RecordConfig config, {required String path}) => Future(() {
    _files.add(_path = path);
    _tell(RecordState.record);
    duringStart?.call();
  });

  Future<String?> stop() => Future(() {
    final path = _state == RecordState.stop ? null : _path;
    _tell(RecordState.stop);
    return path;
  });

  /// A call takes the microphone. The library waits, or it ends the recording.
  void call({bool ends = false}) => _tell(ends ? RecordState.stop : RecordState.pause);

  /// The disk is full.
  void fail() => _states.addError(StateError('No space'));
}

// The start of the example.
class Microphone extends MonoAudioRecorderDevice<String> {
  Microphone() {
    // For example, a call takes the microphone. The library tells its state late, thus also after a stop of the recorder.
    _recorder.onStateChanged().listen((state) {
      if (_isOn && state != RecordState.record) tellStopped();
    }, onError: (Object _) => tellFailed());
  }

  final _recorder = AudioRecorder();
  bool _isOn = false;
  String? _path;

  @override
  Future<void> start() async {
    _path = null;
    if (!await _recorder.hasPermission()) {
      throw const MonoAudioRecorderException(MonoAudioRecorderProblem.denied);
    }
    final path = _path = await newPath();
    _isOn = true;
    await _recorder.start(const RecordConfig(), path: path);
  }

  @override
  Future<String> stop() async {
    _isOn = false;
    // The library can give no path when the microphone went off before.
    return await _recorder.stop() ?? _path!;
  }

  @override
  Future<void> cancel() async {
    _isOn = false;
    await _recorder.stop();
    // The library has a cancel too, but it can keep a file that is complete, or remove the file of the last recording.
    if (_path case final path?) await File(path).delete();
  }
}
// The end of the example.

extension on WidgetTester {
  /// The library answers after some events.
  Future<void> answer() async {
    for (var i = 0; i < 8; i++) {
      await pump(const Duration(milliseconds: 1));
    }
  }

  Future<void> operate(Finder finder) async {
    await click(finder);
    await answer();
  }
}

void main() {
  late RecorderApp app;

  setUp(() {
    app = RecorderApp();
    _files.clear();
    _count = 0;
    useTestClock();
  });

  Future<void> record(WidgetTester tester, {Duration? maxDuration}) async {
    final device = Microphone();
    addTearDown(_library._states.close);
    await tester.pumpMono(app(form: MonoAudioRecorderForm.toggle, device: device, maxDuration: maxDuration));
    await tester.operate(microphone);
    await tester.pump(second);
    await tester.answer();
  }

  test('audio-recorder: the example of the documentation is the example of this test', () {
    String example(String path, String start, String end) {
      final text = io.File(path).readAsStringSync();
      final from = text.indexOf(start) + start.length;
      return text.substring(from, text.indexOf(end, from)).trim();
    }

    final documented = example(
      'lib/src/components/audio_recorder/recorder_device.dart',
      '/// ```dart',
      '/// ```',
    ).split('\n').map((line) => line.replaceFirst(RegExp('^/// ?'), '')).join('\n');
    final tested = example(
      'test/components/audio_recorder/device_example_test.dart',
      '// The start of the example.\n',
      '// The end of the example.\n',
    );
    expect(documented, tested);
  });

  testWidgets('audio-recorder/hold: the example of the documentation sends each file, also after a quick second hold', (
    tester,
  ) async {
    final device = Microphone();
    addTearDown(_library._states.close);
    await tester.pumpMono(app(device: device));
    for (var i = 0; i < 2; i++) {
      final finger = await tester.startGesture(tester.getCenter(microphone));
      await tester.answer();
      expect(dot, findsOneWidget, reason: 'The late state of the first recording does not stop the second one');
      await tester.pump(second);
      await finger.up();
      await tester.pump();
    }
    await tester.answer();
    expect(app.events, ['start', 'send file 1', 'start', 'send file 2']);
    expect(_files, {'file 1', 'file 2'});
  });

  for (final ends in [false, true]) {
    testWidgets('audio-recorder/limit: the example of the documentation keeps a recording that a call '
        '${ends ? 'ended' : 'stopped'}', (tester) async {
      await record(tester);
      _library.call(ends: ends);
      await tester.answer();
      expect(find.text(stoppedText), findsOneWidget);
      await tester.operate(sendButton);
      expect(app.events, ['start', 'send file 1']);
    });
  }

  testWidgets('audio-recorder/limit: the example of the documentation hears a call in the middle of the start', (
    tester,
  ) async {
    final device = Microphone();
    addTearDown(_library._states.close);
    _library.duringStart = _library.call;
    await tester.pumpMono(app(form: MonoAudioRecorderForm.toggle, device: device));
    await tester.operate(microphone);
    expect(find.text(stoppedText), findsOneWidget);
    expect(dot, findsNothing);
    await tester.operate(cancelButton);
    expect(_files, isEmpty);
  });

  testWidgets('audio-recorder/microphone-off: the example of the documentation removes a recording that stopped', (
    tester,
  ) async {
    await record(tester, maxDuration: const Duration(milliseconds: 500));
    expect(find.text(stoppedText), findsOneWidget);
    expect(_files, {'file 1'});
    await tester.operate(cancelButton);
    expect(app.events, ['start', 'cancel']);
    expect(_files, isEmpty);
  });

  testWidgets(
    'audio-recorder/error: the example of the documentation tells a problem, and it keeps the file that went out',
    (tester) async {
      await record(tester);
      await tester.operate(sendButton);
      expect(app.events, ['start', 'send file 1']);
      app.events.clear();
      await tester.pump(doublePress);
      _library.problem = StateError('An error of the library');
      await tester.operate(microphone);
      expect(find.text(failedText), findsOneWidget);
      await tester.pump(doublePress);
      _library.problem = null;
      await tester.operate(microphone);
      _library.fail();
      await tester.answer();
      expect(find.text(failedText), findsOneWidget);
      expect(_files, {'file 1'});
      await tester.pump(doublePress);
      _library.isPermitted = false;
      await tester.operate(microphone);
      expect(find.text(deniedText), findsOneWidget);
      expect(app.events, ['error failed', 'start', 'error failed', 'error denied']);
      expect(_files, {'file 1'});
    },
  );
}

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/press_scale.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/components/audio_recorder/recorder_microphone.dart';
import 'package:monorithm_ui/src/components/audio_recorder/recorder_session.dart';
import 'package:monorithm_ui/src/feedback/feedback_output.dart';

import '../../base/announcements.dart';
import '../../base/fake_microphone.dart';
import '../../base/fake_playback.dart';
import '../../common/common_tests.dart';

const _source = 'audio-recorder';
const _hint = 'Hold to record. Release to send.';
const _again = 'You can use the microphone now. Hold to record.';
const _denied = 'The microphone is blocked. Allow it in the settings of the device, then try again.';
const _stopped = 'Recording stopped';
const _release = 'Release to cancel';
const _second = Duration(seconds: 1);
const _pointer = Around(density: MonoDensity.pointer);

Finder get _mic => find.byType(RecorderMicrophone);
Finder get _dot => find.bySemanticsLabel('Recording');
Finder get _cancel => find.text('Cancel');
Finder get _send => find.text('Stop and send');
Finder get _slide => find.text('Slide to cancel');
Finder _icon(MonoIconData icon) => find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == icon);

/// The recorder of an app, and what the app got.
class _App {
  final FakeMicrophone microphone = FakeMicrophone();
  final List<String> events = [];
  final List<Duration> lengths = [];

  MonoAudioRecorder<String> call({
    MonoAudioRecorderForm? form = MonoAudioRecorderForm.hold,
    MonoAudioRecorderDevice<String>? device,
    Duration? maxDuration,
    Widget? field,
    String? label,
    VoidCallback? onStart,
    VoidCallback? onOpenSettings,
  }) => MonoAudioRecorder(
    device: device ?? microphone,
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

extension on WidgetTester {
  /// The device answered, and the next frame shows it. Two frames, because a focus moves after the first one.
  Future<void> next() async {
    await idle();
    await pump();
    await idle();
    await pump();
  }

  /// A finger comes on the microphone and stays there.
  Future<TestGesture> hold() async {
    final finger = await startGesture(getCenter(_mic));
    await next();
    return finger;
  }

  /// A press of a mouse on the microphone.
  Future<void> start() async {
    await click(_mic);
    await next();
  }

  Future<void> choose(Finder finder) async {
    await tap(finder);
    await next();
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

/// A recorder that starts when it shows, for the tests of the look.
class _Started extends StatefulWidget {
  const _Started({required this.child, this.held = false});

  final Widget child;
  final bool held;

  @override
  State<_Started> createState() => _StartedState();
}

class _StartedState extends State<_Started> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      void visit(Element element) {
        if (element.widget case final RecorderMicrophone microphone) {
          widget.held ? microphone.onHold() : microphone.onPress();
        } else {
          element.visitChildren(visit);
        }
      }

      if (mounted) visit(context as Element);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Field extends StatefulWidget {
  const _Field({this.controller, this.node, this.lines = 1});

  final TextEditingController? controller;
  final FocusNode? node;
  final int lines;

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  late final TextEditingController _own = TextEditingController();
  late final FocusNode _node = FocusNode();

  @override
  void dispose() {
    _own.dispose();
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Message',
    child: EditableText(
      controller: widget.controller ?? _own,
      focusNode: widget.node ?? _node,
      maxLines: widget.lines,
      minLines: widget.lines,
      style: DefaultTextStyle.of(context).style.copyWith(color: context.mono.color.fg),
      cursorColor: context.mono.color.fg,
      backgroundCursorColor: context.mono.color.fgMuted,
    ),
  );
}

void main() {
  late _App app;

  setUp(() {
    app = _App();
    final real = recorderClock;
    recorderClock = () => Duration(
      microseconds: (TestWidgetsFlutterBinding.instance as AutomatedTestWidgetsFlutterBinding).clock
          .now()
          .microsecondsSinceEpoch,
    );
    addTearDown(() => recorderClock = real);
  });

  // n/a audio-recorder/forced-colors: the platforms of Flutter have no forced colors.

  testWidgets('audio-recorder/role: a group with a name, a microphone with a name, and a dot with a text', (
    tester,
  ) async {
    await tester.pumpMono(app());
    expect(
      tester.getSemantics(find.bySemanticsLabel('Audio recorder')),
      isSemantics(label: 'Audio recorder', isButton: false),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Record audio')),
      isSemantics(label: 'Record audio', isButton: true, hasTapAction: true, isFocusable: true),
    );
    expect(_dot, findsNothing);
    final finger = await tester.hold();
    expect(tester.getSemantics(_dot), isSemantics(label: 'Recording', isImage: true));
    await finger.up();
    await tester.pumpMono(app(label: 'Voice message'));
    expect(find.bySemanticsLabel('Voice message'), findsOneWidget);
  });

  group('audio-recorder/permission:', () {
    testWidgets('the recorder asks only after the user starts', (tester) async {
      await tester.pumpMono(app());
      await tester.pump(_second);
      expect(app.microphone.calls, isEmpty);
      final finger = await tester.hold();
      expect(app.microphone.calls, ['start']);
      await finger.up();
    });

    testWidgets('a release before the answer cancels, and a late answer starts nothing', (tester) async {
      final answer = app.microphone.answer = Completer();
      await tester.pumpMono(app());
      final finger = await tester.hold();
      await finger.up();
      await tester.next();
      expect(find.text(_hint), findsOneWidget);
      answer.complete();
      await tester.next();
      expect(app.microphone.isOn, isFalse);
      expect(app.microphone.calls, ['start', 'cancel']);
      expect(_dot, findsNothing);
      expect(app.events, isEmpty, reason: 'The app did not get a start');
    });

    testWidgets('a second press during a late answer records', (tester) async {
      final first = app.microphone.answer = Completer();
      await tester.pumpMono(app());
      await (await tester.hold()).up();
      await tester.next();
      app.microphone.answer = null;
      final finger = await tester.hold();
      expect(app.microphone.calls, ['start'], reason: 'The device does one thing at a time');
      first.complete();
      await tester.next();
      expect(app.microphone.calls, ['start', 'cancel', 'start']);
      expect(_dot, findsOneWidget);
      await tester.pump(_second);
      await finger.up();
      await tester.next();
      expect(app.events, ['start', 'send sound 1']);
    });

    testWidgets('a wait shows a spinner in place of the icon', (tester) async {
      for (final form in MonoAudioRecorderForm.values) {
        final answer = app.microphone.answer = Completer();
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(app(form: form));
        final messages = listen(tester);
        final rect = tester.getRect(_mic);
        await tester.click(_mic);
        await tester.pump();
        expect(_icon(MonoIcons.mic), findsOneWidget, reason: 'A short wait does not change the control');
        await tester.pump(_second);
        await tester.pump();
        expect(_icon(MonoIcons.mic), findsNothing);
        expect(find.byType(Spinner), findsOneWidget);
        expect(tester.getRect(_mic), rect);
        expect(messages, ['Waiting for the microphone']);
        answer.complete();
        await tester.next();
        expect(find.byType(Spinner), findsNothing);
        await tester.choose(_cancel);
        expect(_icon(MonoIcons.mic), findsOneWidget);
      }
    });
  });

  group('audio-recorder/microphone-off:', () {
    testWidgets('after a send, a cancel, and a failure', (tester) async {
      await tester.pumpMono(app(form: MonoAudioRecorderForm.toggle));
      await tester.start();
      expect(app.microphone.isOn, isTrue);
      await tester.pump(_second);
      await tester.choose(_send);
      expect(app.microphone.isOn, isFalse);
      await tester.start();
      await tester.choose(_cancel);
      expect(app.microphone.isOn, isFalse);
      await tester.start();
      app.microphone.tellFailed();
      await tester.next();
      expect(app.microphone.isOn, isFalse);
      expect(app.events, ['start', 'send sound 1', 'start', 'cancel', 'start', 'error failed']);
    });

    testWidgets('the recorder leaves the screen, also before the answer', (tester) async {
      await tester.pumpMono(app());
      await tester.hold();
      await tester.pumpMono(const SizedBox());
      expect(app.microphone.isOn, isFalse);
      expect(app.microphone.calls, ['start', 'cancel']);

      final answer = app.microphone.answer = Completer();
      app.microphone.calls.clear();
      await tester.pumpMono(app());
      await tester.start();
      await tester.pumpMono(const SizedBox());
      answer.complete();
      await tester.next();
      expect(app.microphone.isOn, isFalse);
      expect(app.microphone.calls, ['start', 'cancel']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a different app comes to the front: the recording stops and is not lost', (tester) async {
      addTearDown(() => tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
      await tester.pumpMono(app());
      final finger = await tester.hold();
      await tester.pump(_second);
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.idle();
      expect(app.microphone.isOn, isFalse);
      await finger.up();
      await tester.idle();
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.next();
      expect(app.events, ['start'], reason: 'The late release does not send');
      expect(find.text(_stopped), findsOneWidget);
      await tester.choose(_send);
      expect(app.events, ['start', 'send sound 1']);
      expect(app.lengths, [_second]);
    });

    testWidgets('a different page covers the recorder', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpMono(app(form: MonoAudioRecorderForm.toggle), navigatorKey: navigator);
      await tester.start();
      await tester.pump(_second);
      unawaited(
        navigator.currentState!.push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => const SizedBox.expand())),
      );
      await tester.pumpAndSettle();
      expect(app.microphone.isOn, isFalse);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text(_stopped), findsOneWidget);
      expect(_send, findsOneWidget);
    });

    testWidgets('a new device of the app ends the recording of the old one', (tester) async {
      final next = FakeMicrophone();
      await tester.pumpMono(app(form: MonoAudioRecorderForm.toggle));
      await tester.start();
      await tester.pumpMono(app(form: MonoAudioRecorderForm.toggle, device: next));
      await tester.next();
      expect(app.microphone.isOn, isFalse);
      expect(app.events, ['start', 'cancel']);
      expect(tester.isFocusIn(_mic), isTrue);
      app.microphone.tellFailed();
      await tester.next();
      expect(app.events, ['start', 'cancel'], reason: 'The recorder does not listen to the old device');
      await tester.start();
      expect(next.isOn, isTrue);
    });
  });

  group('audio-recorder/hold:', () {
    testWidgets('it records while the finger is on the microphone, and a release sends', (tester) async {
      await tester.pumpMono(app());
      final finger = await tester.hold();
      expect(app.events, ['start']);
      await tester.pump(const Duration(seconds: 2));
      expect(app.microphone.isOn, isTrue);
      expect(find.text('0:02'), findsOneWidget);
      expect(_slide, findsOneWidget);
      expect(_send, findsNothing);
      await finger.up();
      await tester.next();
      expect(app.events, ['start', 'send sound 1']);
      expect(app.lengths, [const Duration(seconds: 2)]);
      expect(_dot, findsNothing);
      expect(find.text(_hint), findsNothing);
    });

    testWidgets('the page does not scroll below the finger, and a second finger changes nothing', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpMono(
        SingleChildScrollView(
          controller: scroll,
          child: Column(children: [const SizedBox(height: 400), app(), const SizedBox(height: 1000)]),
        ),
        alignment: null,
      );
      final finger = await tester.hold();
      await finger.moveBy(const Offset(0, -80));
      await finger.moveBy(const Offset(0, -80));
      await tester.pump(_second);
      expect(scroll.offset, 0);
      final second = await tester.startGesture(tester.getCenter(_mic), pointer: 77);
      await second.up();
      await tester.next();
      expect(app.events, ['start']);
      await finger.up();
      await tester.next();
      expect(app.events, ['start', 'send sound 1']);
    });

    testWidgets('a pen holds, and a mouse presses', (tester) async {
      await tester.pumpMono(app());
      final pen = await tester.startGesture(tester.getCenter(_mic), kind: PointerDeviceKind.stylus);
      await tester.next();
      expect(_slide, findsOneWidget);
      await tester.pump(_second);
      await pen.up();
      await tester.next();
      expect(app.events, ['start', 'send sound 1']);
      await tester.start();
      expect(_send, findsOneWidget);
    });

    testWidgets('the form comes from the density, and it stays during a hold', (tester) async {
      await tester.pumpMono(app(form: null), around: _pointer);
      expect(find.byType(MonoIconButton), findsOneWidget);
      await tester.pumpMono(app(form: null));
      expect(find.byType(MonoIconButton), findsNothing);
      final finger = await tester.hold();
      await tester.pumpMono(app(form: null), around: _pointer, settle: false);
      await tester.pump(_second);
      expect(find.byType(MonoIconButton), findsNothing);
      await finger.up();
      await tester.next();
      expect(app.events, ['start', 'send sound 1']);
    });
  });

  group('audio-recorder/slide-cancel:', () {
    for (final (direction, side) in [(TextDirection.ltr, -1.0), (TextDirection.rtl, 1.0)]) {
      testWidgets('a slide to the start side cancels (${direction.name})', (tester) async {
        await tester.pumpMono(app(), around: Around(direction: direction));
        final finger = await tester.hold();
        await tester.pump(_second);
        await finger.moveBy(Offset(95 * side, 0));
        await tester.pump();
        expect(find.text(_release), findsNothing);
        await finger.moveBy(Offset(2 * side, 0));
        await tester.pump();
        expect(find.text(_release), findsOneWidget);
        await finger.up();
        await tester.next();
        expect(app.events, ['start', 'cancel']);
        expect(app.microphone.calls, ['start', 'cancel']);
        expect(find.text(_hint), findsNothing);
      });

      testWidgets('a slide back, and a slide to the end side, send (${direction.name})', (tester) async {
        await tester.pumpMono(app(), around: Around(direction: direction));
        final back = await tester.hold();
        await tester.pump(_second);
        await back.moveBy(Offset(120 * side, 0));
        await tester.pump();
        await back.moveBy(Offset(-60 * side, 0));
        await tester.pump();
        expect(find.text(_release), findsNothing);
        await back.up();
        await tester.next();
        final end = await tester.hold();
        await tester.pump(_second);
        await end.moveBy(Offset(-150 * side, 0));
        await tester.pump();
        expect(find.text(_release), findsNothing);
        await end.up();
        await tester.next();
        expect(app.events, ['start', 'send sound 1', 'start', 'send sound 2']);
      });
    }

    testWidgets('a slide before the answer cancels after the start', (tester) async {
      final answer = app.microphone.answer = Completer();
      await tester.pumpMono(app());
      final finger = await tester.hold();
      await finger.moveBy(const Offset(-120, 0));
      await tester.pump();
      expect(find.text(_release), findsNothing);
      answer.complete();
      await tester.next();
      expect(find.text(_release), findsOneWidget);
      await tester.pump(_second);
      await finger.up();
      await tester.next();
      expect(app.events, ['start', 'cancel']);
    });
  });

  group('audio-recorder/short:', () {
    testWidgets('a short hold sends nothing and shows a hint for some time', (tester) async {
      await tester.pumpMono(app());
      final messages = listen(tester);
      final finger = await tester.hold();
      await tester.pump(const Duration(milliseconds: 499));
      await finger.up();
      await tester.next();
      expect(app.events, ['start', 'cancel']);
      expect(app.microphone.isOn, isFalse);
      expect(find.text(_hint), findsOneWidget);
      expect(messages, [_hint]);
      final time = tester.monoAt(_mic).duration.toast;
      await tester.pump(time - const Duration(milliseconds: 100));
      expect(find.text(_hint), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      expect(find.text(_hint), findsNothing);
    });

    testWidgets('Stop and send ignores a press in this time', (tester) async {
      await tester.pumpMono(app(form: MonoAudioRecorderForm.toggle));
      await tester.start();
      await tester.choose(_send);
      expect(app.events, ['start']);
      expect(app.microphone.isOn, isTrue);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.choose(_send);
      expect(app.events, ['start', 'send sound 1']);
    });
  });

  testWidgets('audio-recorder/toggle: a press starts, and the two controls end the recording', (tester) async {
    await tester.pumpMono(app(form: null), around: _pointer);
    await tester.start();
    expect(app.events, ['start']);
    expect(_mic, findsNothing);
    await tester.pump(const Duration(seconds: 3));
    expect(app.microphone.isOn, isTrue, reason: 'A release does not send');
    await tester.choose(_send);
    expect(app.events, ['start', 'send sound 1']);
    expect(app.lengths, [const Duration(seconds: 3)]);
    await tester.start();
    await tester.pump(_second);
    await tester.choose(_cancel);
    expect(app.events, ['start', 'send sound 1', 'start', 'cancel']);
    expect(app.microphone.calls.last, 'cancel');
  });

  group('audio-recorder/keyboard:', () {
    for (final form in MonoAudioRecorderForm.values) {
      for (final key in [LogicalKeyboardKey.space, LogicalKeyboardKey.enter]) {
        testWidgets('${key.keyLabel.trim()} operates the form ${form.name}', (tester) async {
          await tester.pumpMono(app(form: form));
          await tester.tab();
          expect(tester.isFocusIn(_mic), isTrue);
          await tester.sendKeyEvent(key);
          await tester.next();
          expect(app.events, ['start']);
          expect(_cancel, findsOneWidget);
          expect(tester.isOnButton(_send), isTrue);
          await tester.pump(_second);
          await tester.sendKeyEvent(key);
          await tester.next();
          expect(app.events, ['start', 'send sound 1']);
          expect(tester.isFocusIn(_mic), isTrue, reason: 'The focus goes back');
          await tester.sendKeyEvent(key);
          await tester.next();
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.next();
          expect(app.events.last, 'cancel');
          expect(tester.isFocusIn(_mic), isTrue);
        });
      }
    }

    testWidgets('a screen reader starts the form with the two controls', (tester) async {
      await tester.pumpMono(app());
      tester.semantics.tap(find.semantics.byLabel('Record audio'));
      await tester.next();
      expect(app.events, ['start']);
      expect(_send, findsOneWidget);
    });

    testWidgets('a key that the user holds down starts one recording and does not send it', (tester) async {
      await tester.pumpMono(app());
      await tester.tab();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.next();
      await tester.pump(_second);
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
        await tester.next();
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.next();
      expect(app.events, ['start']);
      expect(app.microphone.calls, ['start']);
    });

    testWidgets('Escape before the answer cancels, and at rest it goes to the dialog', (tester) async {
      var others = 0;
      final answer = app.microphone.answer = Completer();
      await tester.pumpMono(
        Focus(
          canRequestFocus: false,
          onKeyEvent: (_, event) {
            if (event.logicalKey == LogicalKeyboardKey.escape && event is KeyDownEvent) others++;
            return KeyEventResult.ignored;
          },
          child: app(),
        ),
      );
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.next();
      expect(others, 0);
      answer.complete();
      await tester.next();
      expect(app.microphone.isOn, isFalse);
      expect(app.events, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      expect(others, 1);
    });

    testWidgets('an Escape of an input method in the field does not cancel', (tester) async {
      final text = TextEditingController();
      final node = FocusNode();
      addTearDown(text.dispose);
      addTearDown(node.dispose);
      app.microphone.answer = Completer();
      await tester.pumpMono(
        app(
          field: _Field(controller: text, node: node),
        ),
      );
      node.requestFocus();
      final finger = await tester.hold();
      text.value = const TextEditingValue(text: 'ka', composing: TextRange(start: 0, end: 2));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      app.microphone.answer!.complete();
      await tester.next();
      expect(app.events, ['start']);
      await finger.up();
    });
  });

  group('audio-recorder/interrupted:', () {
    testWidgets('the system takes the finger: the two controls show', (tester) async {
      await tester.pumpMono(app());
      final finger = await tester.hold();
      await tester.pump(_second);
      await finger.moveBy(const Offset(-120, 0));
      await finger.cancel();
      await tester.next();
      expect(app.events, ['start']);
      expect(app.microphone.isOn, isTrue);
      expect(_cancel, findsOneWidget);
      await tester.choose(_send);
      expect(app.events, ['start', 'send sound 1']);
    });

    testWidgets('the question of the system takes the finger: the next text tells to hold again', (tester) async {
      final answer = app.microphone.answer = Completer();
      await tester.pumpMono(app());
      final finger = await tester.hold();
      await finger.cancel();
      await tester.next();
      expect(find.text(_hint), findsNothing);
      answer.complete();
      await tester.next();
      expect(find.text(_again), findsOneWidget);
      expect(app.microphone.isOn, isFalse);
      expect(app.events, isEmpty);
    });

    testWidgets('the user does not permit the microphone in this question', (tester) async {
      final answer = app.microphone.answer = Completer();
      app.microphone.problem = const MonoAudioRecorderException(MonoAudioRecorderProblem.denied);
      await tester.pumpMono(app());
      final finger = await tester.hold();
      await finger.cancel();
      answer.complete();
      await tester.next();
      expect(find.text(_denied), findsOneWidget);
      expect(app.events, ['error denied']);
    });
  });

  group('audio-recorder/limit:', () {
    testWidgets('during a hold, the recording stops and goes out only after the release', (tester) async {
      await tester.pumpMono(app(maxDuration: const Duration(seconds: 2)));
      final messages = listen(tester);
      final finger = await tester.hold();
      await tester.pump(const Duration(seconds: 2));
      await tester.next();
      expect(app.microphone.isOn, isFalse);
      expect(find.text(_stopped), findsOneWidget);
      expect(messages, [_stopped]);
      await tester.pump(const Duration(seconds: 5));
      expect(app.events, ['start']);
      expect(find.text('0:02'), findsOneWidget);
      await finger.up();
      await tester.next();
      expect(app.events, ['start', 'send sound 1']);
      expect(app.lengths, [const Duration(seconds: 2)]);
    });

    testWidgets('after a stop, a slide still cancels', (tester) async {
      await tester.pumpMono(app(maxDuration: _second));
      final finger = await tester.hold();
      await tester.pump(_second);
      await finger.moveBy(const Offset(-100, 0));
      await tester.pump();
      expect(find.text(_release), findsOneWidget);
      await finger.up();
      await tester.next();
      expect(app.events, ['start', 'cancel']);
    });

    testWidgets('the microphone goes off by itself: Stop and send sends the part before', (tester) async {
      await tester.pumpMono(app(form: MonoAudioRecorderForm.toggle, maxDuration: const Duration(minutes: 1)));
      await tester.start();
      await tester.pump(_second);
      app.microphone.tellStopped();
      await tester.next();
      expect(find.text(_stopped), findsOneWidget);
      expect(_dot, findsNothing);
      await tester.pump(const Duration(minutes: 2));
      expect(app.events, ['start']);
      await tester.choose(_send);
      expect(app.events, ['start', 'send sound 1']);
      expect(app.lengths, [_second]);
      expect(app.microphone.calls, ['start', 'stop']);
    });
  });

  group('audio-recorder/error:', () {
    for (final (problem, text) in [
      (MonoAudioRecorderProblem.denied, _denied),
      (MonoAudioRecorderProblem.noMicrophone, 'There is no microphone. Connect a microphone, then try again.'),
      (MonoAudioRecorderProblem.notSupported, 'This device cannot record audio. Use a different device.'),
      (MonoAudioRecorderProblem.failed, 'Cannot record the audio. Try again.'),
    ]) {
      testWidgets('the text tells the problem and the next step: ${problem.name}', (tester) async {
        app.microphone.problem = problem == MonoAudioRecorderProblem.failed
            ? StateError('An error of the library')
            : MonoAudioRecorderException(problem);
        await tester.pumpMono(app(form: MonoAudioRecorderForm.toggle));
        final messages = listen(tester);
        final rect = tester.getRect(_mic);
        await tester.start();
        expect(find.text(text), findsOneWidget);
        expect(messages, [text]);
        expect(app.events, ['error ${problem.name}']);
        expect(tester.getRect(_mic).right, rect.right);
        await tester.pump(const Duration(minutes: 1));
        expect(find.text(text), findsOneWidget, reason: 'A problem stays until the next press');
        app.microphone.problem = null;
        await tester.start();
        expect(find.text(text), findsNothing);
        expect(_dot, findsOneWidget);
      });
    }

    testWidgets('a recording that the library loses is a problem', (tester) async {
      app.microphone.lost = StateError('No file');
      await tester.pumpMono(app());
      final finger = await tester.hold();
      await tester.pump(_second);
      await finger.up();
      await tester.next();
      expect(app.events, ['start', 'error failed']);
      expect(_mic, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('with a field, the text is above the row, and the field and the microphone keep their places', (
      tester,
    ) async {
      app.microphone.problem = const MonoAudioRecorderException(MonoAudioRecorderProblem.denied);
      for (final form in MonoAudioRecorderForm.values) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          app(form: form, field: const _Field()),
          around: const Around(size: Windows.narrow),
          alignment: Alignment.bottomCenter,
        );
        final field = tester.getRect(find.byType(_Field));
        final mic = tester.getRect(_mic);
        await tester.start();
        expect(tester.getRect(find.byType(_Field)), field);
        expect(tester.getRect(_mic), mic);
        final text = tester.getRect(find.text(_denied));
        expect(text.bottom, lessThan(mic.top));
        expect(text.width, greaterThan(field.width));
      }
    });

    testWidgets('a blocked microphone has a control for the settings', (tester) async {
      var opened = 0;
      app.microphone.problem = const MonoAudioRecorderException(MonoAudioRecorderProblem.denied);
      await tester.pumpMono(app(onOpenSettings: () => opened++));
      await tester.start();
      await tester.choose(find.text('Open the settings'));
      expect(opened, 1);
      app.microphone.problem = const MonoAudioRecorderException(MonoAudioRecorderProblem.noMicrophone);
      await tester.start();
      expect(find.text('Open the settings'), findsNothing);
    });
  });

  testWidgets('audio-recorder/playback: the sound item that plays stops', (tester) async {
    final sound = FakeSound();
    addTearDown(sound.dispose);
    await tester.pumpMono(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MonoAudioPlayer(label: 'Voice note', playback: sound),
          app(),
        ],
      ),
    );
    await tester.choose(find.bySemanticsLabel('Play audio'));
    expect(sound.state.isPlaying, isTrue);
    final finger = await tester.hold();
    expect(sound.state.isPlaying, isFalse);
    await finger.up();
  });

  testWidgets('audio-recorder/time: from the start of the sound, with figures of the same width, and no live region', (
    tester,
  ) async {
    final answer = app.microphone.answer = Completer();
    await tester.pumpMono(app(form: MonoAudioRecorderForm.toggle));
    await tester.start();
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('0:00'), findsNothing);
    answer.complete();
    await tester.next();
    expect(find.text('0:00'), findsOneWidget);
    final messages = listen(tester);
    final width = tester.getSize(find.text('0:00')).width;
    await tester.pump(const Duration(seconds: 61));
    expect(tester.getSize(find.text('1:01')).width, width);
    expect(tester.widget<Text>(find.text('1:01')).style!.fontFeatures, contains(const FontFeature.tabularFigures()));
    expect(messages, isEmpty);
    expect(tester.getSemantics(find.text('1:01')), isSemantics(isLiveRegion: false));
  });

  group('audio-recorder/density:', () {
    testWidgets('the microphone has 52 px, and a start changes neither its place nor the height', (tester) async {
      for (final density in MonoDensity.values) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(app(), around: Around(density: density));
        expect(tester.getSize(_mic), const Size(52, 52));
        final mic = tester.getRect(_mic);
        final row = tester.getSize(find.byType(MonoAudioRecorder<String>));
        final finger = await tester.hold();
        expect(tester.getRect(_mic), mic);
        expect(tester.getSize(find.byType(MonoAudioRecorder<String>)), row);
        await tester.pump(_second);
        await finger.cancel();
        await tester.next();
        expect(tester.getSize(find.byType(MonoAudioRecorder<String>)), row, reason: 'The two controls');
        await tester.choose(_cancel);
      }
    });

    testWidgets('the form toggle keeps its height', (tester) async {
      for (final density in MonoDensity.values) {
        for (final field in [null, const _Field(lines: 4)]) {
          await tester.pumpMono(const SizedBox());
          await tester.pumpMono(
            app(form: MonoAudioRecorderForm.toggle, field: field),
            around: Around(density: density),
          );
          final row = tester.getSize(find.byType(MonoAudioRecorder<String>));
          await tester.start();
          expect(tester.getSize(find.byType(MonoAudioRecorder<String>)), row, reason: '$density, $field');
          await tester.choose(_cancel);
        }
      }
    });

    testWidgets('the controls go below the time when the line is too short', (tester) async {
      await tester.pumpMono(
        app(form: MonoAudioRecorderForm.toggle),
        around: const Around(size: Windows.narrow, textSize: 2),
      );
      await tester.start();
      expect(tester.getRect(_send).top, greaterThan(tester.getRect(find.text('0:00')).bottom));
      expect(tester.takeException(), isNull);
    });
  });

  group('audio-recorder/motion:', () {
    for (final reduced in [false, true]) {
      testWidgets('the text follows the finger 1 : 1 (${reduced ? 'reduced motion' : 'full motion'})', (tester) async {
        await tester.pumpMono(app(), around: Around(reducedMotion: reduced));
        final finger = await tester.hold();
        final start = tester.getRect(_slide);
        await finger.moveBy(const Offset(-40, 7));
        await tester.pump();
        expect(tester.getRect(_slide).left, closeTo(start.left - 40, 0.01));
        await finger.moveBy(const Offset(90, 0));
        await tester.pump();
        expect(tester.getRect(_slide).left, closeTo(start.left, 0.01));
        await finger.up();
      });
    }

    testWidgets('a press makes the microphone smaller, but not with reduced motion or during a recording', (
      tester,
    ) async {
      double scale() => tester.getRect(find.descendant(of: _mic, matching: _icon(MonoIcons.mic))).width / 22;
      for (final reduced in [false, true]) {
        final answer = app.microphone.answer = Completer();
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(app(), around: Around(reducedMotion: reduced));
        final finger = await tester.hold();
        await tester.pump(const Duration(milliseconds: 60));
        await tester.pump(const Duration(milliseconds: 60));
        expect(tester.widget<PressScale>(find.byType(PressScale)).pressed, isTrue);
        expect(scale(), reduced ? 1 : lessThan(1));
        answer.complete();
        await tester.next();
        await tester.pump(_second);
        expect(scale(), closeTo(1, 0.001));
        await finger.up();
        await tester.next();
      }
    });
  });

  testWidgets('audio-recorder/moment: a press, the limit of the slide, a send, and a problem', (tester) async {
    final moments = await tester.pumpMono(app());
    final finger = await tester.hold();
    expect(moments, [moment(MonoMoment.press, _source)]);
    await tester.pump(_second);
    await finger.moveBy(const Offset(-100, 0));
    await finger.moveBy(const Offset(-10, 0));
    await finger.moveBy(const Offset(60, 0));
    expect(moments.skip(1), [
      moment(MonoMoment.threshold, _source, variant: 'on'),
      moment(MonoMoment.threshold, _source, variant: 'off'),
    ]);
    await finger.up();
    await tester.next();
    expect(moments.skip(3), [moment(MonoMoment.send, _source)]);
    app.microphone.problem = const MonoAudioRecorderException(MonoAudioRecorderProblem.denied);
    await tester.start();
    expect(moments.skip(4), [moment(MonoMoment.press, _source), moment(MonoMoment.error, _source)]);
  });

  testWidgets('audio-recorder/playback: the app makes no sound while the microphone is on', (tester) async {
    bool isQuiet() => FeedbackQuiet.instance.stopsSounds;
    await tester.pumpMono(app(maxDuration: const Duration(seconds: 3)));
    expect(isQuiet(), isFalse);
    // A send. The microphone is off before the moment of the send.
    var finger = await tester.hold();
    expect(isQuiet(), isTrue);
    await tester.pump(_second);
    expect(isQuiet(), isTrue);
    await finger.up();
    await tester.next();
    expect(isQuiet(), isFalse);
    // A cancel.
    await tester.start();
    expect(isQuiet(), isTrue);
    await tester.choose(_cancel);
    expect(isQuiet(), isFalse);
    // The maximum length.
    finger = await tester.hold();
    await tester.pump(const Duration(seconds: 3));
    await tester.next();
    expect(isQuiet(), isFalse, reason: 'The recording waits, and the microphone is off');
    await finger.up();
    await tester.next();
    // A failure.
    await tester.start();
    app.microphone.tellFailed();
    await tester.next();
    expect(isQuiet(), isFalse);
    // The question of the system takes the finger.
    final answer = app.microphone.answer = Completer();
    finger = await tester.hold();
    await finger.cancel();
    expect(isQuiet(), isFalse);
    answer.complete();
    await tester.next();
    expect(isQuiet(), isFalse);
    // The recorder goes away.
    await tester.start();
    expect(isQuiet(), isTrue);
    await tester.pumpMono(const SizedBox());
    expect(isQuiet(), isFalse);
  });

  group('audio-recorder field:', () {
    testWidgets('the focus goes from the field to the microphone, with no ring', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpMono(app(field: _Field(node: node)));
      await tester.choose(find.byType(_Field));
      node.requestFocus();
      await tester.pump();
      final finger = await tester.hold();
      expect(node.hasFocus, isFalse);
      expect(tester.isFocusIn(_mic), isTrue);
      expect(tester.widget<FocusRing>(find.descendant(of: _mic, matching: find.byType(FocusRing))).show, isFalse);
      await finger.up();
    });

    testWidgets('the app removes the field at the start of the recording', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      var hasField = true;
      late StateSetter rebuild;
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return app(
              field: hasField ? _Field(node: node) : null,
              onStart: () => rebuild(() => hasField = false),
            );
          },
        ),
      );
      node.requestFocus();
      await tester.pump();
      final finger = await tester.hold();
      expect(find.byType(_Field), findsNothing);
      expect(tester.isFocusIn(_mic), isTrue);
      await tester.pump(_second);
      await finger.up();
      await tester.next();
      expect(app.events, ['start', 'send sound 1']);
    });

    testWidgets('it goes away during a recording, and it keeps its text and its state', (tester) async {
      await tester.pumpMono(app(form: MonoAudioRecorderForm.toggle, field: const _Field()));
      await tester.enterText(find.byType(EditableText), 'Good morning');
      final state = tester.state(find.byType(_Field));
      await tester.start();
      expect(find.semantics.byLabel('Message'), findsNothing);
      await tester.tab();
      await tester.tab();
      await tester.tab();
      expect(tester.isFocusIn(find.byType(_Field)), isFalse, reason: 'Tab does not go to the field');
      await tester.choose(_cancel);
      expect(find.text('Good morning'), findsOneWidget);
      await tester.start();
      await tester.pump(_second);
      await tester.choose(_send);
      expect(find.text('Good morning'), findsOneWidget);
      expect(tester.state(find.byType(_Field)), same(state));
    });
  });

  testWidgets('audio-recorder: Cancel during a slow end of the recording sends nothing', (tester) async {
    final end = app.microphone.end = Completer();
    await tester.pumpMono(app(form: MonoAudioRecorderForm.toggle));
    await tester.start();
    await tester.pump(_second);
    await tester.choose(_send);
    await tester.choose(_send);
    expect(app.microphone.calls, ['start', 'stop']);
    expect(_dot, findsOneWidget);
    await tester.choose(_cancel);
    end.complete();
    await tester.next();
    expect(app.events, ['start', 'cancel']);
    expect(app.microphone.calls, ['start', 'stop', 'cancel']);
  });

  testWidgets('audio-recorder: the theme, the direction, and the text size change during a hold', (tester) async {
    await tester.pumpMono(app());
    final finger = await tester.hold();
    for (final around in [
      const Around(brightness: Brightness.light),
      const Around(direction: TextDirection.rtl),
      const Around(textSize: 2),
      const Around(size: Windows.landscape),
    ]) {
      await tester.pumpMono(app(), around: around);
      expect(_dot, findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.pump(_second);
    await finger.up();
    await tester.next();
    expect(app.events, ['start', 'send sound 1']);
  });

  MonoAudioRecorder<String> recorder({
    MonoAudioRecorderForm form = MonoAudioRecorderForm.toggle,
    MonoAudioRecorderProblem? problem,
    Duration? maxDuration,
    Widget? field,
  }) => _App()(
    form: form,
    device: FakeMicrophone()..problem = problem == null ? null : MonoAudioRecorderException(problem),
    maxDuration: maxDuration,
    field: field,
    onOpenSettings: () {},
  );
  final samples = <String, WidgetBuilder>{
    'at rest': (_) => Column(
      children: [
        recorder(form: MonoAudioRecorderForm.hold),
        recorder(field: const _Field()),
      ],
    ),
    'hold': (_) => _Started(held: true, child: recorder(form: MonoAudioRecorderForm.hold)),
    'controls': (_) => _Started(child: recorder(form: MonoAudioRecorderForm.hold)),
    'stopped': (_) => _Started(
      child: recorder(maxDuration: const Duration(milliseconds: 600), field: const _Field()),
    ),
    'stopped hold': (_) => _Started(
      held: true,
      child: recorder(form: MonoAudioRecorderForm.hold, maxDuration: const Duration(milliseconds: 600)),
    ),
    'problem': (_) => _Started(child: recorder(problem: MonoAudioRecorderProblem.denied)),
    'problem with a field': (_) => _Started(
      child: recorder(
        form: MonoAudioRecorderForm.hold,
        problem: MonoAudioRecorderProblem.denied,
        field: const _Field(),
      ),
    ),
  };
  sizeTests('audio-recorder', samples);
  targetTests('audio-recorder', samples);
  contrastTests('audio-recorder', samples);
}

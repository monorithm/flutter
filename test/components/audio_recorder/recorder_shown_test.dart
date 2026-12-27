// The microphone is on only while the user sees the recorder. The recorder also takes the focus only then.
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/components/audio_recorder/recorder_shown.dart';

import '../../base/fake_microphone.dart';
import '../../common/mono_tester.dart';
import 'recorder_tester.dart';

const _toggle = MonoAudioRecorderForm.toggle;

/// The app tells why it needs the microphone, and then the system asks.
class _Explaining extends FakeMicrophone {
  _Explaining(this.explain);

  final Future<void> Function() explain;

  @override
  Future<void> start() async {
    await explain();
    await super.start();
  }
}

void main() {
  late RecorderApp app;
  late GlobalKey<NavigatorState> navigator;

  setUp(() {
    app = RecorderApp();
    navigator = GlobalKey();
    useTestClock();
  });

  /// A recording of one second in [page].
  Future<void> record(WidgetTester tester, Widget page, {Around around = const Around()}) async {
    await tester.pumpMono(page, around: around, navigatorKey: navigator, alignment: null);
    await tester.start();
    await tester.pump(second);
    expect(app.device.isOn, isTrue);
  }

  /// The microphone is off, and the user can send the recording after the return to the recorder.
  Future<void> expectStopped(WidgetTester tester, {required FutureOr<void> Function() back}) async {
    await tester.pump(const Duration(milliseconds: 200));
    await tester.next();
    expect(app.device.isOn, isFalse);
    await back();
    await tester.pumpAndSettle();
    expect(find.text(stoppedText), findsOneWidget);
    expect(app.events, ['start']);
    await tester.choose(sendButton);
    expect(app.events, ['start', 'send sound 1']);
  }

  group('audio-recorder/microphone-off: a recording stops, and the user decides later:', () {
    testWidgets('a dialog is above the recorder', (tester) async {
      await record(tester, app(form: _toggle));
      unawaited(navigator.currentState!.push(routeOf(const SizedBox(), isDialog: true)));
      await tester.pump();
      await expectStopped(tester, back: () => navigator.currentState!.pop());
    });

    testWidgets('a sheet is above the recorder, also when the recorder is in a second navigator', (tester) async {
      await record(tester, Navigator(onGenerateRoute: (_) => routeOf(app(form: _toggle))));
      unawaited(
        showMonoSheet<void>(
          context: navigator.currentContext!,
          title: 'Files',
          builder: (_) => const SizedBox(height: 100),
        ),
      );
      await tester.pump();
      await expectStopped(tester, back: () => navigator.currentState!.pop());
    });

    testWidgets('an other part of an IndexedStack takes its place', (tester) async {
      final part = ValueNotifier(0);
      addTearDown(part.dispose);
      await record(
        tester,
        ValueListenableBuilder(
          valueListenable: part,
          builder: (_, index, _) => IndexedStack(
            index: index,
            children: [
              app(form: _toggle),
              const SizedBox(),
            ],
          ),
        ),
      );
      part.value = 1;
      await tester.next();
      expect(app.device.isOn, isFalse, reason: 'It goes off immediately');
      await expectStopped(tester, back: () => part.value = 0);
    });

    testWidgets('an Offstage hides it', (tester) async {
      final isOff = ValueNotifier(false);
      addTearDown(isOff.dispose);
      await record(
        tester,
        ValueListenableBuilder(
          valueListenable: isOff,
          builder: (_, value, child) => Offstage(offstage: value, child: child),
          child: app(form: _toggle),
        ),
      );
      isOff.value = true;
      await tester.pump();
      await expectStopped(tester, back: () => isOff.value = false);
    });

    testWidgets('it scrolls away', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await record(
        tester,
        SingleChildScrollView(
          controller: scroll,
          child: Column(
            children: [
              app(form: _toggle),
              const SizedBox(height: 3000),
            ],
          ),
        ),
      );
      scroll.jumpTo(30);
      await tester.pump(second);
      expect(app.device.isOn, isTrue, reason: 'A part of the recorder shows');
      scroll.jumpTo(1000);
      await tester.pump();
      await expectStopped(tester, back: () => scroll.jumpTo(0));
    });
  });

  group('audio-recorder/microphone-off: no recording starts:', () {
    testWidgets('the app is not visible', (tester) async {
      final answer = app.device.answer = Completer();
      await tester.pumpMono(app(form: _toggle));
      await tester.start();
      tester.tellApp([AppLifecycleState.inactive, AppLifecycleState.hidden]);
      answer.complete();
      await tester.idle();
      expect(app.device.isOn, isFalse);
      expect(app.device.calls, ['start', 'cancel']);
      tester.tellApp([AppLifecycleState.inactive, AppLifecycleState.resumed]);
      await tester.next();
      expect(microphone, findsOneWidget);
      expect(app.events, isEmpty);
    });

    testWidgets('the app was not visible during the wait', (tester) async {
      final answer = app.device.answer = Completer();
      await tester.pumpMono(app(form: _toggle));
      await tester.start();
      tester.tellApp([
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      await tester.next();
      answer.complete();
      await tester.next();
      expect(app.device.isOn, isFalse, reason: 'The user does not expect it now');
    });

    for (final (name, isDialog) in [('page', false), ('dialog', true)]) {
      testWidgets('a $name is above the recorder', (tester) async {
        final answer = app.device.answer = Completer();
        await tester.pumpMono(app(form: _toggle), navigatorKey: navigator);
        await tester.start();
        unawaited(navigator.currentState!.push(routeOf(const SizedBox.expand(), isDialog: isDialog)));
        await tester.pump(second);
        answer.complete();
        await tester.next();
        expect(app.device.isOn, isFalse);
        expect(app.events, isEmpty);
      });
    }

    testWidgets('a dialog opens while the library makes the last recording', (tester) async {
      final end = app.device.end = Completer();
      await tester.pumpMono(app(form: _toggle), navigatorKey: navigator);
      await tester.start();
      await tester.pump(second);
      await tester.choose(sendButton);
      await tester.pump(doublePress);
      await tester.start();
      unawaited(navigator.currentState!.push(routeOf(const SizedBox(), isDialog: true)));
      await tester.pump(second);
      end.complete();
      await tester.next();
      expect(app.device.calls, ['start', 'stop'], reason: 'The microphone does not go on for a moment');
      expect(app.events, ['start', 'send sound 1']);
    });
  });

  group('audio-recorder/microphone-off: the user sees the recorder:', () {
    testWidgets('the question of the system makes the app inactive', (tester) async {
      final answer = app.device.answer = Completer();
      await tester.pumpMono(app(form: _toggle));
      await tester.start();
      tester.tellApp([AppLifecycleState.inactive]);
      answer.complete();
      await tester.idle();
      expect(app.device.isOn, isTrue);
    });

    testWidgets('only an app that is resumed or inactive is visible', (tester) async {
      await tester.pumpMono(app());
      final row = tester.element(find.byType(MonoAudioRecorder<String>));
      expect(isRecorderShown(row), isTrue, reason: 'The system did not tell a state');
      for (final (state, isVisible) in [
        (AppLifecycleState.inactive, true),
        (AppLifecycleState.hidden, false),
        (AppLifecycleState.paused, false),
        (AppLifecycleState.hidden, false),
        (AppLifecycleState.inactive, true),
        (AppLifecycleState.resumed, true),
      ]) {
        tester.tellApp([state]);
        expect(isRecorderShown(row), isVisible, reason: state.name);
      }
    });

    testWidgets('the app shows its own dialog before the question', (tester) async {
      final device = _Explaining(() => navigator.currentState!.push(routeOf(const SizedBox(), isDialog: true)));
      await tester.pumpMono(
        app(form: _toggle, device: device),
        navigatorKey: navigator,
      );
      await tester.start();
      await tester.pump(second);
      expect(device.calls, isEmpty);
      navigator.currentState!.pop();
      await tester.next();
      await tester.pump(second);
      expect(device.isOn, isTrue);
      expect(dot, findsOneWidget);
    });

    testWidgets('a menu of the page and a side sheet are open', (tester) async {
      final menu = MonoOverlayController();
      addTearDown(menu.dispose);
      late BuildContext place;
      await record(
        tester,
        Builder(
          builder: (context) {
            place = context;
            return Column(
              children: [
                app(form: _toggle),
                MonoMenu(
                  label: 'More',
                  controller: menu,
                  items: [MonoMenuItem(label: 'Attach a file', onSelected: () {})],
                  builder: (context, controller) => MonoButton(onPressed: controller.toggle, child: const Text('More')),
                ),
              ],
            );
          },
        ),
        around: const Around(size: Windows.desktop, density: MonoDensity.pointer),
      );
      menu.open();
      await tester.pump(second);
      await tester.pump(second);
      expect(find.text('Attach a file'), findsOneWidget);
      expect(app.device.isOn, isTrue);
      menu.close();
      await tester.pump(second);
      unawaited(showMonoSheet<void>(context: place, title: 'Files', builder: (_) => const Text('No files')));
      await tester.pump(second);
      await tester.pump(second);
      expect(find.text('No files'), findsOneWidget);
      expect(app.device.isOn, isTrue);
    });
  });

  group('audio-recorder/keyboard: the start does not take the focus', () {
    for (final (name, isDialog) in [('page', false), ('dialog', true)]) {
      testWidgets('from a $name above the recorder', (tester) async {
        final node = FocusNode(debugLabel: 'above');
        addTearDown(node.dispose);
        final answer = app.device.answer = Completer();
        await tester.pumpMono(app(form: _toggle), navigatorKey: navigator);
        await tester.start();
        final above = Focus(focusNode: node, autofocus: true, child: const SizedBox.expand());
        unawaited(navigator.currentState!.push(routeOf(above, isDialog: isDialog)));
        await tester.next();
        await tester.pump(second);
        expect(node.hasFocus, isTrue);
        answer.complete();
        await tester.next();
        expect(node.hasFocus, isTrue);
      });
    }

    testWidgets('from a page that stops a hold', (tester) async {
      final node = FocusNode(debugLabel: 'above');
      addTearDown(node.dispose);
      await tester.pumpMono(app(), navigatorKey: navigator);
      final finger = await tester.hold();
      await tester.pump(second);
      final above = Focus(focusNode: node, autofocus: true, child: const SizedBox.expand());
      unawaited(navigator.currentState!.push(routeOf(above)));
      await tester.pumpAndSettle();
      await tester.next();
      expect(node.hasFocus, isTrue);
      await finger.up();
    });

    testWidgets('from an open menu of the page, but it takes it next to a side sheet', (tester) async {
      final menu = MonoOverlayController();
      addTearDown(menu.dispose);
      final device = FakeMicrophone();
      var answer = device.answer = Completer();
      late BuildContext place;
      await tester.pumpMono(
        Builder(
          builder: (context) {
            place = context;
            return Column(
              children: [
                app(form: _toggle, device: device),
                MonoMenu(
                  label: 'More',
                  controller: menu,
                  items: [MonoMenuItem(label: 'Attach a file', onSelected: () {})],
                  builder: (context, controller) => MonoButton(onPressed: controller.toggle, child: const Text('More')),
                ),
              ],
            );
          },
        ),
        around: const Around(size: Windows.desktop, density: MonoDensity.pointer),
      );
      await tester.start();
      menu.open();
      await tester.pump(second);
      final focused = tester.focused;
      answer.complete();
      await tester.next();
      expect(dot, findsOneWidget);
      expect(tester.focused, focused);
      menu.close();
      await tester.pump(second);
      await tester.choose(cancelButton);

      answer = device.answer = Completer();
      await tester.pump(second);
      unawaited(showMonoSheet<void>(context: place, title: 'Files', builder: (_) => const Text('No files')));
      await tester.pumpAndSettle();
      await tester.start();
      answer.complete();
      await tester.next();
      expect(tester.isOnButton(sendButton), isTrue);
    });
  });
}

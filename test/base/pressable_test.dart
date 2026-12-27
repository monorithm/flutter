import 'dart:ui' show CheckedState, PointerDeviceKind, SemanticsAction, Tristate;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../common/common_tests.dart';

void main() {
  late PressState state;
  late int presses;

  Widget control({
    bool enabled = true,
    bool busy = false,
    bool target = true,
    PressRole role = PressRole.button,
    FocusNode? node,
    double side = 20,
    String? label = 'Save',
  }) => Pressable(
    source: 'button',
    label: label,
    focusNode: node,
    busy: busy,
    role: role,
    target: target,
    onPressed: enabled ? () => presses++ : null,
    builder: (context, value) {
      state = value;
      return FocusRing(
        show: value.ring,
        child: SizedBox.square(key: const Key('look'), dimension: side),
      );
    },
  );

  setUp(() => presses = 0);

  fingerAndMouse('a press gives one action and one moment', (tester, press) async {
    final moments = await tester.pumpMono(control());
    await press(find.byKey(const Key('look')));
    expect(presses, 1);
    expect(moments, [moment(MonoMoment.press, 'button')]);
  });

  testWidgets('the look is pressed from pointer down to pointer up', (tester) async {
    await tester.pumpMono(control());
    final finger = await tester.startGesture(tester.getCenter(find.byKey(const Key('look'))));
    await tester.pump();
    expect(state.pressed, isTrue);
    expect(presses, 0);
    await tester.pump(const Duration(milliseconds: 100));
    await finger.up();
    await tester.pump();
    expect(state.pressed, isFalse);
    expect(presses, 1);
  });

  testWidgets('a pointer can move on the control, and a release out of it does nothing', (tester) async {
    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      presses = 0;
      final moments = await tester.pumpMono(control(side: 100));
      final from = tester.getTopLeft(find.byKey(const Key('look'))) + const Offset(5, 5);
      final pointer = await tester.startGesture(from, kind: kind);
      await tester.pump(const Duration(milliseconds: 100));
      await pointer.moveBy(const Offset(80, 80));
      await tester.pump();
      expect(state.pressed, isTrue, reason: 'It is still on the control');
      await pointer.moveBy(const Offset(80, 0));
      await tester.pump();
      expect(state.pressed, isFalse, reason: 'It is out of the control');
      await pointer.moveBy(const Offset(-80, 0));
      await tester.pump();
      expect(state.pressed, isTrue);
      await pointer.up();
      await tester.pump();
      expect(presses, 1);
      final second = await tester.startGesture(from, kind: kind);
      await tester.pump(const Duration(milliseconds: 100));
      await second.moveBy(const Offset(0, 200));
      await second.up();
      await tester.pump();
      expect(presses, 1);
      expect(state.pressed, isFalse);
      expect(moments, hasLength(1));
    }
  });

  testWidgets('a control in a control gets the press, the long press, and the look alone', (tester) async {
    late PressState outer;
    var outerPresses = 0;
    var longPresses = 0;
    for (final innerEnabled in [true, false]) {
      presses = 0;
      final moments = await tester.pumpMono(
        Pressable(
          source: 'card',
          onPressed: () => outerPresses++,
          onLongPress: () => longPresses++,
          builder: (context, value) {
            outer = value;
            return SizedBox.square(
              key: const Key('outer'),
              dimension: 200,
              child: Center(child: control(enabled: innerEnabled)),
            );
          },
        ),
      );
      final finger = await tester.startGesture(tester.getCenter(find.byKey(const Key('look'))));
      await tester.pump(const Duration(milliseconds: 200));
      expect(state.pressed, innerEnabled);
      expect(outer.pressed, isFalse);
      await tester.pump(const Duration(seconds: 1));
      await finger.up();
      await tester.pumpAndSettle();
      expect(presses, innerEnabled ? 1 : 0);
      expect((outerPresses, longPresses), (0, 0));
      expect(moments, hasLength(innerEnabled ? 1 : 0));
    }
    await tester.tapAt(tester.getTopLeft(find.byKey(const Key('outer'))) + const Offset(5, 5));
    await tester.longPressAt(tester.getTopLeft(find.byKey(const Key('outer'))) + const Offset(5, 5));
    await tester.pumpAndSettle();
    expect((outerPresses, longPresses), (1, 1));
  });

  testWidgets('a control that goes away or gets disabled in a press does nothing', (tester) async {
    await tester.pumpMono(control());
    final finger = await tester.startGesture(tester.getCenter(find.byKey(const Key('look'))));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpMono(control(enabled: false));
    expect(state.pressed, isFalse);
    await finger.up();
    await tester.pumpMono(control());
    final second = await tester.startGesture(tester.getCenter(find.byKey(const Key('look'))));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpMono(const SizedBox());
    await second.up();
    await tester.pump(const Duration(seconds: 1));
    expect(presses, 0);
  });

  testWidgets('the look of a quick press shows for 100 ms, also in a list', (tester) async {
    await tester.pumpMono(ListView(children: [control(side: 60)]), alignment: null);
    await tester.tap(find.byKey(const Key('look')));
    await tester.pump();
    expect(presses, 1);
    expect(state.pressed, isTrue);
    await tester.pump(const Duration(milliseconds: 100));
    expect(state.pressed, isFalse);
  });

  testWidgets('a scroll cancels the press', (tester) async {
    final moments = await tester.pumpMono(
      ListView(children: [control(side: 60), for (var i = 0; i < 30; i++) const SizedBox(height: 60)]),
      alignment: null,
    );
    final finger = await tester.startGesture(tester.getCenter(find.byKey(const Key('look'))));
    await tester.pump(const Duration(milliseconds: 200));
    expect(state.pressed, isTrue);
    await finger.moveBy(const Offset(0, -60));
    await tester.pump();
    expect(state.pressed, isFalse);
    await finger.up();
    await tester.pumpAndSettle();
    expect(presses, 0);
    expect(moments, isEmpty);
  });

  testWidgets('a quick scroll that starts on the control never shows the pressed look, also not after it', (
    tester,
  ) async {
    final moments = await tester.pumpMono(
      ListView(children: [control(side: 60), for (var i = 0; i < 30; i++) const SizedBox(height: 60)]),
      alignment: null,
    );
    final finger = await tester.startGesture(tester.getCenter(find.byKey(const Key('look'))));
    // A finger moves a little in each frame. The press starts after 100 ms, and the scroll starts before it.
    for (final distance in [1.0, 3.0, 6.0, 12.0, 24.0]) {
      await tester.pump(const Duration(milliseconds: 8));
      await finger.moveBy(Offset(0, -distance));
      await tester.pump();
      expect(state.pressed, isFalse);
    }
    await finger.up();
    await tester.pumpAndSettle();
    expect(state.pressed, isFalse);
    expect(presses, 0);
    expect(moments, isEmpty);
  });

  testWidgets('in a list, a finger that leaves the control in the first 100 ms shows no pressed look', (tester) async {
    await tester.pumpMono(ListView(children: [control(side: 60, target: false)]), alignment: null);
    final center = tester.getCenter(find.byKey(const Key('look')));
    Future<bool> pressedAfter(Offset way) async {
      final finger = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 20));
      if (way != Offset.zero) await finger.moveBy(way);
      await tester.pump(const Duration(milliseconds: 100));
      final isPressed = state.pressed;
      await finger.up();
      await tester.pumpAndSettle();
      expect(state.pressed, isFalse);
      return isPressed;
    }

    // The list has the full width, and it takes only a movement up or down.
    final side = Offset(tester.getSize(find.byType(Pressable)).width, 0);
    expect(await pressedAfter(side), isFalse);
    expect(presses, 0);
    expect(await pressedAfter(Offset.zero), isTrue, reason: 'The next finger is new');
    expect(await pressedAfter(const Offset(4, 0)), isTrue);
    expect(presses, 2);
  });

  testWidgets('the pressed look ends with the key, also with a second key down or with the focus in the control', (
    tester,
  ) async {
    final inner = FocusNode();
    addTearDown(inner.dispose);
    await tester.pumpMono(
      Pressable(
        source: 'button',
        onPressed: () => presses++,
        builder: (context, value) {
          state = value;
          return Focus(focusNode: inner, child: const SizedBox.square(dimension: 60));
        },
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(state.pressed, isTrue);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(state.pressed, isFalse);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    inner.requestFocus();
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(state.pressed, isFalse);
    expect(presses, 2);
  });

  testWidgets('the target is 44 px for touch and 24 px for a pointer, and the look stays 20 px', (tester) async {
    for (final density in MonoDensity.values) {
      await tester.pumpMono(control(), around: Around(density: density));
      final side = density == MonoDensity.touch ? 44.0 : 24.0;
      expect(tester.getSize(find.byType(Pressable)), Size.square(side));
      expect(tester.getSize(find.byKey(const Key('look'))), const Size.square(20));
      await tester.tapAt(tester.getTopLeft(find.byType(Pressable)) + const Offset(1, 1));
      await tester.pump();
    }
    expect(presses, 2, reason: 'A press next to the look operates it');
  });

  testWidgets('Enter and Space press one time, also when the user holds the key', (tester) async {
    final moments = await tester.pumpMono(control());
    await tester.tab();
    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
      await tester.sendKeyDownEvent(key);
      await tester.sendKeyRepeatEvent(key);
      await tester.sendKeyRepeatEvent(key);
      await tester.pump();
      expect(state.pressed, isTrue);
      await tester.sendKeyUpEvent(key);
      await tester.pump();
      expect(state.pressed, isFalse);
    }
    expect(presses, 2);
    expect(moments, hasLength(2));
  });

  testWidgets('a directional pad and a game controller press as Enter does', (tester) async {
    await tester.pumpMono(control());
    await tester.tab();
    for (final key in [LogicalKeyboardKey.select, LogicalKeyboardKey.gameButtonA]) {
      await tester.sendKeyEvent(key);
      await tester.pump();
    }
    expect(presses, 2);
  });

  testWidgets('a link does not operate with Space', (tester) async {
    await tester.pumpMono(control(role: PressRole.link));
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(presses, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(presses, 1);
  });

  testWidgets('the ring shows for a key and not for a press', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpMono(control(node: node));
    await tester.click(find.byKey(const Key('look')));
    await tester.pump();
    expect(node.hasFocus, isTrue, reason: 'A mouse press moves the focus');
    expect(state.ring, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(state.ring, isTrue, reason: 'A key shows the ring of the control with the focus');
    node.unfocus();
    await tester.pump();
    await tester.tab();
    expect(state.ring, isTrue);
  });

  testWidgets('Back and the volume buttons of a phone do not show the ring', (tester) async {
    await tester.pumpMono(control());
    await tester.click(find.byKey(const Key('look')));
    for (final key in [LogicalKeyboardKey.goBack, LogicalKeyboardKey.audioVolumeUp, LogicalKeyboardKey.shiftLeft]) {
      // Android has no USB code for Back, thus the test gives a key that it has.
      await tester.sendKeyEvent(key, physicalKey: PhysicalKeyboardKey.audioVolumeUp);
      await tester.pump();
      expect(state.focused, isTrue);
      expect(state.ring, isFalse, reason: key.debugName);
    }
  });

  testWidgets('a screen reader can move the focus, but not on iOS', (tester) async {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      debugDefaultTargetPlatformOverride = platform;
      await tester.pumpMono(control());
      expect(
        tester.semanticsOf(find.byType(Pressable)).hasAction(SemanticsAction.focus),
        platform == TargetPlatform.android,
      );
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('a control that gets a different focus node keeps the focus and tells no change', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpMono(control());
    await tester.tab();
    expect((state.focused, state.ring), (true, true));
    await tester.pumpMono(control(node: node));
    await tester.pumpAndSettle();
    expect(node.hasPrimaryFocus, isTrue);
    expect((state.focused, state.ring), (true, true));
    await tester.pumpMono(control());
    await tester.pumpAndSettle();
    expect(node.hasFocus, isFalse);
    expect((state.focused, state.ring), (true, true));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(presses, 1);
  });

  testWidgets('a control that takes the place of a different one with the same node shows the ring', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpMono(
      KeyedSubtree(
        key: const Key('a'),
        child: control(node: node),
      ),
    );
    await tester.tab();
    await tester.pumpMono(
      KeyedSubtree(
        key: const Key('b'),
        child: control(node: node),
      ),
    );
    await tester.pumpAndSettle();
    expect(node.hasPrimaryFocus, isTrue);
    expect((state.focused, state.ring), (true, true));
  });

  testWidgets('a control that gets a node with no focus shows no ring', (tester) async {
    final node = FocusNode(canRequestFocus: false);
    addTearDown(node.dispose);
    final changes = <bool>[];
    Widget page(FocusNode? node) => Pressable(
      source: 'button',
      focusNode: node,
      canRequestFocus: node == null,
      onFocusChange: changes.add,
      onPressed: () {},
      builder: (_, value) {
        state = value;
        return const SizedBox.square(dimension: 20);
      },
    );
    await tester.pumpMono(page(null));
    await tester.tab();
    expect(changes, [true]);
    await tester.pumpMono(page(node));
    await tester.pumpAndSettle();
    expect((state.focused, state.ring), (false, false));
    expect(changes, [true, false]);
  });

  testWidgets('a finger that leaves the control in the first 100 ms and stays there shows no pressed look', (
    tester,
  ) async {
    await tester.pumpMono(control());
    final finger = await tester.startGesture(tester.getCenter(find.byKey(const Key('look'))));
    await tester.pump(const Duration(milliseconds: 20));
    expect(state.pressed, isTrue);
    await finger.moveBy(const Offset(0, 200));
    await tester.pump(const Duration(milliseconds: 200));
    expect(state.pressed, isFalse);
    await finger.moveBy(const Offset(0, -200));
    await tester.pump();
    expect(state.pressed, isTrue);
    await finger.up();
    await tester.pumpAndSettle();
    expect(presses, 1);
  });

  testWidgets('an option of a group is also selected for iOS and macOS, which do not read its check', (tester) async {
    for (final (platform, isOn, isSelected) in [
      (TargetPlatform.iOS, true, Tristate.isTrue),
      (TargetPlatform.iOS, false, Tristate.isFalse),
      (TargetPlatform.macOS, true, Tristate.isTrue),
      (TargetPlatform.android, true, Tristate.none),
    ]) {
      debugDefaultTargetPlatformOverride = platform;
      for (final inGroup in [true, null]) {
        await tester.pumpMono(
          Pressable(
            source: 'button',
            label: 'Large',
            inGroup: inGroup,
            checked: isOn,
            onPressed: () {},
            builder: (_, _) => const SizedBox.square(dimension: 20),
          ),
        );
        final flags = tester.semanticsOf(find.byType(Pressable)).flagsCollection;
        expect(flags.isSelected, inGroup == null ? Tristate.none : isSelected, reason: '$platform $isOn $inGroup');
        expect(flags.isChecked, isOn ? CheckedState.isTrue : CheckedState.isFalse);
      }
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('a finger does not move the focus', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpMono(control(node: node));
    await tester.tap(find.byKey(const Key('look')), kind: PointerDeviceKind.touch);
    await tester.pump();
    expect(node.hasFocus, isFalse);
  });

  testWidgets('a disabled control and a busy control keep the focus and do nothing', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    var parent = 0;
    Widget page({required bool enabled, required bool busy}) => GestureDetector(
      onTap: () => parent++,
      child: control(node: node, enabled: enabled, busy: busy),
    );
    final moments = await tester.pumpMono(page(enabled: true, busy: false));
    await tester.tab();
    expect(node.hasPrimaryFocus, isTrue);
    for (final (enabled, busy) in [(false, false), (true, true)]) {
      await tester.pumpMono(
        page(enabled: enabled, busy: busy),
        moments: moments,
      );
      expect(node.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.tap(find.byKey(const Key('look')));
      await tester.pump();
      expect(state.enabled, enabled);
      expect(state.busy, busy);
      expect(tester.semanticsOf(find.byType(Pressable)).flagsCollection.isEnabled.toBoolOrNull(), enabled);
    }
    expect(presses, 0);
    expect(moments, isEmpty);
    expect(parent, 0, reason: 'The control around it gets no press');
  });

  testWidgets('hover shows only for a mouse', (tester) async {
    await tester.pumpMono(control());
    expect(state.hovered, isFalse);
    await tester.hover(find.byKey(const Key('look')));
    expect(state.hovered, isTrue);
  });

  testWidgets('a screen reader gets the role, the name, and the action', (tester) async {
    await tester.pumpMono(control());
    expect(
      tester.getSemantics(find.byType(Pressable)),
      isSemantics(label: 'Save', isButton: true, isEnabled: true, hasTapAction: true, isFocusable: true),
    );
    tester.semantics.tap(find.semantics.byLabel('Save'));
    expect(presses, 1);
  });
}

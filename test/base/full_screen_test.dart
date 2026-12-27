import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/anchored_surface.dart';
import 'package:monorithm_ui/src/base/full_screen.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/text_field/text_field.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';

import '../common/common_tests.dart';
import '../common/mac_text_input.dart';

void main() {
  late MonoOverlayController controller;
  setUp(() => controller = MonoOverlayController());

  Widget button(String label, VoidCallback onPressed, [FocusNode? node]) => Pressable(
    source: 'button',
    onPressed: onPressed,
    focusNode: node,
    builder: (context, state) => SizedBox(width: 160, height: 48, child: Text(label)),
  );
  Widget screen({FocusNode? first, String text = 'Content'}) => ControlledScreen(
    controller: controller,
    source: 'notification-list',
    label: 'Sample',
    initialFocusNode: first,
    builder: (context) => Column(children: [Text(text), button('One', () {}), button('Two', controller.close, first)]),
    child: button('Trigger', controller.open),
  );
  const around = Around(size: Windows.phone, padding: EdgeInsets.fromLTRB(4, 40, 8, 30));

  testWidgets('fills the window, keeps the content in the safe area, and gives the focus back', (tester) async {
    addTearDown(controller.dispose);
    final first = FocusNode();
    addTearDown(first.dispose);
    final moments = await tester.pumpMono(screen(first: first), around: around);
    await tester.tab();
    for (final close in [
      () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
      tester.systemBack,
      () => tester.tap(find.text('Two')),
    ]) {
      moments.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(first.hasPrimaryFocus, isTrue);
      final fill = find.ancestor(of: find.text('Content'), matching: find.byType(ColoredBox)).first;
      expect(tester.getRect(fill), Offset.zero & Windows.phone);
      expect(tester.getRect(find.byType(Column).last).top, 40);
      expect(tester.getRect(find.byType(Column).last).bottom, Windows.phone.height - 30);
      await close();
      await tester.pumpAndSettle();
      expect(find.text('Content'), findsNothing);
      expect(controller.isOpen, isFalse);
      expect(Focus.of(tester.element(find.text('Trigger'))).hasPrimaryFocus, isTrue);
      expect(moments.map((event) => event.moment).where((moment) => moment != MonoMoment.press), [
        MonoMoment.open,
        MonoMoment.close,
      ]);
    }
  });

  testWidgets('a controller that is open at the start opens it, and a new content shows at once', (tester) async {
    addTearDown(controller.dispose);
    controller.open();
    await tester.pumpMono(screen(), around: around);
    await tester.pumpAndSettle();
    expect(find.text('Content'), findsOneWidget);
    await tester.pumpMono(screen(text: 'New content'), around: around);
    await tester.pumpAndSettle();
    expect(find.text('New content'), findsOneWidget);
  });

  testWidgets('on macOS, Tab goes round the text fields of the screen, also from an input method', (tester) async {
    addTearDown(controller.dispose);
    await tester.pumpMono(
      ControlledScreen(
        controller: controller,
        source: 'sample',
        label: 'Sample',
        builder: (context) => Column(
          children: [
            button('One', () {}),
            for (final label in ['Name', 'City']) MonoTextField(label: label),
          ],
        ),
        child: button('Trigger', controller.open),
      ),
      around: around,
    );
    controller.open();
    await tester.pumpAndSettle();
    for (final byCommand in [false, true]) {
      focusIn(tester, find.byType(EditableText).first);
      await tester.pump();
      expect(await tester.wayOfTab(byCommand: byCommand), ['City', 'button', 'Name']);
      // The focus is at the city again.
      expect(await tester.wayOfTab(back: true, byCommand: byCommand), ['Name', 'button', 'City']);
    }
  }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));

  testWidgets('the second press of a quick double press on the control does nothing', (tester) async {
    addTearDown(controller.dispose);
    var presses = 0;
    // The first button of the surface is at the place of the control.
    Widget screen() => ControlledScreen(
      controller: controller,
      source: 'notification-list',
      label: 'Sample',
      builder: (context) => Center(child: button('Item', () => presses++)),
      child: button('Trigger', controller.open),
    );
    await tester.pumpMono(screen(), around: around);
    final place = tester.getCenter(find.text('Trigger'));
    for (final (wait, count) in [(10, 0), (120, 0), (280, 0), (310, 1)]) {
      presses = 0;
      await tester.tapAt(place);
      await tester.pump();
      await tester.pump(Duration(milliseconds: wait));
      expect(find.text('Item'), findsOneWidget);
      await tester.tapAt(place);
      await tester.pumpAndSettle();
      expect(presses, count, reason: '$wait ms');
      // After the motion, the surface takes each press.
      await tester.tapAt(place);
      expect(presses, count + 1);
      controller.close();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('with reduced motion, the time after the opening does not change', (tester) async {
    addTearDown(controller.dispose);
    await tester.pumpMono(screen(), around: around.copyWith(reducedMotion: true));
    final place = tester.getCenter(find.text('Trigger'));
    await tester.tapAt(place);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Two'), warnIfMissed: false);
    await tester.pump();
    expect(controller.isOpen, isTrue);
    await tester.pump(const Duration(milliseconds: 110));
    await tester.tap(find.text('Two'));
    await tester.pumpAndSettle();
    expect(controller.isOpen, isFalse);
  });

  testWidgets('gives close for each cause: the app closes it below a dialog, or removes its control', (tester) async {
    addTearDown(controller.dispose);
    final moments = await tester.pumpMono(screen(), around: around);
    final navigator = Navigator.of(tester.element(find.text('Trigger')), rootNavigator: true);
    controller.open();
    await tester.pumpAndSettle();
    unawaited(
      navigator.push(
        PageRouteBuilder<void>(opaque: false, pageBuilder: (_, _, _) => const Center(child: Text('Above'))),
      ),
    );
    await tester.pumpAndSettle();
    controller.close();
    await tester.pumpAndSettle();
    expect(find.text('Content'), findsNothing);
    expect(find.text('Above'), findsOneWidget);
    expect(moments.map((event) => event.moment), [MonoMoment.open, MonoMoment.close]);
    navigator.pop();
    await tester.pumpAndSettle();
    moments.clear();
    controller.open();
    await tester.pumpAndSettle();
    await tester.pumpMono(const SizedBox(), around: around, moments: moments);
    await tester.pumpAndSettle();
    expect(find.text('Content'), findsNothing);
    expect(moments.map((event) => event.moment), [MonoMoment.open, MonoMoment.close]);
  });

  testWidgets('a control that goes away in the exit motion gives close one time', (tester) async {
    addTearDown(controller.dispose);
    final moments = await tester.pumpMono(screen(), around: around);
    controller.open();
    await tester.pumpAndSettle();
    controller.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.text('Content'), findsOneWidget);
    await tester.pumpMono(const SizedBox(), around: around, moments: moments);
    await tester.pumpAndSettle();
    expect(find.text('Content'), findsNothing);
    expect(moments.map((event) => event.moment), [MonoMoment.open, MonoMoment.close]);
  });

  testWidgets('goes away together with its control', (tester) async {
    await tester.pumpMono(screen(), around: around);
    controller.open();
    await tester.pumpAndSettle();
    await tester.pumpMono(const SizedBox(), around: around);
    controller.dispose();
    await tester.pumpAndSettle();
    expect(find.text('Content'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

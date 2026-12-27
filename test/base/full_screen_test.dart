import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/anchored_surface.dart';
import 'package:monorithm_ui/src/base/full_screen.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';

import '../common/common_tests.dart';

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

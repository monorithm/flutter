import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/components/toast/toast_item.dart';

import '../../common/common_tests.dart';

void main() {
  for (final (name, around) in [
    ('a phone with a tab bar', const Around()),
    ('a tablet with a rail', const Around(size: Size(834, 800))),
    ('a computer with a sidebar', const Around(size: Size(1200, 800), density: MonoDensity.pointer)),
  ]) {
    testWidgets('toast/keyboard: in an app shell, the toasts come after the last control of the app ($name)', (
      tester,
    ) async {
      final page = GlobalKey();
      await tester.pumpMono(
        MonoAppShell(
          label: 'Shop',
          currentIndex: 0,
          onSelected: (_) {},
          groups: const [
            MonoDestinationGroup(
              label: 'Sell',
              destinations: [
                MonoDestination(label: 'Overview', icon: MonoIcon(MonoIcons.chart)),
                MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.box)),
                MonoDestination(label: 'Messages', icon: MonoIcon(MonoIcons.message)),
              ],
            ),
          ],
          builder: (context, index) => Column(
            key: page,
            children: [
              MonoButton(onPressed: () {}, child: const Text('First')),
              MonoButton(onPressed: () {}, child: const Text('Last')),
            ],
          ),
        ),
        around: around,
        alignment: null,
      );
      FocusNode focused() => FocusManager.instance.primaryFocus!;
      bool isInToast() => focused().context!.findAncestorWidgetOfExactType<ToastItem>() != null;
      // The sequence of the app with no toast.
      final app = <FocusNode>[];
      for (var i = 0; i < 40; i++) {
        await tester.tab();
        if (app.contains(focused())) break;
        app.add(focused());
      }
      expect(app.length, greaterThan(3));
      final first = app.indexOf(focused());
      expect(first, 0, reason: 'The sequence goes around');
      MonoToasts.of(page.currentContext!).show(
        tone: MonoToastTone.success,
        title: 'Saved',
        action: MonoToastAction(label: 'Undo', onPressed: () {}),
      );
      await tester.pumpAndSettle();
      app.last.requestFocus();
      await tester.pump();
      for (var i = 0; i < 2; i++) {
        await tester.tab();
        expect(isInToast(), isTrue, reason: 'Tab $i from ${app.last}');
      }
      for (final node in app) {
        await tester.tab();
        expect(focused(), node);
      }
      app.first.requestFocus();
      await tester.pump();
      for (var i = 0; i < 2; i++) {
        await tester.tab(back: true);
        expect(isInToast(), isTrue, reason: 'Shift and Tab $i');
      }
      for (final node in app.reversed) {
        await tester.tab(back: true);
        expect(focused(), node);
      }
    });
  }
}

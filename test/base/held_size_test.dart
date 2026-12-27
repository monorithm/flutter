import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/held_size.dart';

import '../common/common_tests.dart';

void main() {
  testWidgets('the content that does not show gives only its size', (tester) async {
    var presses = 0;
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpMono(
      HeldSize(
        others: [
          GestureDetector(
            onTap: () => presses++,
            child: Focus(
              focusNode: node,
              child: const SizedBox(width: 200, height: 80, child: Text('Save')),
            ),
          ),
          const SizedBox(width: 40, height: 120),
        ],
        child: const Text('Save'),
      ),
    );
    expect(tester.getSize(find.byType(HeldSize)), const Size(200, 120));
    // The finder of a test sees one text, and it is the text on the screen.
    expect(find.text('Save'), findsOneWidget);
    expect(find.text('Save', skipOffstage: false), findsNWidgets(2));
    expect(tester.getCenter(find.text('Save')), tester.getCenter(find.byType(HeldSize)));
    expect(find.bySemanticsLabel('Save'), findsOneWidget);
    await tester.tapAt(tester.getTopLeft(find.byType(HeldSize)) + const Offset(10, 30));
    node.requestFocus();
    await tester.pump();
    expect((presses, node.hasFocus), (0, false));
  });

  testWidgets('a test finds each destination of an app by its text, one time, in each window', (tester) async {
    for (final size in [Windows.phone, Windows.tablet, Windows.desktop]) {
      final selected = <int>[];
      await tester.pumpWidget(const SizedBox());
      await tester.pumpMono(
        MonoAppShell(
          label: 'Main',
          groups: const [
            MonoDestinationGroup(
              destinations: [
                MonoDestination(label: 'Home', icon: MonoIcon(MonoIcons.user)),
                MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.box)),
                MonoDestination(label: 'Photos', icon: MonoIcon(MonoIcons.image)),
              ],
            ),
          ],
          currentIndex: 0,
          onSelected: selected.add,
          builder: (_, _) => const SizedBox(),
        ),
        around: Around(size: size),
      );
      expect(find.text('Orders'), findsOneWidget, reason: '$size');
      await tester.tap(find.text('Orders'));
      expect(selected, [1], reason: '$size');
    }
  });
}

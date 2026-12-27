import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/directed_text.dart';

import '../common/lost_signs.dart';
import '../common/mono_tester.dart';

void main() {
  const text = 'The money of the order goes back: \u2212\$300.00 on March 4';

  testWidgets('a line does not end between the minus sign and its number, at each width', (tester) async {
    var lines = 0;
    for (var width = 120.0; width < 420; width += 2) {
      await tester.pumpMono(SizedBox(width: width, child: const DirectedText(text)), settle: false);
      expect(lostSigns(tester), isEmpty, reason: '$width px');
      // The usual text does it at some of the widths, thus the test finds the error.
      await tester.pumpMono(SizedBox(width: width, child: const Text(text)), settle: false);
      if (lostSigns(tester).isNotEmpty) lines++;
    }
    expect(lines, greaterThan(0));
  });

  testWidgets('a test, a screen reader, and a copy get the text with no mark', (tester) async {
    final copies = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copies.add((call.arguments as Map)['text'] as String);
        return null;
      });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpMono(
      SelectableRegion(focusNode: node, selectionControls: emptyTextSelectionControls, child: const DirectedText(text)),
    );
    expect(find.text(text), findsOneWidget);
    expect(find.bySemanticsLabel(text), findsOneWidget);
    // A container in a selection area gets its place there in the next frame.
    tester.binding.scheduleFrame();
    await tester.pump();
    final region = tester.state<SelectableRegionState>(find.byType(SelectableRegion))..selectAll();
    await tester.pump();
    region.contextMenuButtonItems.firstWhere((item) => item.type == ContextMenuButtonType.copy).onPressed!();
    expect(copies.single, text.replaceAll('\u2212', '-'));
  });

  testWidgets('a label of the component replaces the text for a screen reader', (tester) async {
    await tester.pumpMono(const DirectedText(text, semanticLabel: 'A refund'));
    expect(find.bySemanticsLabel('A refund'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('money')), findsNothing);
  });
}

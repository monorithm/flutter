import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/plain_copy.dart';

import '../common/mono_tester.dart';

void main() {
  testWidgets('plain-copy: a copy of a negative number has a hyphen', (tester) async {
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
      SelectableRegion(
        focusNode: node,
        selectionControls: emptyTextSelectionControls,
        child: const PlainCopy(child: Text('\u2212\$5.00', textDirection: TextDirection.ltr)),
      ),
    );
    final region = tester.state<SelectableRegionState>(find.byType(SelectableRegion))..selectAll();
    await tester.pump();
    region.contextMenuButtonItems.firstWhere((item) => item.type == ContextMenuButtonType.copy).onPressed!();
    await tester.pump();
    expect(copies, ['-\$5.00']);
    await tester.pumpMono(const PlainCopy(child: Text('\u2212\$5.00')));
    expect(tester.takeException(), isNull);
  });
}

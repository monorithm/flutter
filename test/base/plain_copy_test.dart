import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/plain_copy.dart';

import '../common/mono_tester.dart';

void main() {
  /// The text on the clipboard after the user selects all of [child] and copies it.
  Future<String> copyOf(WidgetTester tester, Widget child) async {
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
      SelectableRegion(key: UniqueKey(), focusNode: node, selectionControls: emptyTextSelectionControls, child: child),
    );
    // A container in a selection area gets its place there in the next frame.
    tester.binding.scheduleFrame();
    await tester.pump();
    final region = tester.state<SelectableRegionState>(find.byType(SelectableRegion))..selectAll();
    await tester.pump();
    region.contextMenuButtonItems.firstWhere((item) => item.type == ContextMenuButtonType.copy).onPressed!();
    await tester.pump();
    return copies.single;
  }

  testWidgets('plain-copy: a copy of a negative number has a hyphen', (tester) async {
    const text = PlainCopy(child: Text('\u2212\$5.00', textDirection: TextDirection.ltr));
    expect(await copyOf(tester, text), '-\$5.00');
    // With no selection area, the text has no change.
    await tester.pumpMono(const PlainCopy(child: Text('\u2212\$5.00')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('plain-copy: a copy of a phone number and of an amount has normal spaces', (tester) async {
    const locale = Locale('fr', 'FR');
    final phone = MonoPhoneField.format('+4930123456', locale: locale);
    final amount = MonoMoney.formatMinor(-123450, 'EUR', locale: locale);
    expect([phone, amount], everyElement(contains(RegExp('[\u00a0\u202f]'))));
    expect(await copyOf(tester, PlainCopy(child: Text(phone))), '+49 30 123456');
    expect(await copyOf(tester, PlainCopy(child: Text(amount))), '-1 234,50');
    // The value in a list of the package.
    final list = MonoKeyValueList(items: [MonoKeyValueItem('Phone', phone)]);
    expect(await copyOf(tester, list), contains('+49 30 123456'));
  });
}

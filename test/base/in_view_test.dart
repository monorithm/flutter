import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../common/common_tests.dart';

void main() {
  final fields = <String, Widget>{
    'a text field': const MonoTextField(label: 'Note'),
    'a number with a bar above the keyboard': const MonoTextField(label: 'Price', type: MonoTextFieldType.amount),
    'a code entry': const MonoCodeEntry(),
    'a part of an address with suggestions': MonoAddressField(
      label: 'Address',
      formats: [
        MonoAddressFieldFormat(
          country: 'GH',
          parts: [
            MonoAddressFieldPart(part: 'city', label: 'City', suggestions: (_) => const ['Accra', 'Tema']),
          ],
          lines: const [],
        ),
      ],
    ),
  };

  for (final MapEntry(key: name, value: field) in fields.entries) {
    testWidgets('$name from outside the window comes above the open keyboard with the focus', (tester) async {
      for (final isAbove in [true, false]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpMono(
          SingleChildScrollView(
            child: Column(children: [const SizedBox(height: 1400), field, const SizedBox(height: 1400)]),
          ),
          alignment: null,
          around: const Around(keyboard: 300),
        );
        final page = Scrollable.of(tester.element(find.byWidget(field))).position;
        page.jumpTo(isAbove ? page.maxScrollExtent : 0);
        await tester.pumpAndSettle();
        tester.widget<EditableText>(find.byType(EditableText).last).focusNode.requestFocus();
        await tester.pumpAndSettle();
        // Of an address, only the part with the focus and its suggestions.
        final last = find.text('Tema');
        final place = last.evaluate().isEmpty
            ? tester.getRect(find.byWidget(field))
            : tester.getRect(find.byType(EditableText).last).expandToInclude(tester.getRect(last));
        expect(place.top, greaterThanOrEqualTo(0), reason: 'The field was ${isAbove ? 'above' : 'below'}');
        expect(place.bottom, lessThanOrEqualTo(844 - 300), reason: 'The field was ${isAbove ? 'above' : 'below'}');
      }
    }, variant: const TargetPlatformVariant({TargetPlatform.iOS, TargetPlatform.android}));

    testWidgets('$name comes back into view only when the page has less space or a new size', (tester) async {
      await tester.pumpMono(
        SingleChildScrollView(
          child: Column(children: [const SizedBox(height: 500), field, const SizedBox(height: 1400)]),
        ),
        alignment: null,
        around: const Around(keyboard: 280),
      );
      final text = find.byType(EditableText).last;
      final page = Scrollable.of(tester.element(find.byWidget(field))).position;
      Future<void> scrollToEnd() async {
        page.jumpTo(page.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(tester.getRect(text).bottom, lessThan(0));
      }

      await tester.showKeyboard(text);
      await tester.pumpAndSettle();
      await scrollToEnd();
      // An iPhone sends the message with no change during a scroll.
      for (var i = 0; i < 3; i++) {
        tester.platformDispatcher.onMetricsChanged!();
        await tester.pumpAndSettle();
      }
      expect(page.pixels, page.maxScrollExtent);
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      await tester.pumpAndSettle();
      expect(page.pixels, page.maxScrollExtent, reason: 'a lower keyboard');

      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(tester.getRect(text).top, greaterThan(0));
      expect(tester.getRect(text).bottom, lessThan(844 - 300), reason: 'a higher keyboard');

      await scrollToEnd();
      tester.view
        ..physicalSize = Windows.landscape
        ..viewInsets = const FakeViewPadding(bottom: 200);
      await tester.pumpAndSettle();
      expect(tester.getRect(text).top, greaterThan(0));
      expect(tester.getRect(text).bottom, lessThan(390 - 200), reason: 'a window in landscape');
    }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));
  }
}

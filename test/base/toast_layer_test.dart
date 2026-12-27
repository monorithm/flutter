import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/app/mono_page_route.dart';
import 'package:monorithm_ui/src/app/toast_layer.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';

import '../common/common_tests.dart';

void main() {
  testWidgets('the toasts are above a page and a dialog, and below a tooltip', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    var presses = 0;
    await tester.pumpMono(
      GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => presses++, child: const SizedBox.expand()),
      alignment: null,
      navigatorKey: navigatorKey,
    );
    navigatorKey.currentState!.push(
      RawDialogRoute<void>(
        pageBuilder: (_, _, _) => Column(
          children: [
            const Text('dialog'),
            MonoIconButton(icon: const MonoIcon(MonoIcons.close), label: 'tip', onPressed: () {}),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.text('dialog'));
    ToastLayer.maybeOf(context)!.host = (_) => const Align(alignment: Alignment.bottomRight, child: Text('toast'));
    await tester.hover(find.byType(MonoIconButton));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    final texts = find.byType(Text).evaluate().map((element) => (element.widget as Text).data);
    expect(texts.toList(), ['dialog', 'toast', 'tip']);
    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(100, 100));
    expect(presses, 1, reason: 'A place with no toast lets a press go to the page');
  });

  testWidgets('the bars and the side sheets reserve their space while they show', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    Future<void> show({double? sheet}) => tester.pumpMono(
      Column(
        children: [
          const ToastSpace(bottom: 56, child: Text('bar')),
          if (sheet != null) ToastSpace(end: sheet, child: const Text('sheet')),
        ],
      ),
      navigatorKey: navigatorKey,
      alignment: null,
    );
    await show();
    final layer = ToastLayer.maybeOf(tester.element(find.text('bar')))!;
    expect(layer.space.value, const EdgeInsetsDirectional.only(bottom: 56));
    await show(sheet: 400);
    expect(layer.space.value, const EdgeInsetsDirectional.only(bottom: 56, end: 400));
    await show();
    expect(layer.space.value, const EdgeInsetsDirectional.only(bottom: 56));

    // Below a full page, the bar does not count. Below a dialog, it does.
    navigatorKey.currentState!.push(MonoPageRoute<void>(builder: (_) => const Text('two')));
    await tester.pumpAndSettle();
    expect(layer.space.value, EdgeInsetsDirectional.zero);
    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(layer.space.value, const EdgeInsetsDirectional.only(bottom: 56));
    navigatorKey.currentState!.push(RawDialogRoute<void>(pageBuilder: (_, _, _) => const Text('dialog')));
    await tester.pumpAndSettle();
    expect(layer.space.value, const EdgeInsetsDirectional.only(bottom: 56));
  });

  testWidgets('a bottom sheet gives its place while it shows', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    const place = SheetPlace(sheet: Rect.fromLTRB(0, 422, 390, 844), footerTop: 784, keyboard: 0, isWhole: false);
    SheetPlace? now = place;
    Future<void> show({bool hasSheet = true}) => tester.pumpMono(
      Column(
        children: [
          const ToastSpace(child: Text('page')),
          if (hasSheet) ToastSpace(sheet: () => now, child: const Text('sheet')),
        ],
      ),
      navigatorKey: navigatorKey,
      alignment: null,
    );
    await show();
    final layer = ToastLayer.maybeOf(tester.element(find.text('page')))!;
    expect(layer.space.value, EdgeInsetsDirectional.zero);
    expect(layer.sheets, [place]);
    now = null;
    expect(layer.sheets, isEmpty, reason: 'The sheet goes out');
    now = place;

    // Below a full page, the sheet does not count. Below a dialog, it does.
    navigatorKey.currentState!.push(MonoPageRoute<void>(builder: (_) => const Text('two')));
    await tester.pumpAndSettle();
    expect(layer.sheets, isEmpty);
    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    navigatorKey.currentState!.push(RawDialogRoute<void>(pageBuilder: (_, _, _) => const Text('dialog')));
    await tester.pumpAndSettle();
    expect(layer.sheets, [place]);
    await show(hasSheet: false);
    expect(layer.sheets, isEmpty);
  });
}

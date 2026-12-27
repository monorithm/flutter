import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/common_tests.dart';

const _phone = Around();
const _wide = Around(size: Size(1440, 900), density: MonoDensity.pointer);

void main() {
  Widget page({double height = 200, double? maxWidth, bool hasBar = true}) => MonoPageBody(
    appBar: const MonoAppBar.detail(title: 'Woven bag'),
    actionBar: hasBar
        ? MonoActionBar(
            primary: MonoButton(variant: MonoButtonVariant.primary, onPressed: () {}, child: const Text('Buy')),
          )
        : null,
    maxWidth: maxWidth,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(key: ValueKey('content'), height: 20),
        SizedBox(height: height),
        const Text('Last line'),
      ],
    ),
  );
  final content = find.byKey(const ValueKey('content'));
  final buy = find.widgetWithText(MonoButton, 'Buy');

  testWidgets('the actions stay at the bottom edge, in line with the content', (tester) async {
    await tester.pumpMono(page(height: 2000), around: _phone, alignment: null);
    await tester.pumpAndSettle();
    final place = tester.getRect(buy);
    expect(place.left, 16);
    expect(place.right, tester.getRect(content).right);
    expect(place.bottom, _phone.size.height - 16);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(tester.getRect(buy), place);
    expect(tester.getRect(find.text('Last line')).bottom, lessThan(place.top));
  });

  testWidgets('the actions go above the on-screen keyboard', (tester) async {
    await tester.pumpMono(page(), around: _phone, alignment: null);
    tester.view.viewInsets = FakeViewPadding(bottom: 300 * tester.view.devicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.getRect(buy).bottom, lessThanOrEqualTo(_phone.size.height - 300));
  });

  testWidgets('a narrow column is in the middle of a wide window, and it keeps the margin in a small one', (
    tester,
  ) async {
    for (final hasBar in [true, false]) {
      await tester.pumpMono(page(maxWidth: 560, hasBar: hasBar), around: _wide, alignment: null);
      await tester.pumpAndSettle();
      expect(tester.getSize(content).width, 560);
      expect(tester.getCenter(content).dx, 720);
      if (hasBar) expect(tester.getRect(buy).right, 720 + 280);
      await tester.pumpMono(page(maxWidth: 560, hasBar: hasBar), around: _phone, alignment: null);
      await tester.pumpAndSettle();
      expect(tester.getRect(content).left, 16);
      expect(tester.getRect(content).right, _phone.size.width - 16);
    }
  });

  testWidgets('with an action bar, a press on the status bar also goes to the top', (tester) async {
    await tester.pumpMono(page(height: 2000), around: _phone, alignment: null);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(content.hitTestable(), findsNothing);
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.statusBar.name,
      SystemChannels.statusBar.codec.encodeMethodCall(const MethodCall('handleScrollToTop')),
      (_) {},
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(content).top, greaterThan(0));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a content with its own scroll view gets the margins, and its actions stay at the bottom edge', (
    tester,
  ) async {
    await tester.pumpMono(
      Builder(
        builder: (context) => MonoPageBody(
          appBar: const MonoAppBar.detail(title: 'Edit the product'),
          scrolls: false,
          maxWidth: context.mono.size.formMaxWidth,
          child: MonoForm(
            submitLabel: 'Save the product',
            onSubmit: (_) => null,
            children: const [MonoTextField(label: 'Name', name: 'name')],
          ),
        ),
      ),
      around: _phone,
      alignment: null,
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(MonoTextField)).left, 16);
    final save = tester.getRect(find.widgetWithText(MonoButton, 'Save the product'));
    expect(save.left, 16);
    expect(save.bottom, _phone.size.height - 16);
  });
}

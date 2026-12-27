import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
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

  testWidgets('the margin at each side scrolls too, with and without an action bar', (tester) async {
    double top() => tester.getTopLeft(content).dy;
    for (final hasBar in [true, false]) {
      await tester.pumpMono(page(height: 2000, hasBar: hasBar), around: _phone, alignment: null);
      for (final x in [4.0, _phone.size.width - 4]) {
        final before = top();
        await tester.dragFrom(Offset(x, 400), const Offset(0, -200));
        await tester.pumpAndSettle();
        expect(top(), lessThan(before - 100), reason: 'A finger at $x, action bar $hasBar');
      }
      await tester.pumpMono(page(height: 2000, maxWidth: 560, hasBar: hasBar), around: _wide, alignment: null);
      for (final x in [100.0, _wide.size.width - 100]) {
        final before = top();
        final mouse = TestPointer(1, PointerDeviceKind.mouse)..hover(Offset(x, 400));
        await tester.sendEventToBinding(mouse.scroll(const Offset(0, 50)));
        await tester.pumpAndSettle();
        expect(top(), before - 50, reason: 'A wheel at $x, action bar $hasBar');
      }
    }
  });

  testWidgets('a press on a row of a list with `flush` has its fill from edge to edge, also with an action bar', (
    tester,
  ) async {
    for (final hasBar in [true, false]) {
      await tester.pumpMono(
        MonoPageBody(
          actionBar: hasBar
              ? MonoActionBar(
                  primary: MonoButton(onPressed: () {}, child: const Text('Buy')),
                )
              : null,
          child: MonoList(
            label: 'Orders',
            flush: true,
            children: [MonoListRow.link(title: 'Order 1047', onPressed: () {})],
          ),
        ),
        around: _phone,
        alignment: null,
      );
      final row = tester.getRect(find.byType(MonoListRow));
      expect((row.left, row.right), (0, _phone.size.width), reason: 'action bar $hasBar');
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

  // The place of the content below the bar, below the head, and in line with the bar.
  Widget withHead({
    MonoAppBar? bar = const MonoAppBar.primary(title: 'Orders'),
    MonoPageHead head = const MonoPageHead(title: 'Orders'),
    bool hasSlivers = false,
    bool scrolls = true,
    double? maxWidth,
  }) {
    const rows = SizedBox(key: ValueKey('content'), height: 20);
    return hasSlivers
        ? MonoPageBody.slivers(
            appBar: bar,
            head: head,
            maxWidth: maxWidth,
            slivers: const [SliverToBoxAdapter(child: rows)],
          )
        : MonoPageBody(
            appBar: bar,
            head: head,
            maxWidth: maxWidth,
            scrolls: scrolls,
            child: const Align(alignment: Alignment.topCenter, child: rows),
          );
  }

  testWidgets('on a phone, a head with only the title of the bar takes no space', (tester) async {
    for (final (hasSlivers, scrolls) in [(false, true), (true, true), (false, false)]) {
      await tester.pumpMono(
        withHead(hasSlivers: hasSlivers, scrolls: scrolls),
        around: _phone,
        alignment: null,
      );
      expect(find.text('Orders'), findsOneWidget);
      expect(tester.getRect(content).top - tester.getRect(find.byType(MonoAppBar)).bottom, 16);
    }
  });

  testWidgets('on a phone, a head with a text has 16 px below it', (tester) async {
    await tester.pumpMono(
      withHead(
        head: const MonoPageHead(title: 'Orders', text: 'All orders of December'),
      ),
      around: _phone,
      alignment: null,
    );
    expect(find.text('Orders'), findsOneWidget);
    expect(tester.getRect(content).top - tester.getRect(find.byType(MonoPageHead)).bottom, 16);
  });

  testWidgets('in a wide window, the head has 24 px below it, with and without an app bar', (tester) async {
    for (final bar in [null, const MonoAppBar.primary(title: 'Shop')]) {
      for (final (hasSlivers, scrolls) in [(false, true), (true, true), (false, false)]) {
        await tester.pumpMono(
          withHead(bar: bar, hasSlivers: hasSlivers, scrolls: scrolls),
          around: _wide,
          alignment: null,
        );
        final head = tester.getRect(find.byType(MonoPageHead));
        expect(head.top, bar == null ? 28 : 52 + 28);
        expect(tester.getRect(content).top - head.bottom, 24);
      }
    }
  });

  testWidgets('in a wide window, the title, Back, and the actions of the bar are in line with the content', (
    tester,
  ) async {
    final edit = MonoIconButton(label: 'Edit', icon: const MonoIcon(MonoIcons.edit), onPressed: () {});
    Rect icon(String name) => tester.getRect(
      find.descendant(
        of: find.byWidgetPredicate((widget) => widget is MonoIconButton && widget.label == name),
        matching: find.byType(MonoIcon),
      ),
    );
    for (final density in MonoDensity.values) {
      for (final direction in TextDirection.values) {
        for (final (width, maxWidth) in [(800.0, null), (1440.0, null), (1440.0, 560.0)]) {
          final around = Around(size: Size(width, 900), density: density, direction: direction);
          final isLeftToRight = direction == TextDirection.ltr;
          await tester.pumpMono(
            withHead(
              bar: MonoAppBar.primary(title: 'Orders', end: [edit]),
              maxWidth: maxWidth,
            ),
            around: around,
            alignment: null,
          );
          final body = tester.getRect(find.byType(MonoPageHead));
          final title = tester.getRect(find.text('Orders').first);
          expect(isLeftToRight ? title.left : title.right, isLeftToRight ? body.left : body.right);
          final end = icon('Edit');
          expect(isLeftToRight ? end.right : end.left, isLeftToRight ? body.right : body.left);

          await tester.pumpMono(
            withHead(
              bar: const MonoAppBar.detail(title: 'Order 1042'),
              maxWidth: maxWidth,
            ),
            around: around,
            alignment: null,
          );
          final back = icon('Back');
          expect(isLeftToRight ? back.left : back.right, isLeftToRight ? body.left : body.right);
        }
      }
    }
  });

  group('the keys that scroll', () {
    Widget shell(String name) => MonoAppShell(
      label: 'Main $name',
      contentLabel: name,
      groups: [
        MonoDestinationGroup(
          destinations: [
            MonoDestination(label: name, icon: const MonoIcon(MonoIcons.box)),
            const MonoDestination(label: 'Next', icon: MonoIcon(MonoIcons.bag)),
          ],
        ),
      ],
      currentIndex: 0,
      onSelected: (_) {},
      builder: (context, index) => MonoPageBody(child: SizedBox(key: ValueKey('page $name'), height: 3000)),
    );
    ScrollPosition of(WidgetTester tester, String name) =>
        Scrollable.of(tester.element(find.byKey(ValueKey('page $name')))).position;
    Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    testWidgets('move the page of a shell, with the focus on nothing or in the navigation', (tester) async {
      await tester.pumpWidget(MonoApp(density: MonoDensity.pointer, home: shell('Orders')));
      await tester.pumpAndSettle();
      final page = of(tester, 'Orders');
      expect(FocusManager.instance.primaryFocus, isA<FocusScopeNode>());
      await press(tester, LogicalKeyboardKey.pageDown);
      expect(page.pixels, greaterThan(300));
      await press(tester, LogicalKeyboardKey.end);
      expect(page.pixels, page.maxScrollExtent);
      Focus.of(tester.element(find.text('Next'))).requestFocus();
      await tester.pump();
      await press(tester, LogicalKeyboardKey.home);
      expect(page.pixels, 0);
      await press(tester, LogicalKeyboardKey.pageDown);
      expect(page.pixels, greaterThan(300));
    });

    testWidgets('move the page around, and not a shell that is a part of it', (tester) async {
      await tester.pumpWidget(
        MonoApp(
          density: MonoDensity.pointer,
          home: SingleChildScrollView(
            primary: true,
            child: Column(
              key: const ValueKey('page around'),
              children: [
                for (final name in ['One', 'Two']) SizedBox(height: 700, child: shell(name)),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final page = of(tester, 'around');
      await press(tester, LogicalKeyboardKey.end);
      expect(page.pixels, page.maxScrollExtent);
      expect(of(tester, 'One').pixels, 0);
      expect(of(tester, 'Two').pixels, 0);
    });
  });
}

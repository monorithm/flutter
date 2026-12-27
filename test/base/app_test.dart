import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/app/mono_app.dart';
import 'package:monorithm_ui/src/app/mono_page_route.dart';
import 'package:monorithm_ui/src/app/mono_window.dart';
import 'package:monorithm_ui/src/base/announcer.dart';

import '../common/common_tests.dart';

void main() {
  Widget page(String name, {WidgetBuilder? next}) => Builder(
    builder: (context) => Center(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: next == null ? null : () => Navigator.push(context, MonoPageRoute<void>(builder: next)),
        child: Text(name),
      ),
    ),
  );

  testWidgets('a page comes from the end side, and the page below moves by 30 %', (tester) async {
    for (final direction in TextDirection.values) {
      final sign = direction == TextDirection.ltr ? 1 : -1;
      await tester.pumpMono(
        page('one', next: (_) => page('two')),
        around: Around(direction: direction),
        alignment: null,
      );
      final center = tester.getCenter(find.text('one'));
      await tester.tap(find.text('one'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      expect((tester.getCenter(find.text('two')).dx - center.dx) * sign, greaterThan(300));
      await tester.pump(const Duration(milliseconds: 358));
      expect(tester.getCenter(find.text('one')).dx - center.dx, closeTo(-0.3 * 390 * sign, 2));
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.text('two')), center);
      await tester.systemBack();
      await tester.pumpAndSettle();
      expect(find.text('two'), findsNothing);
      expect(tester.getCenter(find.text('one')), center);
    }
  });

  testWidgets('with reduced motion, the page only fades', (tester) async {
    await tester.pumpMono(
      page('one', next: (_) => page('two')),
      around: const Around(reducedMotion: true),
      alignment: null,
    );
    final center = tester.getCenter(find.text('one'));
    await expectNoMovement(tester, find.text('two'), change: () => tester.tap(find.text('one')));
    expect(tester.getCenter(find.text('two')), center);
  });

  testWidgets('the window has a layout, a margin, and a form', (tester) async {
    late MonoWindow window;
    Future<void> show(Around around) => tester.pumpMono(
      Builder(
        builder: (context) {
          window = MonoWindow.of(context);
          return const SizedBox();
        },
      ),
      around: around,
    );
    await show(const Around());
    expect((window.layout, window.isPhone, window.opensSheets, window.pageMargin), (MonoLayout.phone, true, true, 16));
    await show(const Around(size: Windows.landscape));
    expect((window.layout, window.isPhone, window.opensSheets, window.pageMargin), (MonoLayout.tablet, true, true, 24));
    await show(const Around(size: Windows.tablet));
    expect((window.layout, window.isPhone, window.opensSheets), (MonoLayout.tablet, false, false));
    await show(const Around(size: Windows.desktop));
    expect((window.layout, window.pageMargin), (MonoLayout.desktop, 40));
  });

  testWidgets('the direction follows the language', (tester) async {
    late TextDirection direction;
    for (final (language, expected) in [
      ('en', TextDirection.ltr),
      ('ar', TextDirection.rtl),
      ('he', TextDirection.rtl),
    ]) {
      await tester.pumpWidget(
        MonoApp(
          key: ValueKey(language),
          locale: Locale(language),
          supportedLocales: [Locale(language)],
          home: Builder(
            builder: (context) {
              direction = Directionality.of(context);
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pump();
      expect(direction, expected);
    }
  });

  testWidgets('a message goes to a screen reader', (tester) async {
    late BuildContext context;
    await tester.pumpMono(
      Builder(
        builder: (inner) {
          context = inner;
          return const SizedBox();
        },
      ),
    );
    announce(context, 'Saved');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final announced = tester.takeAnnouncements().map((announcement) => announcement.message).toList();
    expect([...announced, ...tester.spoken()].join(' '), contains('Saved'));
  });

  testWidgets('the texts have the style and the color of the design', (tester) async {
    await tester.pumpMono(const Text('Text'));
    final style = tester.renderObject<RenderParagraph>(find.byType(RichText)).text.style!;
    expect(style.fontFamily, contains('Inter'));
    expect(style.color, tester.monoAt(find.text('Text')).color.fg);
  });
}

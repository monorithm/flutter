import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/app/mono_app.dart';
import 'package:monorithm_ui/src/app/mono_page_route.dart';
import 'package:monorithm_ui/src/app/mono_window.dart';
import 'package:monorithm_ui/src/base/announcer.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/text_field/text_field.dart';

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

  testWidgets('Home and End go to the start and to the end of the page, and in a text they move the cursor', (
    tester,
  ) async {
    final page = ScrollController(), text = TextEditingController(text: 'one two');
    addTearDown(page.dispose);
    addTearDown(text.dispose);
    await tester.pumpWidget(
      MonoApp(
        home: SingleChildScrollView(
          controller: page,
          child: Column(
            children: [
              MonoButton(onPressed: () {}, child: const Text('Send')),
              // A row that scrolls to the side, and a list with space for its content.
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SingleChildScrollView(
                  child: MonoButton(onPressed: () {}, child: const Text('Next')),
                ),
              ),
              MonoTextField(label: 'Name', controller: text),
              const SizedBox(height: 3000),
            ],
          ),
        ),
      ),
    );
    Future<double> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pump();
      return page.offset;
    }

    for (final name in ['Send', 'Next']) {
      Focus.of(tester.element(find.text(name))).requestFocus();
      await tester.pump();
      expect(await press(LogicalKeyboardKey.end), page.position.maxScrollExtent, reason: name);
      expect(await press(LogicalKeyboardKey.home), 0, reason: name);
    }
    await tester.showKeyboard(find.byType(EditableText));
    text.selection = const TextSelection.collapsed(offset: 3);
    await tester.pump();
    expect(await press(LogicalKeyboardKey.end), 0);
    expect(text.selection.baseOffset, 7);
    expect(await press(LogicalKeyboardKey.home), 0);
    expect(text.selection.baseOffset, 0);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('with no title, the app does not change the title of the system', (tester) async {
    await tester.pumpWidget(const MonoApp(home: SizedBox()));
    expect(tester.widget<WidgetsApp>(find.byType(WidgetsApp)).title, isNull);
    await tester.pumpWidget(const MonoApp(title: 'Sample shop', home: SizedBox()));
    expect(tester.widget<WidgetsApp>(find.byType(WidgetsApp)).title, 'Sample shop');
  });
}

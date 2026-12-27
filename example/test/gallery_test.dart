import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_gallery/gallery.dart';
import 'package:monorithm_gallery/main.dart';
import 'package:monorithm_gallery/pages.g.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

void main() {
  GalleryPage pageWith(String title) => pages.singleWhere((page) => page.title == title);

  /// Starts the gallery with the page [page], as `flutter run --route` does.
  Future<void> open(WidgetTester tester, GalleryPage page) async {
    tester.platformDispatcher.defaultRouteNameTestValue = page.route;
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    await tester.pumpWidget(const GalleryApp());
    await tester.pumpAndSettle();
  }

  test('each page has its own route', () {
    expect({for (final page in pages) page.route}, hasLength(pages.length));
  });

  testWidgets('the list opens a page, and Back returns to the list', (tester) async {
    await tester.pumpWidget(const GalleryApp());
    await tester.scrollUntilVisible(find.text('Tokens'), 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Tokens'));
    await tester.pumpAndSettle();
    expect(find.text('Colors'), findsOneWidget);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Colors'), findsNothing);
    expect(find.text('Tokens'), findsOneWidget);
  });

  testWidgets('each control changes its setting for the open page', (tester) async {
    await open(tester, pageWith('Tokens'));
    BuildContext context() => tester.element(find.text('Colors'));
    Future<void> press(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    expect(context().mono.brightness, Brightness.dark);
    await press('Theme: dark');
    expect(context().mono.brightness, Brightness.light);

    expect(context().mono.density, MonoDensity.touch);
    await press('Density: touch');
    expect(context().mono.density, MonoDensity.pointer);

    await press('Direction: ltr');
    expect(Directionality.of(context()), TextDirection.rtl);

    for (final (label, factor) in [
      ('Text: 100 %', 1.3),
      ('Text: 130 %', 1.6),
      ('Text: 160 %', 2),
      ('Text: 200 %', 1),
    ]) {
      await press(label);
      expect(MediaQuery.textScalerOf(context()).scale(10), 10 * factor);
    }

    await press('More contrast: off');
    expect(MediaQuery.highContrastOf(context()), isTrue);

    await press('Reduced motion: off');
    expect(MediaQuery.disableAnimationsOf(context()), isTrue);
  });

  for (final page in pages) {
    testWidgets('the page ${page.title} opens', (tester) async {
      tester.platformDispatcher.defaultRouteNameTestValue = page.route;
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
      await tester.pumpWidget(const GalleryApp());
      // A page can have a motion with no end, thus the test does not wait for the end.
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Back'), findsOneWidget);
    });
  }
}

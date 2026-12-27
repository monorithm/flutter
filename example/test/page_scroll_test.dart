import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_gallery/home.dart';
import 'package:monorithm_gallery/pages.g.dart';
import 'package:monorithm_gallery/screens/seller_dashboard.dart';
import 'package:monorithm_gallery/screens/shop.dart';
import 'package:monorithm_gallery/settings.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

/// The start of a page and the keys that scroll it, before a control has the focus.
void main() {
  final settings = GallerySettings();
  Future<void> open(WidgetTester tester, Widget home, Size size) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GallerySettingsScope(
        settings: settings,
        child: MonoApp(key: UniqueKey(), home: home),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('each page opens at its start', (tester) async {
    for (final size in const [Size(1280, 800), Size(640, 900), Size(390, 844)]) {
      for (final page in pages.where((page) => !page.hasOwnBar && !page.fillsScreen)) {
        await open(tester, PageScreen(page), size);
        final views = tester.stateList<ScrollableState>(find.byType(Scrollable));
        final vertical = views.where((view) => view.position.axis == Axis.vertical);
        expect(vertical.first.position.pixels, 0, reason: '${page.title} at ${size.width}');
      }
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Page Down, End, and Home scroll a page with no focus in it', (tester) async {
    final chart = pages.firstWhere((page) => page.title == 'Chart');
    for (final home in [PageScreen(chart), const HomeScreen(), SellerDashboardScreen(Shop())]) {
      await open(tester, home, const Size(1280, 800));
      final position = tester
          .stateList<ScrollableState>(find.byType(Scrollable))
          .map((view) => view.position)
          .firstWhere((position) => position.axis == Axis.vertical && position.maxScrollExtent > 400);
      Future<double> press(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        return position.pixels;
      }

      expect(await press(LogicalKeyboardKey.pageDown), greaterThan(300));
      expect(await press(LogicalKeyboardKey.end), position.maxScrollExtent);
      expect(await press(LogicalKeyboardKey.home), 0);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }, variant: const TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.windows, TargetPlatform.android}));
}

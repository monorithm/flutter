import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_gallery/gallery.dart';
import 'package:monorithm_gallery/main.dart';
import 'package:monorithm_gallery/pages.g.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

const _phone = Size(390, 844);
final _all = GlobalKey();

void main() {
  setUpAll(() async {
    Future<void> load(String family, List<String> files) {
      final loader = FontLoader(family);
      for (final file in files) {
        loader.addFont(File('../lib/fonts/$file').readAsBytes().then(ByteData.sublistView));
      }
      return loader.load();
    }

    await load('Inter', ['Inter.ttf', 'Inter-Italic.ttf']);
    await load('JetBrains Mono', ['JetBrainsMono.ttf', 'JetBrainsMono-Italic.ttf']);
  });

  GalleryPage pageWith(String title) => pages.singleWhere((page) => page.title == title);

  /// Starts the gallery, with a page as `flutter run --route` does.
  Future<void> start(WidgetTester tester, {GalleryPage? page, Size size = _phone, bool settle = true}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    if (page != null) {
      tester.platformDispatcher.defaultRouteNameTestValue = page.route;
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    }
    await tester.pumpWidget(RepaintBoundary(key: _all, child: const GalleryApp()));
    // A page can have a motion with no end, thus the test of all pages does not wait for the end.
    settle ? await tester.pumpAndSettle() : await tester.pump(const Duration(seconds: 1));
  }

  /// Saves a picture to `build/pictures/`, only with `--dart-define=PICTURES=true`.
  Future<void> picture(WidgetTester tester, String name) async {
    if (!const bool.fromEnvironment('PICTURES')) return;
    await tester.runAsync(() async {
      final image = await tester.renderObject<RenderRepaintBoundary>(find.byKey(_all)).toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final file = File('build/pictures/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(data!.buffer.asUint8List());
    });
  }

  Finder settings() => find.bySemanticsLabel('Settings');

  test('each page has its own route', () {
    expect({for (final page in pages) page.route}, hasLength(pages.length));
  });

  testWidgets('the search finds a page, the list opens it, and Back returns to the list', (tester) async {
    await start(tester);
    await picture(tester, 'home');
    await tester.enterText(find.byType(EditableText), 'col');
    await tester.pumpAndSettle();
    expect(find.text('Icons'), findsNothing);
    await tester.tap(find.text('Colors'));
    await tester.pumpAndSettle();
    expect(find.text('Backgrounds'), findsOneWidget);
    await picture(tester, 'page');

    await tester.tap(find.bySemanticsLabel('Back to Gallery'));
    await tester.pumpAndSettle();
    expect(find.text('Backgrounds'), findsNothing);
    await tester.enterText(find.byType(EditableText), 'nothing has this name');
    await tester.pumpAndSettle();
    expect(find.text('No page has this name.'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), '');
    await tester.pumpAndSettle();
    expect(find.text('No page has this name.'), findsNothing);
    await tester.scrollUntilVisible(find.text('Colors'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('Colors'), findsOneWidget);
  });

  for (final size in [_phone, const Size(1280, 800)]) {
    testWidgets('the settings change the open page and do not cover it (${size.width.round()} px)', (tester) async {
      await start(tester, page: pageWith('Colors'), size: size);
      BuildContext context() => tester.element(find.text('Backgrounds'));
      Future<void> press(String label) async {
        final control = find.text(label).last;
        await tester.ensureVisible(control);
        await tester.pumpAndSettle();
        await tester.tap(control);
        await tester.pumpAndSettle();
      }

      await tester.tap(settings());
      await tester.pumpAndSettle();
      final page = tester.getRect(find.byType(Navigator).last);
      final panel = tester.getRect(find.ancestor(of: find.text('Settings'), matching: find.byType(DecoratedBox)).first);
      expect(page.overlaps(panel), isFalse);
      expect(MediaQuery.sizeOf(context()), page.size);
      await picture(tester, 'settings-${size.width.round()}');

      expect(context().mono.brightness, Brightness.dark);
      await press('Light');
      expect(context().mono.brightness, Brightness.light);
      await press('Pointer');
      expect(context().mono.density, MonoDensity.pointer);
      await press('Right to left');
      expect(Directionality.of(context()), TextDirection.rtl);
      await press('160');
      expect(MediaQuery.textScalerOf(context()).scale(10), 16);
      await press('More contrast');
      expect(MediaQuery.highContrastOf(context()), isTrue);
      await press('Reduced motion');
      expect(MonoTheme.reducedMotionOf(context()), isTrue);
      await picture(tester, 'settings-changed-${size.width.round()}');
      expect(tester.takeException(), isNull);

      await tester.tap(find.bySemanticsLabel('Close the settings'));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(Navigator).last), size);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Backgrounds'), findsNothing, reason: 'Back goes to the list');
    });
  }

  for (final page in pages) {
    testWidgets('the page ${page.title} opens', (tester) async {
      await start(tester, page: page, settle: false);
      if (!page.hasOwnBar) expect(find.bySemanticsLabel('Back to Gallery'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the page ${page.title} has room for a text of 200 %', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester, page: page, settle: false);
      expect(tester.takeException(), isNull);
    });
  }
}

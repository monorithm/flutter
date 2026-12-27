import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_gallery/home.dart';
import 'package:monorithm_gallery/pages.g.dart';
import 'package:monorithm_gallery/settings.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

/// An app can open with a page above a different page, for example from a link. The lower page is in the tree, but it has no
/// layout until the user goes back.
void main() {
  final settings = GallerySettings();
  for (final size in const [Size(390, 844), Size(1280, 800)]) {
    testWidgets('each page can be below a different page from the first frame, at ${size.width.round()} px', (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      addTearDown(tester.view.reset);
      final defects = <String>[];
      // The thumbnails of a gallery and the table of a chart need their own corrections.
      for (final page in pages.where((page) => !const {'Gallery', 'Chart'}.contains(page.title))) {
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          GallerySettingsScope(
            settings: settings,
            child: MonoApp(
              key: UniqueKey(),
              home: Navigator(
                key: navigator,
                pages: [
                  MonoPage<void>(key: const ValueKey(1), child: PageScreen(page)),
                  const MonoPage<void>(key: ValueKey(2), child: Text('Upper')),
                ],
                onDidRemovePage: (_) {},
              ),
            ),
          ),
        );
        for (var frame = 0; frame < 4; frame++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        navigator.currentState!.pop();
        for (var frame = 0; frame < 4; frame++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        final error = tester.takeException();
        if (error != null) defects.add('${page.title}: ${'$error'.split('\n').first}');
        if (find.byType(PageScreen).evaluate().isEmpty) defects.add('${page.title}: does not show');
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      expect(defects, isEmpty);
    });
  }
}

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_gallery/gallery.dart';
import 'package:monorithm_gallery/home.dart';
import 'package:monorithm_gallery/pages.g.dart';
import 'package:monorithm_gallery/settings.dart';
import 'package:monorithm_ui/charts.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'walk.dart';

/// Finds each text that is higher than its lines, and each drawing that does not have the size that it asks for. A box that
/// is too large puts its text at the top left, for example the number in the circle of a step.
void main() {
  setUpAll(loadWalkFonts);

  for (final page in pages) {
    testWidgets('${page.title}: each text and each drawing has a box of its own size', (tester) async {
      final defects = <String>{};
      for (final (width, lineHeight) in [(390.0, null), (1280.0, null), (390.0, 2.0)]) {
        await _open(tester, page, width: width, lineHeight: lineHeight);
        for (final element in find.byType(RichText, skipOffstage: false).evaluate()) {
          final text = element.renderObject! as RenderParagraph;
          if (!text.hasSize || text.size.isEmpty) continue;
          final lines = text.getMaxIntrinsicHeight(text.size.width);
          if (text.size.height > lines + 0.6) {
            defects.add('"${text.text.toPlainText()}": ${text.size}, lines: $lines');
          }
        }
        for (final element in find.byType(CustomPaint, skipOffstage: false).evaluate()) {
          final CustomPaint(:size, :child, :painter) = element.widget as CustomPaint;
          final box = element.renderObject! as RenderBox;
          if (child != null || size.isEmpty || !size.isFinite || !box.hasSize) continue;
          // A small chart takes the box that the app gives it.
          if (element.findAncestorWidgetOfExactType<MonoChartSparkline>() != null) continue;
          if ((box.size - size as Offset).distance > 1) {
            defects.add('${painter.runtimeType}: ${box.size}, and not $size');
          }
        }
      }
      expect(defects, isEmpty, reason: defects.join('\n'));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    });
  }
}

Future<void> _open(WidgetTester tester, GalleryPage page, {required double width, double? lineHeight}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = Size(width, 3200);
  tester.platformDispatcher.lineHeightScaleFactorOverrideTestValue = lineHeight;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final settings = GallerySettings();
  addTearDown(settings.dispose);
  await tester.pumpWidget(
    MonoApp(
      key: UniqueKey(),
      haptics: false,
      reducedMotion: true,
      builder: (context, navigator) => GallerySettingsScope(settings: settings, child: navigator!),
      home: PageScreen(page),
    ),
  );
  // Some pages have a motion with no end, thus the time has a limit.
  for (var i = 0; i < 24; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

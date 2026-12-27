// Makes a picture of each page of the gallery, without a device.
//
//   cd example
//   PAGES=button,badge flutter test tool/pictures.dart
//
// The options are variables of the environment, thus all runs use one compiled file: PAGES (the names of the files in lib/pages/, all when it is empty), THEMES (dark,light), WIDTH (390),
// DENSITY (touch or pointer), DIRECTION (ltr or rtl), TEXT (1), and OUT (build/pictures).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_gallery/gallery.dart';
import 'package:monorithm_gallery/pages.g.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

String _option(String name, String usual) => Platform.environment[name] ?? usual;

final _names = _option('PAGES', '');
final _themes = _option('THEMES', 'dark,light');
final _width = double.parse(_option('WIDTH', '390'));
final _density = _option('DENSITY', 'touch');
final _direction = _option('DIRECTION', 'ltr');
final _text = double.parse(_option('TEXT', '1'));
final _out = _option('OUT', 'build/pictures');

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

  final wanted = _names.isEmpty ? null : {for (final name in _names.split(',')) name.replaceAll('_', '-')};
  for (final page in pages) {
    final name = page.route.substring(1);
    if (wanted != null && !wanted.contains(name)) continue;
    for (final theme in _themes.split(',')) {
      testWidgets('$name $theme', (tester) => _take(tester, page, '$name-$theme', theme));
    }
  }
}

Future<void> _take(WidgetTester tester, GalleryPage page, String name, String theme) async {
  addTearDown(tester.view.reset);
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = Size(_width, 844);
  final content = GlobalKey();
  final all = GlobalKey();
  Widget app() => RepaintBoundary(
    key: all,
    child: MonoApp(
      debugShowCheckedModeBanner: false,
      brightness: theme == 'light' ? Brightness.light : Brightness.dark,
      density: _density == 'pointer' ? MonoDensity.pointer : MonoDensity.touch,
      reducedMotion: true,
      locale: _direction == 'rtl' ? const Locale('ar') : const Locale('en'),
      supportedLocales: const [Locale('en'), Locale('ar')],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(_text)),
        child: child!,
      ),
      home: page.fillsScreen
          ? Builder(builder: page.builder)
          : SingleChildScrollView(
              child: Padding(
                key: content,
                padding: const EdgeInsets.all(16),
                child: Builder(builder: page.builder),
              ),
            ),
    ),
  );
  await tester.pumpWidget(app());
  await tester.pump(const Duration(seconds: 1));
  if (!page.fillsScreen) {
    final height = (content.currentContext!.size!.height).clamp(200, 16000).ceilToDouble();
    tester.view.physicalSize = Size(_width, height);
    await tester.pumpWidget(app());
    await tester.pump(const Duration(seconds: 1));
  }
  final error = tester.takeException();
  await tester.runAsync(() async {
    final box = all.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final ratio = box.size.height > 8000 ? 1.0 : 2.0;
    final image = await box.toImage(pixelRatio: ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final file = File('$_out/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(data!.buffer.asUint8List());
    debugPrint('${file.path} ${box.size.width.round()} x ${box.size.height.round()}');
  });
  expect(error, isNull);
}

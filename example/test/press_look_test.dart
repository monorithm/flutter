import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_gallery/gallery.dart';
import 'package:monorithm_gallery/home.dart';
import 'package:monorithm_gallery/pages.g.dart';
import 'package:monorithm_gallery/settings.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
// The test needs the base of the controls, which is not a part of the API.
// ignore: implementation_imports
import 'package:monorithm_ui/src/base/pressable.dart';

const _window = Rect.fromLTWH(0, 0, 390, 844);

/// Takes pictures of each control of the gallery while a finger presses it, and after a quick scroll that starts on it.
void main() {
  for (final page in pages) {
    testWidgets('${page.title}: a press gives no flash, and a quick scroll leaves no light', (tester) async {
      await _open(tester, page);
      final defects = <String>[];
      final seen = <String, int>{};
      for (final element in find.byType(Pressable).evaluate().toList()) {
        if (!element.mounted) continue;
        final control = element.widget as Pressable;
        final place = _placeOf(element);
        // The picture of a video moves. Two controls of each kind are enough, for example two days of a month.
        if (element.findAncestorWidgetOfExactType<MonoFeedVideo>() != null || seen[place] == 2) continue;
        if (!control.enabled || control.onPressed == null || control.busy) continue;
        await Scrollable.ensureVisible(element, alignment: 0.5);
        await _rest(tester);
        final box = element.renderObject! as RenderBox;
        final rect = (box.localToGlobal(Offset.zero) & box.size).intersect(_window);
        if (!_isOnTop(tester, box, rect.center)) continue;
        seen.update(place, (count) => count + 1, ifAbsent: () => 1);

        ui.Image picture() => (tester.binding.renderViews.first.debugLayer! as OffsetLayer).toImageSync(rect);
        final frames = [picture()];
        final press = await tester.startGesture(rect.center);
        for (var i = 0; i < 32; i++) {
          if (i == 16) await press.cancel();
          await tester.pump(const Duration(milliseconds: 16));
          frames.add(picture());
        }
        await _rest(tester);
        // A press can change a control, for example a microphone.
        frames.add(picture());
        final positions = {
          for (final view in tester.stateList<ScrollableState>(find.byType(Scrollable)))
            if (view.position.hasPixels) view.position: view.position.pixels,
        };
        for (final way in const [Offset(0, -1), Offset(-1, 0)]) {
          final finger = await tester.startGesture(rect.center);
          // A press starts after 100 ms. A finger moves a little in each frame, thus the scroll starts before it.
          for (final distance in [1.0, 2.0, 5.0, 10.0, 20.0]) {
            await tester.pump(const Duration(milliseconds: 8));
            await finger.moveBy(way * distance);
          }
          await finger.cancel();
          await _rest(tester);
          positions.forEach((position, pixels) => position.jumpTo(pixels));
          await _rest(tester);
          frames.add(picture());
        }
        final lights = (await tester.runAsync(() => Future.wait(frames.map(_lights))))!;
        final name = '"${control.label ?? ''}" in $place';
        int detour(int at) => _detour(lights.sublist(0, 17), at) + _detour(lights.sublist(16, 33), at);
        // The edges of the letters of a label also jump a little when its color changes.
        if (_share(lights.first, detour, limit: 10) > 0.07) defects.add('$name flashes');
        for (final after in lights.skip(34)) {
          if (_share(after, (at) => (after[at] - lights[33][at]).abs()) > 0.02) defects.add('$name stays lit');
        }
      }
      expect(defects, isEmpty, reason: defects.join('\n'));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    });
  }
}

Future<void> _open(WidgetTester tester, GalleryPage page) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = _window.size;
  addTearDown(tester.view.reset);
  final settings = GallerySettings();
  addTearDown(settings.dispose);
  await tester.pumpWidget(
    MonoApp(
      haptics: false,
      // The colors change in the same time, but the icons do not get smaller, thus their edges stay in their places.
      reducedMotion: true,
      builder: (context, navigator) => GallerySettingsScope(settings: settings, child: navigator!),
      home: PageScreen(page),
    ),
  );
  await _rest(tester);
}

/// Some pages have a motion with no end, thus the time has a limit.
Future<void> _rest(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// The two components around a control, for example `MonoListRow in MonoList`.
String _placeOf(Element element) {
  final parts = <String>{};
  element.visitAncestorElements((above) {
    final name = '${above.widget.runtimeType}';
    if (name.startsWith('Mono')) parts.add(name);
    return parts.length < 2;
  });
  return parts.join(' in ');
}

bool _isOnTop(WidgetTester tester, RenderBox box, Offset place) {
  if (!_window.contains(place)) return false;
  final parts = tester.hitTestOnBinding(place).path.map((entry) => entry.target).whereType<RenderObject>();
  return parts.contains(box);
}

/// The light of the points of a picture, from 0 to 255.
Future<List<int>> _lights(ui.Image image) async {
  final bytes = (await image.toByteData())!;
  image.dispose();
  return [
    for (var at = 0; at < bytes.lengthInBytes; at += 4 * 7)
      (bytes.getUint8(at) * 299 + bytes.getUint8(at + 1) * 587 + bytes.getUint8(at + 2) * 114) ~/ 1000,
  ];
}

/// How much longer the way of a point is than the direct way from the first frame to the last one.
int _detour(List<List<int>> frames, int at) {
  var way = 0;
  for (var i = 1; i < frames.length; i++) {
    way += (frames[i][at] - frames[i - 1][at]).abs();
  }
  return way - (frames.last[at] - frames.first[at]).abs();
}

/// The part of the points with a [size] of more than [limit] levels.
double _share(List<int> points, int Function(int at) size, {int limit = 6}) =>
    Iterable<int>.generate(points.length).where((at) => size(at) > limit).length / math.max(1, points.length);

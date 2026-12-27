import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_engine.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_frame.dart';

/// The key of the full screen in a picture.
const Key screenKey = ValueKey('screen');

/// Puts [screenKey] around the pages, for `pumpMono`.
Widget screen(BuildContext context, Widget? child) => RepaintBoundary(key: screenKey, child: child);

/// The functions of a test of a sheet.
extension SheetTester on WidgetTester {
  /// The engine of the last sheet.
  SheetEngine get engine => widget<SheetFrame>(find.byType(SheetFrame).last).engine;

  /// The height of the sheet in view.
  double get sheetX => engine.x;

  /// The opacity of the sheet.
  double get sheetOpacity => engine.opacity;

  /// The part of the scrim that shows.
  double get scrim => engine.scrim;

  /// Moves a finger from [start] by [steps], up or down, and lets it go. With [pause], the release has no velocity.
  Future<TestGesture> dragBy(
    Offset start,
    List<double> steps, {
    bool ends = true,
    bool pause = true,
    Duration step = const Duration(milliseconds: 10),
  }) async {
    final finger = await startGesture(start);
    var time = Duration.zero;
    for (final distance in steps) {
      time += step;
      await finger.moveBy(Offset(0, distance), timeStamp: time);
      await pump(step);
    }
    if (pause) await pump(const Duration(milliseconds: 60));
    if (ends) await finger.up(timeStamp: time + const Duration(milliseconds: 1));
    return finger;
  }
}

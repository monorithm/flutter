import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/field_frame.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/date_picker/calendar.dart';

import '../../common/common_tests.dart';

/// The names of a language with longer words than English.
class _German extends MonoLocalizations {
  const _German();

  @override
  String get dateRangePickerClear => 'Zur\u00fccksetzen';
  @override
  String get dateRangePickerApply => '\u00dcbernehmen';
  @override
  String get dateRangePickerSelectEnd => 'W\u00e4hlen Sie den letzten Tag aus';
}

class _GermanDelegate extends LocalizationsDelegate<MonoLocalizations> {
  const _GermanDelegate();

  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<MonoLocalizations> load(Locale locale) => SynchronousFuture(const _German());
  @override
  bool shouldReload(_GermanDelegate old) => false;
}

final Finder _apply = find.byWidgetPredicate(
  (widget) => widget is MonoButton && widget.variant == MonoButtonVariant.primary,
);
final Finder _clear = find.byWidgetPredicate(
  (widget) => widget is MonoButton && widget.variant == MonoButtonVariant.ghost,
);
final Finder _summary = find.descendant(of: find.textContaining('\u00b7'), matching: find.byType(RichText)).last;

/// Opens the picker with a long range.
Future<void> _open(WidgetTester tester, Around around, {bool isGerman = true}) async {
  await tester.pumpMono(
    MonoDateRangePicker(
      label: 'Period',
      locale: const Locale('en', 'GB'),
      today: const MonoDate(2026, 10, 28),
      initialValue: MonoDateRange(const MonoDate(2026, 9, 28), const MonoDate(2027, 10, 27)),
    ),
    around: around,
    builder: isGerman
        ? (context, child) =>
              Localizations.override(context: context, delegates: const [_GermanDelegate()], child: child)
        : null,
  );
  await tester.tap(find.byType(FieldBox).first);
  await tester.pumpAndSettle();
}

void main() {
  for (final (size, textSize) in [
    (Windows.narrow, 1.0),
    (Windows.narrow, 2.0),
    (Windows.phone, 2.0),
    (Windows.phone, 3.0),
    (const Size(800, 900), 1.0),
    (const Size(800, 900), 2.0),
    (const Size(800, 900), 3.0),
    (Windows.landscape, 1.0),
    (Windows.landscape, 2.0),
    (Windows.landscape, 3.0),
    (const Size(1024, 700), 2.0),
    (const Size(1280, 900), 2.0),
    (const Size(1280, 900), 3.0),
  ]) {
    for (final density in MonoDensity.values) {
      for (final isGerman in [false, true]) {
        final around = Around(size: size, textSize: textSize, density: density);
        testWidgets(
          'date-range-picker/apply, date-range-picker/summary: ${isGerman ? 'long' : 'short'} names, $around',
          (tester) async {
            await _open(tester, around, isGerman: isGerman);
            expect([tester.takeException(), find.byType(Calendar)], [isNull, findsOneWidget]);
            // In a sheet, the content scrolls below Apply, thus Clear can be out of view in a low window.
            final (apply, clear) = (tester.getRect(_apply), tester.getRect(_clear));
            expect((Offset.zero & size).intersect(apply), apply);
            expect([clear.left >= 0, clear.right <= size.width], [true, true]);
            // No word of the summary breaks, and no text is cut.
            final summary = tester.renderObject<RenderParagraph>(_summary);
            expect(summary.size.width, greaterThanOrEqualTo(summary.getMinIntrinsicWidth(double.infinity)));
            for (final text in tester.renderObjectList<RenderParagraph>(find.byType(RichText))) {
              final needs = text.softWrap ? 0 : text.getMaxIntrinsicWidth(double.infinity);
              expect(needs, lessThanOrEqualTo(text.size.width + 0.5), reason: text.text.toPlainText());
            }
          },
        );
      }
    }
  }

  testWidgets(
    'date-range-picker/summary, date-range-picker/presets: a line does not take a part of the space next to it',
    (tester) async {
      await _open(tester, const Around(size: Size(1280, 900), density: MonoDensity.pointer), isGerman: false);
      Rect around(Finder content, bool Function(BoxBorder? border) isLine) => tester.getRect(
        find
            .ancestor(
              of: content,
              matching: find.byWidgetPredicate(
                (widget) => widget is DecoratedBox && isLine((widget.decoration as BoxDecoration).border),
              ),
            )
            .first,
      );
      // The line above the footer has 1 px, and the space has 10 px.
      final footer = around(_apply, (border) => border is Border && border.top.width == 1 && border.bottom.width == 0);
      final content = tester.getRect(_apply).expandToInclude(tester.getRect(_summary));
      expect([content.top - footer.top, footer.bottom - content.bottom], [11, 10]);
      // The line next to the presets has 1 px, and the space has 8 px.
      final preset = find.ancestor(of: find.text('Yesterday'), matching: find.byType(Pressable));
      final presets = around(preset, (border) => border is BorderDirectional && border.end.width == 1);
      final button = tester.getRect(preset);
      expect([presets.width, button.left - presets.left, presets.right - button.right], [160, 8, 9]);
    },
  );
}

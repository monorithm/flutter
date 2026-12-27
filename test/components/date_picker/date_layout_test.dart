import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/field_frame.dart';

import '../../common/common_tests.dart';

final Finder _input = find.byType(EditableText);

final RegExp _words = RegExp(r'[\p{Nd}/-]+|\p{Script=Latin}+|\p{Script=Arabic}+', unicode: true);

/// Each character is in view, and each number and each word is on one line.
void _expectWhole(WidgetTester tester) {
  final editable = tester.state<EditableTextState>(_input).renderEditable;
  final text = tester.widget<EditableText>(_input).controller.text;
  for (final word in _words.allMatches(text)) {
    final boxes = editable.getBoxesForSelection(TextSelection(baseOffset: word.start, extentOffset: word.end));
    final tops = {for (final box in boxes) box.top.round()};
    expect(tops, hasLength(1), reason: '${word[0]} is on one line');
    for (final box in boxes) {
      // The space between two letters can start a part of a pixel before the text.
      expect(box.left, greaterThan(-1), reason: '${word[0]} is in view');
      expect(box.right, lessThan(editable.size.width + 1), reason: '${word[0]} is in view');
    }
  }
  final field = tester.getRect(find.byType(FieldBox));
  final entry = MatrixUtils.transformRect(editable.getTransformTo(null), Offset.zero & editable.size);
  expect(field.intersect(entry), entry);
}

void main() {
  const locales = [Locale('en', 'US'), Locale('en', 'GB'), Locale('de', 'DE'), Locale('ja', 'JP'), Locale('ar', 'EG')];
  for (final textSize in [1.0, 2.0, 3.0]) {
    for (final locale in locales) {
      final around = Around(
        size: Windows.narrow,
        textSize: textSize,
        direction: locale.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      );
      testWidgets('date-picker/format, date-picker/typed: the full date is in view, $locale, $around', (tester) async {
        await tester.pumpMono(
          Padding(
            padding: const EdgeInsets.all(16),
            child: MonoDatePicker(
              label: 'Date',
              locale: locale,
              today: const MonoDate(2026, 10, 28),
              initialValue: const MonoDate(2026, 12, 27),
            ),
          ),
          around: around,
        );
        _expectWhole(tester);
        // The user types a date with no space, and then the field shows it at rest.
        await tester.showKeyboard(_input);
        await tester.enterText(_input, '2026-10-26');
        await tester.pumpAndSettle();
        _expectWhole(tester);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        _expectWhole(tester);
        // The placeholder of an empty field.
        await tester.enterText(_input, '');
        await tester.pumpAndSettle();
        final placeholder = tester.renderObject<RenderParagraph>(
          find.descendant(of: find.byKey(const ValueKey('placeholder')), matching: find.byType(RichText)),
        );
        final word = placeholder.getMinIntrinsicWidth(double.infinity);
        expect([placeholder.didExceedMaxLines, word <= placeholder.size.width], [false, true]);
      });
    }
  }
}

import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/check_mark.dart';
import 'package:monorithm_ui/src/base/destination.dart';
import 'package:monorithm_ui/src/base/field_frame.dart';
import 'package:monorithm_ui/src/base/text_style.dart';
import 'package:monorithm_ui/src/components/alert/alert.dart';
import 'package:monorithm_ui/src/components/checkbox/checkbox.dart';
import 'package:monorithm_ui/src/components/date_range_picker/date_range_picker.dart';
import 'package:monorithm_ui/src/components/form/form_summary.dart';
import 'package:monorithm_ui/src/components/select/select.dart';
import 'package:monorithm_ui/src/components/sidebar/sidebar_item.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../common/mono_tester.dart';

void main() {
  testWidgets('text-style/line-height: the height of one line has the text size and the text spacing of the user', (
    tester,
  ) async {
    for (final (hasOptions, textSize, line, usual) in [
      (false, 1.0, 22, 22),
      (false, 2.0, 44, 22),
      (true, 1.0, 32, 32),
      (true, 2.0, 64, 32),
    ]) {
      if (hasOptions) tester.useTextOptions();
      late (double, double) heights;
      await tester.pumpMono(
        Builder(
          builder: (context) {
            final style = textStyleOf(context, MonoTextSize.body);
            heights = (lineHeightOf(context, style), lineHeightOf(context, style, textScaler: TextScaler.noScaling));
            return Text('One line', style: style);
          },
        ),
        around: Around(textSize: textSize),
      );
      expect(heights, (line, usual), reason: 'With the options: $hasOptions, text size: $textSize');
      expect(tester.getSize(find.text('One line')).height, line, reason: 'The text on the screen');
    }
  });

  testWidgets(
    'text-style/line-height alert/icon-style: with higher lines, the icon is at the center of the first line',
    (tester) async {
      const long = 'A long text that goes to a second line on a phone, and then to a third line';
      final summary = FormSummaryController();
      addTearDown(summary.dispose);
      tester.useTextOptions();
      final distances = <String, double>{};
      for (final density in MonoDensity.values) {
        for (final textSize in [1.0, 2.0]) {
          for (final (child, icon) in [
            (const MonoCheckbox(label: long), CheckMark),
            (const MonoAlert(title: long, text: 'Text'), MonoIcon),
            (FormSummary(controller: summary, title: long, problems: const [], onPressed: (_) {}), MonoIcon),
          ]) {
            await tester.pumpMono(
              child,
              around: Around(density: density, textSize: textSize),
            );
            final text = tester.renderObject<RenderParagraph>(find.text(long));
            final first = text.getBoxesForSelection(
              const TextSelection(baseOffset: 0, extentOffset: 1),
              boxHeightStyle: BoxHeightStyle.max,
            );
            final line = first.single.toRect();
            expect(text.size.height, greaterThanOrEqualTo(2 * line.height), reason: 'Two lines or more');
            distances['${child.runtimeType}, ${density.name}, $textSize'] =
                tester.getCenter(find.byType(icon)).dy - text.localToGlobal(line.center).dy;
          }
        }
      }
      expect(distances, hasLength(12));
      expect(distances.values, everyElement(closeTo(0, 1)), reason: '$distances');
    },
  );

  testWidgets('text-style/line-height select/size date-range-picker/field sidebar/destination: with higher lines of '
      'the user, a field and a row keep their height', (tester) async {
    tester.useTextOptions();
    for (final density in MonoDensity.values) {
      final MonoTokens(:size, :fontSize) = MonoTokens(density: density);
      for (final (child, part, height) in [
        (
          const MonoSelect(
            label: 'Size',
            placeholder: 'One',
            options: [MonoSelectOption(value: 1, label: 'Two')],
          ),
          FieldBox,
          size.controlMd,
        ),
        (const MonoDateRangePicker(label: 'Dates', placeholder: 'One'), FieldBox, size.controlMd),
        (
          SidebarItem(
            destination: const MonoDestination(label: 'One', icon: MonoIcon(MonoIcons.home)),
            current: true,
            maxCount: 99,
            onPressed: () {},
          ),
          SidebarItem,
          size.navItem,
        ),
      ]) {
        for (final textSize in [1.0, 2.0]) {
          await tester.pumpMono(
            child,
            around: Around(density: density, textSize: textSize),
          );
          final box = tester.getRect(find.byType(part)), text = tester.getRect(find.text('One'));
          final reason = '${child.runtimeType}, ${density.name}, $textSize';
          if (textSize == 1) expect(box.height, height, reason: reason);
          // The higher line is two times the font size. A larger text keeps the space of the usual text size above it.
          expect(text.top - box.top, closeTo((height - 2 * fontSize.body) / 2, 1), reason: reason);
        }
      }
    }
  });
}

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/tinted_area.dart';
import 'package:monorithm_ui/src/base/tone.dart';
import 'package:monorithm_ui/src/components/badge/badge.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

// n/a badge/forced-colors: Flutter has no forced colors.

const _hebrew = '\u05de\u05d5\u05db\u05df \u05dc\u05de\u05e9\u05dc\u05d5\u05d7 \u05de\u05d7\u05e8';

void main() {
  BoxDecoration look(WidgetTester tester) =>
      tester
              .widget<DecoratedBox>(
                find.descendant(of: find.byType(MonoBadge), matching: find.byType(DecoratedBox)).first,
              )
              .decoration
          as BoxDecoration;
  RenderParagraph label(WidgetTester tester, String words) => tester.renderObject(find.text(words));

  /// The box of the dot of 6 px.
  Finder dot() => find.byWidgetPredicate((widget) => widget is SizedBox && widget.width == 6 && widget.height == 6);

  testWidgets('badge/label: a screen reader reads the text of the status', (tester) async {
    await tester.pumpMono(const MonoBadge('Paid', tone: MonoTone.success, dot: true));
    expect(tester.spoken(), ['Paid']);
  });

  testWidgets('badge/variant badge/solid badge/outline: the fill and the label of each tone', (tester) async {
    for (final brightness in Brightness.values) {
      for (final tone in MonoTone.values) {
        await tester.pumpMono(
          MonoBadge('Paid', tone: tone),
          around: Around(brightness: brightness),
        );
        final color = tester.monoAt(find.byType(MonoBadge)).color;
        final (fill, text, solid) = switch (tone) {
          MonoTone.neutral => (color.selected, color.fg, null),
          MonoTone.info => (color.accentSoft, color.accentText, color.accent),
          MonoTone.success => (color.successSoft, color.successText, color.success),
          MonoTone.warning => (color.warningSoft, color.warningText, color.warning),
          MonoTone.danger => (color.dangerSoft, color.dangerText, color.danger),
          MonoTone.highlight => (color.violetSoft, color.violetText, color.violet),
        };
        expect(look(tester).color, fill, reason: tone.name);
        expect(look(tester).color, isNot(solid), reason: tone.name);
        expect(look(tester).border, isNull);
        expect(label(tester, 'Paid').text.style!.color, text, reason: tone.name);
      }
      await tester.pumpMono(const MonoBadge.outline('Guest'), around: Around(brightness: brightness));
      final color = tester.monoAt(find.byType(MonoBadge)).color;
      expect(look(tester).color, isNull);
      expect(look(tester).border, Border.all(color: color.line));
      expect(label(tester, 'Guest').text.style!.color, color.fg2);
      expect(tester.getSize(find.byType(MonoBadge)).height, 26, reason: 'The border does not add to the height');
    }
  });

  testWidgets('badge/contrast: on an area with a tint, the fill is above the surface color', (tester) async {
    for (final brightness in Brightness.values) {
      for (final tone in MonoTone.values) {
        Widget build({required bool tinted}) => TintedArea(
          tinted: tinted,
          child: Builder(
            builder: (context) => Padding(
              padding: EdgeInsets.zero,
              child: MonoBadge('Paid', tone: tone),
            ),
          ),
        );
        await tester.pumpMono(build(tinted: false), around: Around(brightness: brightness));
        final soft = look(tester).color!;
        // The surface color is there from the first frame, because the fill of an option comes at once.
        await tester.pumpMono(build(tinted: true), around: Around(brightness: brightness), settle: false);
        final color = tester.monoAt(find.byType(MonoBadge)).color;
        final fill = look(tester).color!;
        expect(fill, Color.alphaBlend(soft, color.surface), reason: tone.name);
        expect(fill.a, 1);
        final text = label(tester, 'Paid').text.style!.color!;
        final levels = [text.computeLuminance(), fill.computeLuminance()]..sort();
        expect((levels.last + 0.05) / (levels.first + 0.05), greaterThanOrEqualTo(4.5), reason: '$brightness $tone');
      }
    }
  });

  testWidgets('badge/size: the height is a minimum, and a long label goes to a second line', (tester) async {
    for (final (density, height) in [(MonoDensity.pointer, 22.0), (MonoDensity.touch, 26.0)]) {
      await tester.pumpMono(const MonoBadge('Paid'), around: Around(density: density));
      expect(tester.getSize(find.byType(MonoBadge)).height, height);
      final mono = tester.monoAt(find.byType(MonoBadge));
      final style = label(tester, 'Paid').text.style!;
      expect((style.fontSize, style.fontWeight), (mono.fontSize.caption, mono.fontWeight.strong));
    }
    const long = 'Waiting for the delivery service today';
    await tester.pumpMono(
      const SizedBox(width: 120, child: MonoBadge(long, dot: true)),
      around: const Around(textSize: 2),
    );
    expect(label(tester, long).didExceedMaxLines, isFalse);
    expect(tester.getSize(find.byType(MonoBadge)).height, greaterThan(52));
    final box = tester.getRect(find.byType(MonoBadge));
    final text = tester.getRect(find.text(long));
    expect(box.expandToInclude(text), box);
  });

  testWidgets('badge/dot badge/direction: the dot is at the start side of the label', (tester) async {
    for (final direction in TextDirection.values) {
      await tester.pumpMono(
        const MonoBadge('Paid', tone: MonoTone.success, dot: true),
        around: Around(direction: direction),
      );
      final box = tester.getRect(dot());
      final text = tester.getRect(find.text('Paid'));
      expect(box.size, const Size.square(6));
      expect(direction == TextDirection.ltr ? text.left - box.right : box.left - text.right, 5);
      final decoration = tester.widget<DecoratedBox>(
        find.ancestor(of: dot(), matching: find.byType(DecoratedBox)).first,
      );
      expect((decoration.decoration as BoxDecoration).color, label(tester, 'Paid').text.style!.color);
      expect(tester.spoken(), ['Paid']);
    }
  });

  testWidgets('badge/direction: the lines of a label start at the side of the page', (tester) async {
    for (final direction in TextDirection.values) {
      for (final words in ['Ready for the delivery', _hebrew]) {
        await tester.pumpMono(
          SizedBox(width: 90, child: MonoBadge(words)),
          around: Around(direction: direction),
        );
        final text = label(tester, words);
        expect(text.textAlign, direction == TextDirection.ltr ? TextAlign.left : TextAlign.right);
        expect(text.textDirection, words == _hebrew ? TextDirection.rtl : TextDirection.ltr);
      }
    }
  });

  testWidgets('badge/control: a badge has no focus and emits no moment', (tester) async {
    final moments = await tester.pumpMono(const Row(children: [MonoBadge('Paid'), MonoBadgeCount(3)]));
    await tester.tap(find.byType(MonoBadge));
    await tester.tab();
    expect(moments, isEmpty);
    expect(find.descendant(of: find.byType(Row), matching: find.byType(Focus)), findsNothing);
    expect(tester.semanticsOf(find.text('Paid')).actions, 0);
  });

  testWidgets('badge/count: a round container with the accent fill, or the selected fill for a quiet count', (
    tester,
  ) async {
    ShapeDecoration shape() =>
        tester.widget<DecoratedBox>(find.byType(DecoratedBox).last).decoration as ShapeDecoration;
    await tester.pumpMono(const MonoBadgeCount(3));
    final color = tester.monoAt(find.byType(MonoBadgeCount)).color;
    expect(tester.getSize(find.byType(MonoBadgeCount)), const Size(18, 18));
    expect((shape().color, shape().shape), (color.accent, const StadiumBorder()));
    expect(label(tester, '3').text.style!.fontFeatures, [const FontFeature.tabularFigures()]);
    expect(label(tester, '3').text.style!.color, color.accentFg);
    await tester.pumpMono(const MonoBadgeCount(24, max: 99, variant: MonoBadgeCountVariant.quiet, decorative: true));
    expect(shape().color, color.selected);
    expect(label(tester, '24').text.style!.color, color.fg2);
  });

  testWidgets('badge/count: the count grows with the text size', (tester) async {
    await tester.pumpMono(const MonoBadgeCount(120, max: 99), around: const Around(textSize: 2));
    final box = tester.getRect(find.byType(MonoBadgeCount));
    final text = tester.getRect(find.byType(RichText));
    expect(box.expandToInclude(text), box);
    expect(box.height, greaterThan(18));
  });

  testWidgets('badge/count-max badge/count-name: 9+ on the screen, and the full number for a screen reader', (
    tester,
  ) async {
    await tester.pumpMono(const MonoBadgeCount(9));
    expect(find.text('9'), findsOneWidget);
    await tester.pumpMono(const MonoBadgeCount(1200));
    expect(find.text('\u20669+\u2069'), findsOneWidget);
    expect(tester.spoken(), ['1,200 new']);
    await tester.pumpMono(
      const MonoBadgeCount(1200, variant: MonoBadgeCountVariant.quiet, semanticLabel: '1,200 products'),
    );
    expect(tester.spoken(), ['1,200 products']);
    await tester.pumpMono(const MonoBadgeCount(12, semanticLabel: '12 products'));
    expect(tester.spoken(), ['12 products']);
    await tester.pumpMono(const MonoBadgeCount(12, decorative: true));
    expect(tester.spoken(), isEmpty);
  });

  testWidgets('badge/count-zero: a count of zero does not show', (tester) async {
    await tester.pumpMono(const MonoBadgeCount(0));
    expect(tester.getSize(find.byType(MonoBadgeCount)), Size.zero);
    expect(tester.spoken(), isEmpty);
  });

  final samples = <String, WidgetBuilder>{
    'tones': (context) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        const MonoBadge.outline('Gast mit einem sehr langen Namen'),
        for (final tone in MonoTone.values) MonoBadge('Wartet auf den Lieferdienst heute', tone: tone, dot: true),
      ],
    ),
    'counts': (context) => const Row(
      children: [
        MonoBadgeCount(3),
        MonoBadgeCount(1200, max: 999, variant: MonoBadgeCountVariant.quiet, semanticLabel: '1,200 orders'),
      ],
    ),
  };
  sizeTests('badge', samples);
  contrastTests('badge', samples);

  test('badge/count-name: a quiet count needs its meaning', () {
    MonoBadgeCount quiet({bool decorative = false}) =>
        MonoBadgeCount(24, variant: MonoBadgeCountVariant.quiet, decorative: decorative);
    expect(quiet, throwsAssertionError);
    expect(quiet(decorative: true).semanticLabel, isNull);
  });
}

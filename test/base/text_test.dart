import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/count.dart';
import 'package:monorithm_ui/src/base/directed_text.dart';
import 'package:monorithm_ui/src/base/text_style.dart';
import 'package:monorithm_ui/src/theme/mono_theme.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../common/mono_tester.dart';

const _hebrew = '\u05e9\u05dc\u05d5\u05dd';

void main() {
  /// The result of [read] at a place with the values of [around].
  Future<T> at<T>(WidgetTester tester, Around around, T Function(BuildContext context) read) async {
    late T result;
    await tester.pumpMono(
      Builder(
        builder: (context) {
          result = read(context);
          return const SizedBox();
        },
      ),
      around: around,
    );
    return result;
  }

  testWidgets('text-style/spacing: only Latin has a letter spacing, in pixels of the size', (tester) async {
    TextStyle title(BuildContext context) => textStyleOf(context, MonoTextSize.title2);
    final latin = await at(tester, const Around(), title);
    expect(latin.letterSpacing, moreOrLessEquals(-0.02 * latin.fontSize!));
    final arabic = await at(tester, const Around(locale: Locale('ar')), title);
    expect(arabic.letterSpacing, 0);
    final code = await at(tester, const Around(), (context) => textStyleOf(context, MonoTextSize.body, code: true));
    expect(code.letterSpacing, 0);
    expect(code.fontFamily, const MonoTokens().fontFamily.code);
  });

  testWidgets('text-style/script: the language of the text decides, also in a page of a different language', (
    tester,
  ) async {
    for (final density in MonoDensity.values) {
      final (page, part) = await at(
        tester,
        Around(density: density),
        (context) => (
          textStyleOf(context, MonoTextSize.body),
          textStyleOf(context, MonoTextSize.body, locale: const Locale('hi')),
        ),
      );
      final touch = density == MonoDensity.touch;
      expect(page.fontSize! * page.height!, moreOrLessEquals(touch ? 22 : 20));
      expect(part.fontSize! * part.height!, moreOrLessEquals(touch ? 28 : 24));
      expect(part.locale, const Locale('hi'));
      expect(part.fontFamilyFallback, isNotEmpty);
    }
  });

  testWidgets('text-style/emphasis: no slant in a script with no italic, and a bold text stays bold', (tester) async {
    final weight = const MonoTokens().fontWeight;
    for (final language in ['ar', 'he', 'zh', 'ja', 'ko']) {
      final (emphasis, bold) = await at(
        tester,
        Around(locale: Locale(language)),
        (context) => (
          textStyleOf(context, MonoTextSize.body, italic: true),
          textStyleOf(context, MonoTextSize.body, italic: true, weight: weight.bold),
        ),
      );
      expect((emphasis.fontStyle, emphasis.fontWeight), (FontStyle.normal, weight.strong), reason: language);
      expect((bold.fontStyle, bold.fontWeight), (FontStyle.normal, weight.bold), reason: language);
    }
    final english = await at(
      tester,
      const Around(),
      (context) => textStyleOf(context, MonoTextSize.body, italic: true),
    );
    expect((english.fontStyle, english.fontWeight), (FontStyle.italic, weight.regular));
  });

  testWidgets('text-style/title: a title takes 60 % of the change, and is never smaller than the body', (tester) async {
    for (final density in MonoDensity.values) {
      for (final factor in [0.8, 1.0, 1.3, 2.0, 3.0]) {
        final (scaler, size) = await at(
          tester,
          Around(textSize: factor, density: density),
          (context) => (titleScalerOf(context), context.mono.fontSize),
        );
        final body = size.body * factor;
        for (final title in [size.display, size.title1, size.title2, size.title3]) {
          final grown = title * (1 + (factor - 1) * 0.6);
          final expected = grown < body ? body : grown;
          expect(scaler.scale(title), moreOrLessEquals(expected), reason: '$density $factor $title');
        }
      }
    }
  });

  testWidgets('text-style/limits: a bar stops at 130 %, and a fixed shape stops at its size', (tester) async {
    final (factor, bar, fixed, small) = await at(
      tester,
      const Around(textSize: 2),
      (context) => (
        textFactorOf(context),
        barScalerOf(context),
        fixedScalerOf(context, fontSize: 12, maxSize: 18),
        fixedScalerOf(context, fontSize: 12, maxSize: 8),
      ),
    );
    expect(factor, 2);
    expect(bar.scale(12), moreOrLessEquals(12 * 1.3));
    expect(fixed.scale(12), moreOrLessEquals(18));
    expect(small.scale(12), 12, reason: 'A limit never makes a text smaller than its normal size');
  });

  testWidgets('text-style/options: the shown style is the style that Text makes from the options of the user', (
    tester,
  ) async {
    const text = 'Two bags and one basket';
    Future<TextStyle> shown() async {
      late TextStyle style;
      await tester.pumpMono(
        Builder(
          builder: (context) {
            final plain = textStyleOf(context, MonoTextSize.body);
            style = shownStyleOf(context, plain);
            return Text(text, style: plain);
          },
        ),
      );
      expect(tester.renderObject<RenderParagraph>(find.text(text)).text.style, style);
      return style;
    }

    final plain = await shown();
    tester.useTextOptions();
    final style = await shown();
    expect((style.height, style.letterSpacing, style.wordSpacing, style.fontWeight), (2, 2, 4, FontWeight.bold));
    expect(style.fontSize, plain.fontSize);
  });

  testWidgets('directed-text: the text has its own direction and starts at the start side of the layout', (
    tester,
  ) async {
    for (final layout in TextDirection.values) {
      for (final (text, direction) in [
        ('Sample', TextDirection.ltr),
        (_hebrew, TextDirection.rtl),
        ('100 %', TextDirection.ltr),
      ]) {
        await tester.pumpMono(DirectedText(text), around: Around(direction: layout));
        final shown = tester.widget<Text>(find.text(text));
        expect(shown.textDirection, direction, reason: '$text in $layout');
        expect(shown.textAlign, layout == TextDirection.ltr ? TextAlign.left : TextAlign.right);
      }
    }
    await tester.pumpMono(const DirectedText(_hebrew, align: TextAlign.end));
    expect(tester.widget<Text>(find.text(_hebrew)).textAlign, TextAlign.right);
    await tester.pumpMono(const DirectedText(_hebrew, align: TextAlign.center, semanticLabel: 'Peace'));
    expect(tester.widget<Text>(find.text(_hebrew)).textAlign, TextAlign.center);
    expect(tester.semanticsOf(find.text(_hebrew)).label, 'Peace');
  });

  testWidgets('count: a number above the maximum has a plus sign at its right side', (tester) async {
    Future<String> count(int value, {int max = 99, Locale locale = const Locale('en')}) =>
        at(tester, Around(locale: locale), (context) => countText(context, value, max: max));
    expect(await count(0), '0');
    expect(await count(99), '99');
    expect(await count(100), '\u206699+\u2069');
    expect(await count(12, max: 9), '\u20669+\u2069');
    expect(await count(1200, max: 999), '\u2066999+\u2069');
    expect(await count(1200, max: 5000), '1,200');
    expect(await count(100, locale: const Locale('ar', 'EG')), '\u2066\u0669\u0669+\u2069');
  });
}

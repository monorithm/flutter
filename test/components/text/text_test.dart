import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/fit_row.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/base/directed_text.dart';
import 'package:monorithm_ui/src/components/text/text.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/lost_signs.dart';
import '../../common/common_tests.dart';

// n/a text/copy: the clipboard of Flutter has only plain text, thus a copy has no emphasis to keep.
// n/a text/web-row: the clause is for the web. The test of the defect "row" shows the same behavior with FitRow.

const _hebrew = '\u05e9\u05dc\u05d5\u05dd';

void main() {
  testWidgets('text: the minus sign stays on the line of its number, also next to a link', (tester) async {
    const text = 'The refund of the order is \u2212\$300.00 today';
    var presses = 0;
    for (var width = 200.0; width < 390; width += 5) {
      await tester.pumpMono(
        SizedBox(
          width: width,
          child: Column(
            children: [
              const MonoText(text),
              MonoText.rich([const MonoSpan('$text. '), MonoSpan.link('The order', onPressed: () => presses++)]),
            ],
          ),
        ),
        settle: false,
      );
      expect(find.textContaining(text, findRichText: true), findsNWidgets(2));
      expect(lostSigns(tester), isEmpty, reason: '$width px');
    }
    expect(find.bySemanticsLabel(text), findsOneWidget);
    // The mark does not move the place of the link.
    final box = tester.renderObjectList<RenderParagraph>(find.byType(RichText)).last;
    final start = box.text.toPlainText(includeSemanticsLabels: false).indexOf('The order');
    final link = box.getBoxesForSelection(TextSelection(baseOffset: start, extentOffset: start + 9)).first.toRect();
    await tester.tapAt(box.localToGlobal(link.center));
    expect(presses, 1);
  });

  RenderParagraph paragraph(WidgetTester tester, String words) =>
      tester.renderObject(find.text(words, findRichText: true));
  TextStyle style(WidgetTester tester, String words) => paragraph(tester, words).text.style!;

  /// The styles of the parts of a rich text, by their words.
  Map<String, TextStyle> parts(WidgetTester tester) {
    final found = <String, TextStyle>{};
    tester.renderObject<RenderParagraph>(find.byType(RichText)).text.visitChildren((span) {
      if (span is TextSpan && span.text != null) found[span.text!] = span.style!;
      return true;
    });
    return found;
  }

  /// The box of [words] on the screen.
  Rect boxOf(WidgetTester tester, String words) {
    final box = tester.renderObject<RenderParagraph>(find.byType(RichText).first);
    final start = box.text.toPlainText().indexOf(words);
    final boxes = box.getBoxesForSelection(TextSelection(baseOffset: start, extentOffset: start + words.length));
    return boxes.first.toRect().shift(box.localToGlobal(Offset.zero));
  }

  List<MonoSpan> sentence({VoidCallback? onRules, VoidCallback? onTerms, String before = 'Read the '}) => [
    MonoSpan(before),
    MonoSpan.link('rules', onPressed: onRules ?? () {}),
    const MonoSpan(' and the '),
    MonoSpan.link('terms', onPressed: onTerms ?? () {}),
    const MonoSpan('.'),
  ];

  testWidgets('text/heading: the level is a separate choice from the size', (tester) async {
    await tester.pumpMono(
      const Column(
        children: [
          MonoHeading('Overview', level: 1),
          MonoHeading('Orders', level: 2),
          MonoHeading('Large', level: 3, size: MonoTextSize.title1),
        ],
      ),
    );
    for (final (words, level, size) in [
      ('Overview', 1, MonoTextSize.title1),
      ('Orders', 2, MonoTextSize.title3),
      ('Large', 3, MonoTextSize.title1),
    ]) {
      final semantics = tester.semanticsOf(find.text(words));
      expect(semantics.headingLevel, level);
      expect(semantics.flagsCollection.isHeader, isTrue);
      expect(style(tester, words).fontSize, tester.monoAt(find.text(words)).metrics(size).fontSize);
    }
  });

  testWidgets('text/scale text/letter-spacing text/weight text/color: the type scale of each density', (tester) async {
    const sizes = {
      MonoTextSize.display: (32.0, 30.0, -0.03),
      MonoTextSize.title1: (24.0, 28.0, -0.01),
      MonoTextSize.title2: (20.0, 22.0, -0.02),
      MonoTextSize.title3: (16.0, 17.0, -0.01),
      MonoTextSize.bodyStrong: (14.0, 16.0, -0.01),
      MonoTextSize.body: (14.0, 16.0, -0.02),
      MonoTextSize.small: (13.0, 14.0, -0.01),
      MonoTextSize.caption: (12.0, 13.0, 0.0),
    };
    for (final density in MonoDensity.values) {
      for (final MapEntry(key: size, value: (pointer, touch, spacing)) in sizes.entries) {
        await tester.pumpMono(
          MonoText('Sample', size: size),
          around: Around(density: density),
        );
        final mono = tester.monoAt(find.text('Sample'));
        final shown = style(tester, 'Sample');
        final isTitle = size.name.startsWith('title') || size == MonoTextSize.display;
        expect(shown.fontSize, density == MonoDensity.touch ? touch : pointer, reason: size.name);
        expect(shown.letterSpacing, moreOrLessEquals(spacing * shown.fontSize!), reason: size.name);
        expect(
          shown.fontWeight,
          isTitle || size == MonoTextSize.bodyStrong ? mono.fontWeight.strong : mono.fontWeight.regular,
          reason: size.name,
        );
        expect(shown.color, isTitle ? mono.color.fgStrong : mono.color.fg, reason: size.name);
      }
    }
  });

  testWidgets('text/color: each color of the language', (tester) async {
    for (final color in MonoTextColor.values) {
      await tester.pumpMono(MonoText('Sample', color: color, strong: true));
      final mono = tester.monoAt(find.text('Sample'));
      expect(style(tester, 'Sample').color, switch (color) {
        MonoTextColor.strong => mono.color.fgStrong,
        MonoTextColor.secondary => mono.color.fg2,
        MonoTextColor.muted => mono.color.fgMuted,
        MonoTextColor.success => mono.color.successText,
        MonoTextColor.warning => mono.color.warningText,
        MonoTextColor.danger => mono.color.dangerText,
      });
      expect(style(tester, 'Sample').fontWeight, mono.fontWeight.strong);
    }
  });

  testWidgets('text/scripts: the language tag selects the script, also for a part', (tester) async {
    await tester.pumpMono(
      const MonoText.rich([MonoSpan('A part: '), MonoSpan('part', locale: Locale('ar')), MonoSpan('.')]),
    );
    final shown = parts(tester);
    expect(shown['A part: ']!.letterSpacing, lessThan(0));
    expect(shown['part']!.letterSpacing, 0);
    expect(shown['part']!.height! * shown['part']!.fontSize!, moreOrLessEquals(28));
    await tester.pumpMono(const MonoText('Sample', locale: Locale('ja')));
    expect(paragraph(tester, 'Sample').size.height, 26);
  });

  testWidgets('text/emphasis: italic, or strong and upright in a script with no italic', (tester) async {
    final weight = const MonoTokens().fontWeight;
    Future<TextStyle> emphasis({Locale? page, Locale? part, bool strong = false}) async {
      await tester.pumpMono(
        MonoText.rich([const MonoSpan('Send '), MonoSpan('now', emphasis: true, locale: part)], strong: strong),
        around: Around(locale: page ?? const Locale('en')),
      );
      return parts(tester)['now']!;
    }

    final english = await emphasis();
    expect((english.fontStyle, english.fontWeight), (FontStyle.italic, weight.regular));
    final japanese = await emphasis(page: const Locale('ja'));
    expect((japanese.fontStyle, japanese.fontWeight), (FontStyle.normal, weight.strong));
    final part = await emphasis(part: const Locale('he'), strong: true);
    expect((part.fontStyle, part.fontWeight), (FontStyle.normal, weight.strong));
    final englishPart = await emphasis(page: const Locale('ar'), part: const Locale('en'));
    expect(englishPart.fontStyle, FontStyle.italic);
  });

  testWidgets('text/user-size: a text follows the size of the user, and a title takes 60 %', (tester) async {
    double shown(String words) {
      final text = paragraph(tester, words);
      return text.textScaler.scale(text.text.style!.fontSize!);
    }

    await tester.pumpMono(
      const Column(children: [MonoText('Body'), MonoHeading('Title', level: 1), MonoHeading('Section', level: 2)]),
      around: const Around(textSize: 2),
    );
    expect(shown('Body'), 32);
    expect(shown('Title'), moreOrLessEquals(28 * 1.6));
    expect(shown('Section'), 32, reason: 'A title is never smaller than the body text');
  });

  testWidgets('text/user-size: the option for bold text changes each part of a text', (tester) async {
    await tester.pumpMono(
      Column(children: [MonoText.rich(sentence()), const MonoText('Sample')]),
      builder: (context, page) => MediaQuery(data: MediaQuery.of(context).copyWith(boldText: true), child: page!),
    );
    final weights = <FontWeight?>{};
    for (final text in tester.renderObjectList<RenderParagraph>(find.byType(RichText))) {
      text.text.visitChildren((span) {
        if (span is TextSpan && span.text != null) weights.add(span.style?.fontWeight ?? text.text.style!.fontWeight);
        return true;
      });
    }
    expect(weights, {FontWeight.bold});
  });

  testWidgets('text/numbers: each digit can have the same width', (tester) async {
    await tester.pumpMono(const MonoText('12.50', tabular: true));
    expect(style(tester, '12.50').fontFeatures, [const FontFeature.tabularFigures()]);
  });

  testWidgets('text/lines: an ellipsis for the eyes, and the full text for a screen reader', (tester) async {
    const long = 'One line ends with an ellipsis when the text is longer than the line';
    await tester.pumpMono(const MonoText(long, maxLines: 1));
    expect(paragraph(tester, long).didExceedMaxLines, isTrue);
    expect(tester.semanticsOf(find.text(long)).label, long);

    await tester.pumpMono(MonoText.rich(sentence(before: '$long, thus read the '), maxLines: 1));
    expect(tester.spoken(), ['$long, thus read the rules and the terms.', 'rules', 'terms']);
  });

  testWidgets('text/lines: a word that is longer than its line continues on the next line', (tester) async {
    await tester.pumpMono(SizedBox(width: 100, child: MonoText('a' * 25)));
    expect(tester.getSize(find.byType(MonoText)), const Size(100, 66));
    expect(tester.takeException(), isNull);
  });

  testWidgets('text/lines: all lines show while a link has the focus of a keyboard', (tester) async {
    final long = '${'This text has a limit of one line. ' * 4}Read the ';
    await tester.pumpMono(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MonoText.rich(sentence(before: long), maxLines: 1),
          MonoTextLink('View all', onPressed: () {}),
        ],
      ),
    );
    final closed = tester.getSize(find.byType(MonoText)).height;
    expect(closed, 22);
    await tester.tab();
    await tester.pumpAndSettle();
    final open = tester.getRect(find.byType(MonoText));
    expect(open.height, greaterThan(closed * 2));
    final link = boxOf(tester, 'rules');
    expect(open.contains(link.topLeft) && open.contains(link.bottomRight - const Offset(1, 1)), isTrue);
    await tester.tab(times: 2);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(MonoText)).height, closed);
  });

  testWidgets('text/lines: the link after the ellipsis scrolls into the window when it gets the focus', (tester) async {
    await tester.pumpMono(
      SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 780),
            MonoText.rich(sentence(before: '${'This text has a limit of one line. ' * 6}Read the '), maxLines: 1),
          ],
        ),
      ),
      alignment: null,
    );
    await tester.tab();
    await tester.pumpAndSettle();
    expect(boxOf(tester, 'rules').bottom, lessThanOrEqualTo(844));
  });

  testWidgets('text/focus: a screen reader knows the link that has the focus of a keyboard', (tester) async {
    await tester.pumpMono(MonoText.rich(sentence(before: 'Read the ')));
    final spoken = tester.spoken();
    await tester.tab();
    await tester.pumpAndSettle();
    final link = find.semantics.byPredicate((node) => node.flagsCollection.isFocused == Tristate.isTrue);
    expect(link.evaluate().single.label, 'rules');
    expect(link.evaluate().single.getSemanticsData().flagsCollection.isLink, isTrue);
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    expect(tester.spoken(), spoken);
  });

  testWidgets('text/lines: a press on a control below does not move it before the release', (tester) async {
    var presses = 0;
    await tester.pumpMono(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MonoText.rich(sentence(before: 'This text has a limit of one line, and its links are last. '), maxLines: 1),
          MonoButton(onPressed: () => presses++, child: const Text('Save')),
        ],
      ),
      alignment: Alignment.topCenter,
    );
    await tester.tab();
    await tester.pumpAndSettle();
    final before = tester.getRect(find.byType(MonoButton));
    final mouse = await tester.startGesture(before.center, kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 90));
    expect(tester.getRect(find.byType(MonoButton)), before);
    await mouse.up();
    await tester.pumpAndSettle();
    expect(presses, 1);
    expect(tester.getRect(find.byType(MonoButton)).top, lessThan(before.top));
  });

  testWidgets('text/direction: a text starts at the start edge', (tester) async {
    for (final direction in TextDirection.values) {
      final isLtr = direction == TextDirection.ltr;
      for (final words in ['Sample', _hebrew]) {
        await tester.pumpMono(MonoText(words), around: Around(direction: direction));
        expect(paragraph(tester, words).textAlign, isLtr ? TextAlign.left : TextAlign.right);
      }
      await tester.pumpMono(
        const MonoText('Sample', textAlign: TextAlign.end),
        around: Around(direction: direction),
      );
      expect(paragraph(tester, 'Sample').textAlign, isLtr ? TextAlign.right : TextAlign.left);
      await tester.pumpMono(
        const MonoText('Sample', textAlign: TextAlign.center),
        around: Around(direction: direction),
      );
      expect(paragraph(tester, 'Sample').textAlign, TextAlign.center);
    }
  });

  testWidgets('text/direction: a text of the app takes the place of its column, and a text of a component does not', (
    tester,
  ) async {
    await tester.pumpMono(
      DefaultTextStyle.merge(
        textAlign: TextAlign.center,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const MonoText('Text'),
            const MonoHeading('Heading', level: 2),
            MonoTextLink('Link', onPressed: () {}),
            const DirectedText('Part of a component'),
          ],
        ),
      ),
    );
    for (final text in ['Text', 'Heading', 'Link']) {
      expect(paragraph(tester, text).textAlign, TextAlign.center, reason: text);
    }
    expect(paragraph(tester, 'Part of a component').textAlign, TextAlign.left);
  });

  testWidgets('text/link-sign: a link in a text has the accent color and an underline', (tester) async {
    await tester.pumpMono(MonoText.rich(sentence()));
    final mono = tester.monoAt(find.byType(MonoText));
    final link = parts(tester)['rules']!;
    expect((link.color, link.decoration), (mono.color.accentText, TextDecoration.underline));
    expect(parts(tester)['Read the ']!.decoration, TextDecoration.none);
  });

  testWidgets('text/link-sign: a link alone has an underline at hover, and an opacity of 0.8 while pressed', (
    tester,
  ) async {
    await tester.pumpMono(
      Column(
        children: [
          MonoTextLink('View all', onPressed: () {}),
          MonoTextLink('Help', color: MonoTextLinkColor.secondary, onPressed: () {}),
        ],
      ),
    );
    final mono = tester.monoAt(find.text('Help'));
    expect(style(tester, 'View all').color, mono.color.accentText);
    expect(style(tester, 'Help').color, mono.color.fg2);
    expect(style(tester, 'View all').decoration, TextDecoration.none);
    await tester.hover(find.text('Help'));
    expect(style(tester, 'Help').decoration, TextDecoration.underline);
    expect(style(tester, 'Help').decorationColor, mono.color.fg2);
    final press = await tester.startGesture(tester.getCenter(find.text('View all')));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    final opacity = tester.renderObject<RenderOpacity>(
      find.ancestor(of: find.text('View all'), matching: find.byType(Opacity)),
    );
    expect(opacity.opacity, moreOrLessEquals(0.8));
    await press.up();
    await tester.pumpAndSettle();
  });

  testWidgets('text/link-target: a link alone is a full target, and a link in a text keeps the line height', (
    tester,
  ) async {
    for (final density in MonoDensity.values) {
      await tester.pumpMono(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MonoTextLink('Go', onPressed: () {}),
            MonoText.rich(sentence()),
          ],
        ),
        around: Around(density: density),
      );
      final mono = tester.monoAt(find.text('Go'));
      final target = tester.getSize(find.byType(MonoTextLink));
      expect(target.width, greaterThanOrEqualTo(mono.size.targetMin));
      expect(target.height, greaterThanOrEqualTo(mono.size.targetMin));
      expect(tester.getTopLeft(find.text('Go')).dx, tester.getTopLeft(find.byType(MonoTextLink)).dx);
      expect(tester.getSize(find.byType(MonoText)).height, mono.metrics(MonoTextSize.body).lineHeight);
    }
  });

  fingerAndMouse('text/moment: a press on a link emits press, and a text and a heading emit nothing', (
    tester,
    press,
  ) async {
    final opened = <String>[];
    final moments = await tester.pumpMono(
      Column(
        children: [
          const MonoHeading('Title', level: 1),
          MonoTextLink('View all', onPressed: () => opened.add('all')),
          const MonoText('Text'),
        ],
      ),
    );
    await press(find.text('Title'));
    await press(find.text('Text'));
    expect(moments, isEmpty);
    await press(find.text('View all'));
    expect(opened, ['all']);
    expect(moments, [moment(MonoMoment.press, 'text')]);
  });

  testWidgets('text/moment: a link in a text opens from each of its lines, and the words next to it do nothing', (
    tester,
  ) async {
    final opened = <String>[];
    final moments = await tester.pumpMono(
      SizedBox(
        width: 120,
        child: MonoText.rich([
          const MonoSpan('Read '),
          MonoSpan.link('delivery rules', onPressed: () => opened.add('rules')),
          const MonoSpan(' now'),
        ]),
      ),
    );
    final first = boxOf(tester, 'delivery');
    final second = boxOf(tester, 'rules');
    expect(second.top, greaterThan(first.top), reason: 'The link has two lines');
    await tester.tapAt(first.center);
    await tester.tapAt(second.center);
    expect(opened, ['rules', 'rules']);
    await tester.tapAt(boxOf(tester, 'Read').center);
    await tester.tapAt(boxOf(tester, 'now').center);
    await tester.pumpAndSettle();
    expect(opened, hasLength(2));
    expect(moments, List.filled(2, moment(MonoMoment.press, 'text')));
  });

  testWidgets('text/moment: a screen reader opens a link in a text', (tester) async {
    final opened = <String>[];
    final moments = await tester.pumpMono(MonoText.rich(sentence(onTerms: () => opened.add('terms'))));
    expect(tester.spoken(), ['Read the ', 'rules', ' and the ', 'terms', '.']);
    final link = find.semantics.byLabel('terms');
    expect(link, isSemantics(isLink: true, hasTapAction: true));
    tester.semantics.tap(link);
    expect(opened, ['terms']);
    expect(moments, hasLength(1));
  });

  testWidgets('text/focus: a key shows a ring on each line of a link, and a press shows no ring', (tester) async {
    final opened = <String>[];
    await tester.pumpMono(
      Column(
        children: [
          const MonoHeading('Title', level: 1),
          MonoText.rich(sentence(onRules: () => opened.add('rules'), onTerms: () => opened.add('terms'))),
          MonoTextLink('View all', onPressed: () => opened.add('all')),
        ],
      ),
    );
    final text = find.byType(MonoText).at(1);
    final mono = tester.monoAt(text);
    expect(text, isNot(paints..drrect(color: mono.color.ring)));
    for (final name in ['rules', 'terms', 'all']) {
      await tester.tab();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(opened.last, name);
      if (name != 'all') expect(text, paints..drrect(color: mono.color.ring));
    }
    expect(text, isNot(paints..drrect(color: mono.color.ring)));
    FocusRing ring() => tester.widget(find.descendant(of: find.byType(MonoTextLink), matching: find.byType(FocusRing)));
    expect((ring().show, ring().radius), (true, mono.radius.xs));
    await tester.tab(back: true);
    expect(ring().show, isFalse);
    await tester.click(find.text('View all'));
    await tester.pumpAndSettle();
    expect(ring().show, isFalse);
  });

  testWidgets('text/focus: the app can give the focus to a heading, which is not a Tab stop', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpMono(
      Column(
        children: [
          MonoHeading('Title', level: 1, focusNode: node),
          MonoTextLink('View all', onPressed: () {}),
        ],
      ),
    );
    await tester.tab();
    expect(node.hasFocus, isFalse);
    node.requestFocus();
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
    expect(tester.semanticsOf(find.text('Title')).flagsCollection.isHeader, isTrue);
    expect(find.ancestor(of: find.text('Title'), matching: find.byType(FocusRing)), findsNothing);
  });

  testWidgets('text/no-direct-feedback: a link starts no haptic and no sound', (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpMono(MonoTextLink('View all', onPressed: () {}));
    calls.clear();
    await tester.tap(find.byType(MonoTextLink));
    expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
  });

  testWidgets('row: next to a long title, a price has one line and its full width', (tester) async {
    await tester.pumpMono(
      const SizedBox(
        width: 320,
        child: FitRow(
          gap: 8,
          text: MonoText('A long title of a product with many words'),
          end: MonoText('1,240.00', tabular: true),
        ),
      ),
      around: const Around(size: Windows.narrow, textSize: 2),
    );
    final price = paragraph(tester, '1,240.00');
    expect(price.size.width, greaterThanOrEqualTo(price.getMinIntrinsicWidth(double.infinity)));
    expect(price.size.height, 44);
  });

  testWidgets('change: links come and go, and the text goes away while a link has the focus', (tester) async {
    await tester.pumpMono(MonoText.rich(sentence(before: 'A long text with a limit of one line. '), maxLines: 1));
    await tester.tab(times: 2);
    await tester.pumpMono(MonoText.rich([const MonoSpan('Read the '), MonoSpan.link('rules', onPressed: () {})]));
    expect(tester.takeException(), isNull);
    await tester.pumpMono(const MonoText.rich([MonoSpan('Read the '), MonoSpan.link('rules', onPressed: null)]));
    expect(tester.semantics.find(find.byType(MonoText)).label, contains('Read the'));
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  final samples = <String, WidgetBuilder>{
    'type scale': (context) => Column(
      children: [for (final size in MonoTextSize.values) MonoText('Ihre Einstellungen sind gespeichert', size: size)],
    ),
    'links': (context) => Column(
      children: [
        const MonoHeading('Datenschutzbestimmungen und Lieferung', level: 1),
        MonoText.rich(sentence(before: 'Lesen Sie die Datenschutzbestimmungen und dann die ')),
        MonoTextLink('Alle Bestellungen dieser Woche anzeigen', onPressed: () {}),
      ],
    ),
  };
  sizeTests('text', samples);
  targetTests('text', samples);
  contrastTests('text', samples);

  testWidgets('text/scripts: a link in a different language has the style of its script', (tester) async {
    await tester.pumpMono(
      MonoTextLink('\u0627\u0644\u0639\u0631\u0628\u064a\u0629', locale: const Locale('ar'), onPressed: () {}),
    );
    final link = tester.widget<Text>(find.byType(Text));
    await tester.pumpMono(const MonoText('\u0627\u0644\u0639\u0631\u0628\u064a\u0629', locale: Locale('ar')));
    final text = tester.widget<Text>(find.byType(Text));
    expect(link.locale, const Locale('ar'));
    expect(link.style!.height, text.style!.height);
    expect(link.style!.letterSpacing, text.style!.letterSpacing);
  });
}

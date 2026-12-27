import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/components/avatar/avatar.dart';
import 'package:monorithm_ui/src/components/identity_line/identity_line.dart';
import 'package:monorithm_ui/src/components/identity_line/name_and_handle.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

const _stacked = MonoIdentityLineVariant.stacked;
const _arabicName =
    '\u0645\u062a\u062c\u0631 \u0627\u0644\u062d\u0642\u0627\u0626\u0628 '
    '\u0648\u0627\u0644\u0633\u0644\u0627\u0644 \u0627\u0644\u0635\u063a\u064a\u0631\u0629';

void main() {
  Finder line() => find.byType(MonoIdentityLine);
  RenderParagraph paragraph(WidgetTester tester, String words) =>
      tester.renderObject(find.textContaining(words, findRichText: true).first);
  Rect box(WidgetTester tester, String words) => tester.getRect(find.textContaining(words, findRichText: true).first);
  bool showsHandle(WidgetTester tester) =>
      tester.renderObject<RenderNameAndHandle>(find.byType(NameAndHandle)).showsHandle;

  testWidgets('identity-line/name-once: the name, the meaning of the sign, then the handle', (tester) async {
    await tester.pumpMono(const MonoIdentityLine(name: 'Alex Kim', handle: '@alexkim'));
    expect(tester.spoken(), ['Alex Kim, @alexkim']);
    await tester.pumpMono(const MonoIdentityLine(name: 'Alex Kim', handle: '@alexkim', verified: true));
    expect(tester.spoken(), ['Alex Kim, Verified account, @alexkim']);
    await tester.pumpMono(
      const MonoIdentityLine(name: 'Sample shop', verified: true, verifiedLabel: 'Verified seller', variant: _stacked),
    );
    expect(tester.spoken(), ['Sample shop, Verified seller']);
  });

  testWidgets('identity-line/layout identity-line/avatar identity-line/direction: the two variants', (tester) async {
    for (final direction in TextDirection.values) {
      double gap(Rect first, Rect second) =>
          direction == TextDirection.ltr ? second.left - first.right : first.left - second.right;
      await tester.pumpMono(
        const MonoIdentityLine(name: 'Alex Kim', handle: '@alexkim'),
        around: Around(direction: direction),
      );
      var avatar = tester.getRect(find.byType(MonoAvatar));
      expect(avatar.size, const Size.square(24));
      expect(gap(avatar, box(tester, 'Alex Kim')), moreOrLessEquals(8, epsilon: 0.01));
      expect(gap(box(tester, 'Alex Kim'), box(tester, '@alexkim')), moreOrLessEquals(8, epsilon: 0.01));
      expect(box(tester, 'Alex Kim').center.dy, moreOrLessEquals(box(tester, '@alexkim').center.dy, epsilon: 0.51));

      await tester.pumpMono(
        const MonoIdentityLine(
          name: 'Sample shop',
          handle: '24 members',
          kind: MonoAvatarKind.organization,
          variant: _stacked,
        ),
        around: Around(direction: direction),
      );
      avatar = tester.getRect(find.byType(MonoAvatar));
      expect(avatar.size, const Size.square(40));
      expect(tester.widget<MonoAvatar>(find.byType(MonoAvatar)).kind, MonoAvatarKind.organization);
      expect(gap(avatar, box(tester, 'Sample shop')), moreOrLessEquals(12, epsilon: 0.01));
      expect(box(tester, '24 members').top - box(tester, 'Sample shop').bottom, 2);
      final edge = direction == TextDirection.ltr ? (Rect box) => box.left : (Rect box) => box.right;
      expect(edge(box(tester, '24 members')), moreOrLessEquals(edge(box(tester, 'Sample shop')), epsilon: 0.01));
    }
  });

  testWidgets('identity-line/style: the name is small and strong, and the handle is a muted caption', (tester) async {
    for (final density in MonoDensity.values) {
      await tester.pumpMono(
        const MonoIdentityLine(name: 'Alex Kim', handle: '@alexkim'),
        around: Around(density: density),
      );
      final mono = tester.monoAt(line());
      final name = paragraph(tester, 'Alex Kim').text.style!;
      final handle = paragraph(tester, '@alexkim').text.style!;
      expect(
        (name.fontSize, name.fontWeight, name.color),
        (mono.fontSize.small, mono.fontWeight.strong, mono.color.fg),
      );
      expect((handle.fontSize, handle.color), (mono.fontSize.caption, mono.color.fgMuted));
    }
  });

  testWidgets('identity-line/long: the handle becomes shorter first, then the name wraps and is never cut', (
    tester,
  ) async {
    const name = 'The Sample shop for bags, baskets, and small furniture';
    Future<void> show(double width, {String name = 'Alex Kim', String handle = '@a-very-long-handle-of-a-person'}) =>
        tester.pumpMono(
          SizedBox(
            width: width,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: MonoIdentityLine(name: name, handle: handle),
            ),
          ),
        );
    await show(220);
    expect(paragraph(tester, 'Alex Kim').size.height, tester.monoAt(line()).metrics(MonoTextSize.small).lineHeight);
    expect(paragraph(tester, '@a-very').didExceedMaxLines, isTrue);
    expect(tester.getRect(line()).right, lessThanOrEqualTo(tester.getRect(find.byType(Align).last).right + 0.01));
    expect(tester.spoken(), ['Alex Kim, @a-very-long-handle-of-a-person']);

    await show(200, name: name, handle: '@sampleshop');
    expect(showsHandle(tester), isFalse, reason: 'The handle has no place');
    expect(paragraph(tester, 'The Sample').didExceedMaxLines, isFalse);
    expect(paragraph(tester, 'The Sample').size.height, greaterThan(40));
    expect(tester.spoken(), ['$name, @sampleshop']);
    expect(tester.takeException(), isNull);
  });

  for (final options in [false, true]) {
    testWidgets(
      'identity-line/verified: the sign is on the line of the last word, at its end side${options ? ', with the text options' : ''}',
      (tester) async {
        if (options) tester.useTextOptions();
        for (final (name, isLtr) in [('The Sample shop for bags and baskets', true), (_arabicName, false)]) {
          for (final layout in TextDirection.values) {
            for (var width = 120.0; width <= 400; width += 5) {
              await tester.pumpMono(
                SizedBox(
                  width: width,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: MonoIdentityLine(name: name, handle: '@sampleshop', verified: true),
                  ),
                ),
                around: Around(direction: layout),
              );
              final text = paragraph(tester, name);
              final origin = text.localToGlobal(Offset.zero);
              final last = text
                  .getBoxesForSelection(TextSelection(baseOffset: name.length - 1, extentOffset: name.length))
                  .last
                  .toRect()
                  .shift(origin);
              final sign = tester.getRect(find.byType(MonoIcon));
              final reason = '$width px, $layout, $name';
              expect(sign.center.dy, inInclusiveRange(last.top, last.bottom), reason: reason);
              expect(
                isLtr ? sign.left - last.right : last.left - sign.right,
                moreOrLessEquals(8, epsilon: 0.1),
                reason: reason,
              );
              expect(sign.size, const Size.square(14), reason: reason);
              final box = tester.getRect(line()).inflate(0.1);
              expect(sign.left >= box.left && sign.right <= box.right, isTrue, reason: '$reason: $sign $box');
              // The place for the sign makes no empty line.
              final height = (text.parent! as RenderBox).size.height;
              expect(height - (last.center.dy - origin.dy), lessThan(last.height + 6), reason: reason);
            }
          }
        }
        final mono = tester.monoAt(line());
        expect(tester.widget<MonoIcon>(find.byType(MonoIcon)).color, mono.color.accent);
      },
    );
  }

  testWidgets('identity-line/verified: the sign has the size of the name, also for a large text', (tester) async {
    await tester.pumpMono(const MonoIdentityLine(name: 'Alex Kim', verified: true), around: const Around(textSize: 2));
    expect(tester.getRect(find.byType(MonoIcon)).size, const Size.square(28));
  });

  testWidgets('identity-line/link identity-line/static: one link, and the name has an underline at hover', (
    tester,
  ) async {
    await tester.pumpMono(MonoIdentityLine(name: 'Sam Rivera', handle: '@sam', onPressed: () {}));
    expect(tester.getSemantics(line()), isSemantics(label: 'Sam Rivera, @sam', isLink: true, hasTapAction: true));
    TextDecoration? decoration() => paragraph(tester, 'Sam Rivera').text.style!.decoration;
    expect(decoration(), TextDecoration.none);
    await tester.hover(find.textContaining('@sam'));
    expect(decoration(), TextDecoration.underline);

    await tester.pumpMono(const MonoIdentityLine(name: 'Sam Rivera', handle: '@sam'));
    expect(decoration(), TextDecoration.none);
    expect(find.descendant(of: line(), matching: find.byType(Focus)), findsNothing);
    expect(tester.semanticsOf(line()).actions, 0);
  });

  testWidgets('identity-line/target: a link is a full target', (tester) async {
    for (final density in MonoDensity.values) {
      await tester.pumpMono(
        MonoIdentityLine(name: 'S', onPressed: () {}),
        around: Around(density: density),
      );
      final size = tester.getSize(line());
      final least = tester.monoAt(line()).size.targetMin;
      expect(size.height, greaterThanOrEqualTo(least));
      expect(size.width, greaterThanOrEqualTo(least));
    }
  });

  testWidgets('identity-line/focus: a key shows the ring around the line', (tester) async {
    var presses = 0;
    await tester.pumpMono(MonoIdentityLine(name: 'Sam Rivera', handle: '@sam', onPressed: () => presses++));
    await tester.tab();
    final mono = tester.monoAt(line());
    final ring = tester.widget<FocusRing>(find.byType(FocusRing));
    expect((ring.show, ring.radius, ring.form), (true, mono.radius.sm, FocusRingForm.outside));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(presses, 1);
  });

  testWidgets('identity-line/direction: the texts keep the direction of their script', (tester) async {
    await tester.pumpMono(
      const MonoIdentityLine(name: _arabicName, handle: '@sampleshop'),
      around: const Around(direction: TextDirection.rtl),
    );
    expect(paragraph(tester, _arabicName).textDirection, TextDirection.rtl);
    expect(paragraph(tester, '@sampleshop').textDirection, TextDirection.ltr);
  });

  fingerAndMouse('identity-line/moment: only a link emits press', (tester, press) async {
    var presses = 0;
    final moments = await tester.pumpMono(
      Column(
        children: [
          const MonoIdentityLine(name: 'Alex Kim'),
          MonoIdentityLine(name: 'Sam Rivera', onPressed: () => presses++),
        ],
      ),
    );
    await press(line().first);
    expect(moments, isEmpty);
    await press(line().last);
    expect(presses, 1);
    expect(moments, [moment(MonoMoment.press, 'identity-line')]);
  });

  testWidgets('identity-line/no-direct-feedback: no haptic and no sound', (tester) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpMono(MonoIdentityLine(name: 'Sam Rivera', onPressed: () {}));
    calls.clear();
    await tester.tap(line());
    expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
  });

  final samples = <String, WidgetBuilder>{
    for (final variant in MonoIdentityLineVariant.values)
      variant.name: (context) => MonoIdentityLine(
        name: 'Der Laden f\u00fcr Taschen und Kleinm\u00f6belherstellung',
        handle: '@der-laden-mit-einem-langen-namen',
        variant: variant,
        verified: true,
        onPressed: () {},
      ),
  };
  sizeTests('identity-line', samples);
  targetTests('identity-line', samples);
  contrastTests('identity-line', samples);

  testWidgets('identity-line/verified: a verified line can be in a selection area of the app', (tester) async {
    await tester.pumpMono(
      SelectableRegion(
        selectionControls: emptyTextSelectionControls,
        child: const MonoIdentityLine(name: 'Sam Rivera', handle: '@sam', verified: true),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  Future<List<double>> signAlone(WidgetTester tester, String name) async {
    final widths = <double>[];
    for (var width = 110.0; width < 220; width += 2) {
      await tester.pumpMono(
        SizedBox(
          width: width,
          child: MonoIdentityLine(name: name, verified: true),
        ),
      );
      final line = find.byType(MonoIdentityLine);
      final text = tester.renderObject<RenderParagraph>(
        find.descendant(of: line, matching: find.byType(RichText)).last,
      );
      final end = name.trimRight().length;
      final last = text.getBoxesForSelection(TextSelection(baseOffset: end - 1, extentOffset: end)).last.toRect();
      final sign = tester.getRect(find.byType(MonoIcon).last);
      if ((sign.center.dy - last.shift(text.localToGlobal(Offset.zero)).center.dy).abs() > 4) widths.add(width);
    }
    return widths;
  }

  testWidgets('identity-line/verified: the sign stays on the line of the last word when the name ends with a space', (
    tester,
  ) async {
    expect(await signAlone(tester, 'Sam Rivera '), isEmpty);
  });

  testWidgets('identity-line/verified: the sign stays on the line of the end of a word that is longer than the line', (
    tester,
  ) async {
    expect(await signAlone(tester, 'Samriverasamriverasam'), isEmpty);
  });

  testWidgets('identity-line/layout: an empty handle takes no place', (tester) async {
    const stacked = MonoIdentityLineVariant.stacked;
    await tester.pumpMono(const MonoIdentityLine(name: 'Sam', variant: stacked));
    final name = find.textContaining('Sam', findRichText: true).last;
    final before = tester.getCenter(name);
    await tester.pumpMono(const MonoIdentityLine(name: 'Sam', handle: '', variant: stacked));
    expect(tester.getCenter(name), before);
  });

  testWidgets('identity-line/link: autofocus gives the focus to the link', (tester) async {
    var pressed = 0;
    await tester.pumpMono(MonoIdentityLine(name: 'Sam', onPressed: () => pressed++, autofocus: true));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 300));
    expect(pressed, 1);
  });
}

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/base/tone.dart';
import 'package:monorithm_ui/src/components/avatar/avatar.dart';
import 'package:monorithm_ui/src/components/badge/badge.dart';
import 'package:monorithm_ui/src/components/list_row/list_row.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';

import '../../common/common_tests.dart';

const _long = 'A member with a long name that does not fit on one line of the screen';

void main() {
  Finder row([String? title]) => title == null ? find.byType(MonoListRow) : find.widgetWithText(MonoListRow, title);
  Finder target([String? title]) => find.descendant(of: row(title), matching: find.byType(Pressable));
  Rect box(WidgetTester tester, String words) => tester.getRect(find.text(words, findRichText: true));
  RenderParagraph paragraph(WidgetTester tester, String words) =>
      tester.renderObject(find.descendant(of: find.text(words), matching: find.byType(RichText)));
  TextStyle style(WidgetTester tester, String words) => paragraph(tester, words).text.style!;
  // A text of an amount has the signs that keep its direction.
  Finder amount(String words) => find.textContaining(words, findRichText: true).first;
  BoxDecoration fill(WidgetTester tester, [String? title]) =>
      tester.widget<DecoratedBox>(find.descendant(of: row(title), matching: find.byType(DecoratedBox)).first).decoration
          as BoxDecoration;
  bool hasFocus(WidgetTester tester, String title) => find
      .descendant(of: row(title), matching: find.byElementPredicate((it) => it == primaryFocus?.context))
      .evaluate()
      .isNotEmpty;

  MonoListRow order(
    String title, {
    VoidCallback? onPressed,
    MonoListRowVariant variant = MonoListRowVariant.plain,
    String value = 'EUR 48.00',
    FocusNode? focusNode,
  }) => MonoListRow.link(
    key: ValueKey(title),
    variant: variant,
    start: MonoAvatar(name: title, decorative: true),
    title: title,
    text: '#1048',
    code: true,
    value: value,
    badge: const MonoBadge('Paid', tone: MonoTone.info),
    focusNode: focusNode,
    onPressed: onPressed ?? () {},
  );

  testWidgets('list-row/role list-row/name: a link or a button, and one name in the sequence of the contract', (
    tester,
  ) async {
    await tester.pumpMono(order('Sam Rivera', variant: MonoListRowVariant.outline));
    expect(
      tester.getSemantics(target()),
      isSemantics(label: 'Sam Rivera #1048 EUR 48.00 Paid', isLink: true, hasTapAction: true),
    );
    expect(tester.semanticsOf(target()).flagsCollection.isButton, isFalse);
    expect(tester.spoken(), ['Sam Rivera #1048 EUR 48.00 Paid']);
    await tester.pumpMono(
      MonoListRow.button(
        start: Semantics(label: 'Truck', child: const MonoIcon(MonoIcons.user)),
        title: 'Sequence',
        value: 'Newest first',
        onPressed: () {},
      ),
    );
    expect(tester.getSemantics(target()), isSemantics(label: 'Sequence Newest first', isButton: true));
    expect(tester.spoken(), ['Sequence Newest first']);
  });

  testWidgets('list-row/one-target: a press at each edge of the row starts the action', (tester) async {
    var presses = 0;
    await tester.pumpMono(
      MonoList(
        label: 'Orders',
        children: [order('Sam Rivera', onPressed: () => presses++)],
      ),
    );
    final area = tester.getRect(row());
    expect(area.width, 390);
    for (final place in [area.topLeft, area.topRight, area.bottomLeft, area.bottomRight]) {
      await tester.tapAt(place + (area.center - place) * 0.02);
    }
    expect(presses, 4);
    expect(find.descendant(of: row(), matching: find.byType(Pressable)), findsOneWidget);
  });

  testWidgets('list-row/list: a list with a name and items, with no gap for plain rows and 8 px for outline rows', (
    tester,
  ) async {
    await tester.pumpMono(MonoList(label: 'Orders', children: [order('Alpha'), order('Beta'), order('Gamma')]));
    final list = tester.getSemantics(find.byType(MonoList));
    expect((list.label, list.role), ('Orders', SemanticsRole.list));
    final roles = <SemanticsRole>[];
    list.visitChildren((node) {
      roles.add(node.role);
      return true;
    });
    expect(roles, List.filled(3, SemanticsRole.listItem));
    expect(tester.getTopLeft(row('Beta')).dy, tester.getBottomLeft(row('Alpha')).dy);
    expect(tester.getTopLeft(row('Gamma')).dy, tester.getBottomLeft(row('Beta')).dy);

    const outline = MonoListRowVariant.outline;
    await tester.pumpMono(
      MonoList(
        label: 'Orders',
        children: [
          order('Alpha', variant: outline),
          order('Beta', variant: outline),
        ],
      ),
    );
    expect(tester.getTopLeft(row('Beta')).dy - tester.getBottomLeft(row('Alpha')).dy, 8);
    expect(tester.getTopLeft(row('Alpha')).dy, tester.getTopLeft(find.byType(MonoList)).dy);
  });

  testWidgets('list-row/layout: the gaps, the badge below the value, and the minimum heights', (tester) async {
    await tester.pumpMono(order('Sam Rivera', variant: MonoListRowVariant.outline));
    expect(box(tester, 'Sam Rivera').left - tester.getRect(find.byType(MonoAvatar)).right, 12);
    final badge = tester.getRect(find.byType(MonoBadge));
    final value = tester.getRect(amount('EUR 48.00'));
    final chevron = tester.getRect(find.byType(MonoIcon));
    expect(badge.top - value.bottom, moreOrLessEquals(4, epsilon: 0.01));
    expect(badge.right, moreOrLessEquals(value.right, epsilon: 0.01));
    expect(chevron.left - badge.right, moreOrLessEquals(12, epsilon: 0.01));
    expect(box(tester, '#1048').top - box(tester, 'Sam Rivera').bottom, 2);
    for (final (variant, height) in [(MonoListRowVariant.plain, 72.0), (MonoListRowVariant.outline, 56.0)]) {
      await tester.pumpMono(MonoListRow.link(variant: variant, title: 'Alpha', onPressed: () {}));
      expect(tester.getSize(row()).height, height);
      expect(box(tester, 'Alpha').center.dy, moreOrLessEquals(tester.getCenter(row()).dy, epsilon: 0.5));
    }
  });

  testWidgets('list-row/style list-row/code: the size, the color, and the font of each text', (tester) async {
    await tester.pumpMono(order('Sam Rivera', value: '-5.00'));
    final mono = tester.monoAt(row());
    expect(
      (style(tester, 'Sam Rivera').fontSize, style(tester, 'Sam Rivera').color),
      (mono.fontSize.body, mono.color.fg),
    );
    final text = style(tester, '#1048');
    expect((text.fontSize, text.color), (mono.fontSize.caption, mono.color.fgMuted));
    expect(text.fontFamily, contains(mono.fontFamily.code));
    final value = tester.renderObject<RenderParagraph>(amount('\u22125.00')).text.style!;
    expect((value.fontWeight, value.color), (mono.fontWeight.strong, mono.color.fgStrong));
    expect(value.fontFeatures, contains(const FontFeature.tabularFigures()));
    expect(tester.spoken().single, contains('\u22125.00'));
  });

  group('list-row/long:', () {
    testWidgets('a long title goes to more lines, and the value stays on one line', (tester) async {
      await tester.pumpMono(
        MonoListRow.link(title: _long, text: _long.toLowerCase(), value: 'EUR 12,480.00', onPressed: () {}),
      );
      final value = tester.renderObject<RenderParagraph>(amount('EUR 12,480.00'));
      expect(value.size.height, lessThan(30));
      expect(tester.getRect(amount('EUR 12,480.00')).left, greaterThan(box(tester, _long).right));
      expect(paragraph(tester, _long).didExceedMaxLines, isFalse);
      expect(tester.getSize(row()).height, greaterThan(72));
    });

    testWidgets('the end part goes below the texts when a word has too little space', (tester) async {
      await tester.pumpMono(
        SizedBox(
          width: 280,
          child: MonoListRow.link(title: 'Internationalising', value: '1,240.00', onPressed: () {}),
        ),
        around: const Around(textSize: 1.6),
      );
      final title = box(tester, 'Internationalising');
      final value = tester.getRect(amount('1,240.00'));
      expect(value.top, greaterThanOrEqualTo(title.bottom));
      expect(value.right, moreOrLessEquals(tester.getRect(row()).right - 16, epsilon: 0.01));
      final lines = paragraph(
        tester,
        'Internationalising',
      ).getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 18)).map((it) => it.top).toSet();
      expect(lines, hasLength(1));
    });

    testWidgets('a value longer than the full line goes to a second line', (tester) async {
      await tester.pumpMono(
        SizedBox(
          width: 200,
          child: MonoListRow.link(title: 'Alpha', value: 'Newest first, then the largest total', onPressed: () {}),
        ),
      );
      final value = tester.getRect(amount('Newest first'));
      expect(value.height, greaterThan(40));
      expect(value.width, lessThanOrEqualTo(200 - 32));
    });

    testWidgets('each row is as high as its texts in a surface with little space', (tester) async {
      await tester.pumpMono(
        SizedBox(
          height: 160,
          child: SingleChildScrollView(
            child: MonoList(label: 'Orders', children: [order('Alpha'), order('Beta'), order('Gamma')]),
          ),
        ),
      );
      for (final title in ['Alpha', 'Beta', 'Gamma']) {
        expect(tester.getSize(row(title)).height, greaterThanOrEqualTo(72));
      }
    });
  });

  testWidgets('list-row/outline: the surface, the border, the corners, and the chevron', (tester) async {
    await tester.pumpMono(order('Sam Rivera', variant: MonoListRowVariant.outline));
    final mono = tester.monoAt(row());
    final look = fill(tester);
    expect(look.color, mono.color.surface);
    expect(look.border, Border.all(color: mono.color.line));
    expect(look.borderRadius, BorderRadius.circular(mono.radius.lg));
    expect(tester.widget<MonoIcon>(find.byType(MonoIcon)).size, 18);
    await tester.pumpMono(order('Sam Rivera'));
    expect(find.byType(MonoIcon), findsNothing);
    expect(fill(tester).border, isNull);
    await tester.pumpMono(MonoListRow.link(title: 'Alpha', chevron: true, onPressed: () {}));
    expect(find.byType(MonoIcon), findsOneWidget);
  });

  testWidgets('list-row/fill: hover only for a mouse, pressed for each pointer, with sufficient contrast', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      await tester.pumpMono(order('Sam Rivera'), around: Around(brightness: brightness));
      final color = tester.monoAt(row()).color;
      final finger = await tester.startGesture(tester.getCenter(row()));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 400));
      expect(fill(tester).color, color.pressed);
      expect(style(tester, '#1048').color, color.fg2);
      await expectTextContrast(tester, reason: 'pressed, $brightness');
      await finger.up();
      await tester.pumpAndSettle();
      expect(fill(tester).color!.a, 0, reason: 'No hover after a finger');
      final mouse = await tester.hover(row());
      await tester.pumpAndSettle();
      expect(fill(tester).color, color.hover);
      await expectTextContrast(tester, reason: 'hover, $brightness');
      await mouse.removePointer();
    }
  });

  testWidgets('list-row/focus: the ring is on the inner side for a plain row, and outside for an outline', (
    tester,
  ) async {
    FocusRing ring() => tester.widget(find.descendant(of: row(), matching: find.byType(FocusRing)));
    await tester.pumpMono(order('Alpha'));
    expect(ring().show, isFalse);
    await tester.tab();
    expect((ring().show, ring().form), (true, FocusRingForm.inside));
    await tester.pumpMono(order('Beta', variant: MonoListRowVariant.outline));
    await tester.tab();
    expect((ring().show, ring().form, ring().radius), (true, FocusRingForm.outside, tester.monoAt(row()).radius.lg));
  });

  group('list-row/focus-stays:', () {
    late StateSetter change;
    late List<String> titles;
    late bool hasList;
    final outside = FocusNode(debugLabel: 'outside');
    final presses = <String>[];

    /// A list whose rows go away at a press.
    Future<void> show(WidgetTester tester) async {
      titles = ['Alpha', 'Beta', 'Gamma'];
      hasList = true;
      presses.clear();
      await tester.pumpMono(
        FocusHome(
          label: 'Page',
          child: StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return Column(
                children: [
                  if (hasList)
                    MonoList(
                      label: 'Orders',
                      children: [
                        for (final title in titles)
                          order(
                            title,
                            onPressed: () {
                              presses.add(title);
                              setState(() => titles.remove(title));
                            },
                          ),
                      ],
                    ),
                  Focus(focusNode: outside, child: const SizedBox(width: 50, height: 50)),
                ],
              );
            },
          ),
        ),
      );
    }

    FocusNode homeOf(WidgetTester tester, Finder finder) => FocusHome.maybeOf(tester.element(finder))!;

    testWidgets('after a key, the next row, then the previous row, then the first new row', (tester) async {
      await show(tester);
      await tester.tab(times: 2);
      expect(hasFocus(tester, 'Beta'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(titles, ['Alpha', 'Gamma']);
      expect(hasFocus(tester, 'Gamma'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(hasFocus(tester, 'Alpha'), isTrue);
      change(() => titles = ['Delta', 'Epsilon']);
      await tester.pumpAndSettle();
      expect(hasFocus(tester, 'Delta'), isTrue);
    });

    testWidgets('after a press, the list, and the next Space presses no row', (tester) async {
      await show(tester);
      await tester.click(row('Beta'));
      await tester.pumpAndSettle();
      expect(titles, ['Alpha', 'Gamma']);
      expect(homeOf(tester, row('Alpha')).hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(presses, ['Beta']);
    });

    testWidgets('when the list goes away, the part of the page around it', (tester) async {
      await show(tester);
      await tester.tab();
      change(() => hasList = false);
      await tester.pumpAndSettle();
      expect(homeOf(tester, find.byType(Column).last).hasPrimaryFocus, isTrue);
      expect(outside.hasFocus, isFalse);
    });

    testWidgets('a control that the app selects keeps the focus', (tester) async {
      await show(tester);
      await tester.tab();
      change(() => titles.remove('Alpha'));
      outside.requestFocus();
      await tester.pumpAndSettle();
      expect(outside.hasPrimaryFocus, isTrue);
    });

    testWidgets('a lazy list keeps the row with the focus when it scrolls away', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpMono(
        ListView.builder(controller: scroll, itemCount: 60, itemBuilder: (context, index) => order('Order $index')),
        alignment: null,
      );
      await tester.tab(times: 2);
      final focused = primaryFocus;
      expect(hasFocus(tester, 'Order 1'), isTrue);
      scroll.jumpTo(3000);
      await tester.pumpAndSettle();
      expect(primaryFocus, focused);
      expect(focused!.context!.mounted, isTrue);
      expect(scroll.offset, 3000);
    });
  });

  removalTests(
    'list-row',
    build: (items, onRemove) => MonoList(
      label: 'Orders',
      children: [for (final item in items) order(item, onPressed: () => onRemove(item))],
    ),
    remove: row,
  );

  testWidgets('list-row/disabled: it stays in the focus order, does nothing, and tells its cause', (tester) async {
    final moments = await tester.pumpMono(
      const MonoListRow.button(
        variant: MonoListRowVariant.outline,
        title: 'Delivery to a pickup point',
        text: 'Not available for this order',
        onPressed: null,
        disabledReason: 'The order is too large',
      ),
    );
    await tester.tab();
    expect(hasFocus(tester, 'Delivery to a pickup point'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.tap(row());
    await tester.pumpAndSettle();
    expect(moments, isEmpty);
    expect(
      tester.getSemantics(target()),
      isSemantics(isButton: true, isEnabled: false, hint: 'The order is too large'),
    );
    final opacity = tester.widget<Opacity>(find.descendant(of: row(), matching: find.byType(Opacity)).first);
    expect(opacity.opacity, tester.monoAt(row()).opacity.disabled);
    await tester.hover(row());
    await tester.pumpAndSettle();
    expect(fill(tester).color, tester.monoAt(row()).color.surface);
  });

  testWidgets('list-row/direction: the sides change, and the lines of each text start at the side of the page', (
    tester,
  ) async {
    await tester.pumpMono(
      MonoListRow.link(
        variant: MonoListRowVariant.outline,
        start: const MonoIcon(MonoIcons.user),
        title: _long,
        value: '-5.00',
        onPressed: () {},
      ),
      around: const Around(direction: TextDirection.rtl),
    );
    final icons = find.byType(MonoIcon);
    expect(tester.getRect(icons.first).right, moreOrLessEquals(tester.getRect(row()).right - 14, epsilon: 0.01));
    expect(tester.getRect(icons.last).left, moreOrLessEquals(tester.getRect(row()).left + 14, epsilon: 0.01));
    expect(MonoIcons.chevronRight.mirror, isTrue);
    final text = paragraph(tester, _long);
    expect(text.textDirection, TextDirection.ltr);
    final lines = text.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: _long.length));
    expect(lines.last.right, moreOrLessEquals(text.size.width, epsilon: 6), reason: 'The last line is at the right');
    expect(lines.last.left, greaterThan(0));
  });

  fingerAndMouse('list-row/moment: press comes at the release, before the action', (tester, press) async {
    late final List<Object> moments;
    var before = -1;
    moments = await tester.pumpMono(order('Alpha', onPressed: () => before = moments.length));
    final finger = await tester.startGesture(tester.getCenter(row()));
    await tester.pump(const Duration(milliseconds: 200));
    expect(moments, isEmpty);
    await finger.cancel();
    await press(row());
    expect(moments, [moment(MonoMoment.press, 'list-row')]);
    expect(before, 1);
  });

  testWidgets('list-row/no-direct-feedback: no haptic and no sound', (tester) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpMono(order('Alpha'));
    calls.clear();
    await tester.tap(row());
    expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
  });

  final samples = <String, WidgetBuilder>{
    'a list': (_) => MonoList(label: 'Orders', children: [order('Sam Rivera'), order(_long)]),
    'an outline': (_) => MonoListRow.button(
      variant: MonoListRowVariant.outline,
      start: const MonoIcon(MonoIcons.user),
      title: 'Delivery to your address',
      text: 'EUR 4.90, 1 to 2 days',
      onPressed: () {},
    ),
  };
  sizeTests('list-row', samples);
  targetTests('list-row', samples);
  contrastTests('list-row', samples);
}

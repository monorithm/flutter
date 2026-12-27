import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/field_frame.dart';
import 'package:monorithm_ui/src/base/in_view.dart';
import 'package:monorithm_ui/src/base/keyboard_bar.dart';
import 'package:monorithm_ui/src/base/message_line.dart';
import 'package:monorithm_ui/src/base/text_entry.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';

import '../common/common_tests.dart';

void main() {
  const box = FieldBox(child: SizedBox(height: 20));

  group('FieldFrame', () {
    testWidgets('has 6 px above and below the control', (tester) async {
      await tester.pumpMono(const FieldFrame(label: 'Name', help: 'As on your documents', child: box));
      final control = tester.getRect(find.byType(FieldBox));
      expect(control.top - tester.getRect(find.text('Name')).bottom, 6);
      expect(tester.getRect(find.text('As on your documents')).top - control.bottom, 6);
      expect(control.height, tester.monoAt(find.byType(FieldBox)).size.controlMd);
    });

    testWidgets('has no space for a message that is not there', (tester) async {
      await tester.pumpMono(
        const FieldFrame(label: 'Name', disabledReason: 'Not now', error: 'Wrong', enabled: false, child: box),
      );
      expect(find.text('Not now'), findsOneWidget);
      expect(find.text('Wrong'), findsNothing);
      await tester.pumpMono(const FieldFrame(label: 'Name', disabledReason: 'Not now', child: box));
      expect(find.text('Not now'), findsNothing);
      expect(tester.getRect(find.byType(FieldFrame)).bottom, tester.getRect(find.byType(FieldBox)).bottom);
    });

    testWidgets('a press on the label does not take the focus from the text', (tester) async {
      final text = TextEditingController();
      final node = FocusNode();
      addTearDown(text.dispose);
      addTearDown(node.dispose);
      final changes = <bool>[];
      node.addListener(() => changes.add(node.hasFocus));
      await tester.pumpMono(
        FieldFrame(
          label: 'Name',
          onLabelPressed: node.requestFocus,
          child: TextEntry(controller: text, focusNode: node),
        ),
      );
      await tester.click(find.text('Name'));
      await tester.pumpAndSettle();
      expect(changes, [true]);
      await tester.click(find.text('Name'));
      await tester.pumpAndSettle();
      expect(changes, [true], reason: 'The text kept the focus');
    }, variant: TargetPlatformVariant.desktop());

    testWidgets('a long label wraps next to the end part', (tester) async {
      await tester.pumpMono(
        const FieldFrame(
          label: 'A label that is much longer than the space next to its counter',
          optional: true,
          labelEnd: Text('90 / 100'),
          child: box,
        ),
        around: const Around(size: Windows.narrow, textSize: 2),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('with a large text, the end part goes below a label whose longest word has no space next to it', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        for (final (scale, isBelow) in [(1.0, false), (2.0, true)]) {
          await tester.pumpMono(
            const FieldFrame(label: 'Description', labelEnd: Text('1,120 of 2,000'), child: SizedBox(height: 40)),
            around: Around(size: const Size(320, 640), textSize: scale, direction: direction),
          );
          final frame = tester.getRect(find.byType(FieldFrame));
          final (label, end) = (tester.getRect(find.text('Description')), tester.getRect(find.text('1,120 of 2,000')));
          final text = tester.renderObject<RenderParagraph>(find.text('Description'));
          expect(text.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 11)), hasLength(1));
          expect(end.top, isBelow ? label.bottom : lessThan(label.bottom), reason: '$scale $direction');
          final isLtr = direction == TextDirection.ltr;
          expect(isLtr ? label.left : label.right, isLtr ? frame.left : frame.right);
          expect(
            isLtr ? end.right : end.left,
            isLtr ? frame.right : frame.left,
            reason: 'At the end side in each case',
          );
        }
      }
    });
  });

  group('FieldBox', () {
    BoxDecoration look(WidgetTester tester) =>
        tester
                .widgetList<DecoratedBox>(
                  find.descendant(of: find.byType(FieldBox), matching: find.byType(DecoratedBox)),
                )
                .first
                .decoration
            as BoxDecoration;

    testWidgets('has the colors of its state', (tester) async {
      Future<BoxDecoration> show(FieldBox field) async {
        await tester.pumpMono(field);
        return look(tester);
      }

      const child = SizedBox(height: 20);
      var now = await show(const FieldBox(child: child));
      final color = tester.monoAt(find.byType(FieldBox)).color;
      expect(now.border!.top.color, color.fieldLine);
      expect(now.color, color.surface);
      now = await show(const FieldBox(hovered: true, child: child));
      expect(now.border!.top.color, color.fgMuted);
      now = await show(const FieldBox(focused: true, hovered: true, child: child));
      expect(now.border!.top.color, color.ring);
      expect(now.boxShadow!.single.color, color.accentSoft);
      expect(now.boxShadow!.single.spreadRadius, 3);
      now = await show(const FieldBox(focused: true, invalid: true, child: child));
      expect(now.border!.top.color, color.danger);
      expect(now.boxShadow!.single.color, color.dangerSoft);
      now = await show(const FieldBox(enabled: false, focused: true, invalid: true, child: child));
      expect(now.border!.top.color, color.fieldLine);
      expect(now.color, color.bg);
      expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, lessThan(1));
    });

    testWidgets('puts a prefix at the start with a line as high as the box, in the two directions', (tester) async {
      for (final direction in TextDirection.values) {
        await tester.pumpMono(
          const FieldBox(
            prefix: Text('EUR'),
            child: SizedBox(height: 60, child: Text('25')),
          ),
          around: Around(direction: direction),
        );
        final field = tester.getRect(find.byType(FieldBox));
        final prefix = tester.getRect(find.text('EUR'));
        final value = tester.getRect(find.text('25'));
        final isLtr = direction == TextDirection.ltr;
        expect(isLtr ? prefix.left - field.left : field.right - prefix.right, 11);
        // 10 px, the line of 1 px, and 10 px.
        expect(isLtr ? value.left - prefix.right : prefix.left - value.right, 21);
      }
    });

    testWidgets('changes the color in 150 ms, also with reduced motion', (tester) async {
      const around = Around(reducedMotion: true);
      await tester.pumpMono(const FieldBox(child: SizedBox()), around: around);
      final first = look(tester).border!.top.color;
      await tester.pumpMono(const FieldBox(focused: true, child: SizedBox()), around: around, settle: false);
      await tester.pump(const Duration(milliseconds: 60));
      final middle = look(tester).border!.top.color;
      await tester.pump(const Duration(milliseconds: 100));
      final last = look(tester).border!.top.color;
      expect(middle, isNot(first));
      expect(middle, isNot(last));
    });
  });

  group('MessageLine', () {
    testWidgets('shows the first message, with a sign for an error and for a warning', (tester) async {
      await tester.pumpMono(const MessageLine(error: 'Wrong', warning: 'Look', help: 'Help'));
      expect(find.text('Wrong'), findsOneWidget);
      expect(find.byType(MonoIcon), findsOneWidget);
      expect(find.text('Look'), findsNothing);
      await tester.pumpMono(const MessageLine(warning: 'Look', help: 'Help'));
      expect(find.text('Look'), findsOneWidget);
      expect(find.byType(MonoIcon), findsOneWidget);
      await tester.pumpMono(const MessageLine(help: 'Help', disabledReason: 'Closed'));
      expect(find.text('Help'), findsOneWidget);
      expect(find.byType(MonoIcon), findsNothing);
      await tester.pumpMono(const MessageLine(help: 'Help', disabledReason: 'Closed', error: 'Wrong', enabled: false));
      expect(find.text('Closed'), findsOneWidget);
    });

    testWidgets('a new error is a live message, and a help text is not', (tester) async {
      await tester.pumpMono(const MessageLine(help: 'Help'));
      expect(tester.spoken(), isEmpty);
      await tester.pumpMono(const MessageLine(error: 'Wrong', help: 'Help'));
      final data = find.semantics.byLabel('Wrong').evaluate().single.getSemanticsData();
      expect(data.label, 'Wrong');
      expect(data.flagsCollection.isLiveRegion, isTrue);
    });

    testWidgets('fades in for 150 ms, also with reduced motion', (tester) async {
      const around = Around(reducedMotion: true);
      await tester.pumpMono(const MessageLine(help: 'Help'), around: around);
      await tester.pumpMono(
        const MessageLine(error: 'Wrong', help: 'Help'),
        around: around,
        settle: false,
      );
      double opacity() => tester
          .widgetList<Opacity>(find.descendant(of: find.byType(MessageLine), matching: find.byType(Opacity)))
          .map((fade) => fade.opacity)
          .fold(1, (all, one) => all * one);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(opacity(), inExclusiveRange(0, 1));
      await tester.pump(const Duration(milliseconds: 150));
      expect(opacity(), 1);
    });
  });

  group('KeyboardBar', () {
    late FocusNode node;
    setUp(() => node = FocusNode());
    tearDown(() => node.dispose());

    Widget page({VoidCallback? onNext, VoidCallback? onDone}) => KeyboardBar(
      focusNode: node,
      onNext: onNext,
      onDone: onDone ?? () {},
      child: Focus(focusNode: node, child: const SizedBox(width: 100, height: 40)),
    );

    testWidgets('shows on an iPhone above the keyboard, and goes away with the focus', (tester) async {
      var done = 0;
      const around = Around(keyboard: 300);
      await tester.pumpMono(page(onDone: () => done++), around: around);
      expect(find.text('Done'), findsNothing);
      node.requestFocus();
      await tester.pumpAndSettle();
      final isIphone = defaultTargetPlatform == TargetPlatform.iOS;
      expect(find.text('Done'), isIphone ? findsOneWidget : findsNothing);
      if (!isIphone) return;
      expect(tester.getRect(find.text('Done')).bottom, lessThan(around.size.height - around.keyboard));
      await tester.tap(find.text('Done'));
      await tester.pump();
      expect(done, 1);
      expect(node.hasFocus, isTrue, reason: 'The bar does not take the focus');
      await tester.pumpMono(page(onNext: () {}), around: around);
      expect(find.text('Next'), findsOneWidget);
      await tester.pumpMono(page(onNext: () {}));
      expect(find.text('Next'), findsNothing, reason: 'The keyboard is closed');
      await tester.pumpMono(page(), around: around);
      node.unfocus();
      await tester.pumpAndSettle();
      expect(find.text('Done'), findsNothing);
    }, variant: const TargetPlatformVariant({TargetPlatform.iOS, TargetPlatform.android, TargetPlatform.macOS}));

    testWidgets('no press goes through the bar, also not the second press of a quick double press', (tester) async {
      final below = <Offset>[];
      await tester.pumpMono(
        Stack(
          children: [
            Positioned.fill(
              child: Listener(behavior: HitTestBehavior.opaque, onPointerDown: (event) => below.add(event.position)),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: page(onDone: node.unfocus),
            ),
          ],
        ),
        around: const Around(keyboard: 300),
        alignment: null,
      );
      for (final wait in [30, 150, 250, 400]) {
        node.requestFocus();
        await tester.pumpAndSettle();
        final key = tester.getCenter(find.text('Done'));
        // The part of the bar with no key.
        await tester.tapAt(Offset(20, key.dy));
        await tester.tapAt(key);
        await tester.pump(Duration(milliseconds: wait));
        expect([node.hasFocus, find.text('Done'), below], [false, findsNothing, isEmpty]);
        await tester.tapAt(key);
        expect(below, hasLength(wait < 300 ? 0 : 1), reason: '$wait ms');
        await tester.pump(const Duration(seconds: 1));
        below.clear();
      }
    }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

    testWidgets('the key gives the moment of a button', (tester) async {
      final moments = await tester.pumpMono(page(), around: const Around(keyboard: 300));
      node.requestFocus();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(moments, [moment(MonoMoment.press, 'button')]);
    }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));
  });

  group('bringIntoView', () {
    late ScrollController scroll;
    final key = GlobalKey();
    setUp(() => scroll = ScrollController());
    tearDown(() => scroll.dispose());

    Widget page({double before = 1000, double height = 80, bool reverse = false}) => SingleChildScrollView(
      controller: scroll,
      reverse: reverse,
      child: Column(
        children: [
          SizedBox(height: before),
          SizedBox(key: key, height: height, width: 50),
          const SizedBox(height: 1000),
        ],
      ),
    );

    Widget around1000(ScrollController scroll, Widget child, {double? height}) => SingleChildScrollView(
      controller: scroll,
      child: Column(
        children: [
          const SizedBox(height: 1000),
          SizedBox(height: height, child: child),
          const SizedBox(height: 1000),
        ],
      ),
    );

    Future<Rect> bring(WidgetTester tester, {double? alignment, bool animate = true}) async {
      unawaited(bringIntoView(key.currentContext!, alignment: alignment, animate: animate));
      await tester.pumpAndSettle();
      return tester.getRect(find.byKey(key));
    }

    testWidgets('puts a widget 16 px above the keyboard, and does not move one that shows', (tester) async {
      const around = Around(keyboard: 300);
      await tester.pumpMono(page(), around: around, alignment: null);
      expect((await bring(tester)).bottom, 844 - 300 - 16);
      final before = scroll.offset;
      await bring(tester);
      expect(scroll.offset, before);
      scroll.jumpTo(1500);
      await tester.pump();
      expect((await bring(tester)).top, 16);
      expect((await bring(tester, alignment: 0.5)).center.dy, (844 - 300) / 2);
    });

    testWidgets('operates in a list that starts at the bottom edge', (tester) async {
      await tester.pumpMono(page(reverse: true), alignment: null);
      scroll.jumpTo(0);
      await tester.pump();
      final place = await bring(tester);
      expect(place.top, greaterThanOrEqualTo(15.9));
      expect(place.bottom, lessThanOrEqualTo(844 - 15.9));
    });

    testWidgets('shows the top of a high widget, and leaves the user at its end', (tester) async {
      await tester.pumpMono(page(height: 2000), alignment: null);
      expect((await bring(tester)).top, 16);
      scroll.jumpTo(2400);
      await tester.pump();
      await bring(tester);
      expect(scroll.offset, 2400);
    });

    testWidgets('jumps with reduced motion', (tester) async {
      await tester.pumpMono(page(), around: const Around(reducedMotion: true), alignment: null);
      unawaited(bringIntoView(key.currentContext!));
      expect(scroll.offset, greaterThan(0));
    });

    group('in a list of the page,', () {
      final list = ScrollController();
      tearDownAll(list.dispose);
      Widget nested({bool shrinks = false}) => around1000(
        scroll,
        ListView(
          controller: list,
          shrinkWrap: shrinks,
          physics: shrinks ? const NeverScrollableScrollPhysics() : null,
          children: [
            const SizedBox(height: 400),
            SizedBox(key: key, height: 80, width: 50),
            const SizedBox(height: 400),
          ],
        ),
        height: shrinks ? null : 300,
      );

      testWidgets('the list scrolls, and then the page as far as necessary', (tester) async {
        for (final animate in [true, false]) {
          await tester.pumpMono(nested(), around: const Around(keyboard: 300), alignment: null);
          scroll.jumpTo(700);
          list.jumpTo(0);
          await tester.pump();
          final place = await bring(tester, animate: animate);
          expect(list.offset, greaterThan(0));
          expect(place.bottom, closeTo(844 - 300 - 16, 0.01));
          final before = (scroll.offset, list.offset);
          await bring(tester, animate: animate);
          expect((scroll.offset, list.offset), before, reason: 'It shows already');
          scroll.jumpTo(1450);
          await tester.pump();
          expect((await bring(tester, animate: animate)).top, closeTo(16, 0.01));
        }
      });

      testWidgets('a second call in the same frame gives the same place', (tester) async {
        await tester.pumpMono(nested(), alignment: null);
        scroll.jumpTo(300);
        list.jumpTo(0);
        await tester.pump();
        unawaited(bringIntoView(key.currentContext!, animate: false));
        final once = (scroll.offset, list.offset);
        unawaited(bringIntoView(key.currentContext!, animate: false));
        expect((scroll.offset, list.offset), once);
        await tester.pump();
        expect(tester.getRect(find.byKey(key)).bottom, closeTo(844 - 16, 0.01));
      });

      testWidgets('a list that does not scroll leaves the scroll to the page', (tester) async {
        await tester.pumpMono(nested(shrinks: true), alignment: null);
        expect((await bring(tester)).bottom, closeTo(844 - 16, 0.01));
        expect(list.offset, 0);
      });

      testWidgets('the page does not scroll for a part of the widget that the list hides', (tester) async {
        await tester.pumpMono(
          around1000(
            scroll,
            ListView(
              controller: list,
              children: [
                SizedBox(key: key, height: 500),
                const SizedBox(height: 400),
              ],
            ),
            height: 300,
          ),
          alignment: null,
        );
        scroll.jumpTo(900);
        list.jumpTo(150);
        await tester.pump();
        await bring(tester);
        expect((scroll.offset, list.offset), (900, 150));
      });

      testWidgets('the page does not scroll for a list in a layer above it', (tester) async {
        final layer = OverlayPortalController();
        await tester.pumpMono(
          PageView(
            children: [
              Overlay.wrap(
                child: around1000(
                  scroll,
                  OverlayPortal(
                    controller: layer,
                    overlayChildBuilder: (context) => Positioned(
                      top: 100,
                      left: 0,
                      width: 200,
                      height: 120,
                      child: ListView(
                        controller: list,
                        children: [
                          const SizedBox(height: 200),
                          SizedBox(key: key, height: 40),
                          const SizedBox(height: 400),
                        ],
                      ),
                    ),
                    child: const SizedBox(height: 80),
                  ),
                ),
              ),
            ],
          ),
          alignment: null,
        );
        scroll.jumpTo(500);
        layer.show();
        await tester.pumpAndSettle();
        expect((await bring(tester)).bottom, 100 + 120 - 16);
        expect(scroll.offset, 500);
      });
    });

    testWidgets('looks for the vertical scroll and not for a horizontal one', (tester) async {
      await tester.pumpMono(
        SingleChildScrollView(
          controller: scroll,
          child: Column(
            children: [
              const SizedBox(height: 1000),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(key: key, height: 80, width: 900),
              ),
              const SizedBox(height: 1000),
            ],
          ),
        ),
        alignment: null,
      );
      expect((await bring(tester)).bottom, 844 - 16);
    });
  });
}

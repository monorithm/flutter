import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/tip_view.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/tooltip/tooltip.dart';
import 'package:monorithm_ui/src/theme/mono_theme.dart';

import '../../common/common_tests.dart';

const Duration _delay = Duration(milliseconds: 500);
const Duration _settle = Duration(milliseconds: 200);

Finder tips() => find.byType(TipView);
Finder tip(String text) => find.descendant(of: tips(), matching: find.text(text));

Future<void> settle(WidgetTester tester) async {
  await tester.pump(_settle);
  await tester.pump(_settle);
}

/// Three buttons in the Tab order: Start with no tooltip, then Two, then One.
Widget pair({ValueChanged<bool>? onOne}) => Row(
  mainAxisSize: MainAxisSize.min,
  spacing: 40,
  children: [
    MonoButton(onPressed: () {}, child: const Text('Start')),
    MonoTooltip(
      label: 'Tip two',
      child: MonoButton(onPressed: () {}, child: const Text('Two')),
    ),
    MonoTooltip(
      label: 'Tip one',
      onOpenChanged: onOne,
      child: MonoButton(onPressed: () {}, child: const Text('One')),
    ),
  ],
);

void main() {
  testWidgets(
    'tooltip/focus: a tip that a different tip replaced comes back when a key moves the focus to its control',
    (tester) async {
      await tester.pumpMono(pair());
      await tester.tab();
      await tester.hover(find.text('One'));
      await tester.pump(_delay);
      await settle(tester);
      expect(tip('Tip one'), findsOneWidget);
      await tester.tab();
      await settle(tester);
      expect(tip('Tip two'), findsOneWidget);
      expect(tip('Tip one'), findsNothing);
      await tester.tab();
      await settle(tester);
      expect(tip('Tip one'), findsOneWidget);
    },
  );

  testWidgets(
    'tooltip/delay: after the pointer was on a tip that a different tip replaced, a new hover shows the tip',
    (tester) async {
      await tester.pumpMono(pair());
      await tester.tab();
      final mouse = await tester.hover(find.text('One'));
      await tester.pump(_delay);
      await settle(tester);
      await mouse.moveTo(tester.getCenter(tip('Tip one')));
      await settle(tester);
      expect(tip('Tip one'), findsOneWidget);
      await tester.tab();
      await settle(tester);
      expect(tip('Tip two'), findsOneWidget);
      await mouse.moveTo(Offset.zero);
      await settle(tester);
      await mouse.moveTo(tester.getCenter(find.text('One')));
      await tester.pump();
      await tester.pump(_delay);
      await settle(tester);
      expect(tip('Tip one'), findsOneWidget);
    },
  );

  testWidgets('onOpenChanged tells that a different tip replaced this tip', (tester) async {
    final opens = <bool>[];
    await tester.pumpMono(pair(onOne: opens.add));
    await tester.tab();
    await tester.hover(find.text('One'));
    await tester.pump(_delay);
    await settle(tester);
    await tester.tab();
    await settle(tester);
    expect(opens, [true, false]);
  });

  testWidgets('tooltip/role: the text is the description of a trigger that is a text', (tester) async {
    await tester.pumpMono(const MonoTooltip(label: 'It can change', child: Text('Projected')));
    final data = tester.getSemantics(find.text('Projected')).getSemanticsData();
    expect(data.label, 'Projected');
    expect(data.tooltip, 'It can change');
  });

  testWidgets('tooltip/role: the text is the description of a control of the app with no own node', (tester) async {
    await tester.pumpMono(
      MonoTooltip(
        label: 'It can change',
        child: Semantics(button: true, label: 'Projected', child: const SizedBox.square(dimension: 48)),
      ),
    );
    final data = tester.semanticsOf(find.byType(MonoTooltip));
    expect(data.label, 'Projected');
    expect(data.tooltip, 'It can change');
  });

  testWidgets('tooltip/role: the control gets the name that is the text of the tip: it is there one time', (
    tester,
  ) async {
    late StateSetter change;
    var name = 'Share';
    await tester.pumpMono(
      MonoTooltip(
        label: 'Copy a link',
        child: StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return MonoButton(onPressed: () {}, child: Text(name));
          },
        ),
      ),
    );
    final handle = tester.ensureSemantics();
    change(() => name = 'Copy a link');
    await tester.pump();
    final data = tester.getSemantics(find.byType(MonoButton)).getSemanticsData();
    expect(data.label, 'Copy a link');
    expect(data.tooltip, isEmpty);
    handle.dispose();
  });

  testWidgets('tooltip/wrap: it does not truncate when the text around its control has one line', (tester) async {
    const long = 'A long fact about this control that needs more than one line in a tip of 280 px';
    await tester.pumpMono(
      DefaultTextStyle.merge(
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        child: MonoTooltip(
          label: long,
          child: MonoButton(onPressed: () {}, child: const Text('Share')),
        ),
      ),
    );
    await tester.hover(find.text('Share'));
    await tester.pump(_delay);
    await settle(tester);
    final text = tester.renderObject<RenderParagraph>(find.descendant(of: tip(long), matching: find.byType(RichText)));
    expect(text.didExceedMaxLines, isFalse);
    expect(text.size.height, greaterThan(24));
  });

  testWidgets('tooltip/wrap tooltip/keys: a long key with a text size of 200 % at 320 px stays in the tip', (
    tester,
  ) async {
    await tester.pumpMono(
      MonoTooltip(
        label: 'Send the message',
        keys: 'Ctrl Shift Enter',
        child: MonoButton(onPressed: () {}, child: const Text('Send')),
      ),
      around: const Around(size: Windows.narrow, textSize: 2),
    );
    await tester.hover(find.text('Send'));
    await tester.pump(_delay);
    await settle(tester);
    expect(tester.takeException(), isNull);
    final label = tester.renderObject<RenderParagraph>(
      find.descendant(of: tip('Send the message'), matching: find.byType(RichText)),
    );
    // The longest word has space, thus no word breaks.
    expect(label.size.width, greaterThanOrEqualTo(label.getMinIntrinsicWidth(double.infinity)));
  });

  testWidgets('tooltip/wrap tooltip/keys: three keys with a text size of 200 % at 320 px do not overflow', (
    tester,
  ) async {
    await tester.pumpMono(
      MonoTooltip(
        label: 'Send',
        keys: 'Ctrl Shift Backspace',
        child: MonoButton(onPressed: () {}, child: const Text('Remove')),
      ),
      around: const Around(size: Windows.narrow, textSize: 2),
    );
    await tester.hover(find.text('Remove'));
    await tester.pump(_delay);
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tooltip/position: a tip of the focus goes away when the page hides its control', (tester) async {
    Widget page({required int view}) => IndexedStack(
      index: view,
      children: [
        MonoTooltip(
          label: 'Tip one',
          child: MonoButton(onPressed: () {}, child: const Text('One')),
        ),
        const Text('Second view'),
      ],
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await tester.pumpMono(page(view: 0));
    await tester.tab();
    await settle(tester);
    expect(tip('Tip one'), findsOneWidget);
    await tester.pumpMono(page(view: 1));
    await settle(tester);
    expect(tips(), findsNothing);
  });

  testWidgets('tooltip/escape: Escape does not come to the page while the tip shows (control)', (tester) async {
    await tester.pumpMono(pair());
    await tester.hover(find.text('One'));
    await tester.pump(_delay);
    await settle(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(tips(), findsNothing);
    expect(tester.element(find.text('One')).mono, isNotNull);
  });
}

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/state_block.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/empty_state/empty_state.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

void main() {
  const title = 'No orders at this time';
  const text = 'The order shows here.';
  MonoEmptyState noOrders({VoidCallback? onAdd, int headingLevel = 2}) => MonoEmptyState(
    icon: const MonoIcon(MonoIcons.box),
    title: title,
    text: text,
    headingLevel: headingLevel,
    action: MonoEmptyStateAction(label: 'Add an item', onPressed: onAdd ?? () {}),
  );
  TextStyle style(WidgetTester tester, String text) =>
      tester.renderObject<RenderParagraph>(find.text(text)).text.style!;

  testWidgets('empty-state/content: the title and the text show, and the parts have their space', (tester) async {
    await tester.pumpMono(noOrders());
    final all = tester.getRect(find.byType(MonoEmptyState));
    final icon = tester.getRect(find.byType(MonoIcon));
    final heading = tester.getRect(find.text(title));
    final line = tester.getRect(find.text(text));
    final button = tester.getRect(find.byType(MonoButton));
    expect(icon.center.dy - 24 - all.top, 40);
    expect(heading.top - (icon.center.dy + 24), 14);
    expect(line.top - heading.bottom, 6);
    expect(button.top - line.bottom, closeTo(14, 0.01));
    expect(all.bottom - button.bottom, 40);
  });

  testWidgets('empty-state/heading: the title has the level of the page, before the text and the action', (
    tester,
  ) async {
    await tester.pumpMono(noOrders());
    expect(tester.spoken(), [title, text, 'Add an item']);
    expect(tester.semanticsOf(find.text(title)).headingLevel, 2);
    await tester.pumpMono(noOrders(headingLevel: 3));
    expect(tester.semanticsOf(find.text(title)).headingLevel, 3);
    expect(tester.semanticsOf(find.text(text)).headingLevel, 0);
  });

  testWidgets('empty-state/action: one primary button, or no button', (tester) async {
    var presses = 0;
    await tester.pumpMono(noOrders(onAdd: () => presses++));
    expect(tester.widget<MonoButton>(find.byType(MonoButton)).variant, MonoButtonVariant.primary);
    await tester.tap(find.byType(MonoButton));
    expect(presses, 1);
    await tester.pumpMono(const MonoEmptyState(title: title, text: text));
    expect(find.byType(MonoButton), findsNothing);
    await tester.pumpMono(
      const MonoEmptyState(
        title: title,
        text: text,
        action: MonoEmptyStateAction(label: 'Add an item', onPressed: null, disabledReason: 'Open the shop first'),
      ),
    );
    expect(
      tester.getSemantics(find.byType(MonoButton)),
      isSemantics(label: 'Add an item', hint: 'Open the shop first', isEnabled: false),
    );
  });

  group('empty-state/focus-stays:', () {
    Future<void> show(WidgetTester tester) => tester.pumpMono(const FocusHome(label: 'Page', child: _Orders()));
    FocusNode focus() => FocusManager.instance.primaryFocus!;

    testWidgets('after a key, the nearest control gets the focus', (tester) async {
      await show(tester);
      await tester.tab(times: 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(MonoEmptyState), findsNothing);
      expect(focus().context!.findAncestorWidgetOfExactType<MonoButton>()?.key, const ValueKey('Filter'));
    });

    testWidgets('after a press, the part of the page around it gets the focus', (tester) async {
      await show(tester);
      await tester.tab(times: 2);
      await tester.tap(find.text('Add an item'));
      await tester.pumpAndSettle();
      expect(find.byType(MonoEmptyState), findsNothing);
      expect(focus(), isNot(isA<FocusScopeNode>()));
      expect(focus().context!.findAncestorWidgetOfExactType<MonoButton>(), isNull);
    });
  });

  testWidgets('empty-state/icon: 22 px on a round fill of 48 px, and no name', (tester) async {
    for (final brightness in Brightness.values) {
      await tester.pumpMono(noOrders(), around: Around(brightness: brightness));
      final color = tester.monoAt(find.byType(MonoEmptyState)).color;
      final fill = find.ancestor(of: find.byType(MonoIcon), matching: find.byType(DecoratedBox)).first;
      expect(tester.getSize(find.byType(MonoIcon)), const Size.square(22));
      expect(tester.getSize(fill), const Size.square(48));
      expect(
        tester.widget<DecoratedBox>(fill).decoration,
        BoxDecoration(color: color.selected, shape: BoxShape.circle),
      );
      expect(DefaultTextStyle.of(tester.element(find.byType(MonoIcon))).style.color, color.fg2);
    }
    await tester.pumpMono(
      MonoEmptyState(
        icon: Semantics(label: 'A picture', child: const SizedBox.square(dimension: 22)),
        title: title,
        text: text,
      ),
    );
    expect(tester.spoken(), [title, text]);
  });

  testWidgets('empty-state/layout: one column at the center, 300 px for the text, and nothing is cut', (tester) async {
    const long = 'A long text that needs many more lines than one line, thus it wraps and it is not cut at its end';
    for (final direction in TextDirection.values) {
      await tester.pumpMono(
        const MonoEmptyState(icon: MonoIcon(MonoIcons.box), title: long, text: '$long.'),
        around: Around(direction: direction, size: Windows.tablet),
      );
      final all = tester.getRect(find.byType(MonoEmptyState));
      expect(all.width, Windows.tablet.width);
      for (final part in [find.byType(MonoIcon), find.text(long), find.text('$long.')]) {
        expect(tester.getCenter(part).dx, closeTo(all.center.dx, 0.5));
        expect(tester.getSize(part).width, lessThanOrEqualTo(300));
      }
      for (final text in [long, '$long.']) {
        final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
        expect(paragraph.didExceedMaxLines, isFalse);
        expect(paragraph.textAlign, TextAlign.center);
        expect(paragraph.size.height, greaterThan(40));
      }
    }
    // In a row, the empty state has the width of its content.
    await tester.pumpMono(Row(mainAxisSize: MainAxisSize.min, children: [noOrders()]));
    expect(tester.getSize(find.byType(MonoEmptyState)).width, lessThan(390));
  });

  testWidgets('empty-state/style: the sizes, the weight, the colors, and a line of 19 px for pointer', (tester) async {
    for (final (density, line) in [(MonoDensity.pointer, 19.0), (MonoDensity.touch, 20.4)]) {
      await tester.pumpMono(noOrders(), around: Around(density: density));
      final mono = tester.monoAt(find.byType(MonoEmptyState));
      expect(style(tester, title).fontSize, mono.fontSize.title3);
      expect(style(tester, title).fontWeight, mono.fontWeight.strong);
      expect(style(tester, title).color, mono.color.fgStrong);
      expect(style(tester, text).fontSize, mono.fontSize.small);
      expect(style(tester, text).color, mono.color.fg2);
      expect(style(tester, text).fontSize! * style(tester, text).height!, closeTo(line, 0.05));
    }
  });

  testWidgets('empty-state/not-loading: it is not a status of a load', (tester) async {
    await tester.pumpMono(noOrders());
    expect(tester.semanticsOf(find.text(title)).flagsCollection.isLiveRegion, isFalse);
    expect(tester.semanticsOf(find.text(text)).flagsCollection.isLiveRegion, isFalse);
    expect(tester.hasRunningAnimations, isFalse);
  });

  fingerAndMouse('empty-state/moment: only the button emits a moment', (tester, press) async {
    final moments = await tester.pumpMono(noOrders());
    await press(find.text(title));
    expect(moments, isEmpty);
    await press(find.byType(MonoButton));
    expect(moments, [moment(MonoMoment.press, 'button')]);
  });

  testWidgets('empty-state/layout: in a space that is too low it scrolls, and nothing is cut', (tester) async {
    await tester.pumpMono(
      Column(
        children: [
          SizedBox(
            height: 160,
            child: MonoEmptyState(
              icon: const MonoIcon(MonoIcons.search),
              title: 'No results',
              text: 'No item has this name.',
              action: MonoEmptyStateAction(label: 'Clear', onPressed: () {}),
            ),
          ),
        ],
      ),
      alignment: null,
      around: const Around(size: Windows.landscape, keyboard: 180),
    );
    expect(tester.takeException(), isNull);
    final area = tester.getRect(find.byType(MonoEmptyState));
    expect(area.height, 160);
    await tester.tab();
    await tester.pumpAndSettle();
    final action = tester.getRect(find.byType(MonoButton));
    expect(area.expandToInclude(action), area);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.pumpAndSettle();
    expect(area.expandToInclude(tester.getRect(find.text('No results'))), area);
  });

  testWidgets('empty-state/layout: in a page that scrolls, it has its full height, and Page Down scrolls the page', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpMono(
      ListView(
        controller: scroll,
        children: [
          MonoEmptyState(
            title: 'No results',
            text: 'No item has this name.',
            action: MonoEmptyStateAction(label: 'Clear', onPressed: () {}),
          ),
          const SizedBox(height: 4000),
        ],
      ),
      alignment: null,
    );
    final height = tester.getSize(find.byType(MonoEmptyState)).height;
    expect(height, tester.getSize(find.byType(StateBlock)).height);
    await tester.drag(find.text('No results'), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(50));
    scroll.jumpTo(0);
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(400));
  });

  testWidgets('empty-state/no-direct-feedback: it calls no service of the platform', (tester) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpMono(noOrders());
    calls.clear();
    await tester.tap(find.byType(MonoButton));
    await tester.pumpAndSettle();
    expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
  });

  final samples = <String, WidgetBuilder>{
    'action': (_) => noOrders(),
    'text': (_) => const MonoEmptyState(title: 'No results', text: 'No item has this name. Look for a different word.'),
  };
  sizeTests('empty-state', samples);
  targetTests('empty-state', samples);
  contrastTests('empty-state', samples);
}

/// A control, then an empty state that its action replaces with a list.
class _Orders extends StatefulWidget {
  const _Orders();

  @override
  State<_Orders> createState() => _OrdersState();
}

class _OrdersState extends State<_Orders> {
  int _count = 0;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      MonoButton(key: const ValueKey('Filter'), onPressed: () {}, child: const Text('Filter')),
      if (_count == 0)
        MonoEmptyState(
          title: 'No orders at this time',
          text: 'The order shows here.',
          action: MonoEmptyStateAction(label: 'Add an item', onPressed: () => setState(() => _count = 2)),
        ),
      for (var i = 1; i <= _count; i++)
        MonoButton(key: ValueKey('Order $i'), onPressed: () {}, child: Text('Order $i')),
    ],
  );
}

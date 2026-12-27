import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/anchored_surface.dart';
import 'package:monorithm_ui/src/base/modal_surface.dart';
import 'package:monorithm_ui/src/base/tip_view.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';
import 'package:monorithm_ui/src/components/tooltip/tooltip.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/theme/mono_theme.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

const Duration _delay = Duration(milliseconds: 500);
const Duration _settle = Duration(milliseconds: 200);

Widget _icon(String label, {VoidCallback? onPressed, FocusNode? focusNode, String? reason}) => MonoIconButton(
  label: label,
  icon: const MonoIcon(MonoIcons.search),
  onPressed: reason == null ? onPressed ?? () {} : null,
  disabledReason: reason,
  focusNode: focusNode,
);

Widget _share({String? keys, String label = 'Copy a link', MonoTooltipSide side = MonoTooltipSide.top}) => MonoTooltip(
  label: label,
  keys: keys,
  side: side,
  child: MonoButton(onPressed: () {}, child: const Text('Share')),
);

void main() {
  // n/a tooltip/xr: an XR headset is out of the scope of this package.

  Finder tips() => find.byType(TipView);
  Finder tip(String text) => find.descendant(of: tips(), matching: find.text(text));
  Finder box() => find.descendant(of: tips(), matching: find.byType(DecoratedBox));

  Future<TestGesture> show(WidgetTester tester, Finder trigger) async {
    final mouse = await tester.hover(trigger);
    await tester.pump(_delay);
    await tester.pump(_settle);
    return mouse;
  }

  /// A mouse that is not over a control, thus the device has hover.
  Future<TestGesture> connectMouse(WidgetTester tester) async {
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    return mouse;
  }

  Future<void> moveFocus(WidgetTester tester, {int times = 1}) async {
    await tester.tab(times: times);
    await tester.pump(_settle);
    await tester.pump(_settle);
  }

  testWidgets('tooltip/delay: it shows after 500 ms and goes away with the pointer', (tester) async {
    final opens = <bool>[];
    await tester.pumpMono(
      MonoTooltip(
        label: 'Copy a link',
        onOpenChanged: opens.add,
        child: MonoButton(onPressed: () {}, child: const Text('Share')),
      ),
    );
    final mouse = await tester.hover(find.text('Share'));
    await tester.pump(const Duration(milliseconds: 490));
    expect(tips(), findsNothing);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(_settle);
    expect(tip('Copy a link'), findsOneWidget);
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(tips(), findsNothing);
    expect(opens, [true, false]);
  });

  testWidgets('tooltip/delay: one tip shows at a time, also with one from the focus and one from the pointer', (
    tester,
  ) async {
    await tester.pumpMono(Row(mainAxisSize: MainAxisSize.min, children: [_icon('One'), _icon('Two')]));
    final mouse = await connectMouse(tester);
    await moveFocus(tester);
    expect(tip('One'), findsOneWidget);
    await mouse.moveTo(tester.getCenter(find.byType(MonoIconButton).last));
    await tester.pump();
    await tester.pump(_delay);
    await tester.pump(_settle);
    await tester.pump(_settle);
    expect(tips(), findsOneWidget);
    expect(tip('Two'), findsOneWidget);
  });

  testWidgets('tooltip/delay: during a drag, the pointer only goes across', (tester) async {
    await tester.pumpMono(_icon('Search'));
    final mouse = await connectMouse(tester);
    await mouse.down(const Offset(5, 5));
    await mouse.moveTo(tester.getCenter(find.byType(MonoIconButton)));
    await tester.pump();
    await tester.pump(_delay);
    await tester.pump(_settle);
    expect(tips(), findsNothing);
    await mouse.up();
  });

  testWidgets('tooltip/focus: a key shows it at once, and it goes away with the focus', (tester) async {
    await tester.pumpMono(Row(mainAxisSize: MainAxisSize.min, children: [_share(), _icon('Two')]));
    await connectMouse(tester);
    await tester.tab();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(tip('Copy a link'), findsOneWidget);
    await moveFocus(tester);
    expect(tip('Copy a link'), findsNothing);
    expect(tip('Two'), findsOneWidget);
  });

  testWidgets('tooltip/focus: a press and a focus from the app show no tip', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpMono(_icon('Search', focusNode: node));
    await connectMouse(tester);
    await tester.click(find.byType(MonoIconButton));
    await tester.pump(_settle);
    expect(node.hasFocus, isTrue);
    expect(tips(), findsNothing);
    node.unfocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    node.requestFocus();
    await tester.pump();
    await tester.pump(_settle);
    expect(node.hasFocus, isTrue);
    expect(tips(), findsNothing);
  });

  testWidgets('tooltip/focus: no tip after a dialog closes with Escape or with Enter', (tester) async {
    await tester.pumpMono(
      Builder(
        builder: (context) => _icon(
          'Settings',
          onPressed: () => showModalSurface<void>(
            context: context,
            source: 'dialog',
            motion: const ModalMotion(
              enter: Duration(milliseconds: 100),
              exit: Duration(milliseconds: 100),
              enterCurve: Curves.linear,
              exitCurve: Curves.linear,
            ),
            builder: (context, animation) => Center(
              child: MonoButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
            ),
          ),
        ),
      ),
    );
    await connectMouse(tester);
    await moveFocus(tester);
    expect(tip('Settings'), findsOneWidget);
    for (final key in [LogicalKeyboardKey.escape, LogicalKeyboardKey.enter]) {
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Close'), findsOneWidget);
      expect(tips(), findsNothing);
      if (key == LogicalKeyboardKey.enter) await tester.tab();
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(find.text('Close'), findsNothing);
      expect(tips(), findsNothing);
    }
  });

  testWidgets('tooltip/hover-only tooltip/surfaces: a finger, a long press, and a key on a phone show no tip', (
    tester,
  ) async {
    await tester.pumpMono(_icon('Search'));
    await tester.longPress(find.byType(MonoIconButton));
    await tester.pump(_delay);
    expect(tips(), findsNothing);
    await moveFocus(tester);
    expect(tips(), findsNothing);
  });

  testWidgets('tooltip/focus: on a computer, a key shows the tip before the mouse moves', (tester) async {
    await tester.pumpMono(_icon('Search'));
    await moveFocus(tester);
    expect(tip('Search'), findsOneWidget);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('tooltip/stay: the pointer goes across the gap onto the tip, and back', (tester) async {
    await tester.pumpMono(_share());
    final mouse = await show(tester, find.text('Share'));
    final trigger = tester.getRect(find.byType(MonoButton));
    for (final place in [
      trigger.topCenter - const Offset(0, 3),
      tester.getCenter(box()),
      trigger.topCenter - const Offset(0, 1),
      trigger.center,
    ]) {
      await mouse.moveTo(place);
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(tip('Copy a link'), findsOneWidget, reason: '$place');
    }
    await mouse.moveTo(tester.getCenter(box()));
    await tester.pump();
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(tips(), findsNothing);
  });

  group('tooltip/escape:', () {
    testWidgets('it hides only the tip, until the pointer comes again', (tester) async {
      await tester.pumpMono(_share());
      final mouse = await show(tester, find.text('Share'));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump(_settle);
      await tester.pump(const Duration(seconds: 1));
      expect(tips(), findsNothing);
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      await mouse.moveTo(tester.getCenter(find.text('Share')));
      await tester.pump();
      await tester.pump(_delay);
      await tester.pump(_settle);
      expect(tip('Copy a link'), findsOneWidget);
    });

    testWidgets('a popover around the control stays open, also when the focus is in a field of it', (tester) async {
      final controller = MonoOverlayController();
      final text = TextEditingController();
      final field = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(text.dispose);
      addTearDown(field.dispose);
      await tester.pumpMono(
        AnchoredSurface(
          controller: controller,
          source: 'popover',
          initialFocusNode: field,
          surface: (context) => SizedBox(
            width: 200,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 60),
                _icon('Search'),
                EditableText(
                  controller: text,
                  focusNode: field,
                  style: const TextStyle(),
                  cursorColor: context.mono.color.accent,
                  backgroundCursorColor: context.mono.color.accent,
                ),
              ],
            ),
          ),
          child: MonoButton(onPressed: controller.toggle, child: const Text('Open')),
        ),
      );
      controller.open();
      await tester.pump();
      await tester.pump(_settle);
      expect(field.hasFocus, isTrue);
      final mouse = await show(tester, find.byType(MonoIconButton));
      expect(tip('Search'), findsOneWidget);

      // A press on the tip is a press in the popover.
      await mouse.moveTo(tester.getCenter(box()));
      await mouse.down(tester.getCenter(box()));
      await mouse.up();
      await tester.pump(_settle);
      expect(controller.isOpen, isTrue);

      // With an input method, the first Escape is for the text.
      text.value = const TextEditingValue(text: 'ab', composing: TextRange(start: 0, end: 2));
      await tester.pump();
      expect(tip('Search'), findsOneWidget);
      text.value = const TextEditingValue(text: 'ab');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump(_settle);
      await tester.pump(_settle);
      expect(tips(), findsNothing);
      expect(controller.isOpen, isTrue);
      expect(field.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump(_settle);
      expect(controller.isOpen, isFalse);
    });
  });

  group('tooltip/press:', () {
    testWidgets('a press starts the action and hides the tip', (tester) async {
      var presses = 0;
      await tester.pumpMono(
        MonoTooltip(
          label: 'Copy a link',
          child: MonoButton(onPressed: () => presses++, child: const Text('Share')),
        ),
      );
      final mouse = await show(tester, find.text('Share'));
      await mouse.down(tester.getCenter(find.text('Share')));
      await tester.pumpAndSettle();
      expect(tips(), findsNothing);
      await mouse.up();
      await tester.pump(const Duration(seconds: 1));
      expect(presses, 1);
      expect(tips(), findsNothing);
    });

    testWidgets('a press before the delay ends shows no tip', (tester) async {
      await tester.pumpMono(_icon('Search'));
      final mouse = await tester.hover(find.byType(MonoIconButton));
      await tester.pump(const Duration(milliseconds: 100));
      await mouse.down(tester.getCenter(find.byType(MonoIconButton)));
      await mouse.up();
      await tester.pump(const Duration(seconds: 1));
      expect(tips(), findsNothing);
    });

    for (final around in [true, false]) {
      testWidgets(
        'no tip shows while the popup is open, also when a key opens it (${around ? 'tooltip' : 'icon button'})',
        (tester) async {
          final controller = MonoOverlayController();
          addTearDown(controller.dispose);
          final popup = AnchoredSurface(
            controller: controller,
            source: 'menu',
            surface: (context) => _icon('Print'),
            child: _icon('More actions', onPressed: controller.toggle),
          );
          await tester.pumpMono(around ? MonoTooltip(label: 'All other actions', child: popup) : popup);
          final name = around ? 'All other actions' : 'More actions';
          await tester.tab();
          await tester.pump(_settle);
          final mouse = await show(tester, find.byType(MonoIconButton));
          expect(tip(name), findsOneWidget);
          controller.open();
          await tester.pumpAndSettle();
          await tester.pump(const Duration(seconds: 1));
          expect(tips(), findsNothing);
          await mouse.moveTo(Offset.zero);
          await tester.pump();
          await mouse.moveTo(tester.getCenter(find.byType(AnchoredSurface)));
          await tester.pump();
          await tester.pump(_delay);
          await tester.pump(_settle);
          expect(tips(), findsNothing);
          // One Escape closes the popup.
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(controller.isOpen, isFalse);
          await mouse.moveTo(Offset.zero);
          await tester.pump();
          await mouse.moveTo(tester.getCenter(find.byType(AnchoredSurface)));
          await tester.pump();
          await tester.pump(_delay);
          await tester.pump(_settle);
          expect(tip(name), findsOneWidget);
        },
      );
    }
  });

  group('tooltip/icon-only:', () {
    testWidgets('an icon button has its name, or the cause of its disabled state', (tester) async {
      await tester.pumpMono(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _icon('Search'),
            _icon('Delete', reason: 'Select an item first'),
          ],
        ),
      );
      final mouse = await show(tester, find.byType(MonoIconButton).first);
      expect(tip('Search'), findsOneWidget);
      await mouse.moveTo(tester.getCenter(find.byType(MonoIconButton).last));
      await tester.pump();
      await tester.pump(_delay);
      await tester.pump(_settle);
      expect(tip('Select an item first'), findsOneWidget);
    });

    testWidgets('a tooltip of the app takes the place of the name', (tester) async {
      await tester.pumpMono(MonoTooltip(label: 'Find a product', child: _icon('Search')));
      final mouse = await show(tester, find.byType(MonoIconButton));
      expect(tips(), findsOneWidget);
      expect(tip('Find a product'), findsOneWidget);
      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      await moveFocus(tester);
      expect(tips(), findsOneWidget);
      expect(tip('Find a product'), findsOneWidget);
    });

    testWidgets('a control in a different control shows its own tip', (tester) async {
      await tester.pumpMono(
        MonoTooltip(
          label: 'A filter',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [const SizedBox(width: 120, height: 44), _icon('Remove')],
          ),
        ),
      );
      final mouse = await tester.hover(find.byType(MonoTooltip));
      await tester.pump(_delay);
      await tester.pump(_settle);
      expect(tip('A filter'), findsOneWidget);
      await mouse.moveTo(tester.getCenter(find.byType(MonoIconButton)));
      await tester.pump();
      await tester.pump(_delay);
      await tester.pump(_settle);
      expect(tips(), findsOneWidget);
      expect(tip('Remove'), findsOneWidget);
      await mouse.moveTo(tester.getCenter(find.byType(MonoTooltip)));
      await tester.pump();
      await tester.pump(_delay);
      await tester.pump(_settle);
      expect(tips(), findsOneWidget);
      expect(tip('A filter'), findsOneWidget);
    });
  });

  testWidgets('tooltip/role tooltip/name: the control has its name, and the text is its description', (tester) async {
    await tester.pumpMono(_share(keys: 'Ctrl L'));
    expect(
      tester.getSemantics(find.byType(MonoButton)),
      isSemantics(label: 'Share', tooltip: 'Copy a link, Ctrl L', isButton: true, isEnabled: true, hasTapAction: true),
    );
    await show(tester, find.text('Share'));
    expect(tester.spoken().where((text) => text.contains('Copy a link')), isEmpty, reason: 'The tip has no node');
  });

  testWidgets('tooltip/role tooltip/keys: a text that the control already has is there one time', (tester) async {
    Future<SemanticsData> data(Widget child, {String? keys, String label = 'Search'}) async {
      await tester.pumpMono(MonoTooltip(label: label, keys: keys, child: child));
      return tester.semanticsOf(find.byWidget(child));
    }

    var node = await data(_icon('Search'));
    expect((node.label, node.tooltip), ('Search', ''));
    node = await data(_icon('Search'), keys: 'Ctrl K');
    expect((node.label, node.tooltip), ('Search', 'Ctrl K'));
    node = await data(MonoButton(onPressed: () {}, child: const Text('Search')));
    expect((node.label, node.tooltip), ('Search', ''));
    node = await data(
      _icon('Delete', reason: 'Select an item first'),
      label: 'Select an item first',
      keys: 'Ctrl D',
    );
    expect((node.hint, node.tooltip), ('Select an item first', 'Ctrl D'));
    node = await data(_icon('Delete'), label: 'Select an item first');
    expect(node.tooltip, 'Select an item first', reason: 'The control is not disabled now');
  });

  testWidgets('tooltip/no-control: the tip has only text, and it takes no focus', (tester) async {
    await tester.pumpMono(_share());
    await show(tester, find.text('Share'));
    expect(find.descendant(of: tips(), matching: find.byType(Focus)), findsNothing);
  });

  testWidgets('tooltip/look tooltip/density tooltip/keys: the colors, the sizes, and the key', (tester) async {
    for (final density in MonoDensity.values) {
      for (final brightness in Brightness.values) {
        await tester.pumpMono(
          _share(keys: 'Ctrl L'),
          around: Around(density: density, brightness: brightness),
        );
        final mouse = await show(tester, find.text('Share'));
        final mono = tester.monoAt(find.text('Share'));
        final look = tester.widget<DecoratedBox>(box()).decoration as BoxDecoration;
        expect(look.color, mono.color.fgStrong);
        expect(look.borderRadius, BorderRadius.circular(mono.radius.sm));
        final label = tester.renderObject<RenderParagraph>(tip('Copy a link'));
        final keys = tester.renderObject<RenderParagraph>(tip('Ctrl L'));
        expect(label.text.style!.color, mono.color.bg);
        expect(label.text.style!.fontSize, density == MonoDensity.pointer ? 12 : 13);
        expect(keys.text.style!.fontFamily, mono.fontFamily.code);
        expect(keys.text.style!.color!.a, closeTo(0.6, 0.01));
        final outer = tester.getRect(box());
        final text = tester.getRect(tip('Copy a link'));
        final key = tester.getRect(tip('Ctrl L'));
        expect(text.left - outer.left, 8);
        expect(outer.right - key.right, 8);
        expect(key.left - text.right, 8);
        expect(outer.height, text.height + 10);
        await mouse.moveTo(Offset.zero);
        await tester.pumpAndSettle();
        await mouse.removePointer();
      }
    }
  });

  testWidgets('tooltip/direction: the key is at the left of the label', (tester) async {
    await tester.pumpMono(
      _share(keys: 'Ctrl L'),
      around: const Around(direction: TextDirection.rtl),
    );
    await show(tester, find.text('Share'));
    expect(tester.getRect(tip('Ctrl L')).right, tester.getRect(tip('Copy a link')).left - 8);
  });

  group('tooltip/position:', () {
    testWidgets('it is above at the center, with a gap of 6 px, or below', (tester) async {
      for (final (side, alignment, isAbove) in [
        (MonoTooltipSide.top, Alignment.center, true),
        (MonoTooltipSide.top, Alignment.topCenter, false),
        (MonoTooltipSide.bottom, Alignment.center, false),
        (MonoTooltipSide.bottom, Alignment.bottomCenter, true),
      ]) {
        await tester.pumpMono(_share(side: side), alignment: alignment);
        final mouse = await show(tester, find.text('Share'));
        final trigger = tester.getRect(find.byType(MonoTooltip));
        final rect = tester.getRect(box());
        expect(isAbove ? trigger.top - rect.bottom : rect.top - trigger.bottom, closeTo(6, 0.6), reason: '$side');
        expect(rect.center.dx, closeTo(trigger.center.dx, 0.6));
        await mouse.moveTo(const Offset(1, 400));
        await tester.pumpAndSettle();
        await mouse.removePointer();
      }
    });

    testWidgets('it stays in the window, out of the safe areas', (tester) async {
      await tester.pumpMono(
        Padding(
          padding: const EdgeInsets.only(top: 50),
          child: _share(label: 'A text that is much wider than its control'),
        ),
        alignment: AlignmentDirectional.topEnd.resolve(TextDirection.ltr),
        around: const Around(padding: EdgeInsets.only(top: 40)),
      );
      await show(tester, find.text('Share'));
      final rect = tester.getRect(box());
      expect(rect.right, closeTo(390 - 4, 0.6));
      expect(rect.top, greaterThan(tester.getRect(find.byType(MonoTooltip)).bottom));
    });

    testWidgets('it follows a scroll in the same frame, and it goes away out of view', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpMono(
        ListView(
          controller: scroll,
          children: [
            const SizedBox(height: 400),
            Center(child: _icon('Search')),
            const SizedBox(height: 1200),
          ],
        ),
        alignment: null,
      );
      await connectMouse(tester);
      await moveFocus(tester);
      final trigger = find.byType(MonoIconButton, skipOffstage: false);
      final gap = tester.getRect(trigger).top - tester.getRect(box()).bottom;
      for (final offset in [40.0, 120.0, 200.0]) {
        scroll.jumpTo(offset);
        await tester.pump();
        expect(tester.getRect(trigger).top - tester.getRect(box()).bottom, gap, reason: '$offset');
      }
      scroll.jumpTo(460);
      await tester.pump();
      await tester.pump(_settle);
      expect(tips(), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('it follows a control that moves, and goes away with it', (tester) async {
      final place = ValueNotifier<double?>(0);
      addTearDown(place.dispose);
      await tester.pumpMono(
        ValueListenableBuilder(
          valueListenable: place,
          builder: (context, top, _) => top == null
              ? const SizedBox()
              : Padding(
                  padding: EdgeInsets.only(top: top),
                  child: _icon('Search'),
                ),
        ),
      );
      await connectMouse(tester);
      await moveFocus(tester);
      place.value = 100;
      await tester.pump();
      expect(tester.getRect(find.byType(MonoIconButton)).top - tester.getRect(box()).bottom, closeTo(6, 0.6));
      place.value = null;
      await tester.pump();
      await tester.pump();
      expect(tips(), findsNothing);
    });

    test('with no space on the two sides, it is on its control', () {
      final spot = placeTip(
        anchor: const Rect.fromLTWH(0, 0, 100, 100),
        size: const Size(40, 24),
        view: const Rect.fromLTWH(0, 0, 100, 100),
        above: true,
        gap: 6,
        edge: 4,
      );
      expect(spot.covers, isTrue);
      expect(spot.at, const Offset(30, 4));
    });
  });

  testWidgets('tooltip/layer: it is above a dialog, and its text is not below anything', (tester) async {
    await tester.pumpMono(
      Builder(
        builder: (context) => MonoButton(
          onPressed: () => showModalSurface<void>(
            context: context,
            source: 'dialog',
            motion: const ModalMotion(
              enter: Duration(milliseconds: 100),
              exit: Duration(milliseconds: 100),
              enterCurve: Curves.linear,
              exitCurve: Curves.linear,
            ),
            builder: (context, animation) => Center(child: _icon('Close')),
          ),
          child: const Text('Open'),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await show(tester, find.byType(MonoIconButton));
    expect(tip('Close').hitTestable(), findsOneWidget);
  });

  testWidgets('tooltip/wrap: a short text has one line, and a long text has more lines of 280 px or less', (
    tester,
  ) async {
    const long = 'The value of the last 7 days, projected to the end of the month from the values of the last 90 days';
    await tester.pumpMono(_share(label: long));
    final mouse = await show(tester, find.text('Share'));
    final paragraph = tester.renderObject<RenderParagraph>(tip(long));
    expect(tester.getSize(box()).width, lessThanOrEqualTo(280));
    expect(paragraph.didExceedMaxLines, isFalse);
    final high = paragraph.size.height;
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    await mouse.removePointer();
    await tester.pumpMono(_share());
    await show(tester, find.text('Share'));
    final line = tester.renderObject<RenderParagraph>(tip('Copy a link')).size.height;
    expect(high, greaterThanOrEqualTo(2 * line));
  });

  testWidgets('tooltip/motion: it fades in for 150 ms from 4 px nearer at 0.98, and it fades out for 100 ms', (
    tester,
  ) async {
    await tester.pumpMono(_share());
    final mouse = await tester.hover(find.text('Share'));
    await tester.pump(_delay);
    await tester.pump();
    final start = tester.getRect(box());
    double opacity() => tester
        .widgetList<FadeTransition>(find.descendant(of: tips(), matching: find.byType(FadeTransition)))
        .fold(1, (all, fade) => all * fade.opacity.value);
    expect(opacity(), 0);
    await tester.pump(const Duration(milliseconds: 75));
    expect(opacity(), inExclusiveRange(0.5, 1), reason: 'ease-out');
    await tester.pump(const Duration(milliseconds: 75));
    expect(opacity(), 1);
    final end = tester.getRect(box());
    expect(start.bottom - end.bottom, closeTo(4, 0.01));
    expect(start.width / end.width, closeTo(0.98, 0.001));
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(opacity(), inExclusiveRange(0.5, 1), reason: 'ease-in');
    expect(tester.getRect(box()), end);
    await tester.pump(const Duration(milliseconds: 51));
    await tester.pump();
    expect(tips(), findsNothing);
  });

  testWidgets('tooltip/motion-reduced: it does not move, and the fade stays', (tester) async {
    await tester.pumpMono(_share(), around: const Around(reducedMotion: true));
    await expectNoMovement(
      tester,
      box(),
      change: () async {
        await tester.hover(find.text('Share'));
        await tester.pump(_delay);
      },
    );
    expect(tip('Copy a link'), findsOneWidget);
  });

  testWidgets('tooltip/no-moment: it emits nothing', (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final moments = await tester.pumpMono(_share());
    calls.clear();
    final mouse = await show(tester, find.text('Share'));
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(moments, isEmpty);
    expect(
      calls.where((call) => call.method.startsWith('HapticFeedback') || call.method.startsWith('SystemSound')),
      isEmpty,
    );
  });

  testWidgets('the tip has the theme, the direction, and the text size of its control, and follows a change', (
    tester,
  ) async {
    Widget page() => MonoTheme(brightness: Brightness.light, child: _share());
    await tester.pumpMono(page());
    await show(tester, find.text('Share'));
    Color? fill() => (tester.widget<DecoratedBox>(box()).decoration as BoxDecoration).color;
    expect(fill(), const MonoTokens(brightness: Brightness.light).color.fgStrong);
    final size = tester.getSize(box());
    await tester.pumpMono(page(), around: const Around(textSize: 2, density: MonoDensity.pointer), settle: false);
    await tester.pump(_settle);
    await tester.pump(_settle);
    expect(tester.getSize(box()).height, greaterThan(size.height * 1.4));
  });

  testWidgets('it goes out of the tree while it shows, and while it waits', (tester) async {
    await tester.pumpMono(_share());
    await show(tester, find.text('Share'));
    await tester.pumpMono(const SizedBox());
    expect(tips(), findsNothing);
    await tester.pumpMono(_share());
    await tester.pumpMono(const SizedBox());
    await tester.pump(_delay);
    expect(tester.takeException(), isNull);
  });

  final samples = <String, WidgetBuilder>{
    'long': (context) =>
        _share(keys: 'Ctrl Shift L', label: 'A long description of the action in a different language'),
    'icon': (context) => _icon('Search'),
  };
  sizeTests('tooltip', samples);
  targetTests('tooltip', samples);
  contrastTests('tooltip', samples);

  testWidgets('tooltip sizes: an open tip with a text size of 200 % in a window of 320 px', (tester) async {
    for (final direction in TextDirection.values) {
      await tester.pumpMono(
        Builder(builder: samples['long']!),
        around: Around(size: Windows.narrow, textSize: 2, direction: direction),
      );
      final mouse = await show(tester, find.text('Share'));
      expect(tester.takeException(), isNull);
      final rect = tester.getRect(box());
      expect(rect.left, greaterThanOrEqualTo(4));
      expect(rect.right, lessThanOrEqualTo(316));
      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      await mouse.removePointer();
    }
  });
}

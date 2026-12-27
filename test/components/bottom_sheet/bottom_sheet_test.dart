import 'dart:async';
import 'dart:ui' as ui;
import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/anchored_surface.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/bottom_sheet.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_frame.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_header.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_snap.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';
import 'package:monorithm_ui/src/components/text_field/text_field.dart';
import 'package:monorithm_ui/src/feedback/moments.dart';
import 'package:monorithm_ui/src/theme/mono_theme.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';
import 'sheet_tester.dart';

// n/a bottom-sheet/forced-colors: Flutter has no forced colors. More contrast is a theme of the tokens.
// n/a bottom-sheet/web-back: the web package has the history entry. In an app, Back goes to the route of the sheet.
// n/a bottom-sheet/web-height: the web package has it.
// n/a bottom-sheet/tv: a TV is not a target of this package yet.
// n/a bottom-sheet/tv-close: a TV is not a target of this package yet.
// n/a bottom-sheet/car: a car display shows the templates of its platform, not Flutter widgets.
// n/a bottom-sheet/watch: a watch is not a target of this package yet.
// n/a bottom-sheet/xr: an XR headset is not a target of this package yet.
// n/a bottom-sheet/xr-close: an XR headset is not a target of this package yet.
//
// Not made, a SHOULD rule: bottom-sheet/trigger-state. The package does not know the control that opens the sheet. The
// documentation of showMonoSheet shows how the app tells the state, and a test below looks at this sample.

const Around tabletSide = Around(size: Size(1194, 834));

String? get focused => FocusManager.instance.primaryFocus?.debugLabel;

Widget results({
  MonoSheetSnap initialSnap = MonoSheetSnap.half,
  MonoSheetSnap? snap,
  ValueChanged<MonoSheetSnap>? onSnapChanged,
  VoidCallback? onMap,
  Widget content = const Rows(),
  Widget? footer,
}) => MonoPersistentSheet(
  title: 'Results',
  count: 24,
  initialSnap: initialSnap,
  snap: snap,
  onSnapChanged: onSnapChanged,
  content: content,
  footer: footer,
  child: Align(
    alignment: Alignment.topLeft,
    child: MonoButton(onPressed: onMap ?? () {}, child: const Text('Map')),
  ),
);

/// Opens its sheet in the first frame.
class OpenSheet extends StatefulWidget {
  const OpenSheet(this.opener, {super.key});

  final SheetOpener opener;

  @override
  State<OpenSheet> createState() => _OpenSheetState();
}

class _OpenSheetState extends State<OpenSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final sheet = widget.opener;
      showMonoSheet<void>(
        context: context,
        title: sheet.title,
        count: sheet.count,
        builder: (context) => sheet.child,
        footerBuilder: sheet.footer == null ? null : (context) => sheet.footer!,
      );
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// The names of the nodes in the order of a screen reader, also of the merged ones.
List<String> heard(WidgetTester tester) =>
    [for (final node in tester.semantics.simulatedAccessibilityTraversal()) node.getSemanticsData().label]
      ..removeWhere((name) => name.isEmpty);

/// The two lines at the content are not near a text: the contrast test takes each color near a text.
class _Spaced extends StatelessWidget {
  const _Spaced();

  @override
  Widget build(BuildContext context) =>
      const Padding(padding: EdgeInsets.only(top: 8, bottom: 800), child: Rows(count: 3));
}

final Map<String, WidgetBuilder> samples = {
  'modal': (context) => OpenSheet(SheetOpener(count: 24, footer: save, child: const _Spaced())),
  'long title': (context) => const OpenSheet(
    SheetOpener(title: 'The options of a product with a very long name in this shop', count: 24, child: Rows(count: 3)),
  ),
  'persistent': (context) => SizedBox(
    height: 600,
    child: results(footer: save, content: const _Spaced()),
  ),
};

void main() {
  group('semantics', () {
    testWidgets('bottom-sheet/role, bottom-sheet/name: a modal sheet is a dialog with the title as its name', (
      tester,
    ) async {
      await tester.openSheet(const SheetOpener());
      final node = tester.nodeOf(sheet);
      SemanticsNode? dialog = node;
      while (dialog != null && dialog.role != SemanticsRole.dialog) {
        dialog = dialog.parent;
      }
      expect(dialog, isNotNull);
      final data = dialog!.getSemanticsData();
      expect(data.label, 'Comments');
      expect(data.flagsCollection.scopesRoute, isTrue);
      expect(data.flagsCollection.namesRoute, isTrue);
      expect(find.semantics.byLabel('Open'), findsNothing);
      expect(tester.nodeOf(find.text('Comments')).getSemanticsData().flagsCollection.isHeader, isTrue);
    });

    testWidgets('bottom-sheet/role: a persistent sheet is a region with a name', (tester) async {
      await tester.pumpMono(results());
      expect(heard(tester), containsAllInOrder(['Map', 'Resize the sheet', 'Results', 'Row 1']));
      final names = <String>[];
      for (var node = tester.nodeOf(find.text('Results')).parent; node != null; node = node.parent) {
        names.add(node.getSemanticsData().label);
      }
      expect(names, contains('Results'));
    });

    testWidgets('bottom-sheet/closed-hidden: a closed sheet has no semantics and no focus', (tester) async {
      await tester.openSheet(const SheetOpener());
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(tester.spoken(), ['Open']);
      expect(sheet, findsNothing);
      await tester.tab(times: 3);
      expect(focusIsAt(find.text('Open')), isTrue);
    });

    testWidgets('bottom-sheet/handle-role: the handle is a button in the focus order', (tester) async {
      await tester.openSheet(const SheetOpener());
      expect(
        tester.getSemantics(handle),
        isSemantics(label: 'Resize the sheet', isButton: true, isFocusable: true, hasTapAction: true),
      );
      expect(heard(tester).first, 'Resize the sheet');
    });

    int action(String label) => CustomSemanticsAction.getIdentifier(CustomSemanticsAction(label: label));

    Future<void> act(WidgetTester tester, String label) async {
      final node = tester.getSemantics(handle);
      node.owner!.performAction(node.id, SemanticsAction.customAction, action(label));
      await tester.pumpAndSettle();
    }

    testWidgets('bottom-sheet/handle-role, bottom-sheet/handle-actions: with one snap point, the handle only closes', (
      tester,
    ) async {
      const short = SheetOpener(child: Rows(count: 3));
      final moments = await tester.openSheet(short);
      final node = tester.getSemantics(handle);
      expect(node, isSemantics(label: 'Resize the sheet', isButton: true, isFocusable: true, hasTapAction: false));
      expect(node.getSemanticsData().flagsCollection.isEnabled, Tristate.none, reason: 'It is not a disabled button');
      expect(node.getSemanticsData().customSemanticsActionIds, [action('Collapse')]);
      final height = tester.sheetX;
      await tester.tap(handle);
      await tester.tab(back: true);
      expect(tester.getSemantics(handle), isSemantics(isFocused: true));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(tester.sheetX, height);
      expect(moments, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      await tester.openSheet(short);
      await act(tester, 'Collapse');
      expect(sheet, findsNothing);
    });

    testWidgets('bottom-sheet/handle-role: the handle of a short persistent sheet is only a picture', (tester) async {
      await tester.pumpMono(results());
      Focus.of(tester.element(find.descendant(of: handle, matching: find.byType(FocusRing)))).requestFocus();
      await tester.pumpAndSettle();
      expect(tester.getSemantics(handle), isSemantics(isFocused: true));
      await tester.pumpMono(results(content: const Rows(count: 2)));
      await tester.pumpAndSettle();
      expect(handle, findsNothing);
      expect(Focus.of(tester.element(find.text('Results'))).hasPrimaryFocus, isTrue);
      await tester.pumpMono(results());
      await tester.pumpAndSettle();
      expect(tester.getSemantics(handle), isSemantics(hasTapAction: true));
    });

    testWidgets('bottom-sheet/name: an empty title is an error, and also the snap point Peek of a modal sheet', (
      tester,
    ) async {
      await tester.pumpMono(const SizedBox());
      final context = tester.element(find.byType(SizedBox).last);
      Widget nothing(BuildContext context) => const SizedBox();
      expect(() => showMonoSheet<void>(context: context, title: ' ', builder: nothing), throwsAssertionError);
      expect(
        () =>
            showMonoSheet<void>(context: context, title: 'Comments', initialSnap: MonoSheetSnap.peek, builder: nothing),
        throwsAssertionError,
      );
      expect(
        // ignore: prefer_const_constructors, a const with this value does not compile
        () => MonoPersistentSheet(title: '', content: SizedBox(), child: SizedBox()),
        throwsAssertionError,
      );
    });

    testWidgets('bottom-sheet/trigger-state: the app tells next to a side sheet that it is open', (tester) async {
      var isOpen = false;
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) => MergeSemantics(
            child: Semantics(
              expanded: isOpen,
              child: MonoButton(
                onPressed: () async {
                  setState(() => isOpen = true);
                  await showMonoSheet<void>(context: context, title: 'Comments', builder: (_) => const Rows());
                  if (context.mounted) setState(() => isOpen = false);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
        around: pointer,
      );
      Matcher expanded({required bool value}) =>
          isSemantics(label: 'Open', isButton: true, hasTapAction: true, hasExpandedState: true, isExpanded: value);
      expect(tester.getSemantics(find.text('Open')), expanded(value: false));
      await tester.click(find.text('Open'));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(find.text('Open')), expanded(value: true));
      await tester.click(close);
      await tester.pumpAndSettle();
      expect(tester.getSemantics(find.text('Open')), expanded(value: false));
    });

    testWidgets('bottom-sheet/handle-actions, bottom-sheet/moment-snap-other: Expand and Collapse', (tester) async {
      final moments = await tester.openSheet(const SheetOpener());
      await act(tester, 'Expand');
      expect(tester.sheetX, full);
      expect(namesOf(moments), ['snap']);
      await act(tester, 'Collapse');
      expect(tester.sheetX, half);
      expect(namesOf(moments), ['snap', 'snap']);
      await act(tester, 'Collapse');
      expect(sheet, findsNothing);
      expect(namesOf(moments).last, 'close');
    });

    testWidgets('the opener is not in the semantics tree while a modal sheet is open', (tester) async {
      await tester.pumpMono(const SheetOpener());
      expect(tester.spoken(), ['Open']);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(tester.spoken(), isNot(contains('Open')));
    });
  });

  group('keys and focus', () {
    testWidgets('bottom-sheet/handle-keys: Enter, the up arrow, and the down arrow', (tester) async {
      final moments = await tester.openSheet(const SheetOpener());
      await tester.tab(back: true);
      expect(tester.getSemantics(handle), isSemantics(isFocused: true));
      Future<void> press(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }

      await press(LogicalKeyboardKey.enter);
      expect(tester.sheetX, full);
      await press(LogicalKeyboardKey.enter);
      expect(tester.sheetX, half);
      await press(LogicalKeyboardKey.arrowUp);
      expect(tester.sheetX, full);
      await press(LogicalKeyboardKey.arrowUp);
      expect(tester.sheetX, full);
      await press(LogicalKeyboardKey.arrowDown);
      expect(tester.sheetX, half);
      expect(namesOf(moments), List.filled(4, 'snap'));
      await press(LogicalKeyboardKey.arrowDown);
      expect(sheet, findsNothing);
    });

    testWidgets('bottom-sheet/alternatives: a press on the handle changes the snap point', (tester) async {
      await tester.openSheet(const SheetOpener());
      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(tester.sheetX, full);
      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(tester.sheetX, half);
    });

    testWidgets('bottom-sheet/keyboard, bottom-sheet/focus-trap: Tab stays in the sheet, and Escape closes it', (
      tester,
    ) async {
      await tester.openSheet(SheetOpener(footer: save));
      final order = <String>[];
      for (var i = 0; i < 4; i++) {
        await tester.tab();
        final node = FocusManager.instance.primaryFocus!;
        order.add(tester.nodeOf(find.byElementPredicate((element) => element == node.context)).label);
        expect(find.descendant(of: sheet, matching: find.byElementPredicate((e) => e == node.context)), findsOneWidget);
      }
      expect(order.toSet(), hasLength(3), reason: '$order');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
    });

    testWidgets('bottom-sheet/focus-open: the focus goes to the title and comes back', (tester) async {
      await tester.openSheet(const SheetOpener());
      expect(Focus.of(tester.element(find.text('Comments'))).hasPrimaryFocus, isTrue);
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(focusIsAt(find.text('Open')), isTrue);
    });

    testWidgets('bottom-sheet/focus-open: an app gives the focus to a control of the sheet', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.openSheet(
        SheetOpener(
          initialFocusNode: node,
          child: SampleField(focusNode: node),
        ),
      );
      expect(node.hasPrimaryFocus, isTrue);
    });

    testWidgets('bottom-sheet/focus-open: a control with autofocus gets the focus, and not the title', (tester) async {
      bool hasFocus(Finder finder) => tester.widget<EditableText>(finder).focusNode.hasPrimaryFocus;
      await tester.openSheet(const SheetOpener(child: MonoTextField(label: 'Search', autofocus: true)));
      expect(hasFocus(find.byType(EditableText)), isTrue);
      await tester.systemBack();
      await tester.pumpAndSettle();
      await tester.openSheet(
        SheetOpener(
          footer: MonoButton(autofocus: true, onPressed: () {}, child: const Text('Save')),
        ),
      );
      expect(Focus.of(tester.element(find.text('Save'))).hasPrimaryFocus, isTrue);
      await tester.systemBack();
      await tester.pumpAndSettle();
      expect(focusIsAt(find.text('Open')), isTrue);
    });

    testWidgets('bottom-sheet/focus-open: the title of a sheet below a new page does not take the focus', (
      tester,
    ) async {
      await tester.pumpMono(const SheetOpener());
      final navigator = Navigator.of(tester.element(find.text('Open')));
      await tester.tap(find.text('Open'));
      unawaited(navigator.push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => const Text('Page'))));
      await tester.pumpAndSettle();
      expect(focused, isNot('sheet title'));
    });

    testWidgets('bottom-sheet/focus-view: a control below the view brings the sheet up, then the content scrolls', (
      tester,
    ) async {
      final nodes = [for (var i = 0; i < 30; i++) FocusNode(debugLabel: 'Button $i')];
      addTearDown(() {
        for (final node in nodes) {
          node.dispose();
        }
      });
      await tester.openSheet(
        SheetOpener(
          footer: save,
          child: Column(
            children: [
              for (final node in nodes)
                SizedBox(
                  height: 60,
                  child: MonoButton(focusNode: node, onPressed: () {}, child: Text(node.debugLabel!)),
                ),
            ],
          ),
        ),
      );
      Future<double> bottomOf(int index) async {
        await tester.tab(times: index == 1 ? 3 : 1);
        while (!nodes[index].hasPrimaryFocus) {
          await tester.tab();
        }
        await tester.pumpAndSettle();
        return tester.getBottomLeft(find.text('Button $index')).dy;
      }

      final footer = tester.getTopLeft(find.text('Save')).dy;
      await bottomOf(1);
      expect(tester.sheetX, half);
      expect(await bottomOf(7), lessThan(footer));
      expect(tester.sheetX, full);
      expect(tester.engine.content!.scrolled, 0);
      expect(await bottomOf(25), lessThan(footer));
      expect(tester.sheetX, full);
      expect(tester.engine.content!.scrolled, greaterThan(300));
    });

    testWidgets(
      'bottom-sheet/lost-origin: the opener goes away, and the focus goes to the next, then to the previous',
      (tester) async {
        Widget page(List<String> names) => Column(
          children: [for (final name in names) SheetOpener(key: ValueKey(name), label: name)],
        );
        for (final (left, target) in [
          (['One', 'Three'], 'Three'),
          (['One'], 'One'),
        ]) {
          await tester.pumpMono(page(['One', 'Two', 'Three']));
          await tester.pressButton('Two', byKey: true);
          await tester.pumpAndSettle();
          await tester.pumpMono(page(left));
          await tester.systemBack();
          await tester.pumpAndSettle();
          expect(focusIsAt(find.text(target)), isTrue, reason: target);
          await tester.pumpWidget(const SizedBox());
        }
      },
    );

    testWidgets('bottom-sheet/persistent-focus: a persistent sheet has no scrim and keeps no focus', (tester) async {
      var presses = 0;
      await tester.pumpMono(results(onMap: () => presses++));
      expect(focused, isNot(contains('sheet')));
      await tester.tap(find.text('Map'));
      expect(presses, 1);
      final seen = <String>{};
      for (var i = 0; i < 4; i++) {
        await tester.tab();
        final context = FocusManager.instance.primaryFocus!.context!;
        seen.add(context.findAncestorWidgetOfExactType<SheetFrame>() == null ? 'page' : 'sheet');
      }
      expect(seen, {'page', 'sheet'});
    });

    testWidgets('bottom-sheet/focus: a key shows the ring on the handle, and a press shows none', (tester) async {
      await tester.openSheet(const SheetOpener());
      bool ring() => tester.widget<FocusRing>(find.descendant(of: handle, matching: find.byType(FocusRing))).show;
      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(ring(), isFalse);
      await tester.tab(back: true);
      await tester.tab();
      await tester.tab(back: true);
      while (!ring()) {
        await tester.tab();
      }
      expect(ring(), isTrue);
    });

    testWidgets('bottom-sheet/focus: the ring of a control at an edge of the content is not cut', (tester) async {
      final buttons = [
        for (final name in ['First', 'Last']) MonoButton(block: true, onPressed: () {}, child: Text(name)),
      ];
      for (final footer in [save, null]) {
        await tester.openSheet(
          SheetOpener(
            initialSnap: MonoSheetSnap.full,
            footer: footer,
            child: Column(children: [buttons.first, const Rows(), buttons.last]),
          ),
        );
        // The part of the ring out of the control is 4 px wide.
        final first = tester.getRect(find.widgetWithText(MonoButton, 'First'));
        expect(first.top, tester.getRect(find.byType(SheetHeader)).bottom + 8);
        expect((first.left, first.right), (16, 390 - 16));
        await tester.dragBy(const Offset(195, 400), [-8, -5000]);
        await tester.pumpAndSettle();
        final last = tester.getRect(find.widgetWithText(MonoButton, 'Last'));
        expect(last.bottom, footer == null ? 844 - 16 : tester.getRect(find.byWidget(save)).top - 8 - 16);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('bottom-sheet/focus-view: Tab from the last control to the first one scrolls up to it', (tester) async {
      await tester.openSheet(
        SheetOpener(
          initialSnap: MonoSheetSnap.full,
          child: Column(
            children: [
              for (final name in ['First', 'Last']) ...[MonoButton(onPressed: () {}, child: Text(name)), const Rows()],
            ],
          ),
        ),
      );
      Future<void> tabTo(String name) async {
        for (var i = 0; i < 5 && !focusIsAt(find.text(name)); i++) {
          await tester.tab();
          await tester.pumpAndSettle();
        }
        expect(find.text(name).hitTestable(), findsOneWidget);
      }

      await tabTo('Last');
      expect(tester.engine.content!.scrolled, greaterThan(0));
      await tabTo('First');
      expect(tester.sheetX, full);
    });

    testWidgets(
      'bottom-sheet/layout-focus: a wider window makes a side sheet, and the handle gives its focus to the title',
      (tester) async {
        const opener = SheetOpener();
        await tester.openSheet(opener, around: const Around(size: Windows.tablet));
        await tester.tab(back: true);
        expect(tester.getSemantics(handle), isSemantics(isFocused: true));
        await tester.pumpMono(opener, around: tabletSide);
        await tester.pumpAndSettle();
        expect(sheet, findsOneWidget);
        expect(handle, findsNothing);
        expect(tester.getSize(find.byType(SheetHeader)).width, 400);
        expect(Focus.of(tester.element(find.text('Comments'))).hasPrimaryFocus, isTrue);
        await tester.pumpMono(opener, around: const Around(size: Windows.tablet));
        await tester.pumpAndSettle();
        expect(handle, findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('look', () {
    testWidgets('bottom-sheet/target: the handle and the close button', (tester) async {
      await tester.openSheet(const SheetOpener());
      expect(tester.getSize(handle).height, greaterThanOrEqualTo(44));
      expect(tester.getSize(handle).width, greaterThan(36));
      expect(tester.getSize(close).shortestSide, greaterThanOrEqualTo(44));
      await tester.systemBack();
      await tester.pumpAndSettle();
      await tester.openSheet(const SheetOpener(), around: const Around(density: MonoDensity.pointer));
      expect(tester.getSize(handle).height, greaterThanOrEqualTo(24));
      expect(tester.getSize(close).shortestSide, greaterThanOrEqualTo(24));
    });

    testWidgets('bottom-sheet/surface, bottom-sheet/handle, bottom-sheet/lines: the colors and the sizes', (
      tester,
    ) async {
      await tester.openSheet(const SheetOpener());
      final mono = tester.element(sheet).mono;
      final frame = tester.widget<SheetFrame>(sheet);
      expect(frame.surface.color, mono.color.raised);
      expect(frame.surface.boxShadow, mono.shadow.overlay);
      expect(frame.radius, 16);
      expect(frame.lineColor, mono.color.lineSubtle);
      final bar = find.descendant(of: handle, matching: find.byType(DecoratedBox)).last;
      final rect = tester.getRect(bar);
      expect(rect, const Rect.fromLTWH((390 - 36) / 2, 844 - half + 8, 36, 4));
      final decoration = tester.widget<DecoratedBox>(bar).decoration as BoxDecoration;
      expect((decoration.color, decoration.borderRadius), (mono.color.lineStrong, BorderRadius.circular(2)));
    });

    testWidgets('bottom-sheet/lines: the lines show only while a part of the content is out of view', (tester) async {
      await tester.openSheet(SheetOpener(footer: save));
      RenderSheetFrame frame() => tester.renderObject(sheet);
      final line = tester.element(sheet).mono.color.lineSubtle;
      bool isLine(Symbol method, List<dynamic> values) =>
          method == #drawRect &&
          (values.last as Paint).color.toARGB32() == line.toARGB32() &&
          (values.first as Rect).height == 1;
      expect(
        frame(),
        paints
          ..something(isLine)
          ..something(isLine),
      );
      await tester.systemBack();
      await tester.pumpAndSettle();
      await tester.openSheet(SheetOpener(footer: save, child: const Rows(count: 2)));
      expect(frame(), isNot(paints..something(isLine)));
    });

    testWidgets('bottom-sheet/header, bottom-sheet/density: the title and the count', (tester) async {
      for (final (density, size) in [(MonoDensity.touch, 17.0), (MonoDensity.pointer, 16.0)]) {
        await tester.openSheet(const SheetOpener(count: 24), around: Around(density: density));
        final mono = tester.element(sheet).mono;
        TextStyle styleOf(String text) => tester.renderObject<RenderParagraph>(find.text(text)).text.style!;
        expect((styleOf('Comments').fontSize, styleOf('Comments').color), (size, mono.color.fgStrong));
        expect(styleOf('24').color, mono.color.fgMuted);
        expect(tester.getTopLeft(find.text('Comments')).dx, 16);
        expect(tester.getTopLeft(find.text('24')).dx, greaterThan(tester.getTopRight(find.text('Comments')).dx));
        expect(tester.getCenter(close).dx, greaterThan(390 - 60));
        expect(tester.sheetX, half);
        await tester.systemBack();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('bottom-sheet/top-gap, bottom-sheet/snap-values: the safe area and 16 px stay above the sheet', (
      tester,
    ) async {
      await tester.openSheet(
        const SheetOpener(initialSnap: MonoSheetSnap.full),
        around: const Around(padding: EdgeInsets.only(top: 47, bottom: 34)),
      );
      expect(tester.sheetX, 844 - 47 - 16);
      expect(tester.engine.points.first.x, half);
    });

    testWidgets('bottom-sheet/width: 640 px at the center, and 400 px for a side sheet', (tester) async {
      await tester.openSheet(const SheetOpener(), around: const Around(size: Windows.tablet));
      expect(tester.getRect(find.byType(SheetHeader)).left, (834 - 640) / 2);
      expect(tester.getSize(find.byType(SheetHeader)).width, 640);
      await tester.systemBack();
      await tester.pumpAndSettle();
      await tester.openSheet(const SheetOpener(), around: pointer);
      expect(tester.getRect(find.byType(SheetHeader)).left, 1280 - 400);
    });

    testWidgets('bottom-sheet/direction: right to left', (tester) async {
      await tester.openSheet(const SheetOpener(), around: const Around(direction: TextDirection.rtl));
      expect(tester.getTopRight(find.text('Comments')).dx, 390 - 16);
      expect(tester.getCenter(close).dx, lessThan(60));
      await tester.dragBy(const Offset(195, 844 - half + 10), [-8, -300]);
      await tester.pumpAndSettle();
      expect(tester.sheetX, full);
      await tester.systemBack();
      await tester.pumpAndSettle();
      await tester.openSheet(
        const SheetOpener(),
        around: const Around(direction: TextDirection.rtl, density: MonoDensity.pointer, size: Windows.desktop),
      );
      expect(tester.getRect(find.byType(SheetHeader)).left, 0);
    });

    testWidgets('bottom-sheet/axes: the theme, the density, and the direction change while the sheet is open', (
      tester,
    ) async {
      const opener = SheetOpener();
      await tester.openSheet(opener);
      final dark = tester.widget<SheetFrame>(sheet).surface.color;
      await tester.pumpMono(
        opener,
        around: const Around(brightness: Brightness.light, density: MonoDensity.pointer, direction: TextDirection.rtl),
      );
      expect(tester.widget<SheetFrame>(sheet).surface.color, isNot(dark));
      expect(tester.element(sheet).mono.density, MonoDensity.pointer);
      expect(tester.getCenter(close).dx, lessThan(60));
      expect(tester.sheetX, half);
    });

    testWidgets('a long title takes more lines, with no ellipsis', (tester) async {
      const title = 'The options of a product with a very long name';
      await tester.openSheet(
        const SheetOpener(title: title),
        around: const Around(size: Windows.narrow, textSize: 2),
      );
      final text = tester.renderObject<RenderParagraph>(find.text(title));
      expect(text.didExceedMaxLines, isFalse);
      expect(
        text.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: title.length)).length,
        greaterThan(2),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('the snap points', () {
    testWidgets('bottom-sheet/snap-only: the sheet opens at Half, or at Full', (tester) async {
      await tester.openSheet(const SheetOpener());
      expect(tester.sheetX, half);
      await tester.systemBack();
      await tester.pumpAndSettle();
      await tester.openSheet(const SheetOpener(initialSnap: MonoSheetSnap.full));
      expect(tester.sheetX, full);
    });

    testWidgets('bottom-sheet/short-content: a short content gives one snap point, also after a change', (
      tester,
    ) async {
      await tester.openSheet(const SheetOpener(child: Rows(count: 3)));
      expect(tester.sheetX, headerHeight + spaceAbove + 150 + spaceBelow);
      await tester.dragBy(Offset(195, 844 - tester.sheetX + 10), [-8, -300]);
      await tester.pumpAndSettle();
      expect(tester.sheetX, headerHeight + spaceAbove + 150 + spaceBelow);
    });

    testWidgets('bottom-sheet/short-content: the app gets the name of the one snap point, and Full again', (
      tester,
    ) async {
      final rows = ValueNotifier(40);
      addTearDown(rows.dispose);
      final snaps = <MonoSheetSnap>[];
      await tester.openSheet(
        SheetOpener(
          onSnapChanged: snaps.add,
          child: ValueListenableBuilder(
            valueListenable: rows,
            builder: (_, count, _) => Rows(count: count),
          ),
        ),
      );
      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(snaps, [MonoSheetSnap.full]);
      rows.value = 3;
      await tester.pumpAndSettle();
      expect((tester.sheetX, tester.engine.snap), (headerHeight + spaceAbove + 150 + spaceBelow, MonoSheetSnap.half));
      expect(snaps, [MonoSheetSnap.full, MonoSheetSnap.half]);
      rows.value = 40;
      await tester.pumpAndSettle();
      expect(tester.sheetX, full);
      expect(snaps, [MonoSheetSnap.full, MonoSheetSnap.half, MonoSheetSnap.full]);
    });

    testWidgets('bottom-sheet/persistent-snaps: Peek, Half, Full, and no close', (tester) async {
      final snaps = <MonoSheetSnap>[];
      final moments = await tester.pumpMono(results(onSnapChanged: snaps.add, initialSnap: MonoSheetSnap.peek));
      expect(tester.sheetX, 140);
      expect(moments, isEmpty);
      await tester.flingFrom(const Offset(195, 844 - 130), const Offset(0, -60), 600);
      await tester.pumpAndSettle();
      expect(tester.sheetX, half);
      await tester.dragBy(const Offset(195, 844 - half + 10), [-8, -300]);
      await tester.pumpAndSettle();
      expect(tester.sheetX, full);
      moments.clear();
      await tester.dragBy(const Offset(195, 26), [8, 820]);
      expect(tester.sheetX, greaterThan(90));
      await tester.pumpAndSettle();
      expect(tester.sheetX, 140);
      expect(snaps, [MonoSheetSnap.half, MonoSheetSnap.full, MonoSheetSnap.peek]);
      expect(namesOf(moments), [
        'dragStart',
        'snap',
      ], reason: 'bottom-sheet/moment-threshold: a persistent sheet has none');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(sheet, findsOneWidget);
      expect(find.byType(MonoIconButton), findsNothing);
    });

    testWidgets('bottom-sheet/persistent-snaps: Peek shows the header and one row above the footer', (tester) async {
      for (final (size, keyboard) in [(1.0, 0.0), (2.0, 0.0), (1.0, 250.0)]) {
        await tester.pumpMono(
          MonoPersistentSheet(
            title: 'Results near your place',
            initialSnap: MonoSheetSnap.peek,
            content: const Rows(),
            footer: save,
            child: const SizedBox(),
          ),
          around: Around(size: Windows.narrow, textSize: size, keyboard: keyboard),
        );
        final footer = tester.getRect(find.widgetWithText(MonoButton, 'Save'));
        expect(footer.bottom, 640 - keyboard - 8, reason: 'bottom-sheet/footer: at each snap point');
        final row = tester.getRect(find.text('Row 1'));
        expect(row.top, greaterThanOrEqualTo(tester.getRect(find.byType(SheetHeader)).bottom));
        expect(footer.top - 8 - row.top, greaterThanOrEqualTo(sheetRow), reason: '$size, $keyboard');
        expect(tester.engine.snap, MonoSheetSnap.peek);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a persistent sheet follows the app', (tester) async {
      final snaps = <MonoSheetSnap>[];
      await tester.pumpMono(results(snap: MonoSheetSnap.peek, onSnapChanged: snaps.add));
      expect(tester.sheetX, 140);
      await tester.pumpMono(results(snap: MonoSheetSnap.full, onSnapChanged: snaps.add));
      await tester.pumpAndSettle();
      expect(tester.sheetX, full);
      expect(snaps, isEmpty, reason: 'The app knows its own change');
      // With reduced motion, the moment snap comes at once, but not during the build of the app.
      final heard = ValueNotifier(0);
      addTearDown(heard.dispose);
      Widget page(MonoSheetSnap snap) => MonoFeedback(
        onMoment: (_) => heard.value++,
        child: Column(
          children: [
            ValueListenableBuilder(valueListenable: heard, builder: (_, count, _) => Text('$count')),
            Expanded(child: results(snap: snap)),
          ],
        ),
      );
      await tester.pumpMono(page(MonoSheetSnap.half), around: const Around(reducedMotion: true));
      await tester.pumpMono(page(MonoSheetSnap.full), around: const Around(reducedMotion: true));
      expect(tester.takeException(), isNull);
      expect(heard.value, 1);
    });
  });

  group('open and close', () {
    testWidgets('bottom-sheet/motion, bottom-sheet/moment-open-close: 320 ms in and 200 ms out', (tester) async {
      final moments = await tester.pumpMono(const SheetOpener());
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(namesOf(moments), ['open']);
      expect(tester.sheetX, 0);
      await tester.pump(const Duration(milliseconds: 160));
      expect(tester.sheetX, closeTo(half * tester.element(sheet).mono.easing.easeOut.transform(0.5), 1));
      await tester.pump(const Duration(milliseconds: 159));
      expect(tester.sheetX, lessThan(half));
      await tester.pump(const Duration(milliseconds: 2));
      expect(tester.sheetX, half);
      await tester.pumpAndSettle();
      await tester.tap(close);
      expect(namesOf(moments), ['open', 'close']);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.sheetX, closeTo(half * (1 - tester.element(sheet).mono.easing.easeIn.transform(0.5)), 1));
      await tester.pump(const Duration(milliseconds: 101));
      await tester.pump();
      expect(sheet, findsNothing);
      expect(namesOf(moments), ['open', 'close']);
    });

    testWidgets('bottom-sheet/close-ways: the scrim, the close button, Back, Escape, and a drag', (tester) async {
      final ways = <String, Future<void> Function()>{
        'scrim': () => tester.tapAt(const Offset(195, 100)),
        'close button': () => tester.tap(close),
        'Back': tester.systemBack,
        'Escape': () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
        'drag': () => tester.dragBy(const Offset(195, 844 - half + 10), [8, 250]),
      };
      for (final MapEntry(key: name, value: act) in ways.entries) {
        final results = <String?>[];
        final moments = await tester.openSheet(SheetOpener(onResult: results.add));
        await act();
        await tester.pumpAndSettle();
        expect(sheet, findsNothing, reason: name);
        expect(namesOf(moments).where((name) => name == 'close'), hasLength(1), reason: name);
        expect(results, [null], reason: name);
      }
    });

    testWidgets('bottom-sheet/close-ways: a double press on the button opens the sheet and does not close it', (
      tester,
    ) async {
      for (final reducedMotion in [false, true]) {
        for (final (y, gap) in [(0.95, 60), (0.95, 100), (0.5, 60), (0.0, 60), (0.0, 160), (-0.9, 280)]) {
          final around = Around(reducedMotion: reducedMotion);
          await tester.pumpMono(const SheetOpener(), around: around, alignment: Alignment(0, y));
          final place = tester.getCenter(find.text('Open'));
          await tester.tapAt(place);
          await tester.pump();
          await tester.pump(Duration(milliseconds: gap));
          await tester.tapAt(place);
          await tester.pumpAndSettle();
          expect(sheet, findsOneWidget, reason: 'At $y after $gap ms, reduced motion: $reducedMotion');
          await tester.tapAt(const Offset(20, 8));
          await tester.pumpAndSettle();
          expect(sheet, findsNothing, reason: 'A later press on the scrim');
        }
      }
    });

    testWidgets('bottom-sheet/close-ways: each way first goes back one own step of the content, then it closes', (
      tester,
    ) async {
      final ways = <String, Future<void> Function()>{
        'scrim': () => tester.tapAt(const Offset(195, 100)),
        'close button': () => tester.tap(close),
        'Back': tester.systemBack,
        'Escape': () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
        'drag': () => tester.dragBy(const Offset(195, 844 - half + 10), [8, 250]),
      };
      for (final MapEntry(key: name, value: act) in ways.entries) {
        var steps = 0;
        final moments = await tester.openSheet(
          SheetOpener(
            child: Column(
              children: [
                Builder(
                  builder: (context) => MonoButton(
                    onPressed: () {
                      steps++;
                      ModalRoute.of(context)!.addLocalHistoryEntry(LocalHistoryEntry(onRemove: () => steps--));
                    },
                    child: const Text('Next step'),
                  ),
                ),
                const Rows(),
              ],
            ),
          ),
        );
        await tester.tap(find.text('Next step'));
        await tester.pumpAndSettle();
        expect(steps, 1);
        await act();
        await tester.pumpAndSettle();
        expect((steps, tester.sheetX), (0, half), reason: name);
        expect(namesOf(moments), isNot(contains('close')), reason: name);
        await act();
        await tester.pumpAndSettle();
        expect(sheet, findsNothing, reason: name);
        expect(find.text('Open').hitTestable(), findsOneWidget, reason: name);
      }
    });

    testWidgets('bottom-sheet/close-refused: the app keeps the sheet open, and the next Back comes again', (
      tester,
    ) async {
      var asked = 0;
      final canPop = ValueNotifier(false);
      addTearDown(canPop.dispose);
      final moments = await tester.openSheet(
        SheetOpener(
          child: ValueListenableBuilder(
            valueListenable: canPop,
            builder: (context, value, _) => PopScope(
              canPop: value,
              onPopInvokedWithResult: (didPop, _) => didPop ? null : asked++,
              child: const Rows(),
            ),
          ),
        ),
      );
      await tester.systemBack();
      await tester.pumpAndSettle();
      expect((asked, tester.sheetX), (1, half));
      await tester.dragBy(const Offset(195, 844 - half + 10), [8, 250]);
      await tester.pumpAndSettle();
      expect((asked, tester.sheetX), (2, half));
      await tester.tapAt(const Offset(195, 100));
      await tester.tap(close);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect((asked, tester.sheetX), (5, half));
      expect(namesOf(moments), isNot(contains('close')));
      canPop.value = true;
      await tester.pump();
      await tester.systemBack();
      expect(namesOf(moments).last, 'close');
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
    });

    testWidgets('bottom-sheet/scrim: the opacity follows the sheet', (tester) async {
      await tester.openSheet(const SheetOpener());
      expect(tester.scrim, 1);
      await tester.dragBy(const Offset(195, 844 - half + 10), [8, half / 2], ends: false);
      expect(tester.scrim, closeTo(0.5, 0.001));
      const tokens = MonoTokens();
      expect(tokens.color.scrim, const ui.Color(0x99000000));
      expect(const MonoTokens(brightness: Brightness.light).color.scrim, const ui.Color(0x660a0a0a));
    });

    testWidgets('bottom-sheet/motion-reduced: a fade of 150 ms in and 100 ms out', (tester) async {
      await tester.pumpMono(const SheetOpener(), around: const Around(reducedMotion: true));
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect((tester.sheetX, tester.sheetOpacity, tester.scrim), (half, 0, 0));
      await tester.pump(const Duration(milliseconds: 75));
      expect(tester.scrim, closeTo(tester.sheetOpacity, 0.001));
      expect(tester.sheetOpacity, inExclusiveRange(0, 1));
      await tester.pump(const Duration(milliseconds: 76));
      expect(tester.sheetOpacity, 1);
      await tester.tap(close);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 99));
      expect(tester.sheetX, half);
      expect(tester.sheetOpacity, inExclusiveRange(0, 1));
      await tester.pump(const Duration(milliseconds: 2));
      await tester.pump();
      expect(sheet, findsNothing);
    });

    testWidgets('a sheet from a sheet: each has its scrim, and two quick Backs close two', (tester) async {
      await tester.openSheet(
        const SheetOpener(
          child: SheetOpener(
            label: 'Second',
            title: 'Second',
            child: SheetOpener(label: 'Third', title: 'Third'),
          ),
        ),
      );
      await tester.tap(find.text('Second'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Third'));
      await tester.pumpAndSettle();
      expect(sheet, findsNWidgets(3));
      await tester.systemBack();
      await tester.systemBack();
      await tester.pumpAndSettle();
      expect(sheet, findsOneWidget);
      expect(tester.scrim, 1);
      expect(focusIsAt(find.text('Second')), isTrue);
    });

    testWidgets('two sheets that close together give the focus to the control that opened the first one', (
      tester,
    ) async {
      await tester.openSheet(
        const SheetOpener(
          child: SheetOpener(label: 'Second', title: 'Second'),
        ),
      );
      await tester.tap(find.text('Second'));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(sheet.last)).popUntil((route) => route.isFirst);
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(focusIsAt(find.text('Open')), isTrue);
    });

    testWidgets('a button of the sheet closes it with a result', (tester) async {
      final results = <String?>[];
      await tester.openSheet(
        SheetOpener(
          onResult: results.add,
          footer: Builder(
            builder: (context) => MonoButton(onPressed: () => Navigator.pop(context, 'new'), child: const Text('Add')),
          ),
        ),
      );
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(results, ['new']);
    });

    testWidgets('bottom-sheet/overlay: a surface above the sheet keeps its drag, and Escape closes it first', (
      tester,
    ) async {
      await tester.openSheet(
        SheetOpener(
          child: Column(
            children: [
              const SheetOpener(label: 'List', title: 'List', child: Rows(count: 4)),
              Builder(
                builder: (context) => MonoButton(onPressed: () {}, child: const Text('Other')),
              ),
              const Rows(),
            ],
          ),
        ),
      );
      final first = tester.engine;
      await tester.tap(find.text('List'));
      await tester.pumpAndSettle();
      await tester.dragBy(const Offset(195, 844 - 100), [-8, -50]);
      await tester.pumpAndSettle();
      expect(first.x, half);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(sheet, findsOneWidget);
      expect(tester.engine, first);
    });

    testWidgets('bottom-sheet/no-direct-feedback: the sheet calls no platform feedback', (tester) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.openSheet(const SheetOpener());
      await tester.dragBy(const Offset(195, 844 - half + 10), [8, 250]);
      await tester.pumpAndSettle();
      expect(calls.where((name) => name.contains('Haptic') || name.contains('Sound')), isEmpty);
    });

    testWidgets('bottom-sheet/disabled: a disabled control in the sheet emits no moment and tells the cause', (
      tester,
    ) async {
      final moments = await tester.openSheet(
        const SheetOpener(
          footer: MonoButton(onPressed: null, disabledReason: 'Select a size first', child: Text('Add')),
        ),
      );
      await tester.tap(find.text('Add'), warnIfMissed: false);
      expect(moments, isEmpty);
      expect(tester.spoken().join(' '), contains('Select a size first'));
    });
  });

  group('keyboard of the screen', () {
    const safe = EdgeInsets.only(top: 47, bottom: 34);

    testWidgets('bottom-sheet/footer, bottom-sheet/keyboard-order: the footer stays at the edge', (tester) async {
      final opener = SheetOpener(footer: save);
      await tester.openSheet(opener, around: const Around(padding: safe));
      double bottom() => tester.getBottomLeft(find.widgetWithText(MonoButton, 'Save')).dy;
      expect(bottom(), 844 - 34 - 8);
      final finger = await tester.dragBy(const Offset(195, 844 - half + 10), [-8, -100], ends: false);
      await tester.pump();
      expect(bottom(), 844 - 34 - 8);
      await finger.up();
      await tester.pumpAndSettle();
      await tester.pumpMono(opener, around: const Around(padding: safe, keyboard: 336));
      await tester.pumpAndSettle();
      expect(bottom(), 844 - 336 - 8);
      expect(tester.getBottomLeft(find.byType(SheetHeader)).dy, lessThan(bottom()));
    });

    testWidgets('bottom-sheet/keyboard-order: at Half, the header and one row stay above the footer and the keyboard', (
      tester,
    ) async {
      final opener = SheetOpener(
        footer: save,
        child: const Column(children: [SampleField(), Rows()]),
      );
      Rect footer() => tester.getRect(find.widgetWithText(MonoButton, 'Save'));
      Rect header() => tester.getRect(find.byType(SheetHeader));
      await tester.openSheet(opener);
      await tester.tap(find.byType(EditableText));
      await tester.pumpMono(opener, around: const Around(keyboard: 336));
      await tester.pumpAndSettle();
      expect(tester.sheetX, full);
      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(tester.engine.snap, MonoSheetSnap.half);
      expect(footer().bottom, 844 - 336 - 8);
      expect(footer().top - 8 - header().bottom, greaterThanOrEqualTo(sheetRow));
      expect(tester.getRect(find.byType(EditableText)).bottom, lessThan(footer().top));
      await tester.pumpMono(opener);
      await tester.pumpAndSettle();
      expect(tester.sheetX, half);
      // A phone in landscape: a large text needs more than half of the screen.
      await tester.pumpMono(opener, around: const Around(size: Size(640, 360), textSize: 2));
      await tester.pumpAndSettle();
      expect(tester.engine.snap, MonoSheetSnap.half);
      expect(footer().top - 8 - header().bottom, greaterThanOrEqualTo(sheetRow));
      // The keyboard takes most of the screen: the footer goes below it, and the header and one row stay.
      await tester.pumpMono(opener, around: const Around(size: Size(640, 360), keyboard: 180));
      await tester.pumpAndSettle();
      expect(footer().bottom, 360 - 8);
      expect(180 - header().bottom, greaterThanOrEqualTo(sheetRow));
    });

    testWidgets('bottom-sheet/input-focus: when Half is as high as Full, a field still selects Full', (tester) async {
      const low = Around(size: Size(640, 360));
      const page = MonoPersistentSheet(
        title: 'Results',
        content: Column(children: [SampleField(), Rows()]),
        child: SizedBox(),
      );
      await tester.pumpMono(page, around: low.copyWith(keyboard: 260));
      expect(tester.engine.snap, MonoSheetSnap.half);
      expect(tester.sheetX, 344);
      await tester.tap(find.byType(EditableText));
      await tester.pumpAndSettle();
      await tester.pumpMono(page, around: low);
      await tester.pumpAndSettle();
      expect((tester.engine.snap, tester.sheetX), (MonoSheetSnap.full, 344));
    });

    testWidgets('bottom-sheet/footer: above a tab bar, the footer of a modal sheet is directly above the keyboard', (
      tester,
    ) async {
      final page = Column(
        children: [
          Expanded(
            child: Navigator(
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (context, _, _) => Center(
                  child: MonoButton(
                    onPressed: () => showMonoSheet<void>(
                      context: context,
                      title: 'Comments',
                      useRootNavigator: false,
                      builder: (_) => const Rows(),
                      footerBuilder: (_) => save,
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 80),
        ],
      );
      double bottom() => tester.getBottomLeft(find.widgetWithText(MonoButton, 'Save')).dy;
      await tester.pumpMono(page, around: const Around(padding: safe));
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 319));
      expect(bottom(), closeTo(844 - 80 - 8, 1), reason: 'from the first frame');
      await tester.pumpAndSettle();
      await tester.pumpMono(page, around: const Around(padding: safe, keyboard: 336));
      await tester.pumpAndSettle();
      expect(bottom(), 844 - 336 - 8);
    });

    testWidgets('bottom-sheet/footer: a list of the app gets the bottom safe area only when there is no footer', (
      tester,
    ) async {
      for (final footer in [save, null]) {
        final opener = SheetOpener(
          scrolls: false,
          initialSnap: MonoSheetSnap.full,
          footer: footer,
          child: Builder(
            builder: (context) => ListView.builder(
              padding: EdgeInsetsDirectional.fromSTEB(16, 8, 16, 16 + MediaQuery.paddingOf(context).bottom),
              itemCount: 40,
              itemBuilder: (context, index) => SizedBox(height: 50, child: Text('Row $index')),
            ),
          ),
        );
        await tester.openSheet(opener, around: const Around(padding: safe));
        expect(tester.getRect(find.text('Row 0')).top, tester.getRect(find.byType(SheetHeader)).bottom + 8);
        await tester.dragBy(const Offset(195, 500), [-8, -5000]);
        await tester.pumpAndSettle();
        final last = tester.getRect(find.ancestor(of: find.text('Row 39'), matching: find.byType(SizedBox)).first);
        final edge = footer == null ? 844 - 34 : tester.getRect(find.byWidget(save)).top - 8;
        expect(last.bottom, edge - 16);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('bottom-sheet/input-focus: an input brings the sheet to Full, and it stays there', (tester) async {
      const opener = SheetOpener(child: Column(children: [SampleField(), Rows()]));
      await tester.openSheet(opener, around: const Around(padding: safe));
      await tester.tap(find.byType(EditableText));
      await tester.pumpMono(opener, around: const Around(padding: safe, keyboard: 336));
      await tester.pumpAndSettle();
      expect(tester.sheetX, 844 - 47 - 16);
      await tester.pumpMono(opener, around: const Around(padding: safe));
      await tester.pumpAndSettle();
      expect(tester.sheetX, 844 - 47 - 16);
    });

    testWidgets('bottom-sheet/focus-field: the field goes to the middle, and the header stays', (tester) async {
      final nodes = [FocusNode(), FocusNode()];
      addTearDown(nodes[0].dispose);
      addTearDown(nodes[1].dispose);
      final opener = SheetOpener(
        child: Column(
          children: [
            const Rows(count: 12),
            SampleField(focusNode: nodes[0]),
            const Rows(count: 5),
            SampleField(focusNode: nodes[1]),
            const Rows(count: 12),
          ],
        ),
      );
      await tester.openSheet(opener, around: const Around(padding: safe));
      nodes[0].requestFocus();
      await tester.pumpMono(opener, around: const Around(padding: safe, keyboard: 336));
      await tester.pumpAndSettle();
      final header = tester.getRect(find.byType(SheetHeader));
      final middle = (header.bottom + 844 - 336) / 2;
      expect(tester.getCenter(find.byType(EditableText).first).dy, closeTo(middle, 1));
      // The arrow of the keyboard goes to the next field.
      nodes[1].requestFocus();
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.byType(EditableText).last).dy, closeTo(middle, 1));
      expect(tester.getRect(find.byType(SheetHeader)), header);
    });

    testWidgets('bottom-sheet/keyboard-order: a short sheet goes up by the height of the keyboard, one time', (
      tester,
    ) async {
      const opener = SheetOpener(child: Rows(count: 3));
      await tester.openSheet(opener);
      final height = tester.sheetX;
      await tester.pumpMono(opener, around: const Around(keyboard: 300));
      await tester.pumpAndSettle();
      expect(tester.sheetX, height + 300);
      await tester.pumpMono(opener);
      await tester.pumpAndSettle();
      expect(tester.sheetX, height);
    });

    testWidgets('a persistent sheet above a tab bar counts the keyboard and the safe area one time', (tester) async {
      Widget page() => Column(
        children: [
          Expanded(child: results(footer: const SampleField())),
          const SizedBox(height: 90),
        ],
      );
      await tester.pumpMono(page(), around: const Around(padding: safe));
      await tester.pumpAndSettle();
      double bottom() => tester.getBottomLeft(find.byType(EditableText)).dy;
      expect(bottom(), 844 - 90 - 8);
      await tester.tap(find.byType(EditableText));
      await tester.pumpMono(page(), around: const Around(padding: safe, keyboard: 336));
      await tester.pumpAndSettle();
      expect(bottom(), 844 - 336 - 8);
      expect(tester.sheetX, 844 - 90 - 47 - 16);
    });

    testWidgets('bottom-sheet/keyboard-order: the latest item stays in view', (tester) async {
      const opener = SheetOpener(initialSnap: MonoSheetSnap.full);
      await tester.openSheet(opener, around: const Around(padding: safe));
      await tester.dragBy(const Offset(195, 500), [-8, -5000]);
      await tester.pumpAndSettle();
      await tester.pumpMono(opener, around: const Around(padding: safe, keyboard: 336));
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(find.text('Row 40')).dy, lessThanOrEqualTo(844 - 336));
      expect(tester.getBottomLeft(find.text('Row 40')).dy, greaterThan(844 - 336 - 100));
    });
  });

  group('device classes', () {
    testWidgets('bottom-sheet/phone: the full width, with the drag, and the back gesture closes it', (tester) async {
      await tester.openSheet(const SheetOpener());
      expect(tester.getSize(find.byType(SheetHeader)).width, 390);
      expect(handle, findsOneWidget);
      Future<void> gesture(String method, [double progress = 0]) =>
          tester.binding.defaultBinaryMessenger.handlePlatformMessage(
            'flutter/backgesture',
            const StandardMethodCodec().encodeMethodCall(
              MethodCall(method, {
                'touchOffset': [5.0, 300.0],
                'progress': progress,
                'swipeEdge': 0,
              }),
            ),
            (_) {},
          );
      await gesture('startBackGesture');
      await gesture('updateBackGestureProgress', 0.5);
      await tester.pump();
      expect(tester.sheetX, inExclusiveRange(half * 0.7, half));
      await gesture('cancelBackGesture');
      await tester.pumpAndSettle();
      expect(tester.sheetX, half);
      await gesture('startBackGesture');
      await gesture('updateBackGestureProgress', 0.5);
      await gesture('commitBackGesture');
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('bottom-sheet/phone: all parts stay out of the safe areas at the two sides', (tester) async {
      const notch = EdgeInsets.only(left: 30, right: 48);
      Rect of(Widget part) => tester.getRect(find.byWidget(part));
      const wide = SizedBox(width: double.infinity, height: 10);
      for (final scrolls in [true, false]) {
        final list = scrolls ? wide : ListView(padding: EdgeInsets.zero, children: const [wide]);
        await tester.openSheet(
          SheetOpener(scrolls: scrolls, footer: save, child: list),
          around: const Around(size: Size(640, 360), padding: notch),
        );
        final sides = scrolls ? 16 : 0;
        expect((of(wide).left, of(wide).right), (30 + sides, 640 - 48 - sides));
        expect((of(save).left, of(save).right), (30 + 16, 640 - 48 - 16));
        expect(tester.getRect(close).right, lessThanOrEqualTo(640 - 48));
        expect(tester.getRect(find.text('Comments')).left, 30 + 16);
        // The handle is at the center of the sheet.
        expect(tester.getCenter(handle).dx, 320);
        await tester.pumpWidget(const SizedBox());
      }
      // A sheet that does not come to the edges of the screen needs no more space.
      await tester.openSheet(
        const SheetOpener(child: wide),
        around: const Around(size: Windows.landscape, padding: EdgeInsets.symmetric(horizontal: 47)),
      );
      expect((of(wide).left, of(wide).width), (102 + 16, 640 - 32));
    });

    testWidgets('bottom-sheet/side-sheet: the safe area at the side is in the sheet, and not in the page', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        final isLtr = direction == TextDirection.ltr;
        final around = Around(
          size: const Size(1194, 834),
          direction: direction,
          padding: EdgeInsets.only(left: isLtr ? 0 : 48, right: isLtr ? 48 : 0),
        );
        late EdgeInsets page;
        final padding = Builder(
          builder: (context) {
            page = MediaQuery.paddingOf(context);
            return const SizedBox();
          },
        );
        await tester.pumpMono(
          MonoSideSheetSpace(child: Column(children: [padding, const SheetOpener()])),
          around: around,
        );
        expect(page, around.padding);
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(page, EdgeInsets.zero);
        final header = tester.getRect(find.byType(SheetHeader));
        expect((header.left, header.right), isLtr ? (794, 1146) : (48, 400));
        await tester.pumpWidget(const SizedBox());
        await tester.pumpMono(
          MonoPersistentSheet(title: 'Results', content: const Rows(), child: padding),
          around: around,
        );
        expect(page, EdgeInsets.zero);
        await tester.pumpWidget(const SizedBox());
      }
    });

    for (final (width, isBottom) in [(767.0, true), (768.0, false)]) {
      testWidgets('bottom-sheet/web: ${isBottom ? 'a bottom' : 'a side'} sheet in a window of $width px with a mouse', (
        tester,
      ) async {
        await tester.openSheet(
          const SheetOpener(),
          around: Around(size: Size(width, 900), density: MonoDensity.pointer),
        );
        expect(handle, isBottom ? findsOneWidget : findsNothing);
        if (!isBottom) return;
        for (final (name, part) in [('handle', handle), ('header', find.text('Comments'))]) {
          final start = tester.sheetX;
          final mouse = await tester.startGesture(tester.getCenter(part), kind: ui.PointerDeviceKind.mouse);
          await mouse.moveBy(const Offset(0, 40));
          await tester.pump();
          expect(tester.sheetX, lessThan(start), reason: 'a drag on the $name');
          await mouse.cancel();
          await tester.pumpAndSettle();
          expect(tester.sheetX, start);
        }
      });
    }

    testWidgets('bottom-sheet/tablet: a bottom sheet in portrait and a side sheet in landscape', (tester) async {
      await tester.openSheet(const SheetOpener(), around: const Around(size: Windows.tablet));
      expect(handle, findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.openSheet(const SheetOpener(), around: tabletSide);
      expect(handle, findsNothing);
      await tester.dragBy(const Offset(900, 20), [8, 300]);
      await tester.pumpAndSettle();
      expect(sheet, findsOneWidget);
      await tester.dragBy(const Offset(900, 500), [-20, -100]);
      expect(tester.engine.content!.scrolled, greaterThan(90), reason: 'the content scrolls by itself');
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
    });

    testWidgets('bottom-sheet/desktop, bottom-sheet/side-sheet: the page next to the side sheet operates', (
      tester,
    ) async {
      var presses = 0;
      final page = MonoSideSheetSpace(
        child: Row(
          children: [
            const SheetOpener(),
            const Spacer(),
            MonoButton(onPressed: () => presses++, child: const Text('Page')),
          ],
        ),
      );
      await tester.openSheet(page, around: pointer);
      expect(tester.getRect(find.byType(SheetHeader)).left, 880);
      expect(tester.getBottomRight(find.widgetWithText(MonoButton, 'Page')).dx, lessThanOrEqualTo(880));
      expect(tester.scrim, 0);
      await tester.click(find.text('Page'));
      await tester.pumpAndSettle();
      expect(presses, 1);
      expect(sheet, findsOneWidget);
      expect(tester.spoken(), containsAll(['Page', 'Open']));
      await tester.pumpMono(MonoSideSheetSpace(child: page), around: pointer);
      expect(
        tester.getBottomRight(find.widgetWithText(MonoButton, 'Page')).dx,
        880,
        reason: 'one time in an app shell',
      );
      await tester.click(close);
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(tester.getBottomRight(find.widgetWithText(MonoButton, 'Page')).dx, greaterThan(1200));
    });

    testWidgets(
      'bottom-sheet/desktop: Tab goes from the sheet to the page and back, and Escape operates from the two',
      (tester) async {
        final nodes = [FocusNode(), FocusNode()];
        addTearDown(nodes[0].dispose);
        addTearDown(nodes[1].dispose);
        final page = Row(
          children: [
            SheetOpener(focusNode: nodes[0], footer: save),
            MonoButton(focusNode: nodes[1], onPressed: () {}, child: const Text('Page')),
          ],
        );
        await tester.openSheet(page, around: pointer);
        bool isInSheet() =>
            FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<SheetFrame>() != null;
        await tester.tab(times: 2);
        expect(isInSheet(), isTrue);
        await tester.tab();
        expect(nodes[0].hasPrimaryFocus, isTrue);
        await tester.tab();
        expect(nodes[1].hasPrimaryFocus, isTrue);
        await tester.tab();
        expect(isInSheet(), isTrue);
        await tester.tab(back: true);
        expect(nodes[1].hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(sheet, findsNothing);
        expect(nodes[1].hasPrimaryFocus, isTrue, reason: 'The user went to the page');
        await tester.tab();
        expect(nodes[0].hasPrimaryFocus, isTrue, reason: 'The page has its own loop again');
      },
    );

    testWidgets('bottom-sheet/desktop: the keys scroll a sheet that has only text', (tester) async {
      Future<double> press(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        return tester.engine.content!.scrolled;
      }

      await tester.openSheet(const SheetOpener(), around: pointer);
      expect(await press(LogicalKeyboardKey.pageDown), greaterThan(400));
      expect(await press(LogicalKeyboardKey.pageUp), 0);
      expect(sheet, findsOneWidget);
      await tester.systemBack();
      await tester.pumpAndSettle();
      // Below Full, the sheet goes up first.
      await tester.openSheet(const SheetOpener(), around: const Around(reducedMotion: true));
      expect((await press(LogicalKeyboardKey.pageDown), tester.sheetX), (0, full));
      expect(await press(LogicalKeyboardKey.pageDown), greaterThan(400));
      expect((await press(LogicalKeyboardKey.pageUp), tester.sheetX), (0, full));
    });

    testWidgets('bottom-sheet/desktop: a list of the app keeps the keys of its own scroll', (tester) async {
      final own = ScrollController(), side = ScrollController(), node = FocusNode();
      addTearDown(own.dispose);
      addTearDown(side.dispose);
      addTearDown(node.dispose);
      await tester.openSheet(
        SheetOpener(
          child: Column(
            children: [
              SizedBox(
                height: 200,
                child: ListView(
                  controller: own,
                  children: [
                    Focus(focusNode: node, child: const Text('Own')),
                    const Rows(),
                  ],
                ),
              ),
              SizedBox(
                height: 100,
                child: ListView(
                  controller: side,
                  scrollDirection: Axis.horizontal,
                  children: [
                    MonoButton(onPressed: () {}, child: const Text('Photo')),
                    const SizedBox(width: 2000),
                  ],
                ),
              ),
              const Rows(),
            ],
          ),
        ),
        around: pointer,
      );
      node.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(own.offset, greaterThan(100));
      expect(tester.engine.content!.scrolled, 0);
      // In a carousel, a key for the vertical direction scrolls the sheet.
      Focus.of(tester.element(find.text('Photo'))).requestFocus();
      await tester.pumpAndSettle();
      Actions.invoke(
        tester.element(find.text('Photo')),
        const ScrollIntent(direction: AxisDirection.right, type: ScrollIncrementType.page),
      );
      await tester.pumpAndSettle();
      expect(side.offset, greaterThan(100));
      expect(tester.engine.content!.scrolled, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(tester.engine.content!.scrolled, greaterThan(400));
    });

    testWidgets('bottom-sheet/side-sheet: a menu of the page opens in the free space next to the sheet', (
      tester,
    ) async {
      final controller = MonoOverlayController();
      addTearDown(controller.dispose);
      await tester.openSheet(
        MonoSideSheetSpace(
          child: Row(
            children: [
              const SheetOpener(),
              const Spacer(),
              AnchoredSurface(
                controller: controller,
                source: 'menu',
                minWidth: 300,
                surface: (context) => SizedBox(
                  height: 100,
                  child: MonoButton(onPressed: () {}, child: const Text('Item')),
                ),
                child: MonoButton(onPressed: controller.toggle, child: const Text('Menu')),
              ),
            ],
          ),
        ),
        around: pointer,
      );
      await tester.click(find.text('Menu'));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.widgetWithText(MonoButton, 'Item')).right, lessThanOrEqualTo(880));
      expect(find.text('Item').hitTestable(), findsOneWidget);
      // The menu has its own Escape. The next one closes the sheet.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(controller.isOpen, isFalse);
      expect(sheet, findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
    });

    testWidgets('bottom-sheet/overlay: a menu on the sheet has its own scroll, and Escape closes it first', (
      tester,
    ) async {
      final controller = MonoOverlayController();
      addTearDown(controller.dispose);
      await tester.openSheet(
        SheetOpener(
          scrolls: false,
          child: ListView(
            children: [
              AnchoredSurface(
                controller: controller,
                source: 'menu',
                surface: (context) => SizedBox(
                  width: 200,
                  height: 200,
                  child: ListView.builder(itemExtent: 50, itemCount: 40, itemBuilder: (context, i) => Text('Item $i')),
                ),
                child: const Text('Anchor'),
              ),
              for (var i = 0; i < 40; i++) SizedBox(height: 50, child: Text('Row $i')),
            ],
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.drag(find.text('Item 2'), const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Item 0').hitTestable(), findsNothing);
      expect((tester.sheetX, tester.engine.content!.scrolled), (half, 0));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(controller.isOpen, isFalse);
      expect(sheet, findsOneWidget);
    });

    testWidgets('bottom-sheet/side-sheet-motion: 320 ms in, 200 ms out, and a fade with reduced motion', (
      tester,
    ) async {
      await tester.pumpMono(const SheetOpener(), around: pointer);
      await tester.click(find.text('Open'));
      await tester.pump();
      double left() => tester.getRect(find.byType(SheetHeader)).left;
      expect(left(), 1280);
      await tester.pump(const Duration(milliseconds: 160));
      expect(left(), inExclusiveRange(880, 1280));
      await tester.pump(const Duration(milliseconds: 161));
      expect(left(), 880);
      await tester.click(close);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 199));
      expect(sheet, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2));
      await tester.pump();
      expect(sheet, findsNothing);
      await tester.pumpMono(const SheetOpener(), around: pointer.copyWith(reducedMotion: true));
      await tester.click(find.text('Open'));
      await tester.pump();
      expect((left(), tester.sheetOpacity), (880, 0));
      await tester.pump(const Duration(milliseconds: 151));
      expect(tester.sheetOpacity, 1);
    });

    testWidgets('bottom-sheet/surfaces: the content and the actions are the same in the two containers', (
      tester,
    ) async {
      final opener = SheetOpener(count: 24, footer: save);
      await tester.openSheet(opener);
      final phone = tester.spoken()..remove('Resize the sheet');
      await tester.systemBack();
      await tester.pumpAndSettle();
      await tester.openSheet(opener, around: pointer);
      final side = tester.spoken();
      for (final text in ['Row 1', 'Save']) {
        expect(phone, contains(text));
        expect(side, contains(text));
      }
    });

    testWidgets('a persistent sheet is next to its page on a computer', (tester) async {
      await tester.pumpMono(results(), around: pointer);
      expect(tester.getRect(find.byType(SheetHeader)).left, 880);
      expect(handle, findsNothing);
      await tester.pumpMono(results(), around: const Around(size: Windows.phone));
      await tester.pumpAndSettle();
      expect(handle, findsOneWidget);
    });
  });

  sizeTests(
    'bottom-sheet',
    samples,
    examine: (tester, sample, around) async {
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$sample: $around');
      final header = tester.getRect(find.byType(SheetHeader));
      expect(header.width, tester.engine.isSide ? 400 : lessThanOrEqualTo(640));
      if (sample != 'persistent') expect(header.top, inInclusiveRange(0, around.size.height - 80));
    },
  );

  // The samples open their sheet: the common tests must wait for the end of the entrance.
  for (final MapEntry(key: name, value: build) in samples.entries) {
    testWidgets('bottom-sheet/target, contrast: $name', (tester) async {
      for (final around in [
        const Around(),
        const Around(brightness: Brightness.light),
        pointer,
        pointer.copyWith(brightness: Brightness.light),
      ]) {
        await tester.pumpMono(Builder(builder: build), around: around);
        await tester.pumpAndSettle();
        expect(find.text('Row 1').hitTestable(), findsOneWidget);
        final side = MonoTokens(density: around.density).size.targetMin;
        await expectLater(
          tester,
          meetsGuideline(MinimumTapTargetGuideline(size: Size.square(side), link: 'WCAG 2.5.8')),
        );
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectTextContrast(tester);
      }
    });
  }
}

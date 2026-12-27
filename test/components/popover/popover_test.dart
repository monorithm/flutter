import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/app/destination_stack.dart';
import 'package:monorithm_ui/src/base/anchored_surface.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/base/reveal.dart';
import 'package:monorithm_ui/src/base/tone.dart';
import 'package:monorithm_ui/src/components/accordion/accordion.dart';
import 'package:monorithm_ui/src/components/alert/alert.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_header.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_route.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/dialog/dialog.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';
import 'package:monorithm_ui/src/components/popover/popover.dart';
import 'package:monorithm_ui/src/components/select/select.dart';
import 'package:monorithm_ui/src/components/tabs/tabs.dart';
import 'package:monorithm_ui/src/components/text_field/text_field.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/theme/mono_theme.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';
import '../../common/mac_text_input.dart';

const _tablet = Around(size: Windows.tablet);
const _title = 'Share the list';
const _description = 'Each person with the link can see it.';

void main() {
  Finder trigger() => find.widgetWithText(MonoButton, 'Share');
  Finder surface() => find.byWidgetPredicate(
    (widget) =>
        widget is Semantics && widget.properties.role == SemanticsRole.dialog && widget.properties.label == _title,
  );
  Finder sheet() => find.byType(SheetHeader);
  Finder box() => find.descendant(of: surface(), matching: find.byType(DecoratedBox)).first;
  RenderParagraph text(WidgetTester tester, String value) => tester.renderObject(find.text(value).last);
  String? focused() {
    final context = FocusManager.instance.primaryFocus?.context;
    final button = context?.findAncestorWidgetOfExactType<MonoButton>();
    return button == null ? null : (button.child as Text).data;
  }

  Widget twoButtons(BuildContext context, VoidCallback close) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MonoButton(onPressed: () {}, child: const Text('First')),
      MonoButton(onPressed: close, child: const Text('Done')),
    ],
  );

  Widget popover({
    Widget Function(BuildContext context, VoidCallback close)? content,
    String title = _title,
    bool titleHidden = false,
    String? description = _description,
    MonoPopoverSize size = MonoPopoverSize.md,
    bool flush = false,
    MonoPopoverAlign align = MonoPopoverAlign.start,
    MonoOverlayContainer? container,
    ValueChanged<bool>? onOpenChanged,
    FocusNode? initialFocusNode,
  }) => MonoPopover(
    title: title,
    titleHidden: titleHidden,
    description: description,
    size: size,
    flush: flush,
    align: align,
    container: container,
    onOpenChanged: onOpenChanged,
    initialFocusNode: initialFocusNode,
    contentBuilder: content ?? twoButtons,
    builder: (context, controller) => MonoButton(onPressed: controller.toggle, child: const Text('Share')),
  );

  // With [keeps], the state stays when a test shows the page again.
  Widget page(Widget child, {Alignment alignment = Alignment.topLeft, bool keeps = false}) => Align(
    key: keeps ? null : UniqueKey(),
    alignment: alignment,
    child: Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MonoButton(onPressed: () {}, child: const Text('Before')),
          child,
          MonoButton(onPressed: () {}, child: const Text('Next')),
        ],
      ),
    ),
  );

  Future<void> openByPress(WidgetTester tester) async {
    await tester.tap(trigger());
    await tester.pumpAndSettle();
  }

  Future<void> openByKey(WidgetTester tester, [LogicalKeyboardKey key = LogicalKeyboardKey.enter]) async {
    while (focused() != 'Share') {
      await tester.tab();
    }
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  testWidgets('popover/role popover/title: a dialog that is not modal, with its title and its description', (
    tester,
  ) async {
    await tester.pumpMono(page(popover()), around: _tablet);
    await openByPress(tester);
    final dialog = tester.semanticsOf(surface());
    expect(dialog.role, SemanticsRole.dialog);
    expect(dialog.label, _title);
    expect(dialog.hint, _description);
    expect(tester.getSemantics(find.text(_title)), isSemantics(label: _title, isHeader: true));
    expect(tester.spoken(), containsAll(['Before', 'Next']), reason: 'The page stays active');
    await tester.pumpMono(page(popover(titleHidden: true)), around: _tablet);
    await openByPress(tester);
    expect(find.text(_title), findsNothing);
    expect(find.text(_description), findsNothing);
    expect(tester.semanticsOf(surface()).label, _title);
    expect(tester.semanticsOf(surface()).hint, _description);
  });

  testWidgets(
    'popover/role popover/title popover/phone: the sheet also has its title as its name and its description',
    (tester) async {
      for (final titleHidden in [false, true]) {
        await tester.pumpMono(page(popover(titleHidden: titleHidden)));
        await openByPress(tester);
        final dialog = tester.semanticsOf(surface());
        expect(dialog.role, SemanticsRole.dialog);
        expect(dialog.label, _title);
        expect(dialog.hint, _description);
        expect(find.text(_title), titleHidden ? findsNothing : findsOne);
        expect(find.text(_description), titleHidden ? findsNothing : findsOne);
      }
    },
  );

  testWidgets(
    'popover/trigger-state popover/trigger-look: the trigger tells that it opens a dialog and its state, and it '
    'keeps its hover look',
    (tester) async {
      Color? fill() =>
          (tester
                      .widget<DecoratedBox>(find.descendant(of: trigger(), matching: find.byType(DecoratedBox)).first)
                      .decoration
                  as BoxDecoration)
              .color;
      await tester.pumpMono(page(popover()), around: _tablet);
      final rest = fill();
      expect(
        tester.getSemantics(trigger()),
        isSemantics(isButton: true, isExpanded: false, value: 'Closed', hint: 'Opens a dialog'),
      );
      await openByPress(tester);
      expect(
        tester.getSemantics(trigger()),
        isSemantics(isButton: true, isExpanded: true, value: 'Open', hint: 'Opens a dialog'),
      );
      expect(fill(), isNot(rest));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(fill(), rest);
    },
  );

  testWidgets('popover/trigger-look: with only the tooltip, the trigger has its look at rest', (tester) async {
    await tester.pumpMono(
      page(
        MonoPopover(
          title: _title,
          contentBuilder: twoButtons,
          builder: (context, controller) =>
              MonoIconButton(label: 'Share it', icon: const MonoIcon(MonoIcons.share), onPressed: controller.toggle),
        ),
      ),
      around: const Around(size: Windows.desktop, density: MonoDensity.pointer),
    );
    final button = find.byType(MonoIconButton);
    Color fill() =>
        (tester.widget<DecoratedBox>(find.descendant(of: button, matching: find.byType(DecoratedBox)).first).decoration
                as BoxDecoration)
            .color!;
    // With a mouse, a key shows the tip.
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await tester.tab(times: 2);
    await tester.pumpAndSettle();
    expect(find.text('Share it'), findsOne);
    expect(fill().a, 0);
    await tester.click(button);
    await tester.pumpAndSettle();
    expect(find.text('Share it'), findsNothing);
    expect(surface(), findsOne);
  });

  fingerAndMouse('popover/pointer: a press opens it, and a second press or a press out of it closes it', (
    tester,
    press,
  ) async {
    final opens = <bool>[];
    await tester.pumpMono(page(popover(onOpenChanged: opens.add)), around: _tablet);
    await press(trigger());
    await tester.pumpAndSettle();
    expect(surface(), findsOne);
    await press(find.text('First'));
    await tester.pumpAndSettle();
    expect(surface(), findsOne, reason: 'A press in the popover');
    await press(trigger());
    await tester.pumpAndSettle();
    expect(surface(), findsNothing);
    await press(trigger());
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(700, 900));
    await tester.pumpAndSettle();
    expect(surface(), findsNothing);
    expect(opens, [true, false, true, false]);
  });

  group('the focus:', () {
    testWidgets('popover/keyboard: Enter and Space open it, and the first control gets the focus', (tester) async {
      for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
        await tester.pumpMono(page(popover()), around: _tablet);
        await openByKey(tester, key);
        expect(focused(), 'First');
      }
      await tester.pumpMono(page(popover()));
      await openByKey(tester);
      expect(FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<SheetHeader>()!.title, _title);
    });

    testWidgets('popover/keyboard: the app can give the focus to a different control', (tester) async {
      for (final container in MonoOverlayContainer.values) {
        final node = FocusNode();
        addTearDown(node.dispose);
        await tester.pumpMono(
          page(
            popover(
              container: container,
              initialFocusNode: node,
              content: (context, close) => Column(
                children: [
                  MonoButton(onPressed: () {}, child: const Text('First')),
                  Focus(focusNode: node, child: const Text('Mine')),
                ],
              ),
            ),
          ),
          around: _tablet,
        );
        await openByKey(tester);
        expect(node.hasPrimaryFocus, isTrue, reason: '$container');
      }
    });

    testWidgets('popover/tab: Tab goes through the controls and then to the control after the trigger', (tester) async {
      await tester.pumpMono(page(popover()), around: _tablet);
      await openByKey(tester);
      await tester.tab();
      expect(focused(), 'Done');
      await tester.tab(back: true);
      expect(focused(), 'First');
      await tester.tab(times: 2);
      await tester.pumpAndSettle();
      expect(focused(), 'Next');
      expect(surface(), findsNothing);
      await openByKey(tester);
      await tester.tab(back: true);
      await tester.pumpAndSettle();
      expect(focused(), 'Share');
      expect(surface(), findsNothing);
    });

    testWidgets('popover/tab: on macOS, an input method that sends the step with no key also goes out of the popover', (
      tester,
    ) async {
      final fields = popover(
        content: (_, _) => const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MonoTextField(label: 'Name'),
            MonoTextField(label: 'City'),
          ],
        ),
      );
      for (final byCommand in [false, true]) {
        await tester.pumpMono(page(fields), around: _tablet);
        await openByKey(tester);
        expect(focusedName, 'Name');
        await tester.step(byCommand: byCommand);
        expect(focusedName, 'City');
        await tester.step(back: true, byCommand: byCommand);
        expect(focusedName, 'Name');
        await tester.step(back: true, byCommand: byCommand);
        expect((focusedName, surface().evaluate().length), ('Share', 0));
        await openByKey(tester);
        await tester.step(byCommand: byCommand);
        // The input method composes a word: it gets the key, and the popover stays open.
        tester.compose();
        await tester.pump();
        expect(await KeyEventSimulator.simulateKeyDownEvent(LogicalKeyboardKey.tab), isFalse);
        await KeyEventSimulator.simulateKeyUpEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(focusedName, 'City');
        await tester.step(byCommand: byCommand);
        expect((focusedName, surface().evaluate().length), ('Next', 0));
      }
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));

    testWidgets('popover/tab: the popover is between the trigger and the next control of the page', (tester) async {
      final share = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          popover(),
          SizedBox(height: Windows.tablet.height / 2),
        ],
      );
      await tester.pumpMono(page(share), around: _tablet);
      await openByKey(tester);
      expect(tester.getRect(box()).bottom, lessThan(tester.getRect(find.widgetWithText(MonoButton, 'Next')).top));
      await tester.tab(times: 2);
      await tester.pumpAndSettle();
      expect(surface(), findsNothing);
      expect(focused(), 'Next');
    });

    testWidgets('popover/tab: a popover with no control has the focus itself, and Tab leaves it', (tester) async {
      await tester.pumpMono(page(popover(content: (_, _) => const Text('Only a text'))), around: _tablet);
      await openByKey(tester);
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'popover');
      await tester.tab();
      await tester.pumpAndSettle();
      expect(focused(), 'Next');
    });

    testWidgets('popover/escape: Escape closes it, and the trigger gets the focus', (tester) async {
      for (final container in MonoOverlayContainer.values) {
        await tester.pumpMono(page(popover(container: container)), around: _tablet);
        await openByKey(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('First'), findsNothing);
        expect(focused(), 'Share');
      }
    });

    testWidgets('popover/close-action: an action closes it, and the focus goes to the trigger, also after a dialog', (
      tester,
    ) async {
      for (final container in MonoOverlayContainer.values) {
        for (final opensDialog in [false, true]) {
          await tester.pumpMono(
            page(
              popover(
                container: container,
                content: (context, close) => MonoButton(
                  onPressed: () {
                    final place = Navigator.of(context, rootNavigator: true).context;
                    close();
                    if (opensDialog) unawaited(_ask(place));
                  },
                  child: const Text('Done'),
                ),
              ),
            ),
            around: _tablet,
          );
          await openByKey(tester);
          await tester.tap(find.text('Done'));
          await tester.pumpAndSettle();
          expect(find.text('Done'), findsNothing);
          if (opensDialog) {
            expect(find.text('Is it correct?'), findsOne);
            expect(focused(), isNot('Share'), reason: '$container');
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
            await tester.pumpAndSettle();
            expect(find.text('Is it correct?'), findsNothing);
          }
          expect(focused(), 'Share', reason: '$container, a dialog: $opensDialog');
        }
      }
    });

    testWidgets('popover/close-action: a dialog over an open popover gives the focus back to its control', (
      tester,
    ) async {
      for (final container in MonoOverlayContainer.values) {
        await tester.pumpMono(
          page(
            popover(
              container: container,
              content: (context, close) => Column(
                children: [
                  MonoButton(onPressed: () {}, child: const Text('First')),
                  MonoButton(onPressed: () => unawaited(_ask(context)), child: const Text('Ask')),
                ],
              ),
            ),
          ),
          around: _tablet,
        );
        await openByKey(tester);
        while (focused() != 'Ask') {
          await tester.tab();
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.text('Is it correct?'), findsOne);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Is it correct?'), findsNothing);
        expect(find.text('First'), findsOne, reason: 'The popover stays open');
        expect(focused(), 'Ask', reason: '$container');
      }
    });

    testWidgets('popover/close-action: when the action removes the trigger, the focus stays near it', (tester) async {
      for (final container in MonoOverlayContainer.values) {
        var isThere = true;
        await tester.pumpMono(
          StatefulBuilder(
            builder: (context, setState) => FocusHome(
              label: 'Lists',
              child: page(
                keeps: true,
                isThere
                    ? popover(
                        container: container,
                        content: (context, close) => MonoButton(
                          onPressed: () {
                            close();
                            setState(() => isThere = false);
                          },
                          child: const Text('Remove'),
                        ),
                      )
                    : const SizedBox(),
              ),
            ),
          ),
          around: _tablet,
        );
        await openByKey(tester);
        while (focused() != 'Remove') {
          await tester.tab();
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(trigger(), findsNothing);
        final focus = FocusManager.instance.primaryFocus!;
        expect(focus, isNot(isA<FocusScopeNode>()), reason: '$container');
        await tester.pumpMono(const SizedBox());
      }
    });

    for (final container in MonoOverlayContainer.values) {
      for (final closes in [true, false]) {
        for (final way in ['a key', 'a press', 'a screen reader']) {
          testWidgets('popover/close-action: after $way, an action removes the row${closes ? ' and closes' : ''}: '
              '${way == 'a press' ? 'the part around it' : 'the nearest control'} gets the focus (${container.name})', (
            tester,
          ) async {
            if (way == 'a screen reader') {
              tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
                accessibleNavigation: true,
              );
              addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
            }
            final rows = ['One', 'Two', 'Three'];
            final typed = FocusNode();
            addTearDown(typed.dispose);
            await tester.pumpMono(
              FocusHome(
                label: 'Lists',
                child: StatefulBuilder(
                  builder: (context, setState) => Column(
                    children: [
                      MonoTextField(label: 'Search', focusNode: typed),
                      for (final row in rows)
                        MonoPopover(
                          key: ValueKey(row),
                          title: 'Task',
                          container: container,
                          contentBuilder: (context, close) => MonoButton(
                            onPressed: () {
                              setState(() => rows.remove(row));
                              if (closes) close();
                            },
                            child: const Text('Remove'),
                          ),
                          builder: (context, controller) => MonoButton(onPressed: controller.toggle, child: Text(row)),
                        ),
                    ],
                  ),
                ),
              ),
              around: _tablet,
            );
            typed.requestFocus();
            await tester.pump();
            for (final (row, next) in [('Two', 'Three'), ('Three', 'One')]) {
              for (final name in [row, 'Remove']) {
                switch (way) {
                  case 'a key':
                    while (focused() != name) {
                      await tester.tab();
                    }
                    // The user holds the key.
                    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
                    await tester.pumpAndSettle();
                    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
                    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
                  case 'a press':
                    await tester.tap(find.text(name));
                  default:
                    tester.semantics.tap(find.semantics.byLabel(name));
                }
                await tester.pumpAndSettle();
              }
              expect(find.text(row), findsNothing);
              expect(find.text('Remove'), findsNothing);
              expect(
                focused() ?? FocusManager.instance.primaryFocus!.debugLabel,
                way == 'a press' ? 'focus home' : next,
              );
            }
          });
        }
      }
    }

    testWidgets('popover/close-action: the app gives the focus to a control of its own when the row goes away', (
      tester,
    ) async {
      final undo = FocusNode();
      addTearDown(undo.dispose);
      var isThere = true;
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) => Column(
            children: [
              if (isThere)
                popover(
                  content: (context, close) => MonoButton(
                    onPressed: () {
                      setState(() => isThere = false);
                      undo.requestFocus();
                    },
                    child: const Text('Remove'),
                  ),
                ),
              MonoButton(onPressed: () {}, child: const Text('Next')),
              MonoButton(focusNode: undo, onPressed: () {}, child: const Text('Undo')),
            ],
          ),
        ),
        around: _tablet,
      );
      await openByKey(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(trigger(), findsNothing);
      expect(focused(), 'Undo');
    });
  });

  group('the place:', () {
    testWidgets('popover/position popover/direction: 4 px below the trigger at its start edge, else above it', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        final isLtr = direction == TextDirection.ltr;
        final around = Around(size: Windows.tablet, direction: direction);
        await tester.pumpMono(page(popover(), alignment: Alignment.center), around: around);
        await openByPress(tester);
        final button = tester.getRect(trigger());
        final below = tester.getRect(box());
        expect(below.top - button.bottom, 4);
        expect(isLtr ? below.left : below.right, isLtr ? button.left : button.right);
        await tester.pumpMono(page(popover(), alignment: Alignment.bottomCenter), around: around);
        await openByPress(tester);
        expect(tester.getRect(trigger()).top - tester.getRect(box()).bottom, 4);
      }
    });

    testWidgets('popover/position: the end edge and the center, and it stays in the window', (tester) async {
      for (final align in MonoPopoverAlign.values) {
        await tester.pumpMono(
          page(popover(align: align), alignment: Alignment.center),
          around: _tablet,
        );
        await openByPress(tester);
        final (at, button) = (tester.getRect(box()), tester.getRect(trigger()));
        switch (align) {
          case MonoPopoverAlign.start:
            expect(at.left, button.left);
          case MonoPopoverAlign.center:
            expect(at.center.dx, closeTo(button.center.dx, 0.5));
          case MonoPopoverAlign.end:
            expect(at.right, button.right);
        }
      }
      for (final alignment in [Alignment.topLeft, Alignment.topRight, Alignment.bottomRight]) {
        await tester.pumpMono(
          page(popover(align: MonoPopoverAlign.end), alignment: alignment),
          around: _tablet,
        );
        await openByPress(tester);
        expect(
          (Offset.zero & Windows.tablet).deflate(7.9).expandToInclude(tester.getRect(box())).size,
          (Offset.zero & Windows.tablet).deflate(7.9).size,
        );
      }
    });

    testWidgets('popover/position popover/phone: after a turn of the phone, it stays in the window', (tester) async {
      Widget share() => page(popover(container: MonoOverlayContainer.popover, size: MonoPopoverSize.lg), keeps: true);
      await tester.pumpMono(share(), around: const Around(size: Windows.landscape));
      await openByPress(tester);
      await tester.pumpMono(share());
      expect(tester.getRect(box()).left, greaterThanOrEqualTo(8));
      expect(tester.getRect(box()).right, lessThanOrEqualTo(Windows.phone.width - 8));
    });

    testWidgets('popover/trigger-hidden: it stays in the window, and then the focus goes to a place near the trigger', (
      tester,
    ) async {
      Widget build({required bool shows}) => FocusHome(
        label: 'Lists',
        child: page(
          keeps: true,
          MonoPopover(
            title: _title,
            contentBuilder: twoButtons,
            builder: (context, controller) =>
                shows ? MonoButton(onPressed: controller.toggle, child: const Text('Share')) : const SizedBox.shrink(),
          ),
        ),
      );
      await tester.pumpMono(build(shows: true), around: _tablet);
      await openByKey(tester);
      final place = tester.getRect(trigger());
      await tester.pumpMono(build(shows: false), around: _tablet);
      expect(surface(), findsOne);
      expect(tester.getRect(box()).topLeft, place.bottomLeft + const Offset(0, 4));
      expect(focused(), 'First');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(surface(), findsNothing);
      expect(focused(), 'Next');
      expect(tester.takeException(), isNull);
    });

    // The ways of a page to hide a part that stays in the tree.
    final ways = <String, Widget Function(Widget part, {required bool shows})>{
      'a Visibility': (part, {required shows}) => Visibility(visible: shows, maintainState: true, child: part),
      'an IndexedStack': (part, {required shows}) =>
          IndexedStack(index: shows ? 0 : 1, children: [part, const SizedBox()]),
      'an Offstage': (part, {required shows}) => Offstage(offstage: !shows, child: part),
      'a part that closes': (part, {required shows}) => Reveal(open: shows, keepsContent: true, child: part),
    };
    for (final MapEntry(key: name, value: hide) in ways.entries) {
      // The finders do not search in a hidden part, although its popover shows above the page.
      Finder shown(String text) => find.text(text, skipOffstage: false).hitTestable();
      Finder panel() => find
          .ancestor(
            of: find.text(_title, skipOffstage: false),
            matching: find.byType(DecoratedBox, skipOffstage: false),
          )
          .first;
      Widget build(Widget popover, {required bool shows}) => FocusHome(
        label: 'Lists',
        child: page(
          keeps: true,
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              hide(popover, shows: shows),
              MonoButton(onPressed: () {}, child: const Text('After')),
            ],
          ),
        ),
      );

      testWidgets('popover/trigger-hidden: $name that hides the trigger keeps the popover and its text', (
        tester,
      ) async {
        final opens = <bool>[];
        Widget share({required bool shows}) => build(
          popover(
            onOpenChanged: opens.add,
            content: (_, _) => const MonoTextField(label: 'Note'),
          ),
          shows: shows,
        );
        final moments = await tester.pumpMono(share(shows: true), around: _tablet);
        await openByKey(tester);
        await tester.enterText(find.byType(MonoTextField), 'typed');
        final place = tester.getRect(panel());
        await tester.pumpMono(share(shows: false), around: _tablet, moments: moments);
        expect(tester.getRect(panel()), place);
        expect(shown('typed'), findsOne);
        tester.testTextInput.enterText('typed on');
        await tester.pump();
        expect(shown('typed on'), findsOne, reason: 'The field keeps the focus');
        // The turn of the window.
        final turned = _tablet.copyWith(size: _tablet.size.flipped);
        await tester.pumpMono(share(shows: false), around: turned, moments: moments);
        final window = (Offset.zero & turned.size).deflate(8);
        expect(window.expandToInclude(tester.getRect(panel())), window);
        await tester.pumpMono(share(shows: true), around: _tablet, moments: moments);
        expect(tester.getRect(panel()), place);
        tester.testTextInput.enterText('typed more');
        await tester.pump();
        expect(shown('typed more'), findsOne);

        await tester.pumpMono(share(shows: false), around: turned, moments: moments);
        expect(moments, [moment(MonoMoment.open, 'popover')]);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        expect(shown('typed more'), findsNothing);
        expect(find.text(_title, skipOffstage: false), findsOne, reason: 'It has its exit');
        await tester.pumpAndSettle();
        expect(find.text(_title, skipOffstage: false), findsNothing);
        expect(moments, [moment(MonoMoment.open, 'popover'), moment(MonoMoment.close, 'popover')]);
        expect(opens, [true, false]);
        expect(focused(), 'After', reason: 'The next control of the page');
      });

      testWidgets('popover/trigger-hidden popover/tab: $name, and Tab goes to the next control of the page', (
        tester,
      ) async {
        final share = popover(content: (_, _) => const MonoTextField(label: 'Note'));
        // Tab also stops at a control below an `Offstage`.
        for (final back in [false, if (name != 'an Offstage') true]) {
          await tester.pumpMono(build(share, shows: true), around: _tablet);
          await openByKey(tester);
          await tester.pumpMono(build(share, shows: false), around: _tablet);
          await tester.tab(back: back);
          await tester.pumpAndSettle();
          expect(find.text(_title, skipOffstage: false), findsNothing);
          expect(focused(), back ? 'Before' : 'After');
        }
      });

      testWidgets('popover/trigger-hidden: $name, and after a press the part around the trigger gets the focus', (
        tester,
      ) async {
        final share = popover();
        await tester.pumpMono(build(share, shows: true), around: _tablet);
        await openByPress(tester);
        await tester.pumpMono(build(share, shows: false), around: _tablet);
        await tester.tap(shown('Done'));
        await tester.pumpAndSettle();
        expect(find.text(_title, skipOffstage: false), findsNothing);
        expect(FocusManager.instance.primaryFocus!.debugLabel, 'focus home');
      });

      testWidgets('popover/trigger-hidden popover/role: $name, and a screen reader finds the popover after the page', (
        tester,
      ) async {
        final share = popover();
        await tester.pumpMono(build(share, shows: true), around: _tablet);
        await openByPress(tester);
        final parts = [_title, _description, 'First', 'Done'];
        List<String> read() => tester.spoken().where((text) => parts.contains(text) || text == 'After').toList();
        expect(read(), [...parts, 'After']);
        for (final shows in [false, true, false]) {
          await tester.pumpMono(build(share, shows: shows), around: _tablet);
          expect(read(), shows ? [...parts, 'After'] : ['After', ...parts]);
          expect(tester.takeException(), isNull);
        }
        tester.semantics.tap(find.semantics.byLabel('Done'));
        await tester.pumpAndSettle();
        expect(read(), ['After']);
      });
    }

    testWidgets(
      'popover/trigger-hidden popover/role: a screen reader finds the popover when a row of a list hides its trigger',
      (tester) async {
        Widget build({required bool shows}) => ListView(
          children: [
            Padding(
              padding: const EdgeInsets.all(4),
              child: Visibility(visible: shows, maintainState: true, child: popover()),
            ),
            const Text('Below'),
          ],
        );
        await tester.pumpMono(build(shows: true), around: _tablet);
        await openByPress(tester);
        for (final shows in [false, true, false]) {
          await tester.pumpMono(build(shows: shows), around: _tablet);
          expect(tester.takeException(), isNull);
          expect(tester.spoken(), containsAllInOrder(shows ? [_title, 'Done', 'Below'] : ['Below', _title, 'Done']));
        }
      },
    );

    testWidgets(
      'popover/trigger-hidden popover/role: a screen reader finds the popover of a trigger in a part with no height',
      (tester) async {
        Widget build({required bool shows}) => page(
          keeps: true,
          ClipRect(
            child: Align(heightFactor: shows ? 1 : 0, child: popover()),
          ),
        );
        await tester.pumpMono(build(shows: true), around: _tablet);
        await openByPress(tester);
        for (final shows in [false, true, false]) {
          await tester.pumpMono(build(shows: shows), around: _tablet);
          expect(tester.takeException(), isNull);
          expect(tester.spoken().where((text) => text == 'Done'), hasLength(1), reason: 'The part shows: $shows');
        }
      },
    );

    testWidgets('popover/trigger-hidden popover/role: a screen reader finds the popover of a trigger far out of view', (
      tester,
    ) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpMono(
        ListView(
          controller: scroll,
          children: [
            Column(children: [popover(), const SizedBox(height: 4000), const Text('The end')]),
          ],
        ),
        around: _tablet,
      );
      await openByPress(tester);
      for (final offset in [2000.0, 0.0, 2000.0]) {
        scroll.jumpTo(offset);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tester.spoken().where((text) => text == 'Done'), hasLength(1), reason: 'The scroll is at $offset');
      }
    });

    testWidgets('popover/trigger-hidden: a tab that goes away keeps the popover with its text and its focus', (
      tester,
    ) async {
      Widget build(String value) => page(
        keeps: true,
        MonoTabs<String>(
          label: 'Views',
          value: value,
          tabs: [
            MonoTab(
              value: 'a',
              label: 'First',
              panel: popover(content: (_, _) => const MonoTextField(label: 'Note')),
            ),
            const MonoTab(value: 'b', label: 'Second', panel: Text('The second view')),
          ],
        ),
      );
      final note = find.text('typed on', skipOffstage: false).hitTestable();
      await tester.pumpMono(build('a'), around: _tablet);
      await openByPress(tester);
      await tester.enterText(find.byType(MonoTextField), 'typed');
      await tester.pumpMono(build('b'), around: _tablet);
      await tester.pumpAndSettle();
      tester.testTextInput.enterText('typed on');
      await tester.pump();
      expect(note, findsOne);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(note, findsNothing);
      expect(FocusManager.instance.primaryFocus, isNot(isA<FocusScopeNode>()), reason: 'A control has the focus');
    });

    testWidgets('popover/trigger-hidden: the content of a hidden trigger has its motion, and a new alert shows', (
      tester,
    ) async {
      final failed = ValueNotifier(false);
      addTearDown(failed.dispose);
      Widget build({required bool shows}) => page(
        keeps: true,
        Visibility(
          visible: shows,
          maintainState: true,
          child: popover(
            content: (_, _) => ValueListenableBuilder(
              valueListenable: failed,
              builder: (context, hasFailed, _) => Column(
                children: [
                  const MonoAccordion(
                    sections: [MonoAccordionSection(value: 1, title: 'Delivery', content: Text('Two days'))],
                  ),
                  if (hasFailed) const MonoAlert(tone: MonoTone.danger, title: 'Not saved', text: 'Try again.'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpMono(build(shows: true), around: _tablet);
      await openByPress(tester);
      await tester.pumpMono(build(shows: false), around: _tablet);
      await tester.tap(find.text('Delivery', skipOffstage: false));
      await tester.pumpAndSettle();
      expect(find.text('Two days', skipOffstage: false).hitTestable(), findsOne);
      tester.takeAnnouncements();
      failed.value = true;
      await tester.pumpAndSettle();
      final alert = find.text('Not saved', skipOffstage: false);
      final fades = tester.widgetList<FadeTransition>(
        find.ancestor(of: alert, matching: find.byType(FadeTransition, skipOffstage: false)),
      );
      expect(alert, findsOne);
      expect(fades.map((fade) => fade.opacity.value), everyElement(1));
      expect(tester.takeAnnouncements().map((one) => one.message), contains('Not saved, Try again.'));
    });

    testWidgets('popover/trigger-hidden: a select in the popover of a hidden trigger opens, and it stays open', (
      tester,
    ) async {
      Widget build({required bool shows, bool showsField = true}) => page(
        keeps: true,
        Visibility(
          visible: shows,
          maintainState: true,
          child: popover(
            content: (_, _) => Visibility(
              visible: showsField,
              maintainState: true,
              child: MonoSelect<int>(
                label: 'Country',
                options: [for (var i = 0; i < 3; i++) MonoSelectOption(value: i, label: 'Country $i')],
              ),
            ),
          ),
        ),
      );
      final list = find.text('Country 1', skipOffstage: false);
      final field = find.byType(MonoSelect<int>, skipOffstage: false);
      Future<void> press() async {
        await tester.tapAt(tester.getRect(field).bottomCenter - const Offset(0, 20));
        await tester.pumpAndSettle();
      }

      await tester.pumpMono(build(shows: true), around: _tablet);
      await openByPress(tester);
      await tester.pumpMono(build(shows: false), around: _tablet);
      await press();
      expect(list, findsOne);
      for (final shows in [true, false]) {
        await tester.pumpMono(build(shows: shows), around: _tablet);
        expect(list, findsOne, reason: 'The trigger shows: $shows');
      }
      // The content of the popover hides the field itself.
      await tester.pumpMono(build(shows: false, showsField: false), around: _tablet);
      expect(list, findsNothing);
      expect(find.text(_title, skipOffstage: false), findsOne);
    });

    testWidgets('popover/trigger-hidden: the app can open and close the popover of a hidden trigger', (tester) async {
      final controller = MonoOverlayController();
      addTearDown(controller.dispose);
      await tester.pumpMono(
        page(
          Visibility(
            visible: false,
            maintainState: true,
            child: MonoPopover(
              title: _title,
              controller: controller,
              contentBuilder: twoButtons,
              builder: (context, controller) => MonoButton(onPressed: controller.toggle, child: const Text('Share')),
            ),
          ),
        ),
        around: _tablet,
      );
      controller.open();
      await tester.pumpAndSettle();
      final title = find.text(_title, skipOffstage: false);
      expect(title.hitTestable(), findsOne);
      final fades = find.ancestor(of: title, matching: find.byType(FadeTransition, skipOffstage: false));
      for (final fade in tester.widgetList<FadeTransition>(fades)) {
        expect(fade.opacity.value, 1);
      }
      controller.close();
      await tester.pumpAndSettle();
      expect(title, findsNothing);
    });

    testWidgets('popover/trigger-hidden: it closes when the user leaves the page of the trigger', (tester) async {
      final leaves = <String, Widget Function({required bool isThere})>{
        'a different destination': ({required isThere}) => DestinationStack(
          index: isThere ? 0 : 1,
          names: const ['Lists', 'Settings'],
          builder: (context, index) => index == 0 ? page(keeps: true, popover()) : const Text('Settings'),
        ),
        'a hidden navigator': ({required isThere}) => IndexedStack(
          index: isThere ? 0 : 1,
          children: [
            Navigator(
              onGenerateRoute: (_) => PageRouteBuilder<void>(pageBuilder: (_, _, _) => page(keeps: true, popover())),
            ),
            const Text('Settings'),
          ],
        ),
      };
      for (final MapEntry(key: name, value: build) in leaves.entries) {
        await tester.pumpMono(const SizedBox(), around: _tablet);
        await tester.pumpMono(build(isThere: true), around: _tablet);
        await openByPress(tester);
        expect(surface(), findsOne, reason: name);
        await tester.pumpMono(build(isThere: false), around: _tablet);
        expect(find.text(_title, skipOffstage: false), findsNothing, reason: name);
      }
    });

    testWidgets('popover/trigger-hidden: it closes when a page with no transition covers its page', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpMono(
        Navigator(
          key: navigator,
          onGenerateRoute: (_) => PageRouteBuilder<void>(pageBuilder: (_, _, _) => page(keeps: true, popover())),
        ),
        around: _tablet,
      );
      await openByPress(tester);
      unawaited(
        navigator.currentState!.push(
          PageRouteBuilder<void>(transitionDuration: Duration.zero, pageBuilder: (_, _, _) => const Text('Settings')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOne);
      expect(find.text(_title, skipOffstage: false), findsNothing);
    });

    // The finders do not search in a row that the list keeps out of view, although its popover shows above the page. Thus the
    // test asks which text a press at this place gets.
    Finder shown(String text) => find.text(text, skipOffstage: false).hitTestable();

    // A lazy list with a popover in each row.
    Widget rows({
      ScrollController? scroll,
      ValueChanged<bool>? onOpenChanged,
      bool hasFocus = true,
      required Widget Function(BuildContext context, VoidCallback close) content,
    }) => ListView.builder(
      controller: scroll,
      itemCount: 200,
      itemBuilder: (context, i) => SizedBox(
        height: 60,
        child: Align(
          alignment: Alignment.centerLeft,
          child: MonoPopover(
            title: 'Task $i',
            onOpenChanged: onOpenChanged,
            contentBuilder: content,
            builder: (context, controller) => hasFocus
                ? MonoButton(onPressed: controller.toggle, child: Text('Row $i'))
                : GestureDetector(onTap: controller.toggle, child: Text('Row $i')),
          ),
        ),
      ),
    );

    for (final hasField in [true, false]) {
      testWidgets(
        'popover/trigger-hidden: a row that scrolls away keeps its popover${hasField ? ' and its text' : ''}',
        (tester) async {
          final scroll = ScrollController();
          addTearDown(scroll.dispose);
          final opens = <bool>[];
          const around = Around(size: Windows.desktop, density: MonoDensity.pointer);
          final moments = await tester.pumpMono(
            rows(
              scroll: scroll,
              onOpenChanged: opens.add,
              content: hasField ? (_, _) => const MonoTextField(label: 'Note') : twoButtons,
            ),
            around: around,
          );
          await tester.click(find.text('Row 3'));
          await tester.pumpAndSettle();
          if (hasField) await tester.enterText(find.byType(MonoTextField), 'typed');
          final window = (Offset.zero & around.size).deflate(8);
          for (final offset in [120.0, 3000.0, 6000.0]) {
            scroll.jumpTo(offset);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(shown('Task 3'), findsOne);
            final box = find.ancestor(of: shown('Task 3'), matching: find.byType(DecoratedBox, skipOffstage: false));
            expect(window.expandToInclude(tester.getRect(box.first)), window);
            expect(tester.spoken().where((text) => text == 'Task 3'), hasLength(1), reason: 'A screen reader finds it');
          }
          if (hasField) {
            expect(shown('typed'), findsOne);
            tester.testTextInput.enterText('typed here');
            await tester.pump();
            expect(shown('typed here'), findsOne, reason: 'The field keeps the focus');
          }
          expect(moments, [moment(MonoMoment.open, 'popover')]);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 60));
          expect(find.text('Task 3', skipOffstage: false), findsOne, reason: 'It has its exit');
          await tester.pumpAndSettle();
          expect(find.text('Task 3', skipOffstage: false), findsNothing);
          expect(opens, [true, false]);
          expect(moments, [moment(MonoMoment.open, 'popover'), moment(MonoMoment.close, 'popover')]);
          expect(focused(), 'Row 3');
          // The list then removes the row again.
          await tester.click(find.text('Row 102'));
          await tester.pumpAndSettle();
          expect(find.text('Row 3', skipOffstage: false), findsNothing);
        },
      );
    }

    for (final hasFocus in [true, false]) {
      testWidgets(
        'popover/trigger-hidden popover/phone: the keyboard makes the list lower, and the sheet of a row stays'
        '${hasFocus ? '' : ', also with a trigger that cannot have the focus'}',
        (tester) async {
          final page = Builder(
            builder: (context) => Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
              child: rows(
                hasFocus: hasFocus,
                content: (_, _) => const MonoTextField(label: 'Note'),
              ),
            ),
          );
          await tester.pumpMono(page);
          await tester.tap(find.text('Row 13'));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(MonoTextField), 'typed');
          await tester.pumpMono(page, around: const Around(keyboard: 336));
          expect(sheet(), findsOne);
          expect(find.text('typed'), findsOne);
        },
      );
    }

    testWidgets('popover/layer: the popover of a trigger in a sheet is above the sheet', (tester) async {
      await tester.pumpMono(
        Builder(
          builder: (context) => MonoButton(
            onPressed: () => showContentSheet<void>(
              context: context,
              source: 'bottom-sheet',
              label: 'Sheet',
              builder: (context) => SheetParts(content: popover()),
            ),
            child: const Text('Open'),
          ),
        ),
        around: _tablet,
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await openByPress(tester);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(surface(), findsNothing);
      expect(trigger(), findsOne, reason: 'The sheet stays open');
    });
  });

  group('the look:', () {
    testWidgets('popover/look popover/width popover/density: the fill, the space, and the text sizes', (tester) async {
      for (final (density, brightness, body, caption, radius) in [
        (MonoDensity.pointer, Brightness.dark, 14.0, 12.0, 12.0),
        (MonoDensity.touch, Brightness.light, 16.0, 13.0, 14.0),
      ]) {
        final around = Around(size: Windows.tablet, density: density, brightness: brightness);
        await tester.pumpMono(page(popover()), around: around);
        await openByPress(tester);
        final mono = tester.monoAt(find.text('First'));
        final at = tester.getRect(box());
        final decoration = tester.widget<DecoratedBox>(box()).decoration as BoxDecoration;
        expect(decoration.color, mono.color.raised);
        expect(decoration.boxShadow, mono.shadow.overlay);
        expect(decoration.borderRadius, BorderRadius.circular(radius));
        expect(at.width, 300);
        final title = tester.getRect(find.text(_title));
        final line = tester.getRect(find.text(_description));
        expect(title.topLeft - at.topLeft, const Offset(16, 16));
        expect(line.top - title.bottom, closeTo(4, 0.01));
        expect(tester.getRect(find.widgetWithText(MonoButton, 'First')).top - line.bottom, closeTo(12, 0.01));
        expect(at.bottom - tester.getRect(find.widgetWithText(MonoButton, 'Done')).bottom, 16);
        final (big, small) = (text(tester, _title).text.style!, text(tester, _description).text.style!);
        expect((big.fontSize, big.color, big.fontWeight), (body, mono.color.fgStrong, mono.fontWeight.strong));
        expect((small.fontSize, small.color), (caption, mono.color.fgMuted));
        expect(find.byType(ModalBarrier).evaluate().length, lessThanOrEqualTo(1), reason: 'It has no scrim');
        await tester.pumpMono(page(popover(size: MonoPopoverSize.lg)), around: around);
        await openByPress(tester);
        expect(tester.getSize(box()).width, 400);
      }
    });

    testWidgets('popover/width: a long text wraps, and a high content scrolls', (tester) async {
      const long = 'https://example.com/lists/a-very-long-address-with-no-space-in-it-that-is-wider-than-the-popover';
      await tester.pumpMono(
        page(
          popover(
            title: long,
            description: long,
            container: MonoOverlayContainer.popover,
            content: (_, _) => const SizedBox(height: 2000, child: Text('High')),
          ),
        ),
        around: const Around(size: Size(300, 600)),
      );
      await openByPress(tester);
      final high = find.ancestor(of: find.text('High'), matching: find.byType(SingleChildScrollView)).first;
      final at = tester.getRect(high);
      expect(at.width, 300 - 16);
      expect(at.bottom, lessThanOrEqualTo(592));
      expect(tester.getSize(find.text(long).first).height, greaterThan(40));
      final before = tester.getRect(find.text('High')).top;
      await tester.drag(high, const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('High')).top, lessThan(before - 100));
    });

    testWidgets('a content with flush goes to the edges', (tester) async {
      for (final container in MonoOverlayContainer.values) {
        await tester.pumpMono(
          page(
            popover(
              flush: true,
              titleHidden: true,
              container: container,
              content: (_, _) => const SizedBox(height: 60, width: double.infinity, child: Text('Row')),
            ),
          ),
          around: const Around(size: Windows.phone),
        );
        await openByPress(tester);
        final row = tester.getRect(find.ancestor(of: find.text('Row'), matching: find.byType(SizedBox)).first);
        expect(row.width, container == MonoOverlayContainer.sheet ? Windows.phone.width : 300);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('popover/look: with flush, the title and the description keep their space to the edges', (
      tester,
    ) async {
      for (final container in MonoOverlayContainer.values) {
        for (final direction in TextDirection.values) {
          await tester.pumpMono(
            Directionality(
              textDirection: direction,
              child: page(
                popover(
                  flush: true,
                  container: container,
                  content: (_, _) => const SizedBox(height: 60, width: double.infinity, child: Text('Row')),
                ),
              ),
            ),
            around: _tablet,
          );
          await openByPress(tester);
          final row = tester.getRect(find.ancestor(of: find.text('Row'), matching: find.byType(SizedBox)).first);
          final title = tester.getRect(find.text(_title));
          final help = tester.getRect(find.text(_description));
          for (final text in [title, help]) {
            expect(
              direction == TextDirection.ltr ? text.left - row.left : row.right - text.right,
              16,
              reason: '$container',
            );
          }
          expect(row.top - help.bottom, 12, reason: '$container');
          if (container == MonoOverlayContainer.popover) {
            final around = tester.getRect(box());
            expect(title.top - around.top, 16);
            expect((row.left, row.right, row.bottom), (around.left, around.right, around.bottom));
          }
        }
      }
    });

    testWidgets('popover/axes: the popover has the theme of its trigger and follows a change in it', (tester) async {
      var density = MonoDensity.pointer;
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) => MonoTheme(
            density: density,
            child: page(
              keeps: true,
              popover(
                content: (context, close) => MonoButton(
                  onPressed: () => setState(() => density = MonoDensity.touch),
                  child: const Text('Change'),
                ),
              ),
            ),
          ),
        ),
        around: _tablet,
      );
      await openByPress(tester);
      expect(text(tester, _title).text.style!.fontSize, 14);
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      expect(text(tester, _title).text.style!.fontSize, 16);
    });
  });
  changeTests('popover', content: () => find.text('First'), page: (_) => popover(), open: openByPress, around: _tablet);

  group('popover/phone:', () {
    testWidgets('below 768 px, the task opens in a bottom sheet with the same title and content', (tester) async {
      for (final (size, isSheet) in [
        (Windows.phone, true),
        (const Size(767, 900), true),
        (const Size(768, 900), false),
      ]) {
        await tester.pumpMono(page(popover()), around: Around(size: size));
        await openByPress(tester);
        expect(sheet(), isSheet ? findsOne : findsNothing, reason: '$size');
        for (final part in [_title, _description, 'First', 'Done']) {
          expect(find.text(part), findsOne);
        }
        if (isSheet) {
          expect(tester.getRect(find.widgetWithText(MonoButton, 'Done')).bottom, size.height - 16);
          await tester.tap(find.byType(MonoIconButton));
          await tester.pumpAndSettle();
          expect(sheet(), findsNothing);
          expect(focused(), 'Share');
        }
      }
    });

    testWidgets('a change of the width keeps the container, the focus, and the state of the content', (tester) async {
      await tester.pumpMono(page(popover(), keeps: true), around: _tablet);
      await openByKey(tester);
      final state = tester.element(find.widgetWithText(MonoButton, 'First'));
      await tester.pumpMono(page(popover(), keeps: true));
      expect(sheet(), findsNothing);
      expect(tester.element(find.widgetWithText(MonoButton, 'First')), same(state));
      expect(focused(), 'First');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await openByKey(tester);
      expect(sheet(), findsOne);
      await tester.pumpMono(page(popover(), keeps: true), around: _tablet);
      expect(sheet(), findsOne);
    });
  });
  for (final container in MonoOverlayContainer.values) {
    backTests(
      'popover ${container.name}',
      page: (_) => popover(container: container),
      open: openByPress,
      surface: () => find.text('First'),
      around: _tablet,
    );
    endTests(
      'popover ${container.name}',
      build: (_) => page(popover(container: container)),
      act: (tester) async {
        await tester.tap(trigger());
        await tester.pump();
      },
      around: _tablet,
    );
  }

  testWidgets('popover/motion: it grows from the corner of the trigger in 150 ms, and fades out in 100 ms', (
    tester,
  ) async {
    await tester.pumpMono(page(popover(), alignment: Alignment.center), around: _tablet);
    await tester.tap(trigger());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
    final early = tester.getRect(box());
    await tester.pump(const Duration(milliseconds: 150));
    final full = tester.getRect(box());
    expect(early.width, inExclusiveRange(full.width * 0.97, full.width));
    expect(early.left, closeTo(full.left, 0.5));
    expect(full.top - early.top, inExclusiveRange(2, 4));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(surface(), findsOne);
    expect(tester.getRect(box()), full, reason: 'It only fades out');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();
    expect(surface(), findsNothing);
  });

  testWidgets('popover/motion-reduced: with reduced motion, it only fades', (tester) async {
    await tester.pumpMono(page(popover()), around: const Around(size: Windows.tablet, reducedMotion: true));
    await tester.tap(trigger());
    await tester.pump();
    await expectNoMovement(tester, box(), change: () async {});
  });

  testWidgets('popover/moment popover/no-direct-feedback: open and close, and no press of the trigger', (tester) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    for (final container in MonoOverlayContainer.values) {
      final moments = await tester.pumpMono(page(popover(container: container)), around: _tablet);
      calls.clear();
      await openByPress(tester);
      expect(moments, [moment(MonoMoment.open, 'popover')]);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(moments, [moment(MonoMoment.open, 'popover'), moment(MonoMoment.close, 'popover')]);
      expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
    }
  });

  for (final container in MonoOverlayContainer.values) {
    testWidgets('popover/moment: the app removes an open popover, and gets its close (${container.name})', (
      tester,
    ) async {
      final opens = <bool>[];
      Widget build({required bool shows}) =>
          shows ? popover(container: container, onOpenChanged: opens.add) : const SizedBox();
      final moments = await tester.pumpMono(build(shows: true), around: _tablet);
      await openByPress(tester);
      await tester.pumpMono(build(shows: false), around: _tablet, moments: moments);
      expect(moments, [moment(MonoMoment.open, 'popover'), moment(MonoMoment.close, 'popover')]);
      expect(opens, [true, false]);
    });

    testWidgets('a page gets the close when a row goes away with its open popover (${container.name})', (tester) async {
      final opens = <String>[];
      Widget page({required int count}) => ListView.builder(
        itemCount: count,
        itemBuilder: (context, i) => _Row(
          child: popover(container: container, onOpenChanged: (open) => opens.add('$i $open')),
        ),
      );
      await tester.pumpMono(page(count: 2), around: _tablet);
      await tester.tap(trigger().last);
      await tester.pumpAndSettle();
      expect(opens, ['1 true']);
      await tester.pumpMono(page(count: 1), around: _tablet);
      expect(opens, ['1 true', '1 false']);
    });

    testWidgets(
      'an open popover that goes away with the state that gets its close gives no error (${container.name})',
      (tester) async {
        final opens = <bool>[];
        await tester.pumpMono(
          _Row(
            onOpenChanged: opens.add,
            builder: (changed) => popover(container: container, onOpenChanged: changed),
          ),
          around: _tablet,
        );
        await openByPress(tester);
        expect(find.text('open'), findsOne);
        await tester.pumpMono(const SizedBox(), around: _tablet);
        expect(opens, [true, false]);
      },
    );

    testWidgets('an error of the app in onOpenChanged is not hidden (${container.name})', (tester) async {
      Widget build({required bool shows}) => shows
          ? popover(container: container, onOpenChanged: (open) => open ? null : throw StateError('of the app'))
          : const SizedBox();
      await tester.pumpMono(build(shows: true), around: _tablet);
      await openByPress(tester);
      await tester.pumpMono(build(shows: false), around: _tablet);
      expect(tester.takeException(), isStateError);
    });
  }

  // n/a popover/forced-colors: Flutter has no forced colors.
  // n/a popover/tv: the package has no TV app.
  // n/a popover/car: the package has no app for a car.
  // n/a popover/xr: the package has no app for a headset.

  final samples = <String, WidgetBuilder>{
    'open': (_) => MonoPopover(
      title: _title,
      description: _description,
      controller: MonoOverlayController(isOpen: true),
      contentBuilder: twoButtons,
      builder: (context, controller) => MonoButton(onPressed: controller.toggle, child: const Text('Share')),
    ),
  };
  sizeTests('popover', samples);
  targetTests('popover', samples);
  contrastTests('popover', samples);
}

Future<void> _ask(BuildContext context) => showMonoDialog(
  context: context,
  title: 'Is it correct?',
  description: 'You can change it later.',
  confirmLabel: 'Yes',
  cancelLabel: 'No',
);

/// A row of an app. With a [builder], it shows if its popover is open.
class _Row extends StatefulWidget {
  const _Row({this.child, this.builder, this.onOpenChanged});

  final Widget? child;
  final Widget Function(ValueChanged<bool> changed)? builder;
  final ValueChanged<bool>? onOpenChanged;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  bool _open = false;

  void _changed(bool open) {
    widget.onOpenChanged?.call(open);
    setState(() => _open = open);
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [Text(_open ? 'open' : 'closed'), ?widget.child, ?widget.builder?.call(_changed)],
  );
}

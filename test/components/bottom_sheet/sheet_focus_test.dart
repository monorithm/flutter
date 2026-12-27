import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_route.dart';

import '../../common/common_tests.dart';
import 'sheet_tester.dart';

/// Opens a sheet with the button "Yes" that closes it.
Future<bool?> ask(BuildContext context, {String title = 'Delete the file', String confirm = 'Yes'}) =>
    showMonoSheet<bool>(
      context: context,
      title: title,
      builder: (context) => MonoButton(onPressed: () => Navigator.pop(context, true), child: Text(confirm)),
    );

/// The same with one snap point, as for a dialog or a menu.
Future<bool?> askSmall(BuildContext context, {String title = 'Delete the file', String confirm = 'Yes'}) =>
    showContentSheet<bool>(
      context: context,
      source: 'dialog',
      label: title,
      builder: (context) => SheetParts(
        content: MonoButton(onPressed: () => Navigator.pop(context, true), child: Text(confirm)),
      ),
    );

typedef Ask = Future<bool?> Function(BuildContext context, {String title, String confirm});

void main() {
  for (final (kind, Ask ask) in [('bottom sheet', ask), ('one snap point', askSmall)]) {
    for (final byKey in [false, true]) {
      final way = '$kind, ${byKey ? 'key' : 'finger'}';

      Future<void> press(WidgetTester tester, String name) => tester.pressButton(name, byKey: byKey);

      group(way, () {
        for (final (time, act) in [
          (
            'after the result',
            (BuildContext context) async {
              if (await ask(context) != true || !context.mounted) return;
              await ask(context, title: 'Also the copies', confirm: 'All');
            },
          ),
          (
            'in the same call',
            (BuildContext page) => showMonoSheet<void>(
              context: page,
              title: 'File',
              builder: (context) => button('Yes', (_) {
                Navigator.pop(context);
                unawaited(ask(page, title: 'Also the copies', confirm: 'All'));
              }),
            ),
          ),
        ]) {
          testWidgets('bottom-sheet/focus-open: a second sheet directly after the first one, $time', (tester) async {
            await tester.pumpMono(Column(children: [button('Before'), button('Open', act), button('After')]));
            await press(tester, 'Open');
            await tester.pumpAndSettle();
            await press(tester, 'Yes');
            await tester.pumpAndSettle();
            expect(find.text('All'), findsOneWidget);
            expect(focus(), isNot('Open'), reason: 'The focus is in the second sheet');
            await press(tester, 'All');
            await tester.pumpAndSettle();
            expect(find.text('All'), findsNothing);
            expect(focus(), 'Open');
          });
        }

        testWidgets('bottom-sheet/focus-open: the focus stays where the app moved it after the close', (tester) async {
          final node = FocusNode();
          addTearDown(node.dispose);
          for (final hadFocus in [false, true]) {
            await tester.pumpMono(
              Column(
                children: [
                  button('Open', (context) async {
                    await ask(context);
                    node.requestFocus();
                  }),
                  SampleField(focusNode: node),
                ],
              ),
            );
            if (hadFocus) node.requestFocus();
            await tester.pump();
            await press(tester, 'Open');
            await tester.pumpAndSettle();
            await press(tester, 'Yes');
            await tester.pumpAndSettle();
            expect(focus(), 'field', reason: 'The field had the focus at the open: $hadFocus');
            await tester.pumpWidget(const SizedBox());
          }
        });

        testWidgets(
          'bottom-sheet/focus-open: the focus goes back to the button, and not to the field that had it before',
          (tester) async {
            final node = FocusNode();
            addTearDown(node.dispose);
            await tester.pumpMono(
              Column(
                children: [
                  button('Open', ask),
                  SampleField(focusNode: node),
                ],
              ),
            );
            node.requestFocus();
            await tester.pump();
            await press(tester, 'Open');
            await tester.pumpAndSettle();
            tester.testTextInput.log.clear();
            await press(tester, 'Yes');
            await tester.pumpAndSettle();
            expect(focus(), 'Open');
            final calls = tester.testTextInput.log.map((call) => call.method);
            expect(calls, isNot(contains('TextInput.show')), reason: 'The keyboard does not come up');
          },
        );

        for (final wait in [0, 60, 400]) {
          testWidgets('bottom-sheet/lost-origin: the row of the button goes away $wait ms after the close', (
            tester,
          ) async {
            final rows = ValueNotifier(['One', 'Two', 'Three']);
            final field = FocusNode();
            addTearDown(rows.dispose);
            addTearDown(field.dispose);
            await tester.pumpMono(
              FocusHome(
                child: ValueListenableBuilder(
                  valueListenable: rows,
                  builder: (_, names, _) => Column(
                    children: [
                      SampleField(focusNode: field),
                      for (final row in names)
                        button(row, (context) async {
                          if (await ask(context) != true) return;
                          if (wait > 0) await Future<void>.delayed(Duration(milliseconds: wait));
                          rows.value = [...rows.value]..remove(row);
                        }, ValueKey(row)),
                    ],
                  ),
                ),
              ),
            );
            Future<void> delete(String row) async {
              await press(tester, row);
              await tester.pumpAndSettle();
              await press(tester, 'Yes');
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 500));
              await tester.pumpAndSettle();
              expect(find.text(row), findsNothing);
            }

            field.requestFocus();
            await tester.pump();
            // After a press, the user did not select a different row. The next Space must not press it.
            await delete('Two');
            expect(focus(), byKey ? 'Three' : 'focus home');
            await delete('Three');
            expect(focus(), byKey ? 'One' : 'focus home', reason: 'There is no next row');
          });
        }

        testWidgets('bottom-sheet/lost-origin: the focus does not go to a control that does not show', (tester) async {
          final isThere = ValueNotifier(true);
          addTearDown(isThere.dispose);
          await tester.pumpMono(
            ValueListenableBuilder(
              valueListenable: isThere,
              builder: (_, value, _) => Column(
                children: [
                  button('Before'),
                  if (value)
                    button('Open', (context) async {
                      if (await ask(context) ?? false) isThere.value = false;
                    }),
                  Offstage(child: button('Hidden')),
                  Visibility(visible: false, maintainState: true, child: button('Not visible')),
                  IndexedStack(children: [const SizedBox(), button('Other tab')]),
                ],
              ),
            ),
          );
          await press(tester, 'Open');
          await tester.pumpAndSettle();
          await press(tester, 'Yes');
          await tester.pumpAndSettle();
          expect(focus(), byKey ? 'Before' : 'focus home');
        });

        testWidgets(
          'bottom-sheet/focus-open: a sheet of the page above an open sheet gives the focus back to this sheet',
          (tester) async {
            late BuildContext page;
            await tester.pumpMono(
              Builder(
                builder: (context) {
                  page = context;
                  return Column(children: [button('Before'), button('Open', ask)]);
                },
              ),
            );
            await press(tester, 'Open');
            await tester.pumpAndSettle();
            focusIn(tester, find.widgetWithText(MonoButton, 'Yes'));
            await tester.pump();
            // For example, the session of the user ends.
            unawaited(ask(page, title: 'Sign in again', confirm: 'Sign in'));
            await tester.pumpAndSettle();
            await press(tester, 'Sign in');
            await tester.pumpAndSettle();
            expect(focus(), 'Yes');
            await press(tester, 'Yes');
            await tester.pumpAndSettle();
            expect(focus(), 'Open');
          },
        );

        testWidgets('bottom-sheet/focus-open: the page that opens after the close keeps the focus', (tester) async {
          final node = FocusNode();
          addTearDown(node.dispose);
          await tester.pumpMono(
            Navigator(
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (_, _, _) => Center(
                  child: button('Open', (context) async {
                    await ask(context);
                    if (!context.mounted) return;
                    await Navigator.of(context).push(
                      PageRouteBuilder<void>(
                        pageBuilder: (_, _, _) => Focus(autofocus: true, focusNode: node, child: const SizedBox()),
                      ),
                    );
                  }),
                ),
              ),
            ),
          );
          await press(tester, 'Open');
          await tester.pumpAndSettle();
          await press(tester, 'Yes');
          await tester.pumpAndSettle();
          expect(node.hasPrimaryFocus, isTrue);
          Navigator.pop(node.context!);
          await tester.pumpAndSettle();
          expect(focus(), 'Open');
        });
      });
    }
  }

  testWidgets('bottom-sheet/focus-open: a button that shows only with the focus gets it back', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpMono(
      Column(
        children: [
          ListenableBuilder(
            listenable: node,
            builder: (context, child) => Opacity(opacity: node.hasFocus ? 1 : 0, child: child),
            child: Builder(
              builder: (context) =>
                  MonoButton(focusNode: node, onPressed: () => ask(context), child: const Text('Open')),
            ),
          ),
          button('After'),
        ],
      ),
    );
    await tester.tab();
    expect(focus(), 'Open');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.systemBack();
    await tester.pumpAndSettle();
    expect(focus(), 'Open');
  });

  testWidgets('bottom-sheet/desktop: next to a side sheet, a surface of the page gives the focus back to the page', (
    tester,
  ) async {
    await tester.pumpMono(Column(children: [button('Side', ask), button('Open', askSmall)]), around: pointer);
    await tester.click(find.text('Side'));
    await tester.pumpAndSettle();
    expect(focus(), 'sheet title');
    await tester.click(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.click(find.text('Yes').last);
    await tester.pumpAndSettle();
    expect(find.text('Yes'), findsOneWidget, reason: 'The side sheet stays');
    expect(focus(), 'Open');
  });

  for (final (name, around) in [('a phone', const Around()), ('a computer', pointer)]) {
    testWidgets(
      'bottom-sheet/focus-open: a sheet that a new value of a select opens gives the focus to its field ($name)',
      (tester) async {
        final field = find.byType(MonoSelect<String>);
        await tester.pumpMono(
          Builder(
            builder: (context) => Column(
              children: [
                button('Before'),
                MonoSelect<String>(
                  label: 'Category',
                  options: const [
                    MonoSelectOption(value: 'a', label: 'Alpha'),
                    MonoSelectOption(value: 'b', label: 'Beta'),
                  ],
                  onChanged: (_) => ask(context),
                ),
                button('After'),
              ],
            ),
          ),
          around: around,
        );
        await tester.tab(times: 2);
        final focused = FocusManager.instance.primaryFocus;
        expect(find.descendant(of: field, matching: find.byWidget(focused!.context!.widget)), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.text('Yes'), findsOneWidget);
        expect(FocusManager.instance.primaryFocus, isNot(focused), reason: 'The focus is in the sheet');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Yes'), findsNothing);
        expect(FocusManager.instance.primaryFocus, focused);
      },
    );
  }

  for (final (place, around) in [('page', const Around()), ('sheet', const Around()), ('side sheet', pointer)]) {
    testWidgets('bottom-sheet/lost-origin: after a press in a $place that has no home, no other row gets the focus', (
      tester,
    ) async {
      final rows = ValueNotifier(['One', 'Two', 'Three']);
      addTearDown(rows.dispose);
      final list = ValueListenableBuilder(
        valueListenable: rows,
        builder: (_, names, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SampleField(),
            for (final row in names)
              button(row, (context) async {
                if (await ask(context) ?? false) rows.value = [...rows.value]..remove(row);
              }, ValueKey(row)),
          ],
        ),
      );
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpMono(const SizedBox(), around: around, navigatorKey: navigator);
      unawaited(
        place == 'page'
            // The route of a different package.
            ? navigator.currentState!.push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => Center(child: list)))
            : showMonoSheet<void>(context: navigator.currentContext!, title: 'Files', builder: (_) => list),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(EditableText));
      await tester.pumpAndSettle();
      expect(focus(), 'field');
      for (final name in ['Two', 'Yes']) {
        await tester.pressButton(name, byKey: false);
        await tester.pumpAndSettle();
      }
      expect(find.text('Two'), findsNothing);
      // Also not the text field that had the focus before: a phone then opens its keyboard.
      expect(FocusManager.instance.primaryFocus, isA<FocusScopeNode>());
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(find.text('Yes'), findsNothing);
      // Tab starts at the first control.
      final names = <String>[];
      for (var i = 0; i < 4; i++) {
        await tester.tab();
        names.add(focus());
      }
      expect(names, containsAllInOrder(['field', 'One']));
    });
  }

  testWidgets('bottom-sheet/lost-origin: with a screen reader, the focus goes to the next row', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      accessibleNavigation: true,
    );
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final rows = ValueNotifier(['One', 'Two', 'Three']);
    addTearDown(rows.dispose);
    await tester.pumpMono(
      ValueListenableBuilder(
        valueListenable: rows,
        builder: (_, names, _) => Column(
          children: [
            for (final row in names)
              button(row, (context) async {
                if (await ask(context) ?? false) rows.value = [...rows.value]..remove(row);
              }, ValueKey(row)),
          ],
        ),
      ),
    );
    for (final (row, next) in [('Two', 'Three'), ('Three', 'One')]) {
      for (final name in [row, 'Yes']) {
        tester.semantics.tap(find.semantics.byLabel(name));
        await tester.pumpAndSettle();
      }
      expect(find.text(row), findsNothing);
      expect(focus(), next);
    }
  });

  group('the keys next to a side sheet', () {
    /// Presses Tab until the focus comes to a control again. The result is the names of the controls.
    Future<List<String>> around(WidgetTester tester, {bool back = false}) async {
      final names = <FocusNode, String>{};
      for (var i = 0; i < 30; i++) {
        await tester.tab(back: back);
        final node = FocusManager.instance.primaryFocus!;
        if (names.containsKey(node)) break;
        names[node] = focus();
      }
      return [...names.values];
    }

    testWidgets(
      'bottom-sheet/desktop: in an app shell, Tab goes to the navigation, the content, the sheet, and a toast',
      (tester) async {
        final page = GlobalKey();
        await tester.pumpMono(
          MonoAppShell(
            label: 'Shop',
            currentIndex: 0,
            onSelected: (_) {},
            groups: const [
              MonoDestinationGroup(
                label: 'Sell',
                destinations: [MonoDestination(label: 'Overview', icon: MonoIcon(MonoIcons.chart))],
              ),
            ],
            builder: (context, index) =>
                Column(key: page, children: [button('Top'), button('Open', ask), button('Bottom')]),
          ),
          around: pointer,
          alignment: null,
        );
        const content = ['Top', 'Open', 'Bottom'];
        final shell = await around(tester);
        expect(shell, containsAllInOrder(content));
        expect(shell.length, greaterThan(3));
        await tester.click(find.text('Open'));
        await tester.pumpAndSettle();
        expect(focus(), 'sheet title');
        // From the last control of the page, Tab comes into the sheet.
        focusIn(tester, find.widgetWithText(MonoButton, 'Bottom'));
        await tester.pump();
        final full = await around(tester);
        expect(full.take(2), ['icon-button', 'Yes']);
        expect(full.skip(2), shell, reason: 'No control is left out');
        expect((await around(tester, back: true)).reversed, full);

        MonoToasts.of(page.currentContext!).show(
          tone: MonoToastTone.success,
          title: 'Saved',
          action: MonoToastAction(label: 'Undo', onPressed: () {}),
        );
        await tester.pumpAndSettle();
        focusIn(tester, find.widgetWithText(MonoButton, 'Bottom'));
        await tester.pump();
        final withToast = await around(tester);
        expect(withToast, containsAllInOrder(full));
        expect(withToast.length, greaterThan(full.length));
      },
    );

    testWidgets('bottom-sheet/desktop: a control of the page that uses Tab keeps it', (tester) async {
      final editor = FocusNode(debugLabel: 'editor');
      addTearDown(editor.dispose);
      var tabs = 0;
      await tester.pumpMono(
        Column(
          children: [
            button('Open', ask),
            Focus(
              focusNode: editor,
              onKeyEvent: (_, event) {
                if (event.logicalKey != LogicalKeyboardKey.tab || tabs == 2) return KeyEventResult.ignored;
                if (event is KeyDownEvent) tabs++;
                return KeyEventResult.handled;
              },
              child: const SizedBox(width: 100, height: 40),
            ),
          ],
        ),
        around: pointer,
      );
      await tester.click(find.text('Open'));
      await tester.pumpAndSettle();
      editor.requestFocus();
      await tester.pump();
      await tester.tab(times: 2);
      expect((tabs, focus()), (2, 'editor'));
      await tester.tab();
      expect(focus(), 'icon-button');
      await tester.systemBack();
      await tester.pumpAndSettle();
      expect(await around(tester), unorderedEquals(['editor', 'Open']), reason: 'The page has its own loop again');
    });

    testWidgets('bottom-sheet/desktop: a page with no control, and a side sheet from a side sheet', (tester) async {
      late BuildContext page;
      final isThere = ValueNotifier(true);
      addTearDown(isThere.dispose);
      await tester.pumpMono(
        ValueListenableBuilder(
          valueListenable: isThere,
          builder: (context, value, _) {
            page = context;
            return value ? button('Page') : const SizedBox();
          },
        ),
        around: pointer,
      );
      unawaited(ask(page));
      await tester.pumpAndSettle();
      unawaited(ask(tester.element(find.text('Yes')), title: 'Also the copies', confirm: 'All'));
      await tester.pumpAndSettle();
      expect(await around(tester), ['icon-button', 'All', 'Page']);
      isThere.value = false;
      await tester.pumpAndSettle();
      expect(await around(tester), unorderedEquals(['icon-button', 'All']));
    });
  });
}

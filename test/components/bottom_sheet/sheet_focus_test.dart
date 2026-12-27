import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/bottom_sheet.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_route.dart';
import 'package:monorithm_ui/src/components/button/button.dart';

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

/// A button. [act] gets a context that has only this button.
Widget button(String name, [FutureOr<void> Function(BuildContext context)? act, Key? key]) => Builder(
  key: key,
  builder: (context) => MonoButton(onPressed: () => act?.call(context), child: Text(name)),
);

/// The text of the button that has the focus, or "field", or the name of a different node.
String focus() {
  final node = FocusManager.instance.primaryFocus;
  final place = node?.context;
  if (place == null || !place.mounted || node is FocusScopeNode) return 'lost: $node';
  String? name;
  place.visitAncestorElements((element) {
    if (element.widget case MonoButton(child: Text(:final data?))) name = data;
    if (element.widget is EditableText) name = 'field';
    return name == null;
  });
  return name ?? node!.debugLabel ?? '$node';
}

void main() {
  for (final (kind, Ask ask) in [('bottom sheet', ask), ('one snap point', askSmall)]) {
    for (final byKey in [false, true]) {
      final way = '$kind, ${byKey ? 'key' : 'finger'}';

      Future<void> press(WidgetTester tester, String name) async {
        final finder = find.widgetWithText(MonoButton, name);
        if (byKey) {
          focusIn(tester, finder);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        } else {
          await tester.tap(finder);
        }
      }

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
            await delete('Two');
            expect(focus(), 'Three');
            await delete('Three');
            expect(focus(), 'One', reason: 'There is no next row');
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
          expect(focus(), 'Before');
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
}

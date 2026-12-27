import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/key_sign.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/components/command_menu/command_keys.dart';
import 'package:monorithm_ui/src/components/command_menu/command_panel.dart';
import 'package:monorithm_ui/src/components/command_menu/command_row.dart';
import 'package:monorithm_ui/src/components/command_menu/command_search.dart';
import 'package:monorithm_ui/src/tokens/geometry.g.dart';

import '../../common/common_tests.dart';
import '../../common/mac_text_input.dart';
import 'samples.dart';

// n/a command-menu/forced-colors: Flutter has no forced colors on Android and iOS.
// n/a command-menu/danger: a rule for the app. The documentation of MonoCommand.onSelected tells it.
// n/a command-menu/tv: only for a TV.
// n/a command-menu/car: only for a car display.
// n/a command-menu/watch: only for a watch.
// n/a command-menu/xr: only for a headset.

final _mac = TargetPlatformVariant.only(TargetPlatform.macOS);
const _long = 'A text that is much longer than the space, as a translation can have it';

/// The scale of the menu.
double _scale(WidgetTester tester) => tester
    .widgetList<Transform>(find.ancestor(of: panel, matching: find.byType(Transform)))
    .first
    .transform
    .storage
    .first;

/// The opacity of the menu.
double _opacity(WidgetTester tester) =>
    tester.widget<FadeTransition>(find.ancestor(of: panel, matching: find.byType(FadeTransition)).first).opacity.value;

/// The surface: the box with the fill and the shadow.
Finder get _surface => find.ancestor(of: panel, matching: find.byType(DecoratedBox)).first;

/// A page in a navigator of its own, for example below a tab bar.
Widget _nested(WidgetBuilder page) => Navigator(
  onGenerateRoute: (settings) => PageRouteBuilder<void>(
    settings: settings,
    pageBuilder: (context, _, _) => Center(child: Builder(builder: page)),
  ),
);

/// Opens a dialog of the app from [page].
void _ask(BuildContext page) => unawaited(
  showMonoDialog(
    context: page,
    title: 'Delete the order?',
    description: 'You cannot undo this.',
    confirmLabel: 'Delete',
    cancelLabel: 'Keep',
  ),
);

/// The scroll of the commands.
ScrollPosition _scroll(WidgetTester tester) => tester
    .state<ScrollableState>(find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)))
    .position;

/// All that the screen reader gets in the next 6 s, except the texts before it. [each] runs each 100 ms.
Future<Set<String>> _said(WidgetTester tester, {Future<void> Function()? each}) async {
  final said = <String>{};
  for (var i = 0; i < 60; i++) {
    await each?.call();
    await tester.pump(const Duration(milliseconds: 100));
    said.addAll([
      for (final node in find.semantics.byPredicate((node) => node.flagsCollection.isLiveRegion).evaluate())
        if (node.label.isNotEmpty) node.label,
    ]);
  }
  return said;
}

void main() {
  setUp(done.clear);

  group('the open and the close', () {
    testWidgets('command-menu/run: a command can remove the part of the page with the menu', (tester) async {
      final signedIn = ValueNotifier(true);
      addTearDown(signedIn.dispose);
      await tester.pumpMono(
        ValueListenableBuilder(
          valueListenable: signedIn,
          builder: (context, value, _) => value
              ? MonoCommandMenu(
                  groups: [
                    MonoCommandGroup(
                      label: 'Account',
                      commands: [MonoCommand(id: '1', label: 'Sign out', onSelected: () => signedIn.value = false)],
                    ),
                  ],
                  builder: (context, controller) => MonoButton(onPressed: controller.toggle, child: const Text('Open')),
                )
              : const Text('Sign in'),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign out'));
      // The keyboard goes down while the menu goes out.
      for (var i = 0; i < 20; i++) {
        tester.view.viewInsets = FakeViewPadding(bottom: (336 - i * 21).clamp(0, 336).toDouble());
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpAndSettle();
      expect(find.text('Sign in'), findsOneWidget);
    });

    testWidgets('command-menu/open-keys: Control K opens the menu, and a second press closes it', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      expect(panel, findsOneWidget);
      await tester.controlK();
      expect(panel, findsNothing);
    });

    testWidgets('command-menu/open-keys: Command K opens the menu on a Mac', variant: _mac, (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK(key: LogicalKeyboardKey.metaLeft);
      expect(panel, findsOneWidget);
    });

    testWidgets('command-menu/open-keys: the key opens the menu from a field, and "/" is a character there', (
      tester,
    ) async {
      await tester.pumpMono(
        const Sample(before: [MonoTextField(label: 'Name')]),
        around: desktop,
      );
      await tester.click(find.byType(EditableText));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/');
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      await tester.controlK();
      expect(panel, findsOneWidget);
    });

    testWidgets('command-menu/open-keys: "/" is a character in a text editor, and it opens the menu from its toolbar', (
      tester,
    ) async {
      final text = FocusNode(), button = FocusNode();
      addTearDown(text.dispose);
      addTearDown(button.dispose);
      await tester.pumpMono(
        Sample(
          before: [
            // A text editor of a different package has no [EditableText].
            TextFieldTapRegion(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MonoButton(focusNode: button, onPressed: () {}, child: const Text('Bold')),
                  Focus(focusNode: text, child: const SizedBox(width: 200, height: 48)),
                ],
              ),
            ),
          ],
        ),
        around: desktop,
      );
      for (final (node, opens) in [(text, 0), (button, 1)]) {
        node.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/');
        await tester.pumpAndSettle();
        expect(panel.evaluate().length, opens);
      }
    });

    testWidgets('command-menu/open-keys: the keys are for the input method while it composes a word in a field', (
      tester,
    ) async {
      await tester.pumpMono(
        const Sample(before: [MonoTextField(label: 'Name')]),
        around: desktop,
      );
      await tester.click(find.byType(EditableText));
      await tester.pump();
      // On Android, a keyboard composes each word, also a Latin one.
      final isAndroid = defaultTargetPlatform == TargetPlatform.android;
      for (final (composing, opens) in [(const TextRange(start: 0, end: 1), isAndroid), (TextRange.empty, true)]) {
        tester.testTextInput.updateEditingValue(
          TextEditingValue(text: '\u304b', selection: const TextSelection.collapsed(offset: 1), composing: composing),
        );
        await tester.pump();
        await tester.controlK();
        expect(panel.evaluate().length, opens ? 1 : 0, reason: '$composing');
        await tester.key(LogicalKeyboardKey.escape);
        expect(panel, findsNothing);
      }
    }, variant: const TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.linux, TargetPlatform.android}));

    testWidgets('command-menu/open-keys: "/" opens the menu, and in the open menu it is a character', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/');
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/');
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
    });

    testWidgets('command-menu/open-keys: a key that the user holds does not close the menu', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyK);
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.keyK);
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
    });

    testWidgets('command-menu/open-keys: with two menus on a page, the keys open one, and a second press closes it', (
      tester,
    ) async {
      await tester.pumpMono(
        const Column(mainAxisSize: MainAxisSize.min, children: [Sample(), Sample()]),
        around: desktop,
      );
      for (var i = 0; i < 2; i++) {
        await tester.controlK();
        expect(panel, findsOneWidget);
        await tester.controlK();
        expect(panel, findsNothing);
      }
    });

    testWidgets('command-menu/open-keys: two menus in two nested navigators open one menu', (tester) async {
      await tester.pumpMono(
        Column(
          children: [
            Expanded(child: _nested((_) => const Sample())),
            Expanded(child: _nested((_) => const Sample())),
          ],
        ),
        around: desktop,
        alignment: null,
      );
      await tester.controlK();
      expect(panel, findsOneWidget);
      await tester.controlK();
      expect(panel, findsNothing);
    });

    testWidgets('command-menu/open-keys: the last menu that can open gets the keys', (tester) async {
      final opened = <String>[];
      Widget menu(String name, {MonoCommandKeys keys = MonoCommandKeys.all}) => Sample(
        key: ValueKey(name),
        keys: keys,
        onOpenChanged: (isOpen) => opened.add('$name ${isOpen ? 'open' : 'close'}'),
      );
      Future<void> show(List<Widget> menus) => tester.pumpMono(
        Column(mainAxisSize: MainAxisSize.min, children: menus),
        around: desktop,
      );
      final others = [
        TickerMode(key: const ValueKey('a'), enabled: false, child: menu('a hidden tab')),
        IndexedStack(
          key: const ValueKey('b'),
          sizing: StackFit.passthrough,
          children: [const Text('The tab'), menu('a hidden page')],
        ),
        menu('silent', keys: MonoCommandKeys.none),
      ];
      await show([menu('first'), menu('second'), ...others]);
      await tester.controlK();
      await tester.controlK();
      expect(opened, ['second open', 'second close']);
      opened.clear();
      // When the second menu goes away, the first one gets the keys.
      await show([menu('first'), ...others]);
      await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/');
      await tester.pumpAndSettle();
      expect(opened, ['first open']);
    });

    testWidgets('command-menu/open-keys: the keys do not open a second menu above an open one', (tester) async {
      final controller = MonoOverlayController();
      addTearDown(controller.dispose);
      await tester.pumpMono(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Sample(controller: controller, keys: MonoCommandKeys.none),
            const Sample(),
          ],
        ),
        around: desktop,
      );
      controller.open();
      await tester.pumpAndSettle();
      await tester.controlK();
      expect(panel, findsOneWidget);
      expect(controller.isOpen, isTrue);
    });

    testWidgets('command-menu/open-keys: the keys ask the app one time while its dialog covers the menu', (
      tester,
    ) async {
      late BuildContext page;
      var asks = 0;
      await tester.pumpMono(
        Builder(
          builder: (context) {
            page = context;
            return Sample(
              onCloseRequest: () {
                asks++;
                _ask(page);
                return false;
              },
            );
          },
        ),
        around: desktop,
      );
      await tester.controlK();
      await tester.controlK();
      await tester.controlK();
      expect(asks, 1);
      expect(find.text('Delete the order?'), findsOneWidget);
      // After the dialog, the keys ask again.
      await tester.key(LogicalKeyboardKey.escape);
      expect(find.text('Delete the order?'), findsNothing);
      await tester.controlK();
      expect(asks, 2);
    });

    test('command-menu/open-keys: with a different alphabet, the place of the key counts', () {
      bool isK(LogicalKeyboardKey logical, PhysicalKeyboardKey physical) =>
          CommandKeys.isK(KeyDownEvent(logicalKey: logical, physicalKey: physical, timeStamp: Duration.zero));
      expect(isK(LogicalKeyboardKey.keyK, PhysicalKeyboardKey.keyK), isTrue);
      // The Cyrillic letter at the place of K.
      expect(isK(const LogicalKeyboardKey(0x043b), PhysicalKeyboardKey.keyK), isTrue);
      // On the Dvorak layout, the letter K is at the place of V, and T is at the place of K.
      expect(isK(LogicalKeyboardKey.keyK, PhysicalKeyboardKey.keyV), isTrue);
      expect(isK(LogicalKeyboardKey.keyT, PhysicalKeyboardKey.keyK), isFalse);
    });

    testWidgets('command-menu/open-block: the keys do nothing while a dialog is open', (tester) async {
      await tester.pumpMono(
        Sample(
          before: [
            Builder(
              builder: (context) => MonoButton(onPressed: () => _ask(context), child: const Text('Dialog')),
            ),
          ],
        ),
        around: desktop,
      );
      await tester.click(find.text('Dialog'));
      await tester.pumpAndSettle();
      await tester.controlK();
      expect(panel, findsNothing);
      await tester.key(LogicalKeyboardKey.escape);
      await tester.controlK();
      expect(panel, findsOneWidget);
    });

    testWidgets('command-menu/open-block: the keys do nothing on a page below a different page', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpMono(const Sample(), around: desktop, navigatorKey: navigator);
      unawaited(
        navigator.currentState!.push(
          PageRouteBuilder<void>(pageBuilder: (_, _, _) => const Center(child: Text('Next'))),
        ),
      );
      await tester.pumpAndSettle();
      await tester.controlK();
      expect(panel, findsNothing);
    });

    testWidgets('command-menu/open-block: the keys do nothing while a dialog covers a page in a nested navigator', (
      tester,
    ) async {
      late BuildContext page;
      await tester.pumpMono(
        _nested((context) {
          page = context;
          return const Sample();
        }),
        around: desktop,
        alignment: null,
      );
      _ask(page);
      await tester.pumpAndSettle();
      expect(find.text('Delete the order?'), findsOneWidget);
      await tester.controlK();
      expect(panel, findsNothing);
      await tester.key(LogicalKeyboardKey.escape);
      await tester.controlK();
      expect(panel, findsOneWidget);
    });

    testWidgets('command-menu/open-block: the keys do nothing while a page covers a nested navigator', (tester) async {
      late BuildContext page;
      await tester.pumpMono(
        _nested((context) {
          page = context;
          return const Sample();
        }),
        around: desktop,
        alignment: null,
      );
      unawaited(
        Navigator.of(
          page,
          rootNavigator: true,
        ).push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => const Center(child: Text('Next')))),
      );
      await tester.pumpAndSettle();
      await tester.controlK();
      expect(panel, findsNothing);
    });

    for (final isNested in [false, true]) {
      final place = isNested ? 'a page in a nested navigator' : 'a page';
      Widget page(Widget Function(BuildContext context) child) => isNested ? _nested(child) : Builder(builder: child);
      final alignment = isNested ? null : Alignment.center;

      testWidgets('command-menu/open-keys: the keys open the menu of $place next to a side sheet', (tester) async {
        late BuildContext opener;
        await tester.pumpMono(
          page((context) {
            opener = context;
            return const Sample();
          }),
          around: desktop,
          alignment: alignment,
        );
        unawaited(
          showMonoSheet<void>(
            context: opener,
            title: 'Filters',
            builder: (_) => MonoButton(onPressed: () {}, child: const Text('In stock')),
          ),
        );
        await tester.pumpAndSettle();
        Focus.of(tester.element(find.text('In stock'))).requestFocus();
        await tester.pump();
        await tester.controlK();
        expect(panel, findsOneWidget);
        await tester.controlK();
        expect(panel, findsNothing);
        focusIn(tester, find.widgetWithText(MonoButton, 'In stock'));
      });

      testWidgets('command-menu/open-keys: the keys open the menu of $place above a popover', (tester) async {
        await tester.pumpMono(
          page(
            (context) => Sample(
              before: [
                MonoPopover(
                  title: 'Share',
                  contentBuilder: (_, _) => MonoButton(onPressed: () => _ask(context), child: const Text('Send')),
                  builder: (_, controller) => MonoButton(onPressed: controller.toggle, child: const Text('Share')),
                ),
              ],
            ),
          ),
          around: desktop,
          alignment: alignment,
        );
        await tester.click(find.text('Share'));
        await tester.pumpAndSettle();
        await tester.controlK();
        expect(panel, findsOneWidget);
        await tester.key(LogicalKeyboardKey.escape);
        expect(panel, findsNothing);
        focusIn(tester, find.widgetWithText(MonoButton, 'Send'));
        // A dialog above the popover is modal.
        await tester.click(find.text('Send'));
        await tester.pumpAndSettle();
        expect(find.text('Delete the order?'), findsOneWidget);
        await tester.controlK();
        expect(panel, findsNothing);
      });
    }

    testWidgets('command-menu/open-block: the keys do nothing while a popover is open on the page above', (
      tester,
    ) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpMono(const Sample(), around: desktop, navigatorKey: navigator);
      unawaited(
        navigator.currentState!.push(
          PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: MonoPopover(
                title: 'Help',
                contentBuilder: (_, _) => const Text('A help text'),
                builder: (_, controller) =>
                    MonoButton(onPressed: controller.toggle, child: const Text('Open the help')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.click(find.text('Open the help'));
      await tester.pumpAndSettle();
      expect(find.text('A help text'), findsOneWidget);
      await tester.controlK();
      expect(panel, findsNothing);
    });

    testWidgets('command-menu/slash-off: the app can turn off "/"', (tester) async {
      await tester.pumpMono(const Sample(keys: MonoCommandKeys.controlK), around: desktop);
      await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/');
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      await tester.controlK();
      expect(panel, findsOneWidget);
    });

    testWidgets('command-menu/slash-off: the app can turn off all keys', (tester) async {
      await tester.pumpMono(const Sample(keys: MonoCommandKeys.none), around: desktop);
      await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/');
      await tester.controlK();
      expect(panel, findsNothing);
    });

    fingerAndMouse('command-menu/trigger: the button opens the menu', (tester, press) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await press(find.text('Search'));
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
    });

    testWidgets('command-menu/trigger: the button tells its keys', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      final node = tester.semanticsOf(find.byType(MonoButton));
      expect(node.label, 'Search');
      expect(node.hint, contains('Control K'));
      expect(node.flagsCollection.isButton, isTrue);
    });

    testWidgets('command-menu/trigger: on a Mac, the button tells Command K', variant: _mac, (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      expect(tester.semanticsOf(find.byType(MonoButton)).hint, contains('Command K'));
    });

    testWidgets('command-menu/trigger: a change of the keys keeps the button and its focus', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.tab();
      final focus = FocusManager.instance.primaryFocus;
      expect(focus?.context?.findAncestorWidgetOfExactType<MonoButton>(), isNotNull);
      await tester.pumpMono(const Sample(keys: MonoCommandKeys.none), around: desktop);
      expect(FocusManager.instance.primaryFocus, focus);
      final node = tester.semanticsOf(find.byType(MonoButton));
      expect((node.label, node.hint, node.flagsCollection.isButton), ('Search', '', true));
    });

    testWidgets('command-menu/escape: Escape closes the menu, also with a text', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      await tester.query('ord');
      await tester.key(LogicalKeyboardKey.escape);
      expect(panel, findsNothing);
    });

    testWidgets('command-menu/escape: Escape in a composition is for the input method, and the menu stays', (
      tester,
    ) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      for (final (composing, stays) in const [(TextRange(start: 0, end: 1), true), (TextRange.empty, false)]) {
        tester.testTextInput.updateEditingValue(
          TextEditingValue(text: '\u304a', selection: const TextSelection.collapsed(offset: 1), composing: composing),
        );
        await tester.pump();
        // The platform gets only a key that the app does not handle.
        expect(await tester.sendKeyEvent(LogicalKeyboardKey.escape), !stays);
        await tester.pumpAndSettle();
        expect(panel, stays ? findsOneWidget : findsNothing);
      }
    });

    fingerAndMouse('command-menu/pointer: a press on the scrim closes the menu', (tester, press) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
    });

    fingerAndMouse('command-menu/pointer: a press on the close button closes the menu', (tester, press) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      await press(find.bySemanticsLabel(RegExp('^Close')).last);
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
    });

    fingerAndMouse('command-menu/pointer: a press on a command does it', (tester, press) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      await press(row('Products'));
      await tester.pumpAndSettle();
      expect(done, ['Products']);
      expect(panel, findsNothing);
    });

    testWidgets('command-menu/select: the menu closes, and then the app does the command', (tester) async {
      final events = <String>[];
      await tester.pumpMono(
        Sample(
          onOpenChanged: (isOpen) => events.add(isOpen ? 'open' : 'close'),
          groups: [
            MonoCommandGroup(
              label: 'Pages',
              commands: [command('Orders', onSelected: () => events.add('do'))],
            ),
          ],
        ),
        around: desktop,
      );
      await tester.controlK();
      // A second press during the close does not do the command again.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(events, ['open', 'close', 'do']);
    });

    testWidgets('command-menu/select: the action key of a phone keyboard does the active command', (tester) async {
      await tester.pumpMono(const Sample());
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      await tester.query('prod');
      await tester.testTextInput.receiveAction(TextInputAction.go);
      await tester.pumpAndSettle();
      expect(done, ['Products']);
    });

    testWidgets('command-menu/reset: the input is empty at each open', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      await tester.query('export');
      await tester.key(LogicalKeyboardKey.escape);
      await tester.controlK();
      expect(tester.widget<EditableText>(input).controller.text, isEmpty);
      expect(tester.labels, hasLength(5));
      expect(tester.active, 'Orders');
    });

    testWidgets('command-menu/moment: open, select, and close, and none for a move', (tester) async {
      final moments = await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      await tester.key(LogicalKeyboardKey.arrowDown);
      await tester.query('o');
      expect(moments, const [MonoMomentEvent(MonoMoment.open, source: 'command-menu')]);
      moments.clear();
      await tester.key(LogicalKeyboardKey.enter);
      expect(moments, const [
        MonoMomentEvent(MonoMoment.select, source: 'command-menu'),
        MonoMomentEvent(MonoMoment.close, source: 'command-menu'),
      ]);
    });

    testWidgets('command-menu/no-direct-feedback: the menu calls no service of the platform', (tester) async {
      final calls = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      await tester.key(LogicalKeyboardKey.arrowDown);
      await tester.key(LogicalKeyboardKey.enter);
      expect(done, ['Products']);
      expect(calls.where((name) => name.startsWith('HapticFeedback') || name.startsWith('SystemSound')), isEmpty);
    });

    testWidgets('the controller of the app opens and closes the menu', (tester) async {
      final controller = MonoOverlayController();
      addTearDown(controller.dispose);
      await tester.pumpMono(Sample(controller: controller, hasTrigger: false), around: desktop);
      controller.open();
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
      controller.close();
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
    });

    testWidgets('command-menu/moment: with a new controller, the app gets each open and each close', (tester) async {
      final [a, b, c] = [for (var i = 0; i < 3; i++) MonoOverlayController()];
      for (final controller in [a, b, c]) {
        addTearDown(controller.dispose);
      }
      final states = <bool>[];
      Future<void> show(MonoOverlayController controller) => tester.pumpMono(
        Sample(controller: controller, onOpenChanged: states.add),
        around: desktop,
      );
      await show(a);
      a.open();
      await tester.pumpAndSettle();
      await show(b);
      expect(
        [panel.evaluate().length, states],
        [
          0,
          [true, false],
        ],
      );
      b.open();
      await tester.pumpAndSettle();
      expect(
        [panel.evaluate().length, states],
        [
          1,
          [true, false, true],
        ],
      );
      c.open();
      await show(c);
      expect(
        [panel.evaluate().length, states],
        [
          1,
          [true, false, true],
        ],
      );
      c.close();
      await tester.pumpAndSettle();
      expect(
        [panel.evaluate().length, states],
        [
          0,
          [true, false, true, false],
        ],
      );
    });

    testWidgets('command-menu/focus: a new controller that is open keeps the place of the focus', (tester) async {
      final open = MonoOverlayController()..open();
      addTearDown(open.dispose);
      final field = FocusNode();
      addTearDown(field.dispose);
      final states = <bool>[];
      Future<void> show(MonoOverlayController? controller) => tester.pumpMono(
        Sample(
          controller: controller,
          onOpenChanged: states.add,
          hasTrigger: false,
          before: [Focus(focusNode: field, child: const Text('Heading'))],
        ),
        around: desktop,
      );
      await show(null);
      field.requestFocus();
      await tester.pump();
      await show(open);
      expect(
        [panel.evaluate().length, states, field.hasPrimaryFocus],
        [
          1,
          [true],
          false,
        ],
      );
      await tester.key(LogicalKeyboardKey.escape);
      expect(
        [panel.evaluate().length, states, field.hasPrimaryFocus],
        [
          0,
          [true, false],
          true,
        ],
      );
    });

    testWidgets('command-menu/moment: the app removes an open menu, and gets its close', (tester) async {
      final controller = MonoOverlayController();
      addTearDown(controller.dispose);
      final states = <bool>[];
      Widget page({required bool shows}) =>
          shows ? Sample(controller: controller, onOpenChanged: states.add) : const SizedBox();
      final moments = await tester.pumpMono(page(shows: true), around: desktop);
      await tester.controlK();
      await tester.pumpMono(page(shows: false), around: desktop, moments: moments);
      await tester.pumpAndSettle();
      expect(moments, const [
        MonoMomentEvent(MonoMoment.open, source: 'command-menu'),
        MonoMomentEvent(MonoMoment.close, source: 'command-menu'),
      ]);
      expect(states, [true, false]);
      expect(controller.isOpen, isFalse);
      // The menu comes back, for example with its page. It does not open by itself.
      await tester.pumpMono(page(shows: true), around: desktop, moments: moments);
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(states, [true, false]);
    });

    testWidgets('an open menu that goes away with the state that gets its close gives no error', (tester) async {
      final states = <bool>[];
      await tester.pumpMono(_Page(onOpenChanged: states.add), around: desktop);
      await tester.controlK();
      expect(find.text('open'), findsOneWidget);
      await tester.pumpMono(const SizedBox(), around: desktop);
      await tester.pumpAndSettle();
      expect(states, [true, false]);
    });

    testWidgets('an error of the app in onOpenChanged of a removed menu is not hidden', (tester) async {
      Widget page({required bool shows}) =>
          shows ? Sample(onOpenChanged: (open) => open ? null : throw StateError('of the app')) : const SizedBox();
      await tester.pumpMono(page(shows: true), around: desktop);
      await tester.controlK();
      await tester.pumpMono(page(shows: false), around: desktop);
      expect(tester.takeException(), isStateError);
    });

    testWidgets('command-menu/moment: a menu that is open at its start also tells its open', (tester) async {
      final controller = MonoOverlayController(isOpen: true);
      addTearDown(controller.dispose);
      final states = <bool>[];
      await tester.pumpMono(
        Sample(controller: controller, onOpenChanged: states.add),
        around: desktop,
      );
      expect(panel, findsOneWidget);
      expect(states, [true]);
      await tester.key(LogicalKeyboardKey.escape);
      expect(panel, findsNothing);
      expect(states, [true, false]);
    });

    testWidgets('an app that opens the menu during a build gets no error', (tester) async {
      final controller = MonoOverlayController();
      addTearDown(controller.dispose);
      final asks = ValueNotifier(false);
      addTearDown(asks.dispose);
      final states = <bool>[];
      await tester.pumpMono(
        _Page(
          controller: controller,
          onOpenChanged: states.add,
          child: ValueListenableBuilder(
            valueListenable: asks,
            builder: (context, asks, _) {
              if (asks) controller.open();
              return const SizedBox();
            },
          ),
        ),
        around: desktop,
      );
      asks.value = true;
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
      expect(find.text('open'), findsOneWidget);
      expect(states, [true]);
    });

    testWidgets('an app that gives a controller, and takes it away again, keeps the state of the menu', (tester) async {
      final controller = MonoOverlayController();
      addTearDown(controller.dispose);
      final states = <bool>[];
      Future<int> show(MonoOverlayController? controller) async {
        await tester.pumpMono(
          Sample(controller: controller, onOpenChanged: states.add),
          around: desktop,
        );
        await tester.pumpAndSettle();
        return panel.evaluate().length;
      }

      await show(null);
      await tester.controlK();
      // The controller of the app is closed.
      expect(await show(controller), 0);
      expect(await show(null), 0);
      expect(states, [true, false]);
      await show(controller);
      controller.open();
      await tester.pumpAndSettle();
      expect(await show(null), 1);
      expect(states, [true, false, true]);
      await tester.key(LogicalKeyboardKey.escape);
      expect(panel, findsNothing);
      expect(states, [true, false, true, false]);
    });

    testWidgets('the menu goes away with its page', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      await tester.pumpMono(const Text('Empty'), around: desktop);
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
    });
  });

  group('the focus', () {
    testWidgets('command-menu/focus: the input has the focus, also while the user moves', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      focusIn(tester, input);
      await tester.key(LogicalKeyboardKey.arrowDown);
      focusIn(tester, input);
      await tester.hover(row('Products'));
      await tester.pumpAndSettle();
      focusIn(tester, input);
    });

    testWidgets('command-menu/focus: the focus is back at its place before the command', (tester) async {
      String? place;
      await tester.pumpMono(
        Sample(
          before: [MonoButton(onPressed: () {}, child: const Text('First'))],
          groups: [
            MonoCommandGroup(
              label: 'Pages',
              commands: [
                command(
                  'Orders',
                  onSelected: () {
                    final button = FocusManager.instance.primaryFocus?.context
                        ?.findAncestorWidgetOfExactType<MonoButton>();
                    place = (button?.child as Text?)?.data;
                  },
                ),
              ],
            ),
          ],
        ),
        around: desktop,
      );
      await tester.tab();
      focusIn(tester, find.widgetWithText(MonoButton, 'First'));
      await tester.controlK();
      await tester.key(LogicalKeyboardKey.enter);
      expect(place, 'First');
    });

    for (final hasTrigger in [true, false]) {
      testWidgets(
        'command-menu/focus: the place went away, thus ${hasTrigger ? 'the trigger' : 'the nearest control'} gets it',
        (tester) async {
          Widget page({required bool hasRow}) => Sample(
            hasTrigger: hasTrigger,
            before: [
              MonoButton(key: const ValueKey('a'), onPressed: () {}, child: const Text('A')),
              if (hasRow) MonoButton(key: const ValueKey('b'), onPressed: () {}, child: const Text('B')),
            ],
          );
          await tester.pumpMono(page(hasRow: true), around: desktop);
          await tester.tab(times: 2);
          focusIn(tester, find.widgetWithText(MonoButton, 'B'));
          await tester.controlK();
          await tester.pumpMono(page(hasRow: false), around: desktop);
          await tester.key(LogicalKeyboardKey.escape);
          focusIn(tester, find.widgetWithText(MonoButton, hasTrigger ? 'Search' : 'A'));
        },
      );
    }

    testWidgets('command-menu/focus: a command can open a dialog, and the dialog has the focus', (tester) async {
      late BuildContext page;
      await tester.pumpMono(
        Sample(
          before: [
            Builder(
              builder: (context) {
                page = context;
                return const SizedBox.shrink();
              },
            ),
          ],
          groups: [
            MonoCommandGroup(
              label: 'Actions',
              commands: [command('Delete the order', onSelected: () => _ask(page))],
            ),
          ],
        ),
        around: desktop,
      );
      await tester.tab();
      await tester.controlK();
      await tester.key(LogicalKeyboardKey.enter);
      expect(find.text('Delete the order?'), findsOneWidget);
      expect(FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<Sample>(), isNull);
    });
  });

  group('the keyboard', () {
    testWidgets('command-menu/keyboard: the arrows move, and they continue at the other end', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      expect(tester.active, 'Orders');
      await tester.key(LogicalKeyboardKey.arrowUp);
      expect(tester.active, 'Export the orders');
      await tester.key(LogicalKeyboardKey.arrowDown);
      expect(tester.active, 'Orders');
      await tester.key(LogicalKeyboardKey.arrowDown);
      await tester.key(LogicalKeyboardKey.enter);
      expect(done, ['Products']);
    });

    testWidgets('command-menu/keyboard: a directional pad and a game controller also do the command', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      for (final key in [LogicalKeyboardKey.select, LogicalKeyboardKey.gameButtonA]) {
        await tester.controlK();
        await tester.key(LogicalKeyboardKey.arrowDown);
        await tester.key(key);
      }
      expect(done, ['Products', 'Products']);
    });

    testWidgets('command-menu/keyboard: a new query makes the first command active', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      await tester.key(LogicalKeyboardKey.arrowDown);
      await tester.key(LogicalKeyboardKey.arrowDown);
      await tester.query('o');
      expect(tester.active, tester.labels.first);
      await tester.key(LogicalKeyboardKey.arrowDown);
      // The keyboard of a phone can replace the text.
      await tester.query('pro');
      expect(tester.active, tester.labels.first);
    });

    testWidgets('command-menu/keyboard: after a different change, the same command stays active', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      await tester.key(LogicalKeyboardKey.arrowDown);
      expect(tester.active, 'Products');
      final more = [
        MonoCommandGroup(label: 'New', commands: [command('Invoices')]),
        ...sampleGroups(),
      ];
      await tester.pumpMono(Sample(groups: more), around: desktop);
      await tester.pumpAndSettle();
      expect(tester.active, 'Products');
      await tester.key(LogicalKeyboardKey.enter);
      expect(done, ['Products']);
    });

    testWidgets('command-menu/keyboard: when the active command goes away, the first is active', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      await tester.key(LogicalKeyboardKey.arrowUp);
      await tester.pumpMono(Sample(groups: [sampleGroups().first]), around: desktop);
      await tester.pumpAndSettle();
      expect(tester.active, 'Orders');
    });

    testWidgets('command-menu/keyboard: the active command is in view, also in a long list', (tester) async {
      await tester.pumpMono(Sample(groups: manyGroups(200)), around: desktop);
      await tester.controlK();
      expect(find.byType(CommandRow).evaluate().length, lessThan(40), reason: 'Only the rows near the view are there');
      for (final (key, label) in [
        (LogicalKeyboardKey.arrowUp, 'Page 200'),
        (LogicalKeyboardKey.arrowDown, 'Page 1'),
        (LogicalKeyboardKey.pageDown, 'Page 9'),
      ]) {
        await tester.key(key);
        expect(tester.active, label);
        final list = tester.getRect(find.byType(ListView)), active = tester.getRect(row(label));
        expect(active.top, greaterThanOrEqualTo(list.top), reason: label);
        expect(active.bottom, lessThanOrEqualTo(list.bottom), reason: label);
      }
      await tester.pumpMono(
        Sample(
          groups: [
            MonoCommandGroup(label: 'New', commands: [for (var i = 0; i < 30; i++) command('New $i')]),
            ...manyGroups(200),
          ],
        ),
        around: desktop,
      );
      await tester.pumpAndSettle();
      expect(tester.active, 'Page 9');
      final list = tester.getRect(find.byType(ListView)), active = tester.getRect(row('Page 9'));
      expect(list.contains(active.center), isTrue);
    });

    testWidgets('command-menu/keyboard: the keys in a composition are for the input method', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'or',
          selection: TextSelection.collapsed(offset: 2),
          composing: TextRange(start: 0, end: 2),
        ),
      );
      await tester.pumpAndSettle();
      final (active, focus) = (tester.active, FocusManager.instance.primaryFocus);
      for (final key in [
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.numpadEnter,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.pageDown,
        LogicalKeyboardKey.pageUp,
        LogicalKeyboardKey.tab,
      ]) {
        expect(await tester.sendKeyEvent(key), isFalse, reason: '$key');
        await tester.pumpAndSettle();
        expect((tester.active, FocusManager.instance.primaryFocus), (active, focus), reason: '$key');
      }
      expect(done, isEmpty);
      expect(panel, findsOneWidget);
    });
  });

  testWidgets('command-menu/focus: on macOS, Tab stays in the menu, also from an input method', (tester) async {
    await tester.pumpMono(
      const Sample(before: [MonoTextField(label: 'Page')]),
      around: desktop,
    );
    await tester.controlK();
    final way = <List<FocusNode>>[];
    for (final byCommand in [false, true]) {
      for (final back in [false, true]) {
        final nodes = <FocusNode>[];
        for (var i = 0; i < 4; i++) {
          await tester.step(back: back, byCommand: byCommand);
          expect(focusedContext.findAncestorWidgetOfExactType<CommandPanel>(), isNotNull);
          nodes.add(FocusManager.instance.primaryFocus!);
        }
        way.add(nodes);
      }
    }
    expect(way.sublist(2), way.sublist(0, 2));
  }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));

  group('the search', () {
    testWidgets('command-menu/match: each word must be in the label, the detail, or the other names', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      for (final (query, labels) in [
        ('stock', ['Products']),
        ('3 orders', ['Orders']),
        ('ORDERS', ['Orders', 'Export the orders']),
        ('cafe', ['Caf\u00e9 menu']),
        ('product create', ['Create a product']),
        ('zzz', <String>[]),
      ]) {
        await tester.query(query);
        expect(tester.labels, labels, reason: query);
      }
    });

    testWidgets('command-menu/match: a match in the label comes first, with its group', (tester) async {
      await tester.pumpMono(
        Sample(
          groups: [
            MonoCommandGroup(
              label: 'Pages',
              commands: [
                command('Products', keywords: ['Export']),
              ],
            ),
            MonoCommandGroup(
              label: 'Actions',
              commands: [
                command('Print the list', keywords: ['Export']),
                command('Export the orders'),
              ],
            ),
          ],
        ),
        around: desktop,
      );
      await tester.controlK();
      await tester.query('export');
      expect(tester.labels, ['Export the orders', 'Print the list', 'Products']);
      expect(tester.widgetList<CommandGroupName>(find.byType(CommandGroupName)).map((name) => name.label), [
        'Actions',
        'Pages',
      ]);
    });

    test('command-menu/match: the sequence of the words does not change the sequence of the commands', () {
      final create = command('Create a product', keywords: ['new']);
      final stock = command('Stock', keywords: ['new product']);
      for (final query in ['product new', 'new product']) {
        List<String> labels(List<MonoCommandGroup> groups) => [
          for (final group in matchCommands(groups, query))
            for (final one in group.commands) one.command.label,
        ];
        expect(
          labels([
            MonoCommandGroup(label: 'Actions', commands: [stock, create]),
          ]),
          ['Create a product', 'Stock'],
          reason: query,
        );
        expect(
          labels([
            MonoCommandGroup(label: 'Pages', commands: [stock]),
            MonoCommandGroup(label: 'Actions', commands: [create]),
          ]),
          ['Create a product', 'Stock'],
          reason: query,
        );
      }
    });

    testWidgets('command-menu/match: a group with no command does not show', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      await tester.query('stock');
      expect(find.text('Pages'), findsOneWidget);
      expect(find.text('Actions'), findsNothing);
    });

    testWidgets('command-menu/match-sign: the matched part is bold and strong', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      await tester.query('CAFE');
      final mono = tester.monoAt(panel);
      final spans = <TextSpan>[];
      tester
          .widget<Text>(find.descendant(of: row('Caf\u00e9 menu'), matching: find.text('Caf\u00e9 menu')))
          .textSpan!
          .visitChildren((span) {
            if (span case TextSpan(text: _?)) spans.add(span);
            return true;
          });
      expect(spans.map((span) => span.text), ['Caf\u00e9', ' menu']);
      expect(spans.first.style?.color, isSameColorAs(mono.color.fgStrong));
      expect(spans.first.style?.fontWeight, mono.fontWeight.bold);
      expect(spans.last.style?.color, isNull);
    });

    testWidgets('command-menu/no-result: the list repeats the query and tells what to do', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      await tester.query('  zebra ');
      expect(
        find.text('No command matches \u201czebra\u201d. Use a shorter word, or a different word.'),
        findsOneWidget,
      );
      await tester.key(LogicalKeyboardKey.enter);
      expect(done, isEmpty);
      expect(panel, findsOneWidget);
    });

    testWidgets('command-menu/count: a screen reader gets the number after the user stops typing', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      tester.spoken();
      for (final text in ['o', 'or', 'ord']) {
        await tester.enterText(input, text);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.spoken().where((text) => text.contains('result')), isEmpty);
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.spoken().where((text) => text.contains('result')), [contains('2 results')]);
    });

    testWidgets('command-menu/count: a move and a rebuild of the app do not tell the number again', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      await tester.query('o');
      expect(await _said(tester), contains(contains('4 results')));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpMono(const Sample(), around: desktop, settle: false);
      expect(await _said(tester), {startsWith('Products')});
      // A different number is new.
      await tester.pumpMono(Sample(groups: [sampleGroups().first]), around: desktop, settle: false);
      expect(await _said(tester), {contains('2 results')});
      // Also the same number for a different query.
      await tester.query('or');
      expect(await _said(tester), {contains('1 result')});
      await tester.query('ord');
      expect(await _said(tester), {contains('1 result')});
    });

    testWidgets('command-menu/count: an app that rebuilds each 100 ms does not stop the number', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      await tester.enterText(input, 'o');
      expect(
        await _said(tester, each: () => tester.pumpMono(const Sample(), around: desktop, settle: false)),
        contains(contains('4 results')),
      );
    });

    testWidgets('command-menu/keyboard: the list does not move below a mouse', (tester) async {
      await tester.pumpMono(Sample(groups: manyGroups(60)), around: desktop);
      await tester.controlK();
      final mouse = await tester.hover(input);
      // The mouse is on a command that the top edge of the list cuts.
      _scroll(tester).jumpTo(tester.getRect(row('Page 3')).center.dy - tester.getRect(find.byType(ListView)).top);
      final place = _scroll(tester).pixels;
      await tester.pump();
      await mouse.moveTo(tester.getRect(find.byType(ListView)).topCenter + const Offset(0, 4));
      await tester.pumpAndSettle();
      expect([tester.active, _scroll(tester).pixels], ['Page 3', place]);
      await tester.pumpMono(Sample(groups: manyGroups(60)), around: desktop);
      expect([tester.active, _scroll(tester).pixels], ['Page 3', place]);
    });

    testWidgets('command-menu/count: a new active command is told when the app takes the old one away', (tester) async {
      Future<void> show(List<String> labels) => tester.pumpMono(
        Sample(
          groups: [
            MonoCommandGroup(label: 'Pages', commands: [for (final label in labels) command(label)]),
          ],
        ),
        around: desktop,
        settle: false,
      );
      await show(['One page', 'Second page']);
      await tester.controlK();
      await tester.query('page');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      expect(await _said(tester), contains('Second page'));
      await show(['One page', 'New page']);
      expect(await _said(tester), {allOf(contains('2 results'), contains('One page'))});
      expect(tester.active, 'One page');
    });

    testWidgets('command-menu/keyboard: the list keeps the active command in view until the user scrolls it', (
      tester,
    ) async {
      Future<void> show(int count, double height) => tester.pumpMono(
        Sample(groups: manyGroups(count)),
        around: desktop.copyWith(size: Size(Windows.desktop.width, height)),
      );
      Rect list() => tester.getRect(find.byType(ListView));
      await show(60, 800);
      await tester.controlK();
      for (var moves = 0; moves < 7; moves++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      }
      await tester.pumpAndSettle();
      // A lower window, for example above an on-screen keyboard.
      final before = list().height;
      await show(60, 400);
      expect(list().height, lessThan(before));
      expect(list().expandToInclude(tester.getRect(row('Page 8'))), list());
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();
      final place = _scroll(tester).pixels;
      expect(row('Page 8'), findsNothing);
      await show(60, 400);
      await show(60, 440);
      expect(_scroll(tester).pixels, place);
      // New commands: the active one comes into view again.
      await show(61, 440);
      expect(list().expandToInclude(tester.getRect(row('Page 8'))), list());
    });
  });

  group('the search with a server', () {
    late Map<String, Completer<List<MonoCommandGroup>>> asked;
    setUp(() => asked = {});
    Future<List<MonoCommandGroup>> ask(String query, Future<void> cancelled) => (asked[query] = Completer()).future;
    List<MonoCommandGroup> answer(List<String> labels) => [
      MonoCommandGroup(label: 'Results', commands: [for (final label in labels) command(label)]),
    ];

    testWidgets('command-menu/loading: a spinner after 300 ms, and the list stays', (tester) async {
      await tester.pumpMono(Sample(onSearch: ask), around: desktop);
      await tester.controlK();
      final list = tester.getRect(find.byType(ListView));
      await tester.enterText(input, 'inv');
      await tester.pump(const Duration(milliseconds: 210));
      expect(asked.keys, ['inv']);
      await tester.pump(const Duration(milliseconds: 280));
      expect(find.byType(Spinner), findsNothing);
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.byType(Spinner), findsOneWidget);
      expect(find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == MonoIcons.search), findsNothing);
      expect(tester.labels, hasLength(5));
      expect(tester.getRect(find.byType(ListView)), list);
      // The commands are not the answer, thus Enter does nothing.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(done, isEmpty);
      asked['inv']!.complete(answer(['Invoices']));
      await tester.pumpAndSettle();
      expect(find.byType(Spinner), findsNothing);
      expect(tester.labels, ['Invoices']);
    });

    testWidgets('command-menu/keyboard: a late answer makes its first command active', (tester) async {
      await tester.pumpMono(Sample(onSearch: ask), around: desktop);
      await tester.controlK();
      await tester.enterText(input, 'x');
      await tester.pump(const Duration(milliseconds: 210));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.active, 'Products');
      asked['x']!.complete(answer(['Export', 'Products']));
      await tester.pumpAndSettle();
      expect(tester.active, 'Export');
    });

    testWidgets('command-menu/keyboard: the first command of a late answer is in view, also after a scroll', (
      tester,
    ) async {
      await tester.pumpMono(
        Sample(onSearch: ask, groups: manyGroups(60)),
        around: desktop,
      );
      await tester.controlK();
      await tester.enterText(input, 'x');
      await tester.pump(const Duration(milliseconds: 210));
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 10));
      expect(_scroll(tester).pixels, greaterThan(300));
      asked['x']!.complete(answer([for (var i = 1; i <= 40; i++) 'Page $i']));
      await tester.pumpAndSettle();
      expect([tester.labels.first, tester.active, _scroll(tester).pixels], ['Page 1', 'Page 1', 0]);
    });

    testWidgets('an old answer does not replace a new one', (tester) async {
      await tester.pumpMono(Sample(onSearch: ask), around: desktop);
      await tester.controlK();
      await tester.enterText(input, 'a');
      await tester.pump(const Duration(milliseconds: 210));
      await tester.enterText(input, 'ab');
      await tester.pump(const Duration(milliseconds: 210));
      asked['ab']!.complete(answer(['New']));
      await tester.pumpAndSettle();
      asked['a']!.complete(answer(['Old']));
      await tester.pumpAndSettle();
      expect(tester.labels, ['New']);
    });

    testWidgets('an error tells the problem, and Enter tries again', (tester) async {
      await tester.pumpMono(Sample(onSearch: ask), around: desktop);
      await tester.controlK();
      await tester.enterText(input, 'a');
      await tester.pump(const Duration(milliseconds: 210));
      asked['a']!.completeError(StateError('No network'));
      await tester.pumpAndSettle();
      expect(find.text('Cannot load the commands.'), findsOneWidget);
      asked.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 10));
      asked['a']!.complete(answer(['Invoices']));
      await tester.pumpAndSettle();
      expect(tester.labels, ['Invoices']);
    });

    testWidgets('command-menu/count: an error is told again when the second try also gives it', (tester) async {
      await tester.pumpMono(Sample(onSearch: ask), around: desktop);
      await tester.controlK();
      await tester.enterText(input, 'a');
      for (var tries = 0; tries < 2; tries++) {
        await tester.pump(const Duration(milliseconds: 210));
        asked['a']!.completeError(StateError('No network'));
        expect(await _said(tester), {'Cannot load the commands.'}, reason: 'try $tries');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump(const Duration(milliseconds: 1));
      }
    });

    testWidgets('command-menu/loading: the app takes the server away, and the menu searches by itself', (tester) async {
      // Before the question, before the spinner, with the spinner, and after an error.
      for (final wait in [50, 260, 800, 1400]) {
        await tester.pumpMono(
          Sample(onSearch: ask, key: ValueKey(wait)),
          around: desktop,
        );
        await tester.controlK();
        await tester.enterText(input, 'orders');
        await tester.pump(Duration(milliseconds: wait));
        expect(asked.containsKey('orders'), wait > 200);
        if (wait == 1400) asked['orders']!.completeError(StateError('No network'));
        await tester.pump();
        await tester.pumpMono(Sample(key: ValueKey(wait)), around: desktop);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(find.text('Cannot load the commands.'), findsNothing);
        expect(find.byType(Spinner), findsNothing);
        expect(
          [tester.labels, tester.active],
          [
            ['Orders', 'Export the orders'],
            'Orders',
          ],
          reason: 'after $wait ms',
        );
        await tester.key(LogicalKeyboardKey.escape);
        asked.clear();
      }
    });

    testWidgets('command-menu/loading: the app adds the server, and the commands stay until the answer', (
      tester,
    ) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      await tester.query('orders');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpMono(Sample(onSearch: ask), around: desktop, settle: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));
      expect(asked.keys, ['orders']);
      expect(
        [tester.labels, tester.active],
        [
          ['Orders', 'Export the orders'],
          'Export the orders',
        ],
      );
      // They are not the answer of the server.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(done, isEmpty);
      asked['orders']!.complete(answer(['Order 7', 'Order 8']));
      await tester.pumpAndSettle();
      expect(
        [tester.labels, tester.active],
        [
          ['Order 7', 'Order 8'],
          'Order 7',
        ],
      );
      await tester.key(LogicalKeyboardKey.enter);
      expect(done, ['Order 7']);
    });

    testWidgets('the close ends a question to the server', (tester) async {
      var isCancelled = false;
      await tester.pumpMono(
        Sample(
          onSearch: (query, cancelled) {
            unawaited(cancelled.then((_) => isCancelled = true));
            return ask(query, cancelled);
          },
        ),
        around: desktop,
      );
      await tester.controlK();
      await tester.enterText(input, 'a');
      await tester.pump(const Duration(milliseconds: 210));
      await tester.key(LogicalKeyboardKey.escape);
      expect(isCancelled, isTrue);
      asked['a']!.complete(answer(['Late']));
      await tester.pumpAndSettle();
    });
  });

  group('the look', () {
    testWidgets('command-menu/look: the fill, the shadow, the radius, and the lines', variant: _mac, (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      final mono = tester.monoAt(panel);
      final look = tester.widget<DecoratedBox>(_surface).decoration as BoxDecoration;
      expect(look.color, mono.color.raised);
      expect(look.boxShadow, mono.shadow.overlay);
      expect(look.borderRadius, BorderRadius.circular(mono.radius.lg));
      final lines = tester
          .widgetList<DecoratedBox>(find.descendant(of: panel, matching: find.byType(DecoratedBox)))
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .map((box) => box.border)
          .whereType<Border>();
      expect(lines, contains(Border(bottom: BorderSide(color: mono.color.lineSubtle))));
      expect(lines, contains(Border(top: BorderSide(color: mono.color.lineSubtle))));
      final list = tester.getRect(find.byType(ListView)), menu = tester.getRect(panel);
      expect(list.top - menu.top, inInclusiveRange(48, 49));
    });

    testWidgets('command-menu/position: 560 px wide, 96 px from the top, and it does not move', (tester) async {
      await tester.pumpMono(Sample(groups: manyGroups(60)), around: desktop);
      await tester.controlK();
      final menu = tester.getRect(panel);
      expect(menu.width, 560);
      expect(menu.top, 96);
      expect(menu.center.dx, Windows.desktop.width / 2);
      expect(menu.height, lessThanOrEqualTo(480));
      final header = tester.getRect(input);
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.getRect(input), header);
      await tester.query('page 60');
      expect(tester.getRect(panel).topLeft, menu.topLeft);
      expect(tester.getRect(panel).height, lessThan(menu.height));
    });

    testWidgets('command-menu/position: a low window keeps the end of the menu in view', (tester) async {
      await tester.pumpMono(
        Sample(groups: manyGroups(60)),
        around: desktop.copyWith(size: const Size(1000, 400)),
      );
      await tester.controlK();
      expect(tester.getRect(panel).bottom, 384);
    });

    testWidgets('command-menu/active: the fill, the line, and the color of the detail', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      final mono = tester.monoAt(panel);
      Color? detail(String label, String text) =>
          tester.widget<Text>(find.descendant(of: row(label), matching: find.text(text))).style?.color;
      expect(tester.option('Orders').isActive, isTrue);
      expect(tester.option('Orders').isSelected, isTrue);
      expect((tester.option('Orders').border! as Border).top.width, 1);
      expect(detail('Orders', '3 new'), isSameColorAs(mono.color.fg2));
      expect(tester.option('Export the orders').isSelected, isFalse);
      expect(detail('Export the orders', 'Options'), isSameColorAs(mono.color.fgMuted));
      final finger = await tester.startGesture(tester.getCenter(row('Export the orders')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(detail('Export the orders', 'Options'), isSameColorAs(mono.color.fg2));
      await finger.cancel();
      await tester.pumpAndSettle();
    });

    testWidgets('command-menu/active: a command at hover becomes the active command', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      final mouse = await tester.hover(row('Create a product'));
      await tester.pumpAndSettle();
      expect(tester.active, 'Create a product');
      // The command stays active when the mouse leaves the list.
      await mouse.moveTo(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(tester.active, 'Create a product');
    });

    testWidgets('command-menu/active: a list that appears below a mouse at rest keeps its first command', (
      tester,
    ) async {
      await tester.pumpMono(const Sample(), around: desktop);
      final mouse = await tester.hover(find.text('Search'));
      await mouse.moveTo(const Offset(640, 300));
      await tester.pumpAndSettle();
      await tester.controlK();
      expect(tester.active, 'Orders');
    });

    testWidgets('command-menu/end: a long label and a long detail go to more lines', (tester) async {
      await tester.pumpMono(
        Sample(
          groups: [
            MonoCommandGroup(
              label: 'Pages',
              commands: [
                command(_long, detail: _long, shortcut: 'E'),
                command('Orders'),
              ],
            ),
          ],
        ),
        around: desktop.copyWith(size: const Size(500, 800)),
      );
      await tester.controlK();
      expect(tester.takeException(), isNull);
      final line = tester.getRect(row(_long));
      expect(line.height, greaterThan(tester.getRect(row('Orders')).height));
      final detail = find.descendant(of: row(_long), matching: find.text(_long)).last;
      final space = line.width - 2 * CommandMenuGeometry(tester.monoAt(panel)).itemPadding;
      expect(tester.getRect(detail).width, lessThanOrEqualTo(space * 0.4 + 0.01));
    });

    testWidgets('command-menu/end: below 768 px, a command with a detail does not show its key', (tester) async {
      int keys(String label) => find.descendant(of: row(label), matching: find.byType(KeySign)).evaluate().length;
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      expect((keys('Export the orders'), keys('Create a product')), (1, 1));
      await tester.pumpMono(const Sample(), around: desktop.copyWith(size: const Size(700, 800)));
      await tester.pumpAndSettle();
      expect((keys('Export the orders'), keys('Create a product')), (0, 1));
    });

    for (final (density, size) in [(MonoDensity.pointer, 15.0), (MonoDensity.touch, 16.0)]) {
      testWidgets('command-menu/density: the sizes for ${density.name}', (tester) async {
        await tester.pumpMono(const Sample(), around: desktop.copyWith(density: density));
        await tester.click(find.text('Search'));
        await tester.pumpAndSettle();
        expect(tester.widget<EditableText>(input).style.fontSize, size);
        expect(tester.getRect(row('Orders')).height, tester.monoAt(panel).size.controlMd);
      });
    }

    testWidgets('command-menu/hints: the footer and the key show with a mouse', variant: _mac, (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      expect(find.text('Move'), findsOneWidget);
      expect(find.text('Esc'), findsOneWidget);
      expect(find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == MonoIcons.close), findsNothing);
      await tester.pumpMono(const Sample(), around: desktop.copyWith(size: const Size(700, 800)));
      await tester.pumpAndSettle();
      expect(find.text('Move'), findsNothing);
      expect(find.text('Esc'), findsNothing);
      expect(find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == MonoIcons.close), findsOneWidget);
    });

    testWidgets('command-menu/hints: with a finger, an icon closes the menu', (tester) async {
      await tester.pumpMono(const Sample(), around: const Around(size: Windows.tablet));
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      expect(find.text('Move'), findsNothing);
      expect(find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == MonoIcons.close), findsOneWidget);
    });

    testWidgets('command-menu/phone: the menu fills the window, and the last command is above the keyboard', (
      tester,
    ) async {
      const around = Around(size: Windows.phone, padding: EdgeInsets.only(top: 40, bottom: 30));
      await tester.pumpMono(Sample(groups: manyGroups(60)), around: around);
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      expect(tester.getRect(_surface), Offset.zero & Windows.phone);
      expect(tester.getRect(input).top, greaterThanOrEqualTo(40));
      await tester.pumpMono(Sample(groups: manyGroups(60)), around: around.copyWith(keyboard: 300));
      await tester.pumpAndSettle();
      expect(tester.getRect(_surface), Offset.zero & Windows.phone);
      await tester.key(LogicalKeyboardKey.arrowUp);
      expect(tester.getRect(row('Page 60')).bottom, lessThanOrEqualTo(Windows.phone.height - 300));
    });

    backTests(
      'command-menu/phone',
      page: (context) => const Sample(),
      open: (tester) => tester.tap(find.text('Search')),
      surface: () => panel,
      around: const Around(size: Windows.phone),
    );

    testWidgets('command-menu/phone: each Back goes to the app when the app keeps the menu open', (tester) async {
      var asks = 0;
      await tester.pumpMono(
        Sample(
          onCloseRequest: () {
            asks++;
            return asks > 2;
          },
        ),
        around: const Around(size: Windows.phone),
      );
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      for (final isOpen in [true, true, false]) {
        await tester.systemBack();
        await tester.pumpAndSettle();
        expect(panel, isOpen ? findsOneWidget : findsNothing);
      }
      expect(asks, 3);
    });

    testWidgets('command-menu/direction: the sides change, and a text keeps its order', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop.copyWith(direction: TextDirection.rtl));
      await tester.controlK();
      final icon = tester.getCenter(find.descendant(of: row('Orders'), matching: find.byType(MonoIcon)));
      final label = tester.getCenter(find.descendant(of: row('Orders'), matching: find.text('Orders')));
      final detail = find.descendant(of: row('Orders'), matching: find.text('3 new'));
      expect(icon.dx, greaterThan(label.dx));
      expect(label.dx, greaterThan(tester.getCenter(detail).dx));
      expect(tester.widget<Text>(detail).textDirection, TextDirection.ltr);
      final key = tester.getCenter(find.descendant(of: row('Create a product'), matching: find.byType(KeySign)));
      expect(key.dx, lessThan(tester.getCenter(row('Create a product')).dx));
    });
  });

  group('the motion', () {
    testWidgets('command-menu/motion: in from scale 0.98 for 150 ms, and out for 100 ms with no scale', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.click(find.text('Search'));
      await tester.pump();
      await tester.pump();
      expect(_opacity(tester), 0);
      expect(_scale(tester), closeTo(0.98, 0.001));
      await tester.pump(const Duration(milliseconds: 75));
      final half = _opacity(tester);
      expect(half, greaterThan(0.5), reason: 'ease-out');
      expect(half, lessThan(1));
      await tester.pump(const Duration(milliseconds: 76));
      expect(_opacity(tester), 1);
      expect(_scale(tester), 1);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(_opacity(tester), greaterThan(0.5), reason: 'ease-in');
      expect(_scale(tester), 1);
      await tester.pump(const Duration(milliseconds: 51));
      await tester.pump();
      expect(panel, findsNothing);
    });

    testWidgets('command-menu/motion-reduced: the menu only fades', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop.copyWith(reducedMotion: true));
      await tester.click(find.text('Search'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(_scale(tester), 1);
      expect(_opacity(tester), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
    });
  });

  group('the screen reader', () {
    testWidgets('command-menu/role: a dialog with a name, an input, groups, and commands', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      final dialog = find.semantics.byPredicate((node) => node.role == SemanticsRole.dialog);
      expect(dialog.evaluate().single.label, 'Command menu');
      final list = find.semantics.byPredicate((node) => node.role == SemanticsRole.list);
      expect(list.evaluate().single.label, 'Command menu');
      final field = tester.semanticsOf(input);
      expect(field.flagsCollection.isTextField, isTrue);
      expect(field.label, 'Type a command or search');
      expect(tester.semanticsOf(find.text('Pages').first).headingLevel, 3);
      final option = tester.semanticsOf(row('Orders'));
      expect(option.label, contains('Orders'));
      expect(option.label, contains('3 new'));
      expect(option.flagsCollection.isSelected, Tristate.isTrue);
      expect(tester.semanticsOf(row('Products')).flagsCollection.isSelected, isNot(Tristate.isTrue));
      expect(option.hasAction(SemanticsAction.tap), isTrue);
    });

    testWidgets('command-menu/role: a move tells the new active command', (tester) async {
      await tester.pumpMono(const Sample(), around: desktop);
      await tester.controlK();
      tester.spoken();
      await tester.key(LogicalKeyboardKey.arrowUp);
      expect(tester.spoken().first, allOf(contains('Export the orders'), contains('Options')));
    });

    testWidgets('command-menu/role: the app can give the names', (tester) async {
      final controller = MonoOverlayController();
      addTearDown(controller.dispose);
      await tester.pumpMono(
        MonoCommandMenu(groups: sampleGroups(), label: 'Shop search', placeholder: 'Find', controller: controller),
        around: desktop,
      );
      controller.open();
      await tester.pumpAndSettle();
      final dialog = find.semantics.byPredicate((node) => node.role == SemanticsRole.dialog);
      expect(dialog.evaluate().single.label, 'Shop search');
      expect(tester.semanticsOf(input).label, 'Find');
    });
  });

  group('the sizes', () {
    for (final size in [Windows.phone, Windows.tablet, Windows.desktop, const Size(360, 480)]) {
      for (final textSize in [1.0, 2.0, 3.0]) {
        testWidgets('no text goes out at ${size.width} px with a text size of $textSize', variant: _mac, (
          tester,
        ) async {
          await tester.pumpMono(
            Sample(
              groups: [
                MonoCommandGroup(
                  label: _long,
                  commands: [command(_long, detail: _long, shortcut: 'Shift')],
                ),
                ...sampleGroups(),
              ],
            ),
            around: desktop.copyWith(size: size, textSize: textSize),
          );
          await tester.controlK();
          expect(tester.takeException(), isNull);
          expect(tester.getRect(input).height, lessThanOrEqualTo(tester.getRect(panel).height));
          await tester.query('zebra $_long');
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('the text of each color has a sufficient contrast', variant: _mac, (tester) async {
      for (final brightness in Brightness.values) {
        await tester.pumpMono(const Text('Empty'), around: desktop);
        await tester.pumpMono(const Sample(), around: desktop.copyWith(brightness: brightness));
        await tester.controlK();
        await expectTextContrast(tester, reason: brightness.name);
      }
    });
  });
}

/// A page of the app that keeps the state of the menu. It goes away together with the menu.
class _Page extends StatefulWidget {
  const _Page({required this.onOpenChanged, this.controller, this.child = const SizedBox()});

  final ValueChanged<bool> onOpenChanged;
  final MonoOverlayController? controller;
  final Widget child;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(_open ? 'open' : 'closed'),
      Sample(
        controller: widget.controller,
        onOpenChanged: (open) {
          widget.onOpenChanged(open);
          setState(() => _open = open);
        },
      ),
      widget.child,
    ],
  );
}

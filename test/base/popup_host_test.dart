import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/anchored_surface.dart';
import 'package:monorithm_ui/src/base/popup_host.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/base/trigger_scope.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_route.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';

import '../common/common_tests.dart';

void main() {
  Widget control(String label, VoidCallback onPressed, {bool? expanded}) => Pressable(
    source: 'button',
    label: label,
    expanded: expanded,
    onPressed: onPressed,
    builder: (context, state) => SizedBox.square(dimension: 48, child: Text(state.hovered ? 'hover' : 'rest')),
  );

  testWidgets('a control in a TriggerScope emits no press, tells the state, and keeps the hover look', (tester) async {
    var isOpen = false;
    late StateSetter update;
    final moments = await tester.pumpMono(
      StatefulBuilder(
        builder: (context, setState) {
          update = setState;
          return TriggerScope(isOpen: isOpen, child: control('Open it', () => update(() => isOpen = !isOpen)));
        },
      ),
    );
    final button = find.byType(Pressable);
    expect(tester.getSemantics(button), isSemantics(isExpanded: false, value: 'Closed'));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(tester.getSemantics(button), isSemantics(isExpanded: true, value: 'Open'));
    expect(find.text('hover'), findsOne);
    expect(moments, isEmpty);
  });

  testWidgets('a screen reader goes back to a field that kept the focus when its list closes', (tester) async {
    final semantics = tester.ensureSemantics();
    final nodes = <int>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, (message) async {
      if (message case {'type': 'focus', 'nodeId': final int id}) nodes.add(id);
      return null;
    });
    addTearDown(() => messenger.setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, null));
    final controller = MonoOverlayController();
    addTearDown(controller.dispose);
    final field = FocusNode();
    addTearDown(field.dispose);
    await tester.pumpMono(
      Center(
        child: AnchoredSurface(
          controller: controller,
          source: 'combobox',
          movesFocus: false,
          returnFocusNode: field,
          surface: (context) => const Text('Option'),
          child: Focus(
            focusNode: field,
            child: Semantics(container: true, label: 'City', child: const SizedBox.square(dimension: 48)),
          ),
        ),
      ),
    );
    field.requestFocus();
    await tester.pump();
    controller.open();
    await tester.pumpAndSettle();
    expect(nodes, isEmpty);
    controller.close();
    await tester.pumpAndSettle();
    expect(nodes, hasLength(1));
    expect(field.hasFocus, isTrue);
    // With the focus in a different part, the screen reader stays there.
    nodes.clear();
    controller.open();
    await tester.pumpAndSettle();
    field.unfocus();
    await tester.pump();
    controller.close();
    await tester.pumpAndSettle();
    expect(nodes, isEmpty);
    semantics.dispose();
  });

  testWidgets('a screen reader goes into a surface at its open, and back to the trigger at its close', (tester) async {
    final semantics = tester.ensureSemantics();
    final nodes = <int>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, (
      message,
    ) async {
      if (message case {'type': 'focus', 'nodeId': final int id}) nodes.add(id);
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(
        SystemChannels.accessibility,
        null,
      ),
    );
    final controller = MonoOverlayController();
    addTearDown(controller.dispose);
    Future<void> pump({required bool isDialog}) => tester.pumpMono(
      Center(
        child: AnchoredSurface(
          controller: controller,
          source: 'menu',
          surface: (context) =>
              Semantics(scopesRoute: isDialog, explicitChildNodes: true, child: control('First action', () {})),
          child: control('Open it', controller.toggle),
        ),
      ),
    );

    await pump(isDialog: false);
    await tester.tap(find.bySemanticsLabel('Open it'));
    await tester.pumpAndSettle();
    expect(nodes, [tester.getSemantics(find.bySemanticsLabel('First action')).id]);
    nodes.clear();
    controller.close();
    await tester.pumpAndSettle();
    expect(nodes, [tester.getSemantics(find.bySemanticsLabel('Open it')).id]);

    // A screen reader goes into a dialog without help, and it starts at the name.
    await pump(isDialog: true);
    nodes.clear();
    await tester.tap(find.bySemanticsLabel('Open it'));
    await tester.pumpAndSettle();
    expect(nodes, isEmpty);
    semantics.dispose();
  });

  testWidgets('the scope gets each key of the control first, and it can press the control', (tester) async {
    var presses = 0;
    final keys = <LogicalKeyboardKey>[];
    await tester.pumpMono(
      TriggerScope(
        isOpen: false,
        onKey: (event, press) {
          if (event is KeyDownEvent) keys.add(event.logicalKey);
          if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.arrowDown) return KeyEventResult.ignored;
          press();
          return KeyEventResult.handled;
        },
        child: control('Open it', () => presses++),
      ),
    );
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(presses, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(presses, 2);
    expect(keys, [LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.enter]);
  });

  for (final container in MonoOverlayContainer.values) {
    group('${container.name}:', () {
      late GlobalKey<PopupHostState> host;
      late FocusNode inside;
      setUp(() {
        host = GlobalKey();
        inside = FocusNode(debugLabel: 'inside');
      });

      Widget popup({MonoOverlayController? controller, ValueChanged<bool>? onOpenChanged}) {
        Widget content(BuildContext context) => Focus(
          focusNode: inside,
          child: const SizedBox(width: 200, height: 100, child: Text('Content')),
        );
        return Column(
          children: [
            PopupHost(
              key: host,
              controller: controller,
              source: 'popover',
              label: 'Sample',
              container: container,
              surface: content,
              sheet: (context) => SheetParts(content: Builder(builder: content)),
              initialFocusNode: inside,
              sheetFocusNode: inside,
              onOpenChanged: onOpenChanged,
              builder: (context, controller) => control('Open it', controller.toggle),
            ),
            control('Next', () {}),
          ],
        );
      }

      String? focused() =>
          FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<Pressable>()?.label;

      testWidgets('it opens, gives the focus to the content, and gives it back', (tester) async {
        final opens = <bool>[];
        final moments = await tester.pumpMono(popup(onOpenChanged: opens.add));
        await tester.tap(find.byType(Pressable).first);
        await tester.pumpAndSettle();
        expect(host.currentState!.isOpen, isTrue);
        expect(inside.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(host.currentState!.isOpen, isFalse);
        expect(find.text('Content'), findsNothing);
        expect(focused(), 'Open it');
        expect(opens, [true, false]);
        expect(moments, [moment(MonoMoment.open, 'popover'), moment(MonoMoment.close, 'popover')]);
      });

      testWidgets('each later open gives the focus again', (tester) async {
        await tester.pumpMono(popup());
        for (var i = 0; i < 3; i++) {
          await tester.tap(find.byType(Pressable).first);
          await tester.pumpAndSettle();
          expect(inside.hasPrimaryFocus, isTrue, reason: 'Open ${i + 1}');
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
        }
      });

      testWidgets('closeThen calls the action when the control has the focus again', (tester) async {
        await tester.pumpMono(popup());
        await tester.tap(find.byType(Pressable).first);
        await tester.pumpAndSettle();
        String? during;
        host.currentState!.closeThen(() => during = focused());
        await tester.pumpAndSettle();
        expect(during, 'Open it');
      });

      testWidgets('an app that opens it in a build, and removes it while it is open, gets no error', (tester) async {
        final controller = MonoOverlayController(isOpen: true);
        addTearDown(controller.dispose);
        await tester.pumpMono(popup(controller: controller));
        expect(find.text('Content'), findsOne);
        await tester.pumpMono(const SizedBox());
        await tester.pumpAndSettle();
        expect(find.text('Content'), findsNothing);
      });

      testWidgets('a new layout that gives the controller to a different host keeps the surface open', (tester) async {
        final controller = MonoOverlayController();
        addTearDown(controller.dispose);
        await tester.pumpMono(popup(controller: controller));
        controller.open();
        await tester.pumpAndSettle();
        // The key of the host is a different one, thus its state is a new one.
        host = GlobalKey();
        await tester.pumpMono(popup(controller: controller));
        await tester.pumpAndSettle();
        expect(controller.isOpen, isTrue);
        expect(find.text('Content'), findsOne);
      });

      testWidgets('an app that gives a controller, and takes it away again, keeps the state of the surface', (
        tester,
      ) async {
        final controller = MonoOverlayController();
        addTearDown(controller.dispose);
        await tester.pumpMono(popup());
        await tester.tap(find.byType(Pressable).first);
        await tester.pumpAndSettle();
        expect(find.text('Content'), findsOne);
        // The controller of the app is closed.
        await tester.pumpMono(popup(controller: controller));
        await tester.pumpAndSettle();
        expect(find.text('Content'), findsNothing);
        await tester.pumpMono(popup());
        await tester.pumpAndSettle();
        expect(find.text('Content'), findsNothing);
        await tester.pumpMono(popup(controller: controller));
        controller.open();
        await tester.pumpAndSettle();
        await tester.pumpMono(popup());
        await tester.pumpAndSettle();
        expect(find.text('Content'), findsOne);
        host.currentState!.close();
        await tester.pumpAndSettle();
        expect(find.text('Content'), findsNothing);
      });
    });
  }

  testWidgets('Tab leaves the surface to the next control, and Shift+Tab to its own control', (tester) async {
    final host = GlobalKey<PopupHostState>();
    await tester.pumpMono(
      Column(
        children: [
          PopupHost(
            key: host,
            source: 'menu',
            label: 'Sample',
            container: MonoOverlayContainer.popover,
            surface: (_) => const SizedBox.square(dimension: 100),
            sheet: (_) => const SheetParts(content: SizedBox()),
            builder: (context, controller) => control('Open it', controller.toggle),
          ),
          control('Next', () {}),
        ],
      ),
      around: const Around(size: Windows.tablet),
    );
    for (final (back, label) in [(true, 'Open it'), (false, 'Next')]) {
      await tester.tap(find.byType(Pressable).first);
      await tester.pumpAndSettle();
      host.currentState!.leaveByTab(back: back);
      await tester.pumpAndSettle();
      expect(host.currentState!.isOpen, isFalse);
      expect(FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<Pressable>()!.label, label);
    }
  });
}

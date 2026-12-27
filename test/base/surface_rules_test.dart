import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/anchored_surface.dart';
import 'package:monorithm_ui/src/base/modal_surface.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/theme/mono_theme.dart';

import '../common/common_tests.dart';

const String _long = 'A long text in the surface that needs more than one line, because it is wider than the surface';

Widget _button(String label, VoidCallback onPressed) => Pressable(
  source: 'button',
  onPressed: onPressed,
  builder: (context, state) => SizedBox(height: 48, child: Text(label)),
);

Widget _anchored(
  MonoOverlayController controller, {
  Widget? inside,
  ValueChanged<bool>? onOpenChanged,
  bool stays = false,
  bool flips = false,
}) => AnchoredSurface(
  controller: controller,
  source: 'popover',
  staysWhenHidden: stays,
  flipsAlign: flips,
  onOpenChanged: onOpenChanged,
  surface: (context) => ColoredBox(
    key: const Key('surface'),
    color: context.mono.color.raised,
    child: SizedBox(width: 160, height: 100, child: inside ?? const Text(_long)),
  ),
  child: _button('Trigger', controller.toggle),
);

ModalMotion _motion(BuildContext context) => ModalMotion(
  enter: const Duration(milliseconds: 200),
  exit: const Duration(milliseconds: 100),
  enterCurve: context.mono.easing.easeOut,
  exitCurve: context.mono.easing.easeIn,
);

void main() {
  late MonoOverlayController controller;
  setUp(() => controller = MonoOverlayController());
  tearDown(() => controller.dispose());

  double opacity(WidgetTester tester) => tester
      .widgetList<FadeTransition>(
        find.ancestor(of: find.byKey(const Key('surface')), matching: find.byType(FadeTransition)),
      )
      .fold(1, (all, fade) => all * fade.opacity.value);

  testWidgets('popover/motion menu/motion: it starts 4 px nearer to the trigger', (tester) async {
    await tester.pumpMono(_anchored(controller));
    controller.open();
    await tester.pump();
    await tester.pump();
    final start = tester.getRect(find.byKey(const Key('surface'))).top;
    await tester.pumpAndSettle();
    final end = tester.getRect(find.byKey(const Key('surface'))).top;
    expect(end - start, moreOrLessEquals(4, epsilon: 0.5));
  });

  testWidgets('popover/motion menu/motion: it fades out with ease-in, thus slow at the start', (tester) async {
    await tester.pumpMono(_anchored(controller));
    controller.open();
    await tester.pumpAndSettle();
    controller.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final eased = tester.monoAt(find.text('Trigger')).easing.easeIn.transform(0.5);
    expect(opacity(tester), moreOrLessEquals(1 - eased, epsilon: 0.02));
  });

  testWidgets('dialog/motion bottom-sheet/motion: the exit has ease-in, thus slow at the start', (tester) async {
    late Animation<double> animation;
    late BuildContext page;
    await tester.pumpMono(
      Builder(
        builder: (context) {
          page = context;
          return const SizedBox();
        },
      ),
    );
    unawaited(
      showModalSurface<void>(
        context: page,
        source: 'dialog',
        motion: _motion(page),
        builder: (context, moves) {
          animation = moves;
          return const SizedBox();
        },
      ),
    );
    await tester.pumpAndSettle();
    Navigator.of(page).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(animation.value, moreOrLessEquals(1 - page.mono.easing.easeIn.transform(0.5), epsilon: 0.02));
    await tester.pumpAndSettle();
  });

  Widget oneLine(Widget child) =>
      DefaultTextStyle.merge(maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, child: child);
  bool isCut(WidgetTester tester) => tester
      .renderObject<RenderParagraph>(find.descendant(of: find.text(_long), matching: find.byType(RichText)))
      .didExceedMaxLines;

  testWidgets('the text of an anchored surface wraps when the text around its trigger has one line', (tester) async {
    await tester.pumpMono(oneLine(_anchored(controller)));
    controller.open();
    await tester.pumpAndSettle();
    expect(isCut(tester), isFalse);
  });

  testWidgets('the text of a modal surface wraps when the text around its opener has one line', (tester) async {
    late BuildContext page;
    await tester.pumpMono(
      oneLine(
        Builder(
          builder: (context) {
            page = context;
            return const SizedBox();
          },
        ),
      ),
    );
    unawaited(
      showModalSurface<void>(
        context: page,
        source: 'dialog',
        motion: _motion(page),
        builder: (context, _) => const Center(child: SizedBox(width: 200, child: Text(_long))),
      ),
    );
    await tester.pumpAndSettle();
    expect(isCut(tester), isFalse);
  });

  group('the app closes a dialog from a surface in it:', () {
    Future<List<Object?>> dialog(WidgetTester tester, Widget Function(BuildContext dialog) inside) async {
      final results = <Object?>[];
      late BuildContext page;
      await tester.pumpMono(
        Builder(
          builder: (context) {
            page = context;
            return const SizedBox();
          },
        ),
      );
      unawaited(
        showModalSurface<String>(
          context: page,
          source: 'dialog',
          motion: _motion(page),
          builder: (context, _) => Center(
            child: Builder(builder: (context) => _anchored(controller, inside: inside(context))),
          ),
        ).then(results.add),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      return results;
    }

    fingerAndMouse('controller.close, then Navigator.pop', (tester, press) async {
      final results = await dialog(
        tester,
        (dialog) => _button('Delete', () {
          controller.close();
          Navigator.pop(dialog, 'deleted');
        }),
      );
      await press(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(results, ['deleted']);
    });

    fingerAndMouse('only Navigator.pop', (tester, press) async {
      final results = await dialog(tester, (dialog) => _button('Delete', () => Navigator.pop(dialog, 'deleted')));
      await press(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(results, ['deleted']);
    });

    testWidgets('Navigator.pop at the end of a task while the surface is open', (tester) async {
      late BuildContext context;
      final results = await dialog(tester, (dialog) {
        context = dialog;
        return const Text('Inside');
      });
      Navigator.pop(context, 'saved');
      await tester.pumpAndSettle();
      expect(results, ['saved']);
    });
  });

  testWidgets('with flipsAlign and no space from the start edge, the end edges align', (tester) async {
    for (final flips in [false, true]) {
      await tester.pumpMono(
        Padding(
          padding: const EdgeInsets.all(12),
          child: _anchored(controller, flips: flips),
        ),
        alignment: Alignment.topRight,
      );
      controller.open();
      await tester.pumpAndSettle();
      final end = tester.getRect(find.byKey(const Key('surface'))).right;
      final trigger = tester.getRect(find.text('Trigger')).right;
      expect(end == trigger, flips, reason: 'flips: $flips, $end, $trigger');
      controller.close();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('popUntil stops at the dialog of an open surface, and Back closes only the surface', (tester) async {
    late BuildContext page;
    var asks = 0;
    await tester.pumpMono(
      Builder(
        builder: (context) {
          page = context;
          return const SizedBox();
        },
      ),
    );
    unawaited(
      showModalSurface<void>(
        context: page,
        source: 'dialog',
        settings: const RouteSettings(name: 'dialog'),
        motion: _motion(page),
        builder: (context, _) => PopScope(
          canPop: false,
          onPopInvokedWithResult: (_, _) => asks++,
          child: Center(child: _anchored(controller)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    controller.open();
    await tester.pumpAndSettle();
    Navigator.of(page).popUntil(ModalRoute.withName('dialog'));
    await tester.pumpAndSettle();
    expect(find.text('Trigger'), findsOneWidget);
    expect(controller.isOpen, isTrue);
    await tester.systemBack();
    await tester.pumpAndSettle();
    expect((controller.isOpen, asks), (false, 0));
    await tester.systemBack();
    await tester.pumpAndSettle();
    expect(asks, 1);
    expect(find.text('Trigger'), findsOneWidget);
  });

  testWidgets('a held Escape key closes only the top surface', (tester) async {
    late BuildContext page;
    await tester.pumpMono(
      Builder(
        builder: (context) {
          page = context;
          return const SizedBox();
        },
      ),
    );
    for (final name in ['First', 'Second']) {
      unawaited(
        showModalSurface<void>(
          context: page,
          source: 'dialog',
          motion: _motion(page),
          builder: (context, _) => Center(child: _button(name, () {})),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tab();
    }
    await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
    expect(find.text('Second'), findsNothing);
    expect(find.text('First'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('First'), findsNothing);
  });

  fingerAndMouse('in a route of the app, an action closes the surface and then the route', (tester, press) async {
    final results = <Object?>[];
    late BuildContext page;
    await tester.pumpMono(
      Builder(
        builder: (context) {
          page = context;
          return const SizedBox();
        },
      ),
    );
    unawaited(
      Navigator.of(page)
          .push(
            PageRouteBuilder<String>(
              pageBuilder: (route, _, _) => Center(
                child: _anchored(
                  controller,
                  inside: _button('Delete', () {
                    controller.close();
                    Navigator.pop(route, 'deleted');
                  }),
                ),
              ),
            ),
          )
          .then(results.add),
    );
    await tester.pumpAndSettle();
    await press(find.text('Trigger'));
    await tester.pumpAndSettle();
    await press(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(results, ['deleted']);
    expect(find.text('Trigger'), findsNothing);
  });

  testWidgets('a surface does not open again by itself when the app removes its trigger and adds it again', (
    tester,
  ) async {
    final opens = <bool>[];
    Widget page({required bool has}) => has ? _anchored(controller, onOpenChanged: opens.add) : const SizedBox();
    await tester.pumpMono(page(has: true));
    controller.open();
    await tester.pumpAndSettle();
    await tester.pumpMono(page(has: false));
    expect(controller.isOpen, isFalse);
    await tester.pumpMono(page(has: true));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('surface')), findsNothing);
    expect(opens, [true]);
  });

  group('with staysWhenHidden, a surface', () {
    // The trigger is not on the stage, and the surface is above it in the window.
    Finder surface() => find.byKey(const Key('surface'), skipOffstage: false);
    Widget page({required bool shows}) => Column(
      children: [
        if (!shows) const SizedBox(height: 60),
        Visibility(
          visible: shows,
          maintainState: true,
          child: _anchored(controller, stays: true, inside: const _Entry()),
        ),
      ],
    );

    testWidgets('stays at the last place of the trigger, with its text and its focus', (tester) async {
      await tester.pumpMono(page(shows: true));
      controller.open();
      await tester.pumpAndSettle();
      final place = tester.getRect(surface());
      await tester.enterText(find.byType(EditableText, skipOffstage: false), 'Draft');
      await tester.pumpMono(page(shows: false));
      expect(surface().hitTestable(), findsOneWidget);
      expect(tester.getRect(surface()), place);
      expect(find.text('Draft', skipOffstage: false), findsOneWidget);
      expect(tester.widget<EditableText>(find.byType(EditableText, skipOffstage: false)).focusNode.hasFocus, isTrue);
      controller.close();
      await tester.pumpAndSettle();
      expect(surface(), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}

class _Entry extends StatefulWidget {
  const _Entry();

  @override
  State<_Entry> createState() => _EntryState();
}

class _EntryState extends State<_Entry> {
  final _text = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => EditableText(
    controller: _text,
    focusNode: _focus,
    style: DefaultTextStyle.of(context).style,
    cursorColor: context.mono.color.fg,
    backgroundCursorColor: context.mono.color.fg,
  );
}

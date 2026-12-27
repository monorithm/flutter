import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/focus_after.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/base/pressable.dart';

import '../common/common_tests.dart';

/// Three controls with a part that goes away at its press.
class _Page extends StatefulWidget {
  const _Page({super.key, this.accepts, this.next, this.nested = false});

  final bool Function(FocusNode node)? accepts;
  final Widget? next;
  final bool nested;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  bool _there = true;

  void remove() => setState(() => _there = false);

  Widget _control(String name, {VoidCallback? onPressed}) => Pressable(
    key: Key(name),
    source: 'button',
    label: name,
    onPressed: onPressed ?? () {},
    builder: (_, _) => const SizedBox.square(dimension: 44),
  );

  @override
  Widget build(BuildContext context) {
    final leaving = FocusAfter(
      accepts: widget.accepts,
      child: _control('leaves', onPressed: remove),
    );
    final part = widget.nested
        ? FocusAfter(
            child: FocusHome(label: 'inner', child: leaving),
          )
        : leaving;
    return FocusHome(
      label: 'page',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [_control('before'), if (_there) part else ?widget.next, _control('after')],
      ),
    );
  }
}

void main() {
  String? focused() {
    String? name;
    final context = FocusManager.instance.primaryFocus?.context;
    context?.visitAncestorElements((element) {
      final widget = element.widget;
      if (widget is Pressable) name = widget.label;
      if (widget is FocusHome) name = widget.label;
      return name == null;
    });
    return name;
  }

  Future<void> removeByKey(WidgetTester tester) async {
    await tester.tab(times: 2);
    expect(focused(), 'leaves');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('leaves')), findsNothing);
  }

  testWidgets('after a key, the focus goes to the next control, or to the one that the part accepts', (tester) async {
    await tester.pumpMono(const _Page());
    await removeByKey(tester);
    expect(focused(), 'after');
    await tester.pumpMono(_Page(key: UniqueKey(), accepts: (node) => false));
    await removeByKey(tester);
    expect(focused(), 'page');
  });

  testWidgets('after a press, the focus goes to the part around it, and not to the control before', (tester) async {
    await tester.pumpMono(const _Page());
    await tester.tab();
    expect(focused(), 'before');
    await tester.tap(find.byKey(const Key('leaves')), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(focused(), 'page');
  });

  testWidgets('a part in a part that goes away uses the outer one', (tester) async {
    await tester.pumpMono(_Page(nested: true, accepts: (node) => false));
    await removeByKey(tester);
    expect(focused(), 'after');
    await tester.pumpMono(_Page(key: UniqueKey(), nested: true));
    await tester.tap(find.byKey(const Key('leaves')), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(focused(), 'page', reason: 'The inner part went away too');
  });

  testWidgets('a new control with autofocus keeps the focus', (tester) async {
    await tester.pumpMono(
      _Page(
        next: Pressable(
          source: 'button',
          label: 'new',
          autofocus: true,
          onPressed: () {},
          builder: (_, _) => const SizedBox.square(dimension: 44),
        ),
      ),
    );
    await removeByKey(tester);
    expect(focused(), 'new');
  });

  testWidgets('a focus at a different place does not move', (tester) async {
    await tester.pumpMono(const _Page());
    await tester.tab();
    await tester.tap(find.byKey(const Key('leaves')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('leaves')), findsNothing);
    expect(focused(), 'before');
  });

  testWidgets('a key that the user holds down does nothing to the next control', (tester) async {
    final keys = <KeyEvent>[];
    await tester.pumpMono(
      Focus(
        canRequestFocus: false,
        onKeyEvent: (node, event) {
          if (event.logicalKey == LogicalKeyboardKey.backspace) keys.add(event);
          return KeyEventResult.ignored;
        },
        child: const _Page(),
      ),
    );
    await tester.tab(times: 2);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.backspace);
    keys.clear();
    // The part goes away while the key is down.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(focused(), 'after');
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.backspace);
    expect(keys, isEmpty);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.backspace);
    expect(keys, hasLength(3), reason: 'A new press of the key operates again');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.backspace);
  });

  group('in a lazy list', () {
    late ScrollController scroll;
    late StateSetter change;
    late List<int> rows;

    Future<void> show(WidgetTester tester) async {
      rows = [for (var i = 0; i < 100; i++) i];
      scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpMono(
        FocusHome(
          label: 'page',
          child: StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return ListView.builder(
                controller: scroll,
                itemExtent: 60,
                itemCount: rows.length,
                findChildIndexCallback: (key) {
                  final index = rows.indexOf((key as ValueKey<int>).value);
                  return index < 0 ? null : index;
                },
                itemBuilder: (context, index) => FocusAfter(
                  key: ValueKey(rows[index]),
                  child: Pressable(
                    source: 'button',
                    label: 'row ${rows[index]}',
                    onPressed: () => change(() => rows = [...rows]..removeAt(index)),
                    builder: (_, _) => const SizedBox.square(dimension: 44),
                  ),
                ),
              );
            },
          ),
        ),
        alignment: null,
      );
      await tester.tab(times: 2);
      expect(focused(), 'row 1');
    }

    testWidgets('the part with the focus stays while the user scrolls away from it', (tester) async {
      await show(tester);
      for (final offset in [500.0, 1500.0, 4000.0]) {
        scroll.jumpTo(offset);
        await tester.pumpAndSettle();
        expect((scroll.offset, focused()), (offset, 'row 1'));
      }
    });

    testWidgets('a part that new rows move out of sight keeps the focus, and then goes away', (tester) async {
      await show(tester);
      change(() => rows = [for (var i = 100; i < 130; i++) i, ...rows]);
      await tester.pumpAndSettle();
      expect(focused(), 'row 1');
      change(() => rows.remove(1));
      await tester.pumpAndSettle();
      expect(focused(), startsWith('row '));
      expect(scroll.offset, 0);
    });

    testWidgets('after a way far down and back, the focus goes to the next row, which the list made again', (
      tester,
    ) async {
      await show(tester);
      for (final offset in [4000.0, 0.0]) {
        scroll.jumpTo(offset);
        await tester.pumpAndSettle();
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(rows.take(2), [0, 2]);
      expect((scroll.offset, focused()), (0, 'row 2'));
    });

    testWidgets('the list does not scroll when a part out of sight goes away', (tester) async {
      await show(tester);
      scroll.jumpTo(700);
      await tester.pumpAndSettle();
      change(() => rows = [...rows]..remove(1));
      await tester.pumpAndSettle();
      expect(scroll.offset, 700);
      expect(focused(), isNot('row 1'));
      expect(focused(), isNotNull);
    });

    testWidgets('the list scrolls to the next control when the user saw the part', (tester) async {
      await show(tester);
      // Only the last 20 px of row 1 and the full row 2 show.
      scroll.jumpTo(100);
      await tester.pumpAndSettle();
      change(() => rows = [...rows]..remove(1));
      await tester.pumpAndSettle();
      expect((scroll.offset, focused()), (60, 'row 2'));
      // Row 3 shows already.
      change(() => rows = [...rows]..remove(2));
      await tester.pumpAndSettle();
      expect((scroll.offset, focused()), (60, 'row 3'));
    });
  });

  for (final byKey in [true, false]) {
    testWidgets('a part that goes away below an open page gives its place to a different control (key $byKey)', (
      tester,
    ) async {
      final navigator = GlobalKey<NavigatorState>();
      final page = GlobalKey<_PageState>();
      await tester.pumpMono(_Page(key: page), navigatorKey: navigator);
      await tester.tab(times: 2);
      expect(focused(), 'leaves');
      unawaited(
        navigator.currentState!.push(
          PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => Center(
              child: Pressable(
                source: 'button',
                label: 'above',
                autofocus: true,
                onPressed: () {},
                builder: (_, _) => const SizedBox.square(dimension: 44),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(focused(), 'above');
      if (!byKey) await tester.tapAt(const Offset(5, 5));
      final changes = <String?>[];
      void add() => changes.add(focused());
      FocusManager.instance.addListener(add);
      page.currentState!.remove();
      await tester.pumpAndSettle();
      expect(focused(), 'above');
      expect(changes, isEmpty);
      FocusManager.instance.removeListener(add);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(focused(), byKey ? 'after' : 'page');
    });
  }

  testWidgets('a part that a global key moves keeps the focus', (tester) async {
    final key = GlobalKey();
    Widget page({required bool first}) {
      final part = FocusAfter(
        key: key,
        child: Pressable(
          source: 'button',
          label: 'moves',
          onPressed: () {},
          builder: (_, _) => const SizedBox.square(dimension: 44),
        ),
      );
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(child: first ? part : null),
          SizedBox(child: first ? null : part),
        ],
      );
    }

    await tester.pumpMono(page(first: true));
    await tester.tab();
    expect(focused(), 'moves');
    await tester.pumpMono(page(first: false));
    await tester.pump();
    expect(focused(), 'moves');
  });
}

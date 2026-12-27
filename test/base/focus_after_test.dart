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
      child: _control('leaves', onPressed: () => setState(() => _there = false)),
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

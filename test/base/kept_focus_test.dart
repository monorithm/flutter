import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/base/roving.dart';

import '../common/common_tests.dart';

void main() {
  Widget button(String name, {FocusNode? node, bool stop = true, VoidCallback? onPressed}) => Pressable(
    source: 'button',
    focusNode: node,
    skipTraversal: !stop,
    onPressed: onPressed ?? () {},
    builder: (context, state) => Text(state.focused ? '[$name]' : name),
  );

  Widget removable(String name) => _Removable(
    key: ValueKey(name),
    builder: (context, remove) => button(name, onPressed: remove),
  );

  Widget page(List<Widget> children, {bool home = true}) {
    final column = Column(mainAxisSize: MainAxisSize.min, children: children);
    return home ? FocusHome(label: 'Filters', child: column) : column;
  }

  String? focused() {
    final names = [
      for (final text in find.byType(Text).evaluate().map((element) => (element.widget as Text).data!))
        if (text.startsWith('[')) text,
    ];
    return names.singleOrNull;
  }

  testWidgets('after a key, the next control gets the focus, else the previous one', (tester) async {
    await tester.pumpMono(page([button('a'), removable('b'), removable('c')]));
    await tester.tab(times: 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(focused(), '[c]');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(focused(), '[a]');
  });

  testWidgets('a control that is not a Tab stop also has a next control', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    late BuildContext area;
    await tester.pumpMono(
      page([
        button('a'),
        Builder(
          builder: (context) {
            area = context;
            return button('b', node: node, stop: false);
          },
        ),
        button('c'),
      ]),
    );
    await tester.tab();
    node.requestFocus();
    await tester.pump();
    keepFocusNear(area);
    await tester.pump();
    expect(focused(), '[c]');
  });

  testWidgets('in a group with one Tab stop, the next item gets the focus', (tester) async {
    await tester.pumpMono(
      page([
        RovingGroup(
          child: Row(
            children: [
              for (final name in ['a', 'b', 'c'])
                _Removable(
                  key: ValueKey(name),
                  builder: (context, remove) => RovingItem(
                    builder: (context, node, tabStop) => button(name, node: node, stop: tabStop, onPressed: remove),
                  ),
                ),
            ],
          ),
        ),
        button('after'),
      ]),
    );
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(focused(), '[c]');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(focused(), '[a]');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(focused(), '[after]');
  });

  testWidgets('after a press, the home gets the focus, and never a different control', (tester) async {
    await tester.pumpMono(page([button('a'), removable('b'), button('c')]));
    await tester.click(find.text('a'));
    await tester.click(find.text('b'));
    await tester.pumpAndSettle();
    expect(focused(), isNull);
    expect(find.text('b'), findsNothing);
    expect(FocusManager.instance.primaryFocus!.debugLabel, 'focus home');
    expect(tester.semantics.find(find.byType(FocusHome).last).label, 'Filters');
    await tester.tab();
    expect(focused(), '[a]', reason: 'The home is not a Tab stop');
  });

  testWidgets('with no home, the last field does not get the focus back', (tester) async {
    await tester.pumpMono(page([button('field'), removable('b')], home: false));
    await tester.click(find.text('field'));
    await tester.click(find.text('b'));
    await tester.pumpAndSettle();
    expect(focused(), isNull);
  });

  testWidgets('the reading order has no row that a lazy list keeps out of view', (tester) async {
    final nodes = [for (var i = 0; i < 3; i++) FocusNode(debugLabel: '$i')];
    addTearDown(() {
      for (final node in nodes) {
        node.dispose();
      }
    });
    await tester.pumpMono(
      Column(
        children: [
          button('after the list', node: nodes[2]),
          Expanded(
            child: ListView.builder(
              itemCount: 60,
              itemBuilder: (context, i) => i == 0
                  ? _Kept(child: button('kept', node: nodes[1]))
                  : SizedBox(height: 100, child: i == 40 ? button('row', node: nodes[0]) : null),
            ),
          ),
        ],
      ),
      alignment: null,
    );
    expect(readingOrder(nodes), [nodes[2], nodes[1]]);
    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(3900);
    await tester.pumpAndSettle();
    expect(nodes[1].context, isNotNull, reason: 'The list keeps the row');
    expect(readingOrder(nodes), [nodes[2], nodes[0]]);
  });

  testWidgets('a focus at a different place stays', (tester) async {
    await tester.pumpMono(page([button('a'), removable('b')]));
    await tester.click(find.text('a'));
    await tester.tap(find.text('b'));
    await tester.pumpAndSettle();
    expect(find.text('b'), findsNothing);
    expect(focused(), '[a]');
  });
}

class _Removable extends StatefulWidget {
  const _Removable({super.key, required this.builder});

  final Widget Function(BuildContext context, VoidCallback remove) builder;

  @override
  State<_Removable> createState() => _RemovableState();
}

class _RemovableState extends State<_Removable> {
  bool _gone = false;

  @override
  Widget build(BuildContext context) => _gone
      ? const SizedBox.shrink()
      : widget.builder(context, () {
          keepFocusNear(context);
          setState(() => _gone = true);
        });
}

/// A row that its list keeps while it is out of view.
class _Kept extends StatefulWidget {
  const _Kept({required this.child});

  final Widget child;

  @override
  State<_Kept> createState() => _KeptState();
}

class _KeptState extends State<_Kept> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

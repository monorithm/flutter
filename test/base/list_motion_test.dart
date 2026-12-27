import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/list_motion.dart';
import 'package:monorithm_ui/src/base/motion.dart';

import '../common/mono_tester.dart';

/// Groups with items of 40 px and names of 20 px. The window of the list is 200 px high.
class _List extends StatelessWidget {
  const _List(this.groups, {this.scroll, this.onPress, this.heights = const {}});

  final Map<String, List<String>> groups;
  final ScrollController? scroll;
  final ValueChanged<String>? onPress;
  final Map<String, double> heights;

  @override
  Widget build(BuildContext context) {
    final list = ListMotion(
      scroll: scroll == null ? null : () => scroll!.hasClients ? (position: scroll!.position, above: 0) : null,
      distance: 16,
      items: [
        for (final MapEntry(key: group, value: ids) in groups.entries) ...[
          MotionItem.name(
            group: group,
            child: SizedBox(height: 20, child: Text(group)),
          ),
          for (final id in ids)
            MotionItem(
              id: id,
              group: group,
              child: GestureDetector(
                onTap: () => onPress?.call(id),
                child: Focus(
                  debugLabel: id,
                  child: SizedBox(height: heights[id] ?? 40, child: Text(id)),
                ),
              ),
            ),
        ],
      ],
    );
    return SizedBox(
      width: 300,
      height: 200,
      child: scroll == null ? list : SingleChildScrollView(controller: scroll, child: list),
    );
  }
}

double _opacity(WidgetTester tester, String text) => tester
    .widgetList<Opacity>(find.ancestor(of: find.text(text), matching: find.byType(Opacity)))
    .fold(1, (all, one) => all * one.opacity);

/// On a phone, the text directly before a group has the name of the group.
const _computer = TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.windows});

void main() {
  const five = ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'];
  late ScrollController scroll;
  late double origin;
  setUp(() => scroll = ScrollController());
  tearDown(() => scroll.dispose());

  double top(WidgetTester tester, String text) => tester.getTopLeft(find.text(text)).dy - origin;

  Future<void> show(
    WidgetTester tester,
    Map<String, List<String>> groups, {
    bool scrolls = true,
    Around around = const Around(),
    ValueChanged<String>? onPress,
    Map<String, double> heights = const {},
    bool settle = false,
  }) async {
    await tester.pumpMono(
      _List(groups, scroll: scrolls ? scroll : null, onPress: onPress, heights: heights),
      around: around,
      settle: settle,
    );
    origin = tester.getTopLeft(find.byType(_List)).dy;
  }

  testWidgets('the room of a new item opens, then the item moves up and fades in', (tester) async {
    await show(tester, {'Today': five});
    await show(tester, {
      'Today': ['new', ...five],
    });
    final time = travelTime(tester.monoAt(find.text('a')), 40);
    expect(top(tester, 'a'), 20);
    expect(_opacity(tester, 'new'), 0);
    await tester.pump(time ~/ 2);
    expect(top(tester, 'a'), closeTo(40, 1));
    expect(_opacity(tester, 'new'), 0);
    await tester.pump(time ~/ 2 + const Duration(milliseconds: 1));
    expect(top(tester, 'a'), 60);
    expect(top(tester, 'new'), closeTo(36, 1));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_opacity(tester, 'new'), inExclusiveRange(0.5, 1));
    await tester.pump(const Duration(milliseconds: 100));
    expect((_opacity(tester, 'new'), top(tester, 'new')), (1, 20));
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('an item that goes away fades out, then its room closes', (tester) async {
    await show(tester, {'Today': five});
    await show(tester, {'Today': five.skip(1).toList()});
    final time = travelTime(tester.monoAt(find.text('b')), 40);
    await tester.pump(const Duration(milliseconds: 50));
    expect(_opacity(tester, 'a'), inExclusiveRange(0, 1));
    expect(top(tester, 'b'), 60);
    await tester.pump(const Duration(milliseconds: 50));
    expect(_opacity(tester, 'a'), 0);
    await tester.pump(time ~/ 2);
    expect(top(tester, 'b'), closeTo(40, 1));
    await tester.pump(time ~/ 2 + const Duration(milliseconds: 1));
    expect(top(tester, 'b'), 20);
    await tester.pump();
    expect(find.text('a'), findsNothing);
  });

  testWidgets('items that change together have one time, and come in 25 ms apart with a limit of 100 ms', (
    tester,
  ) async {
    await show(tester, {'Today': five});
    await show(tester, {
      'Today': ['1', '2', '3', ...five],
    });
    final time = travelTime(tester.monoAt(find.text('a')), 120);
    await tester.pump(time ~/ 2);
    expect(top(tester, 'a'), closeTo(80, 1));
    await tester.pump(time ~/ 2 + const Duration(milliseconds: 26));
    expect(_opacity(tester, '1'), greaterThan(0));
    expect(_opacity(tester, '2'), lessThan(0.1));
    expect(_opacity(tester, '3'), 0);
    await tester.pump(const Duration(milliseconds: 225));
    expect(_opacity(tester, '3'), 1);

    await show(tester, {
      'Today': [for (var i = 10; i < 20; i++) '$i', '1', '2', '3', ...five],
    });
    await tester.pump(travelTime(tester.monoAt(find.text('a')), 400));
    await tester.pump(const Duration(milliseconds: 299));
    expect(_opacity(tester, '19'), inExclusiveRange(0.9, 1));
    await tester.pump(const Duration(milliseconds: 2));
    expect(_opacity(tester, '19'), 1);
  });

  testWidgets('a change above the visible part keeps the place of the items', (tester) async {
    await show(tester, {'Today': five});
    scroll.jumpTo(100);
    await tester.pump();
    expect(top(tester, 'c'), 0);
    await show(tester, {
      'Today': ['new', ...five],
    });
    expect((top(tester, 'c'), scroll.offset), (0, 140));
    expect(tester.binding.transientCallbackCount, 0);

    await show(tester, {'Today': five.skip(1).toList()});
    expect((top(tester, 'c'), scroll.offset), (0, 60));

    // An item that goes away and that the top edge cuts.
    scroll.jumpTo(30);
    await tester.pump();
    await show(tester, {'Today': five.skip(2).toList()});
    expect((top(tester, 'c'), scroll.offset), (30, 20));
    await tester.pumpAndSettle();
    expect((top(tester, 'c'), scroll.offset), (0, 20));

    // An item above the visible part becomes higher.
    scroll.jumpTo(60);
    await tester.pump();
    await show(tester, {'Today': five.skip(2).toList()}, heights: {'c': 70});
    expect((top(tester, 'd'), scroll.offset), (0, 90));
  });

  testWidgets('an item that goes to a different group moves no other item', (tester) async {
    await show(tester, {
      'Today': ['a', 'b', 'c', 'x'],
      'Earlier': ['d', 'e', 'f', 'g'],
    });
    scroll.jumpTo(60);
    await tester.pump();
    expect(top(tester, 'b'), 0);
    await show(tester, {
      'Today': ['new', 'b', 'c', 'x'],
      'Earlier': ['a', 'd', 'e', 'f', 'g'],
    });
    expect(top(tester, 'b'), 0);
    await tester.pumpAndSettle();
    expect((top(tester, 'b'), top(tester, 'c')), (0, 40));
  });

  testWidgets('there is no motion for the first items, for a different list, and for older items at the end', (
    tester,
  ) async {
    await show(tester, const {});
    await show(tester, {
      'Today': ['a'],
    });
    expect((_opacity(tester, 'a'), tester.binding.transientCallbackCount), (1, 0));
    await show(tester, {
      'Today': ['x', 'y'],
    });
    expect((find.text('a').evaluate().length, tester.binding.transientCallbackCount), (0, 0));
    await show(tester, {
      'Today': ['x', 'y'],
      'Earlier': ['z'],
    });
    expect((_opacity(tester, 'z'), tester.binding.transientCallbackCount), (1, 0));
  });

  testWidgets('the name of a group comes with its first item and goes away with its last one', (tester) async {
    await show(tester, {
      'Earlier': ['a', 'b', 'c'],
    });
    await show(tester, {
      'Today': ['new'],
      'Earlier': ['a', 'b', 'c'],
    });
    expect((_opacity(tester, 'Today'), top(tester, 'Earlier')), (0, 0));
    await tester.pumpAndSettle();
    expect((_opacity(tester, 'Today'), top(tester, 'Earlier')), (1, 60));

    // The top edge cuts the name.
    await show(tester, {
      'Today': ['new'],
      'Earlier': ['a', 'b', 'c', 'd', 'e', 'f'],
    });
    scroll.jumpTo(20);
    await tester.pump();
    await show(tester, {
      'Earlier': ['a', 'b', 'c', 'd', 'e', 'f'],
    });
    await tester.pump(const Duration(milliseconds: 50));
    expect(_opacity(tester, 'new'), inExclusiveRange(0, 1));
    expect(top(tester, 'Earlier'), 40);
    await tester.pumpAndSettle();
    expect((top(tester, 'Earlier'), scroll.offset), (0, 0));

    // On a new day, only the name changes.
    await show(tester, {
      'Yesterday': ['a', 'b', 'c', 'd', 'e', 'f'],
    });
    expect((_opacity(tester, 'Yesterday'), find.text('Earlier').evaluate().length), (1, 0));
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('an item that goes away gets no press, no focus, and no reading, and a room that opens gets no press', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final pressed = <String>[];
    await show(tester, {'Today': five}, onPress: pressed.add);
    Focus.of(tester.element(find.text('a'))).requestFocus();
    await tester.pump();
    await show(tester, {
      'Today': ['new', ...five.skip(1)],
    }, onPress: pressed.add);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(tester.getCenter(find.text('a')));
    expect(Focus.of(tester.element(find.text('a'))).hasFocus, isFalse);
    expect(find.semantics.byLabel('a'), findsNothing);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tapAt(tester.getTopLeft(find.text('new')) + const Offset(4, 2));
    expect(pressed, isEmpty);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tapAt(tester.getCenter(find.text('new')));
    await tester.tapAt(tester.getCenter(find.text('b')));
    expect(pressed, ['new', 'b']);
    await tester.pumpAndSettle();
    semantics.dispose();
  });

  testWidgets('reduced motion opens the room in one step and keeps the fade', (tester) async {
    const around = Around(reducedMotion: true);
    await show(tester, {'Today': five}, around: around);
    await show(tester, {
      'Today': ['new', ...five],
    }, around: around);
    expect(top(tester, 'a'), 60);
    await tester.pump(const Duration(milliseconds: 75));
    expect(top(tester, 'new'), 20);
    expect(_opacity(tester, 'new'), inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 76));
    expect(_opacity(tester, 'new'), 1);
    await show(tester, {'Today': five}, around: around);
    await tester.pump(const Duration(milliseconds: 50));
    expect(top(tester, 'a'), 60);
    expect(_opacity(tester, 'new'), inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 51));
    await tester.pump();
    expect((top(tester, 'a'), find.text('new').evaluate().length), (20, 0));
  });

  testWidgets('there is no motion while the window is hidden', (tester) async {
    await show(tester, {'Today': five});
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await show(tester, {
      'Today': ['new', ...five],
    });
    expect((_opacity(tester, 'new'), top(tester, 'a')), (1, 60));
    await show(tester, {
      'Today': ['newer', 'new', ...five],
    });
    expect(_opacity(tester, 'newer'), 0);
    await tester.pumpAndSettle();
  });

  testWidgets('a change in the middle of a motion starts from the look that shows', (tester) async {
    await show(tester, {'Today': five});
    await show(tester, {'Today': five.skip(1).toList()});
    await tester.pump(const Duration(milliseconds: 60));
    final opacity = _opacity(tester, 'a');
    await show(tester, {'Today': five});
    expect(_opacity(tester, 'a'), closeTo(opacity, 0.01));
    expect(top(tester, 'b'), 60);
    await tester.pumpAndSettle();
    expect((_opacity(tester, 'a'), top(tester, 'b')), (1, 60));

    await show(tester, {
      'Today': ['new', ...five],
    });
    await tester.pump(const Duration(milliseconds: 120));
    final height = top(tester, 'a');
    await show(tester, {'Today': five});
    expect(top(tester, 'a'), closeTo(height, 0.5));
    await tester.pumpAndSettle();
    expect((top(tester, 'a'), find.text('new').evaluate().length), (20, 0));
  });

  testWidgets('a screen reader finds the items of a group as a list with the name of the group', variant: _computer, (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await show(tester, {
      'Today': ['a', 'b'],
      'Earlier': ['c'],
    });
    final lists = <String, int>{};
    void look(SemanticsNode node) {
      if (node.role == SemanticsRole.list) lists[node.label] = node.childrenCount;
      node.visitChildren((child) {
        look(child);
        return true;
      });
    }

    look(tester.getSemantics(find.byType(ListMotion)));
    expect(lists, {'Today': 2, 'Earlier': 1});
    semantics.dispose();
  });

  testWidgets('on a phone, a screen reader does not read the name of a group again at its list', (tester) async {
    final semantics = tester.ensureSemantics();
    await show(tester, {
      'Today': ['a', 'b'],
    });
    expect(find.bySemanticsLabel('Today'), findsOneWidget);
    final lists = <String>[];
    void look(SemanticsNode node) {
      if (node.role == SemanticsRole.list) lists.add(node.label);
      node.visitChildren((child) {
        look(child);
        return true;
      });
    }

    look(tester.getSemantics(find.byType(ListMotion)));
    expect(lists, ['']);
    semantics.dispose();
  });
}

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/base/list_navigator.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/base/roving.dart';

import 'common_tests.dart';

// The common tests operate with the shared parts. Small samples are sufficient here.
void main() {
  removalTests(
    'sample',
    build: (items, onRemove) => RovingGroup(
      axis: Axis.horizontal,
      child: Row(
        children: [
          for (final item in items)
            RovingItem(
              key: ValueKey(item),
              builder: (context, node, tabStop) => _button(item, () {
                keepFocusNear(context);
                onRemove(item);
              }, node: node),
            ),
        ],
      ),
    ),
    remove: (item) => find.byKey(ValueKey(item)),
  );

  changingListTests(
    'sample',
    build: _List.new,
    reach: (tester) async {
      for (var i = 0; i < 2; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      }
    },
  );

  lateAnswerTests(
    'sample',
    build: _Search.new,
    search: (tester, query) async {
      unawaited(tester.state<_SearchState>(find.byType(_Search)).search(query));
      await tester.pump();
    },
  );

  endTests('sample', build: (_) => _button('Save', () {}), act: (tester) => tester.tap(find.text('Save')));
}

Widget _button(String label, VoidCallback onPressed, {FocusNode? node}) => Pressable(
  source: 'button',
  label: label,
  focusNode: node,
  onPressed: onPressed,
  builder: (context, state) => Text(label),
);

class _List extends StatefulWidget {
  const _List(this.items, this.onChosen);

  final List<String> items;
  final ValueChanged<String> onChosen;

  @override
  State<_List> createState() => _ListState();
}

class _ListState extends State<_List> {
  final ListNavigator _list = ListNavigator();

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.enter) {
      if (_list.active case final active?) widget.onChosen(widget.items[active]);
      return KeyEventResult.handled;
    }
    return _list.onKey(event);
  }

  @override
  Widget build(BuildContext context) {
    _list.setItems(widget.items.length, idOf: (index) => widget.items[index]);
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Column(children: [for (final item in widget.items) Text(item)]),
    );
  }
}

class _Search extends StatefulWidget {
  const _Search(this.load);

  final Future<List<String>> Function(String query) load;

  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState extends State<_Search> {
  int _last = 0;
  List<String> _items = [];

  Future<void> search(String query) async {
    final own = ++_last;
    try {
      final items = await widget.load(query);
      if (mounted && own == _last) setState(() => _items = items);
    } on StateError {
      if (mounted && own == _last) setState(() => _items = []);
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [for (final item in _items) Text(item)]);
}

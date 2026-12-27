import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'visible_part.dart';
import 'written_text.dart';

/// A group of controls with one Tab stop. The arrow keys move the focus in the direction on the screen.
///
/// While the focus is in the group, its item is the Tab stop. Else the Tab stop is the selected item, else the item that had
/// the focus last, else the first item. A disabled item is not in the group for the keys, unless [visitsDisabled] is true.
///
/// When the item with the focus goes out of the tree, the focus goes to the nearest item, or to the selected item when
/// [returnsToSelected] is true. This does not call [RovingItem.onReached].
class RovingGroup extends StatefulWidget {
  /// Makes one Tab stop for the items in [child].
  const RovingGroup({
    super.key,
    this.axis,
    this.loop = true,
    this.homeAndEnd = true,
    this.visitsDisabled = false,
    this.returnsToSelected = false,
    this.remembersLast = true,
    this.scrollsIntoView = true,
    this.movesByKey = true,
    required this.child,
  });

  /// The arrow keys that move the focus: horizontal, vertical, or null for the two.
  final Axis? axis;

  /// True: after the last item comes the first item.
  final bool loop;

  /// True: Home and End go to the first item and to the last item.
  final bool homeAndEnd;

  /// True: a disabled item also gets the focus, thus the user learns its cause.
  final bool visitsDisabled;

  /// True: when the item with the focus goes away, the selected item gets the focus, not the nearest one.
  final bool returnsToSelected;

  /// False: with no selected item, the first item is the Tab stop, not the item that had the focus last.
  final bool remembersLast;

  /// True scrolls to the item that a key reached. False: the component scrolls by itself.
  final bool scrollsIntoView;

  /// False: each item is a Tab stop, and the arrow keys do nothing. The group then only keeps the focus of an item that goes
  /// away, for example in a tab bar.
  final bool movesByKey;

  /// The content with its [RovingItem] widgets.
  final Widget child;

  /// The state of the nearest group, or null.
  static RovingGroupState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_RovingScope>()?.group;

  @override
  State<RovingGroup> createState() => RovingGroupState();
}

/// The state of a [RovingGroup].
class RovingGroupState extends State<RovingGroup> {
  final List<_RovingItemState> _items = [];

  /// The items in the reading order at the last change of the group.
  List<_RovingItemState> _order = const [];
  _RovingItemState? _current;
  _RovingItemState? _last;

  /// The items before the one that went away with the focus. Flutter removes the items of a frame in no fixed order, thus
  /// some of them can also go away after it.
  List<_RovingItemState>? _lost;
  bool _refreshes = false;
  bool _looks = false;

  /// True while the group goes away with all its items.
  bool _leaves = false;
  int _version = 0;

  void _add(_RovingItemState item) {
    _items.add(item);
    _refresh();
  }

  void _remove(_RovingItemState item, {bool hadFocus = false}) {
    _items.remove(item);
    if (_last == item) _last = null;
    if (_current == item) _current = null;
    if (hadFocus) _lost = _order.take(math.max(0, _order.indexOf(item))).toList();
    _refresh();
  }

  void _refresh() {
    if (_refreshes) return;
    _refreshes = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshes = false;
      if (!mounted) return;
      _setOrder(_ordered);
      if (_lost case final before?) {
        _lost = null;
        final place = before.where(_items.contains).length;
        // A control with autofocus in the place of the item gets the focus first.
        scheduleMicrotask(() {
          final focused = FocusManager.instance.primaryFocus;
          if (!mounted || focused != null && focused is! FocusScopeNode) return;
          final selected = widget.returnsToSelected ? _order.where(_isSelected).firstOrNull : null;
          (selected ?? _nearest(_order, place))?._node.requestFocus();
        });
      }
    });
  }

  void _setOrder(List<_RovingItemState> order) => setState(() {
    _order = order;
    _version++;
  });

  /// Looks after this frame if the items have a new sequence.
  void _lookAtOrder() {
    if (_looks || _refreshes) return;
    _looks = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _looks = false;
      if (!mounted || _refreshes) return;
      final order = _ordered;
      if (!listEquals(_order, order)) _setOrder(order);
    });
  }

  @override
  void didUpdateWidget(RovingGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    _lookAtOrder();
  }

  @override
  void deactivate() {
    _leaves = true;
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _leaves = false;
  }

  void _focusChanged(_RovingItemState item, bool focused) {
    if (focused ? _current == item : _current != item) return;
    setState(() {
      _current = focused ? item : null;
      if (focused) _last = item;
    });
  }

  bool _canVisit(_RovingItemState item) => item.widget.enabled || widget.visitsDisabled;

  bool _isSelected(_RovingItemState item) => item.widget.selected && _canVisit(item);

  /// The item at [place] or the nearest one after it, else before it.
  _RovingItemState? _nearest(List<_RovingItemState> items, int place) {
    for (var distance = 0; distance < items.length; distance++) {
      for (final index in [place + distance, place - 1 - distance]) {
        if (index >= 0 && index < items.length && _canVisit(items[index])) return items[index];
      }
    }
    return null;
  }

  /// The items in the reading order of the screen. In a row that a lazy list keeps out of its view, they have no place. The last
  /// sequence then stays, with the new items at its end.
  List<_RovingItemState> get _ordered {
    final items = _items.where((item) => item._node.context != null).toList();
    if (!items.every((item) => hasPlace(item._node.context!.findRenderObject()))) {
      return {..._order.where(items.contains), ...items}.toList();
    }
    return inReadingOrder(items, (item) => item._node.rect, direction: Directionality.of(context));
  }

  _RovingItemState? get _stop {
    if (_current case final current? when _canVisit(current)) return current;
    final items = _order.where(_items.contains);
    return items.where(_isSelected).firstOrNull ??
        items.where((item) => widget.remembersLast && item == _last && _canVisit(item)).firstOrNull ??
        items.where(_canVisit).firstOrNull ??
        // With no item that is available, the group is also one Tab stop.
        items.where((item) => item.widget.selected).firstOrNull ??
        items.firstOrNull;
  }

  /// Moves the focus from [leaving] to the nearest item out of it. False: there is no such item.
  bool _focusNear(RenderObject leaving) {
    final items = _ordered;
    bool goes(_RovingItemState item) => isInside(leaving, item._node.context?.findRenderObject());
    final from = items.indexWhere(goes);
    final next = from < 0 ? null : _nearest(items.where((item) => !goes(item)).toList(), from);
    next?._node.requestFocus();
    return next != null;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !widget.movesByKey) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isAltPressed) return KeyEventResult.ignored;
    // In a text, the arrow keys move the caret.
    if (WrittenText.focused != null) return KeyEventResult.ignored;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final horizontal = widget.axis != Axis.vertical;
    final vertical = widget.axis != Axis.horizontal;
    final int step;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowRight when horizontal:
        step = isRtl ? -1 : 1;
      case LogicalKeyboardKey.arrowLeft when horizontal:
        step = isRtl ? 1 : -1;
      case LogicalKeyboardKey.arrowDown when vertical:
        step = 1;
      case LogicalKeyboardKey.arrowUp when vertical:
        step = -1;
      case LogicalKeyboardKey.home when widget.homeAndEnd:
        return _moveTo(_ordered.where(_canReach).firstOrNull, back: true);
      case LogicalKeyboardKey.end when widget.homeAndEnd:
        return _moveTo(_ordered.where(_canReach).lastOrNull);
      case _:
        return KeyEventResult.ignored;
    }
    final items = _ordered;
    var index = items.indexWhere((item) => item._node.hasFocus);
    if (index < 0) return KeyEventResult.ignored;
    for (var i = 0; i < items.length; i++) {
      index += step;
      if (index < 0 || index >= items.length) {
        if (!widget.loop) return KeyEventResult.handled;
        index = (index + items.length) % items.length;
      }
      if (_canReach(items[index])) return _moveTo(items[index], back: step < 0);
    }
    return KeyEventResult.handled;
  }

  bool _canReach(_RovingItemState item) => _canVisit(item) && item._node.canRequestFocus;

  KeyEventResult _moveTo(_RovingItemState? item, {bool back = false}) {
    if (item == null) return KeyEventResult.ignored;
    if (widget.scrollsIntoView) {
      FocusTraversalPolicy.defaultTraversalRequestFocusCallback(
        item._node,
        alignmentPolicy: back
            ? ScrollPositionAlignmentPolicy.keepVisibleAtStart
            : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    } else {
      item._node.requestFocus();
    }
    item.widget.onReached?.call();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onKeyEvent: _onKey,
    child: _RovingScope(group: this, version: _version, stop: widget.movesByKey ? _stop : null, child: widget.child),
  );
}

class _RovingScope extends InheritedWidget {
  const _RovingScope({required this.group, required this.version, required this.stop, required super.child});

  final RovingGroupState group;
  final int version;
  final _RovingItemState? stop;

  @override
  bool updateShouldNotify(_RovingScope oldWidget) => version != oldWidget.version || stop != oldWidget.stop;
}

/// One item of a [RovingGroup].
class RovingItem extends StatefulWidget {
  /// Gives a focus node to the control that [builder] makes.
  const RovingItem({
    super.key,
    this.focusNode,
    this.enabled = true,
    this.selected = false,
    this.onReached,
    required this.builder,
  });

  /// The focus node of the app.
  final FocusNode? focusNode;

  /// False for a disabled item.
  final bool enabled;

  /// True for the selected item. It is the Tab stop at the start.
  final bool selected;

  /// Called when a key moved the focus to the item, for example to select it.
  final VoidCallback? onReached;

  /// Builds the control. Give the node and [tabStop] to it: `skipTraversal: !tabStop`.
  final Widget Function(BuildContext context, FocusNode node, bool tabStop) builder;

  @override
  State<RovingItem> createState() => _RovingItemState();
}

class _RovingItemState extends State<RovingItem> {
  FocusNode? _own;
  FocusNode get _node => widget.focusNode ?? (_own ??= FocusNode(debugLabel: 'roving item'));
  RovingGroupState? _group;
  bool _hadFocus = false;

  @override
  void initState() {
    super.initState();
    _node.addListener(_onFocus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final group = RovingGroup.maybeOf(context);
    if (group == _group) return;
    _group?._remove(this);
    _group = group?.._add(this);
  }

  @override
  void didUpdateWidget(RovingItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _own)?.removeListener(_onFocus);
      _node.addListener(_onFocus);
    }
    oldWidget.selected != widget.selected || oldWidget.enabled != widget.enabled
        ? _group?._refresh()
        : _group?._lookAtOrder();
  }

  @override
  void deactivate() {
    _hadFocus = _node.hasFocus;
    // Else Flutter gives the focus to the item that had it before, and a control with autofocus in this place does not get it.
    if (_hadFocus && !(_group?._leaves ?? true)) FocusManager.instance.primaryFocus?.unfocus();
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    // A global key moved the item.
    if (_hadFocus && !(_group?._leaves ?? true)) _node.requestFocus();
  }

  @override
  void dispose() {
    _node.removeListener(_onFocus);
    _group?._remove(this, hadFocus: _hadFocus);
    _own?.dispose();
    super.dispose();
  }

  void _onFocus() {
    _group?._focusChanged(this, _node.hasFocus);
  }

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_RovingScope>();
    return widget.builder(context, _node, scope == null || scope.stop == null || scope.stop == this);
  }
}

/// Moves the focus from the item of a [RovingGroup] in [leaving] to the nearest item of its group. False: there is no such
/// item.
bool focusNearestItem(BuildContext leaving) {
  final area = leaving.findRenderObject();
  final group = leaving.getInheritedWidgetOfExactType<_RovingScope>()?.group;
  return area != null && group != null && group.mounted && group._focusNear(area);
}

/// True when [child] is [area] or is in it.
bool isInside(RenderObject area, RenderObject? child) {
  for (RenderObject? node = child; node != null; node = node.parent) {
    if (node == area) return true;
  }
  return false;
}

/// The [items] in the reading order: row by row from the top, and in each row from the start side to the end side. The items
/// of a row can have different heights.
List<T> inReadingOrder<T>(Iterable<T> items, Rect Function(T item) rectOf, {required TextDirection direction}) {
  final places = [for (final item in items) (item, rectOf(item))]
    ..sort((a, b) => a.$2.center.dy.compareTo(b.$2.center.dy));
  final rows = <List<(T, Rect)>>[];
  for (final place in places) {
    final row = rows.lastOrNull;
    if (row != null && _sameRow(row.first.$2, place.$2)) {
      row.add(place);
    } else {
      rows.add([place]);
    }
  }
  final way = direction == TextDirection.rtl ? -1 : 1;
  return [
    for (final row in rows)
      for (final place in row..sort((a, b) => way * a.$2.center.dx.compareTo(b.$2.center.dx))) place.$1,
  ];
}

bool _sameRow(Rect a, Rect b) =>
    math.min(a.bottom, b.bottom) - math.max(a.top, b.top) > math.min(a.height, b.height) / 2 ||
    a.center.dy == b.center.dy;

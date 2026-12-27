import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// A group of controls with one Tab stop. The arrow keys move the focus in the direction on the screen.
///
/// The Tab stop is the item that had the focus last, else the selected item, else the first item. A disabled item is not in
/// the group for the keys, unless [visitsDisabled] is true.
class RovingGroup extends StatefulWidget {
  /// Makes one Tab stop for the items in [child].
  const RovingGroup({
    super.key,
    this.axis,
    this.loop = true,
    this.homeAndEnd = true,
    this.visitsDisabled = false,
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
  _RovingItemState? _last;
  int _version = 0;

  void _add(_RovingItemState item) {
    _items.add(item);
    _refresh();
  }

  void _remove(_RovingItemState item) {
    _items.remove(item);
    if (_last == item) _last = null;
    _refresh();
  }

  void _refresh() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _version++);
    });
  }

  void _focused(_RovingItemState item) {
    if (_last != item) setState(() => _last = item);
  }

  bool _canVisit(_RovingItemState item) => item.widget.enabled || widget.visitsDisabled;

  /// The items in the reading order of the screen.
  List<_RovingItemState> get _ordered {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final places = {
      for (final item in _items)
        if (item._node.context?.findRenderObject() case final RenderBox box when box.hasSize)
          item: box.localToGlobal(box.size.center(Offset.zero)),
    };
    return places.keys.toList()..sort((a, b) {
      final from = places[a]!, to = places[b]!;
      final row = from.dy.compareTo(to.dy);
      if (row != 0 && (from.dy - to.dy).abs() > 4) return row;
      return isRtl ? to.dx.compareTo(from.dx) : from.dx.compareTo(to.dx);
    });
  }

  _RovingItemState? get _stop {
    if (_items.isEmpty) return null;
    if (_last case final last? when _items.contains(last) && _canVisit(last)) return last;
    for (final item in _items) {
      if (item.widget.selected && _canVisit(item)) return item;
    }
    for (final item in _items) {
      if (_canVisit(item)) return item;
    }
    return null;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isAltPressed) return KeyEventResult.ignored;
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
        return _moveTo(_ordered.where(_canVisit).firstOrNull);
      case LogicalKeyboardKey.end when widget.homeAndEnd:
        return _moveTo(_ordered.where(_canVisit).lastOrNull);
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
      if (_canVisit(items[index])) return _moveTo(items[index]);
    }
    return KeyEventResult.handled;
  }

  KeyEventResult _moveTo(_RovingItemState? item) {
    if (item == null) return KeyEventResult.ignored;
    item._node.requestFocus();
    item.widget.onReached?.call();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onKeyEvent: _onKey,
    child: _RovingScope(group: this, version: _version, stop: _stop, child: widget.child),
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
    if (oldWidget.selected != widget.selected || oldWidget.enabled != widget.enabled) _group?._refresh();
  }

  @override
  void dispose() {
    _node.removeListener(_onFocus);
    _group?._remove(this);
    _own?.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (_node.hasFocus) _group?._focused(this);
  }

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_RovingScope>();
    return widget.builder(context, _node, scope == null || scope.stop == null || scope.stop == this);
  }
}

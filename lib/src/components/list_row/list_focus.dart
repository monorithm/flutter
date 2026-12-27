import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/focus_after.dart';
import '../../base/kept_focus.dart';
import '../../base/last_input.dart';
import '../../base/tab_order.dart';

/// The focus in a list. It has no render object, thus [child] can be a box or a sliver.
///
/// - Tab goes through all the rows before the controls next to the list.
/// - When the user scrolled away from the row with the focus in a lazy list, Tab and the arrow keys still start from this row.
/// - The focus of a row that goes away goes to the next row or to the previous one (see `MonoListRow`). With no such row, the
///   first row gets it after a key. After a press, the list keeps it, because the next Space would press a row.
/// - When the list goes away with the focus, the part of the page around it gets the focus.
class ListFocus extends StatefulWidget {
  /// Holds the focus of the rows in [child].
  const ListFocus({super.key, this.isNew, required this.child});

  /// For a lazy list: tells that no row is left from the time before the last change.
  final bool Function()? isNew;

  /// The rows.
  final Widget child;

  @override
  State<ListFocus> createState() => _ListFocusState();
}

class _ListFocusState extends State<ListFocus> {
  final PageTabOrder _tabOrder = PageTabOrder();
  late final FocusNode _list = FocusNode(debugLabel: 'list', skipTraversal: true)..addListener(_onFocus);
  late final Map<Type, Action<Intent>> _steps = {
    NextFocusIntent: _Step<NextFocusIntent>(this),
    PreviousFocusIntent: _Step<PreviousFocusIntent>(this),
    DirectionalFocusIntent: _Step<DirectionalFocusIntent>(this),
  };

  @override
  void initState() {
    super.initState();
    LastInput.instance.hold();
  }

  @override
  void dispose() {
    _list.dispose();
    LastInput.instance.release();
    super.dispose();
  }

  // The list gets the focus only when the row that had it has no next row and no previous row.
  Future<void> _onFocus() async {
    if (!_list.hasPrimaryFocus || !LastInput.isKey) return;
    final row = await _firstRow();
    if (mounted && _list.hasPrimaryFocus && row != null) showFocused(row);
  }

  Future<FocusNode?> _firstRow() async {
    Iterable<FocusNode> rows() => readingOrder(_list.traversalDescendants);
    final list = context.findRenderObject();
    // Only a lazy list is a sliver. It does not have all its rows.
    if (list is! RenderSliver) return rows().firstOrNull;
    // The user scrolled to a different part of the page.
    if (!(list.geometry?.visible ?? false)) return null;
    final view = Scrollable.of(context);
    if (widget.isNew?.call() ?? false) {
      final position = view.position;
      final start = RenderAbstractViewport.of(list).getOffsetToReveal(list, 0).offset;
      // The user also sees the part of the page above the list.
      if (_jump(position, start - position.viewportDimension / 2)) await WidgetsBinding.instance.endOfFrame;
      return mounted ? rows().firstOrNull : null;
    }
    // The other rows are still there: the list does not move.
    final edge = (view.context.findRenderObject()! as RenderBox).localToGlobal(Offset.zero).dy;
    return rows().where((row) => row.rect.top >= edge).firstOrNull ?? rows().lastOrNull;
  }

  @override
  Widget build(BuildContext context) => FocusAfter(
    accepts: (_) => false,
    child: FocusHome(
      focusNode: _list,
      child: Actions(
        actions: _steps,
        child: FocusTraversalGroup(policy: _tabOrder, child: widget.child),
      ),
    ),
  );
}

/// Scrolls to [offset], or to the end of the content. It tells if the position changed.
bool _jump(ScrollPosition position, double offset) {
  final target = offset.clamp(position.minScrollExtent, position.maxScrollExtent);
  if (target == position.pixels) return false;
  position.jumpTo(target);
  return true;
}

/// A step of the focus with a key. A lazy list has only the rows near the window. Thus it first scrolls back to the row with
/// the focus, and the step then finds the rows next to it.
class _Step<T extends Intent> extends Action<T> {
  _Step(this._list);

  final _ListFocusState _list;

  /// The action of the page for this step.
  Action<Intent>? _pageAction(T intent) => Actions.maybeFind<Intent>(_list.context, intent: intent);

  @override
  bool isEnabled(T intent) => _pageAction(intent)?.isEnabled(intent) ?? false;

  @override
  bool consumesKey(T intent) => _pageAction(intent)?.consumesKey(intent) ?? false;

  @override
  Object? invoke(T intent) {
    final row = switch (intent) {
      DirectionalFocusIntent(direction: TraversalDirection.left || TraversalDirection.right) => null,
      _ => _RowPlace.ofFocus(),
    };
    if (row == null) return Actions.maybeInvoke(_list.context, intent);
    unawaited(
      row.show().then((_) {
        if (_list.mounted) Actions.maybeInvoke(_list.context, intent);
      }),
    );
    return true;
  }

  @override
  KeyEventResult toKeyEventResult(T intent, Object? invokeResult) =>
      _pageAction(intent)?.toKeyEventResult(intent, invokeResult) ?? KeyEventResult.ignored;
}

/// The place of the row with the focus in a lazy list. It can also be a full [ListFocus] in a lazy list of the app, for example
/// the rows of one day.
class _RowPlace {
  _RowPlace(this._element, this._row);

  final SliverMultiBoxAdaptorElement _element;
  final RenderBox _row;

  /// The row with the focus, when the list does not have the rows next to it. Else null.
  static _RowPlace? ofFocus() {
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused == null) return null;
    _RowPlace? place;
    RenderObject? part = focused.findRenderObject();
    focused.visitAncestorElements((element) {
      if (element is! SliverMultiBoxAdaptorElement) return true;
      final list = element.renderObject;
      while (part != null && part!.parent != list) {
        part = part!.parent;
      }
      if (part case final RenderBox row when list.constraints.axis == Axis.vertical) {
        final found = _RowPlace(element, row);
        if (!found._hasRowsAround) place = found;
      }
      return place == null;
    });
    return place;
  }

  RenderSliverMultiBoxAdaptor get _list => _element.renderObject;

  bool get _hasRowsAround {
    final data = _row.parentData;
    if (data is! SliverMultiBoxAdaptorParentData || data.keptAlive) return false;
    final index = data.index!;
    return (index == 0 || _list.childBefore(_row) != null) &&
        (index + 1 == _element.estimatedChildCount || _list.childAfter(_row) != null);
  }

  /// Scrolls until the list has the rows next to this row. The row is then in the middle of the window.
  Future<void> show() async {
    // The list knows only the heights of the rows near the window, thus a long way can have more than one step.
    for (var step = 0; step < 8 && _row.attached && !_hasRowsAround; step++) {
      // In a list of the app, a row that moved can have no place.
      if (_list.childScrollOffset(_row) == null) return;
      final offset = RenderAbstractViewport.of(_row).getOffsetToReveal(_row, 0.5).offset;
      final hasMoved = _jump(Scrollable.of(_element).position, offset);
      // A key before this one can have moved the list in the same frame.
      if (!hasMoved && !WidgetsBinding.instance.hasScheduledFrame) return;
      await WidgetsBinding.instance.endOfFrame;
    }
  }
}

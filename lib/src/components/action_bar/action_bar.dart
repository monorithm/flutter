import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/action_space.dart';
import '../../base/directed_text.dart';
import '../../base/fit_row.dart';
import '../../base/text_style.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';

export 'action_bar_view.dart' hide PageActionBarView;

/// The layout of a [MonoActionBar].
enum MonoActionBarLayout {
  /// A column on a phone and in a window less than 768 px wide, else a row.
  auto,

  /// A row at the end side, for example in a dialog on a tablet.
  row,

  /// A column with the full width, for example in a bottom sheet.
  stack,
}

/// The actions of a form, a dialog, or a page, always in the same order.
///
/// ```dart
/// MonoActionBar(
///   status: 'Saved 2 minutes ago',
///   secondary: [MonoButton(variant: MonoButtonVariant.ghost, onPressed: close, child: const Text('Cancel'))],
///   primary: MonoButton(variant: MonoButtonVariant.primary, onPressed: save, child: const Text('Save')),
/// )
/// ```
///
/// In a row, the primary action is last, at the end side. In a column, it is first, at the top. The focus and a screen reader
/// always go through the start part, the secondary actions, and then the primary action.
///
/// For a bar that stays at the bottom edge while the content scrolls, use a `MonoActionBarView`.
class MonoActionBar extends StatefulWidget {
  /// Makes a bar with one [primary] action.
  const MonoActionBar({
    super.key,
    required this.primary,
    this.secondary = const [],
    this.status,
    this.startAction,
    this.layout = MonoActionBarLayout.auto,
    this.label,
  });

  /// The one primary action, a [MonoButton].
  final Widget primary;

  /// The other actions, for example "Cancel". None of them is a primary button.
  ///
  /// When an action comes or goes while the bar shows, for example "Back" in the second step of a flow, give each action a key.
  /// Then the focus stays on its action. With no keys, the last actions keep their focus.
  final List<Widget> secondary;

  /// A text at the start side, for example "Saved 2 minutes ago".
  final String? status;

  /// An action that is apart from the others, for example "Delete". Next to a [status], for example "Undo", it keeps its size
  /// in the column.
  final Widget? startAction;

  /// The layout.
  final MonoActionBarLayout layout;

  /// The name of the group for a screen reader. With no name, the bar is not a group.
  final String? label;

  @override
  State<MonoActionBar> createState() => _MonoActionBarState();
}

class _MonoActionBarState extends State<MonoActionBar> {
  // The actions keep their state and their focus when the window turns and the layout changes.
  final GlobalKey _primary = GlobalKey();
  final GlobalKey _start = GlobalKey();
  Map<Object, GlobalKey> _secondary = const {};

  static bool _isPrimary(Widget? action) => action is MonoButton && action.variant == MonoButtonVariant.primary;

  /// The state belongs to the action and not to its place: the key of the app, else the place from the end, because a new
  /// action usually comes before "Cancel".
  Object _idOf(int index) => widget.secondary[index].key ?? widget.secondary.length - index;

  @override
  Widget build(BuildContext context) {
    assert(
      !widget.secondary.any(_isPrimary) && !_isPrimary(widget.startAction),
      'An action bar has only one primary action',
    );
    _secondary = {for (var i = 0; i < widget.secondary.length; i++) _idOf(i): _secondary[_idOf(i)] ?? GlobalKey()};
    final isStack = switch (widget.layout) {
      MonoActionBarLayout.auto => MonoWindow.of(context).opensSheets,
      MonoActionBarLayout.row => false,
      MonoActionBarLayout.stack => true,
    };
    final bar = FocusTraversalGroup(
      policy: OrderedTraversalPolicy(),
      child: isStack ? _column(context) : _row(context),
    );
    final label = widget.label;
    return label == null ? bar : Semantics(container: true, explicitChildNodes: true, label: label, child: bar);
  }

  /// Gives an action its place in the order. In the column, the place on the screen is different.
  Widget _action(int place, GlobalKey? key, Widget action, {required bool isStack}) => FocusTraversalOrder(
    key: key,
    order: NumericFocusOrder(place.toDouble()),
    // The same widgets in the two layouts, else the action would lose its state.
    child: Semantics(
      container: isStack,
      sortKey: isStack ? OrdinalSortKey(place.toDouble(), name: 'action bar ${identityHashCode(this)}') : null,
      child: action,
    ),
  );

  List<Widget> _actions({required bool isStack}) => [
    for (final (index, action) in widget.secondary.indexed)
      _action(index + 1, _secondary[_idOf(index)], action, isStack: isStack),
    _action(widget.secondary.length + 1, _primary, widget.primary, isStack: isStack),
  ];

  Widget _row(BuildContext context) {
    final gap = ActionBarGeometry(context.mono).rowGap;
    final actions = Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: gap,
      runSpacing: gap,
      children: _actions(isStack: false),
    );
    final start = _startPart(context, isStack: false);
    return ActionSpace(
      minHeight: null,
      child: start == null
          ? Align(alignment: AlignmentDirectional.centerEnd, heightFactor: 1, child: actions)
          : FitRow(
              gap: gap,
              runGap: gap,
              textWraps: false,
              endAlignment: AlignmentDirectional.centerEnd,
              text: Align(alignment: AlignmentDirectional.centerStart, heightFactor: 1, child: start),
              end: actions,
            ),
    );
  }

  Widget _column(BuildContext context) {
    final mono = context.mono;
    return ActionSpace(
      minHeight: mono.size.controlLg,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ActionBarGeometry(mono).stackGap,
        children: [..._actions(isStack: true).reversed, ?_startPart(context, isStack: true)],
      ),
    );
  }

  Widget? _startPart(BuildContext context, {required bool isStack}) {
    final mono = context.mono;
    final status = widget.status;
    // The key is directly around the action, thus the action keeps its focus when a status comes or goes.
    final startAction = switch (widget.startAction) {
      null => null,
      final action => KeyedSubtree(key: _start, child: action),
    };
    if (status == null) return startAction == null ? null : _action(0, null, startAction, isStack: isStack);
    final Widget text = DirectedText(
      status,
      style: textStyleOf(context, MonoTextSize.small, color: mono.color.fgMuted),
    );
    final part = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: mono.space.x2,
      runSpacing: mono.space.x2,
      children: [text, ?startAction],
    );
    final place = FocusTraversalOrder(order: const NumericFocusOrder(0), child: part);
    if (!isStack) return place;
    return ActionSpace(
      minHeight: null,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        sortKey: OrdinalSortKey(0, name: 'action bar ${identityHashCode(this)}'),
        child: place,
      ),
    );
  }
}

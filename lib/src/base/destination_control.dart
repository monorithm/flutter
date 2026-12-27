import 'package:flutter/widgets.dart';

import '../feedback/feedback.g.dart';
import '../l10n/formats.dart';
import '../l10n/localizations.dart';
import '../theme/mono_theme.dart';
import 'destination.dart';
import 'in_view.dart';
import 'last_input.dart';
import 'pressable.dart';
import 'roving.dart';
import 'spoken.dart';

/// Finds an id that two destinations have. Use it in an `assert` of a widget with destinations: [widget] is its name.
bool hasDifferentIds(String widget, Iterable<MonoDestination> destinations) {
  final ids = <String>{};
  for (final MonoDestination(:id) in destinations) {
    if (!ids.add(id)) {
      throw FlutterError(
        'Two destinations of a $widget have the id "$id".\n'
        'Give each destination a different id, also in different groups. A destination with no id has its label as its id.',
      );
    }
  }
  return true;
}

/// The focus nodes of the destinations, by their ids. An app shell gives the same nodes to its three bars, thus a destination
/// keeps the focus when a different bar shows.
class DestinationNodes extends InheritedWidget {
  /// Gives the nodes to the bars in [child].
  const DestinationNodes({super.key, required this.nodeOf, required super.child});

  /// The node for the id of a destination.
  final FocusNode Function(String id) nodeOf;

  /// The node of the app shell for [id], or null with no app shell.
  static FocusNode? maybeOf(BuildContext context, String id) =>
      context.dependOnInheritedWidgetOfExactType<DestinationNodes>()?.nodeOf(id);

  @override
  bool updateShouldNotify(DestinationNodes oldWidget) => false;
}

/// The behavior of one destination in each bar: a link with its name, its count in words, and its state.
///
/// It must be in a `RovingGroup` with `movesByKey: false`: a destination that goes away then gives its focus to the current
/// one.
class DestinationControl extends StatefulWidget {
  /// Makes the link.
  const DestinationControl({
    super.key,
    required this.source,
    required this.destination,
    required this.current,
    this.value,
    this.scrolls = false,
    required this.onPressed,
    required this.builder,
  });

  /// The id of the contract of the bar.
  final String source;

  /// The destination.
  final MonoDestination destination;

  /// True for the current destination.
  final bool current;

  /// A value for a screen reader, for example the position.
  final String? value;

  /// True in a bar that can scroll: the full focus ring then shows, and not only the control.
  final bool scrolls;

  /// The action.
  final VoidCallback onPressed;

  /// Builds the look.
  final Widget Function(BuildContext context, PressState state) builder;

  @override
  State<DestinationControl> createState() => _DestinationControlState();
}

class _DestinationControlState extends State<DestinationControl> {
  @override
  void initState() {
    super.initState();
    if (!widget.scrolls) return;
    // A bar comes into the tree, for example the rail in place of the sidebar. The user must see the destination with the
    // focus, else the current one.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final hasFocus = DestinationNodes.maybeOf(context, widget.destination.id)?.hasFocus ?? false;
      final barHasFocus = Focus.maybeOf(context, createDependency: false)?.hasFocus ?? false;
      // The user did not go to the current destination, thus only the bar scrolls, and not the page around it.
      if (hasFocus || widget.current && !barHasFocus) _show(onlyBar: !hasFocus);
    });
  }

  @override
  Widget build(BuildContext context) {
    final DestinationControl(:source, :destination, :current, :value, :scrolls, :onPressed, :builder) = widget;
    final words = MonoLocalizations.of(context);
    final items = destination.count ?? 0;
    final badge = items > 0
        ? destination.badgeLabel ?? words.commonNew(MonoFormats.of(context).number(items), items)
        : destination.hasDot
        ? destination.badgeLabel ?? words.commonNewItems
        : null;
    return RovingItem(
      focusNode: DestinationNodes.maybeOf(context, destination.id),
      selected: current,
      builder: (context, node, _) => Pressable(
        source: source,
        focusNode: node,
        role: PressRole.link,
        target: false,
        // A press on the current destination changes nothing, thus it has no moment.
        moment: current ? null : MonoMoment.select,
        onPressed: destination.enabled ? onPressed : null,
        onFocusChange: scrolls ? (hasFocus) => _focusChanged(hasFocus: hasFocus) : null,
        label: joinSpoken(context, [destination.label, badge]),
        value: value,
        hint: destination.enabled ? null : destination.disabledReason ?? words.commonDisabled,
        selected: current,
        builder: builder,
      ),
    );
  }

  void _focusChanged({required bool hasFocus}) {
    if (!hasFocus || !LastInput.isKey) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _show();
    });
  }

  /// Scrolls the bar with no motion until the control and its focus ring show, out of the safe areas.
  void _show({bool onlyBar = false}) => bringIntoView(
    context,
    margin: context.mono.space.x2 + MediaQuery.viewPaddingOf(context).top,
    animate: false,
    onlyNearest: onlyBar,
  );
}

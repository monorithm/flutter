import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/destination.dart';
import '../../base/destination_control.dart';
import '../../base/directed_text.dart';
import '../../base/navigation_bar.dart';
import '../../base/text_style.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'sidebar_item.dart';

/// The main navigation of a wide window: the destinations in groups, at the start side of the content.
///
/// Show it in a window of 1024 px or more. An app shell does it, and it shows a rail or a tab bar in a smaller window.
///
/// ```dart
/// MonoSidebar(
///   label: 'Main',
///   currentIndex: index,
///   onSelected: (index) => setState(() => this.index = index),
///   groups: const [
///     MonoDestinationGroup(
///       label: 'Sell',
///       destinations: [
///         MonoDestination(label: 'Overview', icon: MonoIcon(MonoIcons.chart)),
///         MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.box), count: 12),
///       ],
///     ),
///   ],
/// )
/// ```
class MonoSidebar extends StatefulWidget {
  /// Makes the bar. Give it a height, for example the one of the window.
  const MonoSidebar({
    super.key,
    required this.label,
    required this.groups,
    required this.currentIndex,
    required this.onSelected,
    this.onReselected,
    this.maxCount = 99,
    this.footer,
  });

  /// The name of the navigation for a screen reader, for example Main.
  final String label;

  /// The groups of the destinations. Each destination has a different [MonoDestination.id], also in different groups.
  final List<MonoDestinationGroup> groups;

  /// The index of the current destination. The first destination of the first group has the index 0, and the count continues in
  /// the next groups.
  final int currentIndex;

  /// Called with the index of the destination that the user selects. The moment select comes first.
  final ValueChanged<int> onSelected;

  /// Called for a press on the current destination: show its first level again. With no [onReselected], the bar calls
  /// [onSelected], thus the user can always go back from a detail screen.
  final ValueChanged<int>? onReselected;

  /// The largest count that shows. A larger count shows the maximum and a plus sign.
  final int maxCount;

  /// A part below the groups, at the bottom edge, for example a link to the help.
  final Widget? footer;

  @override
  State<MonoSidebar> createState() => _MonoSidebarState();
}

class _MonoSidebarState extends State<MonoSidebar> {
  /// The keys of the destinations, by their ids. Thus a destination that goes to a different group keeps the focus.
  final Map<String, GlobalKey> _keys = {};

  List<MonoDestination> get _destinations => [for (final group in widget.groups) ...group.destinations];

  @override
  void didUpdateWidget(MonoSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ids = {for (final destination in _destinations) destination.id};
    _keys.removeWhere((id, _) => !ids.contains(id));
  }

  @override
  Widget build(BuildContext context) {
    assert(hasDifferentIds('MonoSidebar', _destinations));
    final mono = context.mono;
    final geometry = SidebarGeometry(mono);
    // A release build has no assertion, and one key at two places stops the app. The second destination then has no key.
    final used = <String>{};
    var index = 0;
    final parts = <Widget>[
      for (final (place, group) in widget.groups.indexed) ...[
        if (place > 0) SizedBox(height: geometry.groupGap),
        // Two groups can have the same label, and a label can change.
        _Group(
          key: ValueKey(place),
          label: group.label,
          children: [
            for (final destination in group.destinations)
              _item(destination, index++, key: used.add(destination.id) ? _keys[destination.id] ??= GlobalKey() : null),
          ],
        ),
      ],
    ];
    return NavigationSide(
      label: widget.label,
      // A long word stays on one line, also with a larger text.
      width: math.max(mono.size.sidebar, barScalerOf(context).scale(geometry.widthText)),
      line: geometry.line,
      padding: EdgeInsets.symmetric(horizontal: geometry.paddingInline, vertical: geometry.paddingBlock),
      footer: widget.footer == null
          ? null
          : Padding(
              padding: EdgeInsetsDirectional.only(top: geometry.groupGap),
              child: widget.footer,
            ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: parts),
    );
  }

  Widget _item(MonoDestination destination, int index, {required Key? key}) => Semantics(
    key: key,
    role: SemanticsRole.listItem,
    container: true,
    explicitChildNodes: true,
    child: SidebarItem(
      destination: destination,
      current: index == widget.currentIndex,
      maxCount: widget.maxCount,
      onPressed: () =>
          index == widget.currentIndex ? (widget.onReselected ?? widget.onSelected)(index) : widget.onSelected(index),
    ),
  );
}

class _Group extends StatelessWidget {
  const _Group({super.key, required this.label, required this.children});

  final String? label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = SidebarGeometry(mono);
    return Semantics(
      role: SemanticsRole.list,
      container: true,
      explicitChildNodes: true,
      label: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: geometry.destinationGap,
        children: [
          if (label case final label?)
            // The name of the list tells it.
            ExcludeSemantics(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: geometry.groupLabelHeight),
                child: Padding(
                  padding: EdgeInsetsDirectional.only(start: geometry.destinationPadding),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    heightFactor: 1,
                    child: DirectedText(
                      label,
                      style: textStyleOf(context, MonoTextSize.caption, color: mono.color.fgMuted),
                    ),
                  ),
                ),
              ),
            ),
          ...children,
        ],
      ),
    );
  }
}

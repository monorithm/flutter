import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'bar_text.dart';
import 'roving.dart';

/// The frame of a sidebar and of a navigation rail: a landmark with a name, a fill, a line at the end side, and a list that
/// scrolls when it is higher than the window.
///
/// It adds the safe areas at the start side, at the top, and at the bottom.
class NavigationSide extends StatelessWidget {
  /// Makes the bar.
  const NavigationSide({
    super.key,
    required this.label,
    required this.width,
    required this.line,
    required this.padding,
    this.showsScrollbar = true,
    this.footer,
    required this.child,
  });

  /// The name of the navigation for a screen reader.
  final String label;

  /// The width with the line, without the safe area.
  final double width;

  /// The width of the line.
  final double line;

  /// The space around the destinations, in the part that scrolls.
  final EdgeInsetsGeometry padding;

  /// False: a scroll bar takes no space from the destinations.
  final bool showsScrollbar;

  /// A part at the bottom edge.
  final Widget? footer;

  /// The destinations.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final safe = MediaQuery.viewPaddingOf(context);
    final isLtr = Directionality.of(context) == TextDirection.ltr;
    final start = isLtr ? safe.left : safe.right;
    final space = padding.add(EdgeInsets.only(top: safe.top, bottom: safe.bottom));
    return Semantics(
      role: SemanticsRole.navigation,
      container: true,
      explicitChildNodes: true,
      label: label,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: mono.color.bg,
          border: BorderDirectional(
            end: BorderSide(color: mono.color.lineSubtle, width: line),
          ),
        ),
        child: Padding(
          padding: EdgeInsetsDirectional.only(start: start, end: line),
          child: SizedBox(
            width: width - line,
            child: BarText(
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(scrollbars: showsScrollbar),
                child: RovingGroup(
                  movesByKey: false,
                  returnsToSelected: true,
                  // Its own list: a press on the status bar of an iPhone scrolls the page, and not the navigation.
                  child: CustomScrollView(
                    primary: false,
                    slivers: [
                      if (footer == null)
                        SliverToBoxAdapter(
                          child: Padding(padding: space, child: child),
                        )
                      else
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Padding(
                            padding: space,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [child, footer!],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

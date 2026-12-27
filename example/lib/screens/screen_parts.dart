import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

/// The column of a screen with its own app bar. In a wide window, it is narrow and at the center.
class ScreenColumn extends StatelessWidget {
  const ScreenColumn({super.key, required this.child});

  final Widget child;

  static const double _maxWidth = 560;

  /// The margin at each side in [width].
  static double marginOf(BuildContext context, double width) =>
      math.max(MonoWindow.of(context).pageMargin, (width - _maxWidth) / 2);

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    return Padding(
      padding: EdgeInsets.only(left: safe.left, right: safe.right),
      child: MediaQuery.removePadding(
        context: context,
        removeLeft: true,
        removeRight: true,
        child: LayoutBuilder(
          builder: (context, constraints) => Padding(
            padding: EdgeInsets.symmetric(horizontal: marginOf(context, constraints.maxWidth)),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// The body of a screen with its own app bar: the content scrolls, and [bar] stays above the keyboard. In a wide window, the
/// content stays in a narrow column at the center.
class ScreenBody extends StatelessWidget {
  const ScreenBody({super.key, required this.children, this.bar, this.gap});

  final List<Widget> children;
  final MonoActionBar? bar;
  final double? gap;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final content = LayoutBuilder(
      builder: (context, constraints) {
        final side = ScreenColumn.marginOf(context, constraints.maxWidth);
        return Padding(
          padding: EdgeInsets.symmetric(vertical: mono.space.x4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: gap ?? mono.space.x5,
            children: [
              for (final child in children)
                Padding(
                  // A row has a margin of its own, thus its content aligns with the other content.
                  padding: EdgeInsets.symmetric(horizontal: child is MonoList ? side - mono.space.x4 : side),
                  child: child,
                ),
            ],
          ),
        );
      },
    );
    if (bar case final bar?) return MonoActionBarView(bar: bar, child: content);
    return SingleChildScrollView(
      primary: true,
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: content,
    );
  }
}

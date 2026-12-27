import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

/// The column of a screen with its own app bar. In a wide window, it is narrow and at the center.
class ScreenColumn extends StatelessWidget {
  const ScreenColumn({super.key, required this.child});

  final Widget child;

  static const double _maxWidth = 560;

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
            padding: EdgeInsets.symmetric(
              horizontal: math.max(MonoWindow.of(context).pageMargin, (constraints.maxWidth - _maxWidth) / 2),
            ),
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
    final content = Padding(
      padding: EdgeInsets.symmetric(vertical: mono.space.x4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap ?? mono.space.x5, children: children),
    );
    return ScreenColumn(
      child: switch (bar) {
        final bar? => MonoActionBarView(flush: true, bar: bar, child: content),
        null => SingleChildScrollView(
          primary: true,
          padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
          child: content,
        ),
      },
    );
  }
}

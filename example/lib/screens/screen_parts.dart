import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

/// The body of a screen: the content scrolls, and [footer] stays above the keyboard. On a wide window, the two stay in a
/// narrow column at the center.
class ScreenBody extends StatelessWidget {
  const ScreenBody({super.key, required this.children, this.footer, this.gap});

  final List<Widget> children;
  final Widget? footer;
  final double? gap;

  static const double _maxWidth = 560;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final margin = MonoWindow.of(context).pageMargin;
    final media = MediaQuery.of(context);
    final bottom = math.max(media.padding.bottom, media.viewInsets.bottom);
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.max(margin, (constraints.maxWidth - _maxWidth) / 2);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                primary: true,
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.only(top: mono.space.x4, bottom: mono.space.x6 + (footer == null ? bottom : 0)),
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
              ),
            ),
            if (footer case final footer?)
              Padding(padding: EdgeInsets.fromLTRB(side, mono.space.x3, side, bottom + mono.space.x4), child: footer),
          ],
        );
      },
    );
  }
}

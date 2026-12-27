import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';

/// The scroll of the design: the physics of the platform, a thin scrollbar on a computer, and no color at the end of a list.
class MonoScrollBehavior extends ScrollBehavior {
  /// Makes the behavior.
  const MonoScrollBehavior();

  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) =>
      switch (getPlatform(context)) {
        TargetPlatform.android ||
        TargetPlatform.fuchsia => StretchingOverscrollIndicator(axisDirection: details.direction, child: child),
        _ => child,
      };

  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) {
    final isComputer = switch (getPlatform(context)) {
      TargetPlatform.linux || TargetPlatform.macOS || TargetPlatform.windows => true,
      _ => false,
    };
    if (!isComputer || axisDirectionToAxis(details.direction) == Axis.horizontal) return child;
    final color = context.mono.color.lineStrong;
    return RawScrollbar(
      controller: details.controller,
      thumbColor: color,
      thickness: 6,
      radius: const Radius.circular(3),
      crossAxisMargin: 2,
      mainAxisMargin: 2,
      child: child,
    );
  }
}

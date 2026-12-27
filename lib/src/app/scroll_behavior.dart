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
    return ThinScrollbar(controller: details.controller, child: child);
  }
}

/// The thin scrollbar of a computer. A list gets it from [MonoScrollBehavior]. A part that scrolls in the two directions adds
/// the horizontal one.
class ThinScrollbar extends StatelessWidget {
  /// Shows a scrollbar for [axis] at the edge of [child].
  const ThinScrollbar({
    super.key,
    this.controller,
    this.axis = Axis.vertical,
    this.always = false,
    required this.child,
  });

  /// The controller of the scroll view.
  final ScrollController? controller;

  /// The direction of the scroll.
  final Axis axis;

  /// True: the scrollbar also shows at rest, while the content does not fit. It then needs the [controller].
  final bool always;

  /// The scroll view.
  final Widget child;

  @override
  Widget build(BuildContext context) => RawScrollbar(
    controller: controller,
    thumbVisibility: always,
    notificationPredicate: (message) => message.depth == 0 && message.metrics.axis == axis,
    thumbColor: context.mono.color.lineStrong,
    thickness: 6,
    radius: const Radius.circular(3),
    crossAxisMargin: 2,
    mainAxisMargin: 2,
    child: child,
  );
}

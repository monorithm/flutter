import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'shell_focus.dart';

/// Puts the bars of an app shell at the edges of the window, and the content between them.
class ShellLayout extends MultiChildLayoutDelegate {
  /// Makes the layout.
  ShellLayout({required this.direction, required this.isTyping, required this.skip});

  /// The direction of the layout.
  final TextDirection direction;

  /// True while the keyboard of the device is open. It covers the tab bar, and the content goes to the bottom edge of the
  /// window. Thus each part of the content knows how much of it the keyboard covers.
  final bool isTyping;

  /// The place of the link that goes to the content, from the start edge.
  final Offset skip;

  @override
  void performLayout(Size size) {
    final isLtr = direction == TextDirection.ltr;
    final across = BoxConstraints(minWidth: size.width, maxWidth: size.width, maxHeight: size.height);
    var top = 0.0, bottom = 0.0, side = 0.0;
    if (hasChild(ShellPart.header)) {
      top = layoutChild(ShellPart.header, across).height;
      positionChild(ShellPart.header, Offset.zero);
    }
    if (hasChild(ShellPart.tabBar)) {
      bottom = layoutChild(ShellPart.tabBar, across).height;
      positionChild(ShellPart.tabBar, Offset(0, size.height - bottom));
    }
    if (hasChild(ShellPart.navigation)) {
      final height = math.max(0.0, size.height - top);
      side = layoutChild(
        ShellPart.navigation,
        BoxConstraints(maxWidth: size.width, minHeight: height, maxHeight: height),
      ).width;
      positionChild(ShellPart.navigation, Offset(isLtr ? 0 : size.width - side, top));
    }
    layoutChild(
      ShellPart.content,
      BoxConstraints.tight(
        Size(math.max(0, size.width - side), math.max(0, size.height - top - (isTyping ? 0 : bottom))),
      ),
    );
    positionChild(ShellPart.content, Offset(isLtr ? side : 0, top));
    final link = layoutChild(
      ShellPart.skip,
      BoxConstraints.loose(Size(math.max(0, size.width - 2 * skip.dx), size.height)),
    );
    positionChild(ShellPart.skip, Offset(isLtr ? skip.dx : size.width - skip.dx - link.width, skip.dy));
  }

  @override
  bool shouldRelayout(ShellLayout oldDelegate) =>
      direction != oldDelegate.direction || isTyping != oldDelegate.isTyping || skip != oldDelegate.skip;
}

/// A wheel or a trackpad on a bar with nothing to scroll moves the content next to it, as on a web page.
class ScrollRelay extends StatefulWidget {
  /// Relays from the bar in [child] to [content].
  const ScrollRelay({super.key, required this.content, required this.child});

  /// The content that scrolls.
  final GlobalKey content;

  /// The bar.
  final Widget child;

  @override
  State<ScrollRelay> createState() => _ScrollRelayState();
}

class _ScrollRelayState extends State<ScrollRelay> {
  bool _scrolls = false;

  void _relay(PointerEvent event) {
    final box = widget.content.currentContext?.findRenderObject();
    if (_scrolls || box is! RenderBox || !box.hasSize) return;
    // The content gets the event at its center. No event of this type is a press.
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, box.localToGlobal(box.size.center(Offset.zero)), event.viewId);
    for (final entry in result.path) {
      entry.target.handleEvent(event.transformed(entry.transform), entry);
      if (entry.target == box) break;
    }
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollMetricsNotification>(
    onNotification: (notification) {
      _scrolls = notification.metrics.maxScrollExtent > notification.metrics.minScrollExtent;
      return false;
    },
    child: Listener(onPointerSignal: _relay, onPointerPanZoomStart: _relay, child: widget.child),
  );
}

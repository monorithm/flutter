import 'package:flutter/widgets.dart';

import '../base/motion.dart';
import '../theme/mono_theme.dart';
import 'open_surfaces.dart';
import 'page_shown.dart';

/// Scrolls the main list of the page around [context] to its start.
void scrollPageToTop(BuildContext context) {
  final scroll = PrimaryScrollController.maybeOf(context);
  if (scroll == null || !scroll.hasClients || scroll.positions.length > 1) return;
  scrollToStart(context, scroll.position);
}

/// Scrolls the view of [position] to its start.
void scrollToStart(BuildContext context, ScrollPosition position) {
  final start = position.minScrollExtent;
  if (reducedMotionOf(context)) {
    position.jumpTo(start);
  } else {
    final mono = context.mono;
    position.animateTo(start, duration: travelTime(mono, position.pixels - start), curve: mono.easing.easeOut);
  }
}

/// Scrolls the main list of a page to its start when the user presses the status bar of an iPhone.
///
/// The main list is the one of the [PrimaryScrollController], for example a vertical list with no controller of its own.
/// While a sheet, a menu, or a different surface is open, the page stays where it is.
class StatusBarTap extends StatefulWidget {
  /// Adds the behavior to [child].
  const StatusBarTap({super.key, required this.child});

  /// The page.
  final Widget child;

  @override
  State<StatusBarTap> createState() => _StatusBarTapState();
}

class _StatusBarTapState extends State<StatusBarTap> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void handleStatusBarTap() {
    if (OpenSurfaces.any || !isPageShown(context)) return;
    scrollPageToTop(context);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/shell_scope.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';

/// The content of a screen: it scrolls, it has the margins of the window, and it is never wider than 1200 px.
///
/// The margin at each side is 16 px, 24 px from 768 px, and 40 px from 1024 px. Use it in the content of a [MonoAppShell], or
/// in a page with no app shell. A screen that needs the full space, for example a map, does not use it.
///
/// ```dart
/// MonoPageBody(
///   child: Column(
///     crossAxisAlignment: CrossAxisAlignment.stretch,
///     children: [MonoPageHead(title: 'Orders'), OrderList()],
///   ),
/// )
/// ```
class MonoPageBody extends StatelessWidget {
  /// Shows one widget that scrolls.
  const MonoPageBody({super.key, required Widget this.child, this.controller}) : slivers = null;

  /// Shows slivers, for example a long list that builds its rows while the user scrolls.
  const MonoPageBody.slivers({super.key, required List<Widget> this.slivers, this.controller}) : child = null;

  /// The content.
  final Widget? child;

  /// The slivers, one below the other.
  final List<Widget>? slivers;

  /// The controller of the scroll. The default is the one of the page, thus a press on the status bar of an iPhone goes to the
  /// top.
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = AppShellGeometry(mono);
    final window = MonoWindow.of(context);
    final safe = MediaQuery.viewPaddingOf(context);
    final bottom = math.max(safe.bottom, MediaQuery.viewInsetsOf(context).bottom);
    final isBelowPhoneBar = window.layout == MonoLayout.phone && (ShellScope.maybeOf(context)?.hasPhoneBar ?? true);
    return LayoutBuilder(
      builder: (context, constraints) {
        final free = constraints.maxWidth - safe.left - safe.right;
        final side = window.pageMargin + math.max(0, (free - mono.size.contentMaxWidth) / 2);
        return CustomScrollView(
          controller: controller,
          primary: controller == null,
          slivers: [
            SliverPadding(
              // ignore-rule: sides of the device
              padding: EdgeInsets.fromLTRB(
                safe.left + side,
                safe.top + (isBelowPhoneBar ? mono.space.x4 : geometry.contentPaddingStart),
                safe.right + side,
                bottom + geometry.contentPaddingEnd,
              ),
              sliver: child == null ? SliverMainAxisGroup(slivers: slivers!) : SliverToBoxAdapter(child: child),
            ),
          ],
        );
      },
    );
  }
}

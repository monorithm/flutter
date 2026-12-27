import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/shell_scope.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../app_bar/app_bar.dart';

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
  const MonoPageBody({super.key, required Widget this.child, this.appBar, this.controller}) : slivers = null;

  /// Shows slivers, for example a long list that builds its rows while the user scrolls.
  const MonoPageBody.slivers({super.key, required List<Widget> this.slivers, this.appBar, this.controller})
    : child = null;

  /// The content.
  final Widget? child;

  /// The slivers, one below the other.
  final List<Widget>? slivers;

  /// The app bar of the page, for example a [MonoAppBar.detail]. It stays above the content, and it has the space of the status
  /// bar. Do not put the bar and the body into a column: the space of the status bar is then there two times.
  ///
  /// Give the [MonoAppBar] itself, not a widget that builds it. Else a [MonoPageHead] does not know that the bar has the title.
  final Widget? appBar;

  /// The controller of the scroll. The default is the one of the page, thus a press on the status bar of an iPhone goes to the
  /// top.
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = AppShellGeometry(mono);
    final window = MonoWindow.of(context);
    final appBar = this.appBar;
    final all = MediaQuery.viewPaddingOf(context);
    final safe = appBar == null ? all : all.copyWith(top: 0);
    final bottom = math.max(safe.bottom, MediaQuery.viewInsetsOf(context).bottom);
    final isBelowPhoneBar =
        window.layout == MonoLayout.phone && (appBar != null || (PageBarScope.maybeOf(context)?.hasPhoneBar ?? true));
    final body = LayoutBuilder(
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
    if (appBar == null) return body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        appBar,
        Expanded(
          child: MediaQuery.removeViewPadding(
            context: context,
            removeTop: true,
            child: PageBarScope(
              hasPhoneBar: true,
              hasTitle: appBar is MonoAppBar && appBar.hasMainHeading,
              child: body,
            ),
          ),
        ),
      ],
    );
  }
}

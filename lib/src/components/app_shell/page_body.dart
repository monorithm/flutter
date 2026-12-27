import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/over_margin.dart';
import '../../base/shell_scope.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../action_bar/action_bar.dart';
import '../action_bar/action_bar_view.dart';
import '../app_bar/app_bar.dart';
import 'page_head.dart';

/// The content of a screen: it scrolls, it has the margins of the window, and it is never wider than 1200 px.
///
/// The margin at each side is 16 px, 24 px from 768 px, and 40 px from 1024 px. In a window less than 768 px wide, the photo of a
/// `MonoGallery` goes over the margin to the two edges. Use it in the content of a [MonoAppShell], or in a page with no app
/// shell. A screen that needs the full space, for example a map, does not use it.
///
/// ```dart
/// MonoPageBody(
///   head: MonoPageHead(title: 'Orders', actions: [ExportButton()]),
///   child: OrderList(),
/// )
/// ```
///
/// A page with its own app bar and with its actions at the bottom edge, for example the page of a product:
///
/// ```dart
/// MonoPageBody(
///   appBar: const MonoAppBar.detail(title: 'Woven bag'),
///   actionBar: MonoActionBar(
///     primary: MonoButton(onPressed: buy, variant: MonoButtonVariant.primary, child: const Text('Buy')),
///   ),
///   maxWidth: context.mono.size.formMaxWidth,
///   child: const ProductDetails(),
/// )
/// ```
class MonoPageBody extends StatelessWidget {
  /// Shows one widget that scrolls.
  const MonoPageBody({
    super.key,
    required Widget this.child,
    this.appBar,
    this.head,
    this.actionBar,
    this.maxWidth,
    this.scrolls = true,
    this.controller,
  }) : slivers = null,
       assert(scrolls || actionBar == null, 'With an action bar, the body scrolls. Set scrolls to true.'),
       assert(
         scrolls || controller == null,
         'With scrolls set to false, give the controller to the scroll view of the child.',
       );

  /// Shows slivers, for example a long list that builds its rows while the user scrolls.
  const MonoPageBody.slivers({
    super.key,
    required List<Widget> this.slivers,
    this.appBar,
    this.head,
    this.actionBar,
    this.maxWidth,
    this.controller,
  }) : child = null,
       scrolls = true;

  /// The content.
  final Widget? child;

  /// The slivers, one below the other.
  final List<Widget>? slivers;

  /// The app bar of the page, for example a [MonoAppBar.detail]. It stays above the content, and it has the space of the status
  /// bar. Do not put the bar and the body into a column: the space of the status bar is then there two times.
  ///
  /// Give the [MonoAppBar] itself, not a widget that builds it. Else a [MonoPageHead] does not know that the bar has the title.
  ///
  /// In a window of 768 px or more, the title, Back, and the actions of the bar are in line with the content.
  final Widget? appBar;

  /// The head of the page: the title, one line of text, and the actions. It scrolls with the content, and the content starts
  /// below it with the correct space. When the app bar of a phone has the title, a head with only a title takes no space.
  final MonoPageHead? head;

  /// The actions of the page. They stay at the bottom edge, above the on-screen keyboard, in line with the content.
  final MonoActionBar? actionBar;

  /// The largest width of the content and of the actions, for example `context.mono.size.formMaxWidth` for a form or a text. The
  /// column is in the middle of a wide window. The default is 1200 px.
  final double? maxWidth;

  /// False: [child] has its own scroll view, for example a `MonoForm`. The page then gives only the app bar and the margins at the
  /// sides.
  final bool scrolls;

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
    final isPhone = window.layout == MonoLayout.phone;
    final isBelowPhoneBar = isPhone && (appBar != null || (PageBarScope.maybeOf(context)?.hasPhoneBar ?? true));
    final head = switch (this.head) {
      null => null,
      final head => _HeadWithSpace(head: head, space: isPhone ? mono.space.x4 : mono.space.x6),
    };

    Widget body(double side) {
      final sides = EdgeInsets.only(
        left: safe.left + side,
        right: safe.right + side,
      ); // ignore-rule: sides of the device
      final block = EdgeInsets.only(
        top: safe.top + (isBelowPhoneBar ? mono.space.x4 : geometry.contentPaddingStart),
        bottom: geometry.contentPaddingEnd,
      );
      if (!scrolls) {
        return PagePadding(
          padding: sides,
          child: head == null
              ? child
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(top: block.top),
                      child: head,
                    ),
                    Expanded(child: child!),
                  ],
                ),
        );
      }
      final content = child == null ? null : SliverToBoxAdapter(child: child);
      final sliver = head == null && content != null
          ? content
          : SliverMainAxisGroup(
              slivers: [
                if (head != null) SliverToBoxAdapter(child: head),
                if (content == null) ...slivers! else content,
              ],
            );
      if (actionBar case final bar?) {
        return PageActionBarView(
          bar: bar,
          sides: sides,
          controller: controller ?? PrimaryScrollController.maybeOf(context),
          slivers: [SliverPagePadding(padding: sides + block, sliver: sliver)],
        );
      }
      return CustomScrollView(
        controller: controller,
        primary: controller == null,
        slivers: [
          SliverPagePadding(
            padding: sides + block + EdgeInsets.only(bottom: bottom),
            sliver: sliver,
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final free = constraints.maxWidth - safe.left - safe.right;
        final side = switch (maxWidth) {
          null => window.pageMargin + math.max(0.0, (free - mono.size.contentMaxWidth) / 2),
          final width => math.max(window.pageMargin, (free - width) / 2),
        };
        final page = PageMargin(side: side, width: free - 2 * side, child: body(side));
        if (appBar == null) return page;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            isPhone ? appBar : BarMargin(side: side, child: appBar),
            Expanded(
              child: MediaQuery.removeViewPadding(
                context: context,
                removeTop: true,
                child: PageBarScope(
                  hasPhoneBar: true,
                  hasTitle: appBar is MonoAppBar && appBar.hasMainHeading,
                  child: page,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The head of a page and the space below it. With no head on the screen, there is no space.
class _HeadWithSpace extends StatelessWidget {
  const _HeadWithSpace({required this.head, required this.space});

  final MonoPageHead head;
  final double space;

  @override
  Widget build(BuildContext context) => head.showsIn(context)
      ? Padding(
          padding: EdgeInsets.only(bottom: space),
          child: head,
        )
      : head;
}

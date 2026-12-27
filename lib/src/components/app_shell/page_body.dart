import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/bar_facts.dart';
import '../../base/over_margin.dart';
import '../../base/shell_scope.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../action_bar/action_bar.dart';
import '../action_bar/action_bar_view.dart';
import '../app_bar/app_bar.dart';
import 'fixed_head.dart';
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
class MonoPageBody extends StatefulWidget {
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
  /// From 768 px, the bar does not show when the last level of the `MonoBreadcrumb` in the header of the [MonoAppShell] has the
  /// same text as the title of the [head]: the breadcrumb is the way back, and the head has the title. Thus give the actions of
  /// the bar also to the head. With no level for this page in the breadcrumb, the bar with Back shows.
  ///
  /// This is only for a detail page of [MonoAppShell.router]. A page of [MonoAppShell.openDetail] keeps its bar, because the
  /// header does not know the page. Thus give it no head with the same title and actions.
  ///
  /// In a window of 768 px or more, the title, Back, and the actions of the bar are in line with the content.
  final Widget? appBar;

  /// The head of the page: the title, one line of text, and the actions. It scrolls with the content, and the content starts
  /// below it with the correct space. When the app bar of a phone has the title, a head with only a title takes no space.
  ///
  /// With [scrolls] set to false, the head stays at the top edge. While the on-screen keyboard leaves too little space for a
  /// text field below it, the head does not show.
  final MonoPageHead? head;

  /// The actions of the page. They stay at the bottom edge, above the on-screen keyboard, in line with the content.
  final MonoActionBar? actionBar;

  /// The largest width of the content and of the actions, for example `context.mono.size.formMaxWidth` for a form or a text. The
  /// column is in the middle of a wide window. The default is 1200 px.
  final double? maxWidth;

  /// False: [child] has its own scroll view, for example a `MonoForm`. The page then gives only the app bar, a [head] that stays,
  /// and the margins at the sides.
  ///
  /// For a form with a [head] that scrolls, keep the default, and give the page a `MonoForm` with `scrolls: false`.
  final bool scrolls;

  /// The controller of the scroll. The default is the one of the page, thus a press on the status bar of an iPhone goes to the
  /// top.
  final ScrollController? controller;

  @override
  State<MonoPageBody> createState() => _MonoPageBodyState();
}

class _MonoPageBodyState extends State<MonoPageBody> {
  /// The scroll view and the content are the same ones in each form of the page: with and without an app bar, a head, and an
  /// action bar. Thus a field keeps its text and its focus when the app gives a part to the page, or takes it away.
  final GlobalKey _view = GlobalKey();
  final GlobalKey _content = GlobalKey();

  /// True when the breadcrumb of the shell names this page.
  bool? _isInPath;

  static bool _didTellTwoBars = false;

  /// Tells the developer one time that two bars show, one above the other.
  static bool _tellsTwoBars(PageBarScope? scope) {
    if (_didTellTwoBars || !(scope?.hasDetailBar ?? false)) return true;
    _didTellTwoBars = true;
    debugPrint(
      'On a phone, a detail page shows two bars: the phoneHeader of the MonoAppShell, and the appBar of its MonoPageBody. '
      'Give the shell no phoneHeader while the detail page is open, for example: '
      "phoneHeader: order == null ? const MonoAppBar.primary(title: 'Orders') : null",
    );
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final MonoPageBody(:actionBar, :child, :slivers, :maxWidth, :scrolls, :controller) = widget;
    final mono = context.mono;
    final geometry = AppShellGeometry(mono);
    final window = MonoWindow.of(context);
    final isPhone = window.layout == MonoLayout.phone;
    final scope = PageBarScope.maybeOf(context);
    assert(widget.appBar == null || !isPhone || _tellsTwoBars(scope));
    // The breadcrumb of the shell names this page: it is the way back, and the head has the title and the actions. While a page
    // comes or goes, the breadcrumb names a different one, and the bar of the page that is not the current one does not change.
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    final title = widget.head?.title;
    final isInPath = _isInPath = isCurrent || _isInPath == null ? title != null && title == scope?.pathEnd : _isInPath!;
    final appBar = !isPhone && isInPath ? null : widget.appBar;
    final all = MediaQuery.viewPaddingOf(context);
    final safe = appBar == null ? all : all.copyWith(top: 0);
    // A bar of a different package that covers the page gives its height only as padding, for example with `extendBody`.
    final bottom = math.max(
      math.max(safe.bottom, MediaQuery.paddingOf(context).bottom),
      MediaQuery.viewInsetsOf(context).bottom,
    );
    final isBelowPhoneBar = isPhone && (appBar != null || (scope?.hasPhoneBar ?? true));
    final head = switch (widget.head) {
      null => null,
      final head => _HeadWithSpace(head: head, space: isPhone ? mono.space.x4 : mono.space.x6),
    };

    final content = child == null ? null : KeyedSubtree(key: _content, child: child);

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
              ? content
              : FixedHead(
                  head: Padding(
                    padding: EdgeInsets.only(top: block.top),
                    child: head,
                  ),
                  child: content!,
                ),
        );
      }
      final sliver = SliverMainAxisGroup(
        slivers: [
          // With a key, the content is not in the place of the head when the head goes away.
          if (head != null) SliverToBoxAdapter(key: const ValueKey('head'), child: head),
          if (content == null) ...slivers! else SliverToBoxAdapter(child: content),
        ],
      );
      final scroll = controller ?? PrimaryScrollController.maybeOf(context);
      if (actionBar case final bar?) {
        return PageActionBarView(
          bar: bar,
          sides: sides,
          contentKey: _view,
          controller: scroll,
          slivers: [SliverPagePadding(padding: sides + block, sliver: sliver)],
        );
      }
      return PageActionBarView.scrollView(
        key: _view,
        controller: scroll,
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
        return _BelowBar(
          // The same widgets in each window, thus Back keeps the focus when the width of the window changes.
          bar: BarMargin(side: isPhone ? null : side, child: appBar),
          child: page,
        );
      },
    );
  }
}

/// A page below its own app bar. The bar can be in a widget of the app, thus it tells itself if it has the title of the page.
class _BelowBar extends StatefulWidget {
  const _BelowBar({required this.bar, required this.child});

  final Widget bar;
  final Widget child;

  @override
  State<_BelowBar> createState() => _BelowBarState();
}

class _BelowBarState extends State<_BelowBar> {
  final BarFacts _facts = BarFacts();

  @override
  void dispose() {
    _facts.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      BarPlace(facts: _facts, child: widget.bar),
      Expanded(
        child: MediaQuery.removeViewPadding(
          context: context,
          removeTop: true,
          child: ListenableBuilder(
            listenable: _facts,
            builder: (context, child) =>
                PageBarScope(hasPhoneBar: true, hasTitle: _facts.hasMainHeading, child: child!),
            child: widget.child,
          ),
        ),
      ),
    ],
  );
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

import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/announcer.dart';
import '../../base/focus_after.dart';
import '../../base/in_view.dart';
import '../../base/kept_focus.dart';
import '../../base/last_input.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import 'page_window.dart';
import 'pagination_more.dart';
import 'pagination_pages.dart';

/// The end of a long list: the pages in a wide window, and a count with Load more on a phone.
///
/// The pages replace the items of the list, and Load more adds items to it. Thus the app has the two parts, and the width of
/// the window selects one: the pages from 768 px, and Load more below it. A list with only one way uses
/// [MonoPagination.pages] or [MonoPagination.loadMore].
///
/// ```dart
/// MonoPagination(
///   label: 'Pages of the orders',
///   page: page,
///   pageCount: 5,
///   onPageChanged: (page) => setState(() => this.page = page),
///   shown: orders.length,
///   total: 86,
///   loading: isLoading,
///   onLoadMore: loadMore,
/// )
/// ```
class MonoPagination extends StatefulWidget {
  /// Shows the pages or Load more, by the width of the window.
  const MonoPagination({
    super.key,
    this.label,
    required int this.page,
    required this.pageCount,
    required ValueChanged<int> this.onPageChanged,
    required int this.shown,
    required int this.total,
    required VoidCallback this.onLoadMore,
    this.loading = false,
    this.loadingLabel,
    this.countLabel,
  }) : _hasPages = true,
       _hasMore = true;

  /// Shows only the pages, in each window. On a phone that is too narrow for one line, the pages next to the current page do
  /// not show.
  const MonoPagination.pages({
    super.key,
    this.label,
    required int this.page,
    required this.pageCount,
    required ValueChanged<int> this.onPageChanged,
  }) : _hasPages = true,
       _hasMore = false,
       shown = null,
       total = null,
       onLoadMore = null,
       loading = false,
       loadingLabel = null,
       countLabel = null;

  /// Shows only the count and Load more, in each window.
  ///
  /// A server that gives a list part by part often does not know the total. Then give null for [total], and null for
  /// [onLoadMore] after the last part.
  const MonoPagination.loadMore({
    super.key,
    required int this.shown,
    required this.total,
    required this.onLoadMore,
    this.loading = false,
    this.loadingLabel,
    this.countLabel,
  }) : _hasPages = false,
       _hasMore = true,
       label = null,
       page = null,
       pageCount = null,
       onPageChanged = null;

  final bool _hasPages;
  final bool _hasMore;

  /// The name of the pages for a screen reader. The default is "Pagination".
  final String? label;

  /// The current page. The first page is 1. When the list becomes shorter, the last page replaces a page that is not there.
  final int? page;

  /// The number of the pages. While the app does not know it, for example during a load, give null: the last number then
  /// stays.
  final int? pageCount;

  /// Called with the page that the user selects. The moment select comes first.
  final ValueChanged<int>? onPageChanged;

  /// The number of the items that show.
  final int? shown;

  /// The number of all the items. Null in [MonoPagination.loadMore]: the app does not know it, and the count tells only how
  /// many items show.
  final int? total;

  /// Called for a press on Load more: add the items at the end of the list. Null in [MonoPagination.loadMore]: there are no
  /// more items, and the button goes away.
  final VoidCallback? onLoadMore;

  /// True while the items load. The button shows its activity, and it does not start again.
  final bool loading;

  /// The activity of the button for a screen reader, for example "Loading orders".
  final String? loadingLabel;

  /// Makes the text of the count from the two numbers in the format of the locale. The default is "20 of 86", and "20 shown"
  /// when the total is null.
  final String Function(String shown, String? total)? countLabel;

  @override
  State<MonoPagination> createState() => _MonoPaginationState();
}

class _MonoPaginationState extends State<MonoPagination> {
  final FocusNode _area = FocusNode(debugLabel: 'pagination', canRequestFocus: false, skipTraversal: true);
  final Map<PagePart, FocusNode> _nodes = {};
  late int? _pageCount = widget.pageCount;

  /// True when the place is too narrow for the pages next to the current page.
  bool _isShort = false;

  /// The node of a part. It stays while the part goes away and comes back.
  FocusNode _nodeOf(PagePart part) =>
      _nodes[part] ??= FocusNode(debugLabel: 'pagination $part', skipTraversal: part == PagePart.count);

  @override
  void didUpdateWidget(MonoPagination oldWidget) {
    super.didUpdateWidget(oldWidget);
    _pageCount = widget.pageCount ?? _pageCount;
    if (widget.shown != oldWidget.shown && _showsMore) announce(context, _count);
  }

  @override
  void dispose() {
    _area.dispose();
    for (final node in _nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  bool get _showsMore => widget._hasMore && (!widget._hasPages || MonoWindow.of(context).layout == MonoLayout.phone);

  String get _count {
    final formats = MonoFormats.of(context);
    final words = MonoLocalizations.of(context);
    final shown = formats.number(widget.shown!);
    final total = widget.total == null ? null : formats.number(widget.total!);
    return widget.countLabel?.call(shown, total) ??
        (total == null ? words.paginationShown(shown) : words.paginationCount(shown, total));
  }

  /// A part with the focus can go away. The focus then goes to the current page or to the count.
  void _keepFocus(int page) {
    final focused = FocusManager.instance.primaryFocus;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      bool shows(FocusNode? node) => node != null && (node.context?.mounted ?? false) && node.canRequestFocus;
      if (!mounted || shows(focused)) return;
      final next = [_nodes[PagePart.page(page)], _nodes[PagePart.count]].where(shows).firstOrNull;
      // With no part, the focus goes to a control near it.
      if (next == null) return;
      next.requestFocus();
      // After a touch, the page does not move: the user can read a different part of it.
      if (LastInput.isKey) bringIntoView(next.context!, animate: false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final showsMore = _showsMore;
    final count = _pageCount ?? 0;
    final page = (widget.page ?? 1).clamp(1, count < 1 ? 1 : count);
    if (_area.hasFocus) _keepFocus(page);
    if (!showsMore && count <= 1) return const SizedBox.shrink();
    final home = FocusHome.maybeOf(context);
    return FocusAfter(
      // A control of the same content, and not a destination of a bar next to it.
      accepts: home == null ? null : (node) => node.ancestors.contains(home),
      child: Focus(
        focusNode: _area,
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        child: showsMore
            ? PaginationMore(
                count: _count,
                isDone: widget.onLoadMore == null || widget.total != null && widget.shown! >= widget.total!,
                loading: widget.loading,
                loadingLabel: widget.loadingLabel,
                onLoadMore: widget.onLoadMore,
                nodeOf: _nodeOf,
              )
            : PaginationPages(
                label: widget.label ?? MonoLocalizations.of(context).paginationLabel,
                page: page,
                slots: pageWindow(page, count),
                // From 768 px, the pages next to the current page always show, and a row that is too wide has two lines.
                shortSlots: pageWindow(page, count, near: MonoWindow.of(context).layout != MonoLayout.phone),
                isShort: _isShort,
                onShort: (isShort) {
                  if (mounted && isShort != _isShort) setState(() => _isShort = isShort);
                },
                count: count,
                onPageChanged: widget.onPageChanged!,
                nodeOf: _nodeOf,
              ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Pagination', group: GalleryGroup.navigation, builder: (context) => const _Samples());

class _Samples extends StatefulWidget {
  const _Samples();

  @override
  State<_Samples> createState() => _SamplesState();
}

class _SamplesState extends State<_Samples> {
  static const _total = 86, _size = 20;

  int _page = 1;
  int _middle = 6;
  int _shown = _size;
  Timer? _load;

  @override
  void dispose() {
    _load?.cancel();
    super.dispose();
  }

  void _loadMore() => setState(() {
    _load = Timer(const Duration(milliseconds: 800), () {
      setState(() {
        _load = null;
        _shown = math.min(_shown + _size, _total);
      });
    });
  });

  static String _count(String shown, String? total) => '$shown of $total orders';

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'Automatic: pages from 768 px, Load more below it',
        children: [
          MonoPagination(
            label: 'Pages of the orders',
            page: _page,
            pageCount: (_total / _size).ceil(),
            onPageChanged: (page) => setState(() => _page = page),
            shown: _shown,
            total: _total,
            loading: _load != null,
            loadingLabel: 'Loading orders',
            countLabel: _count,
            onLoadMore: _loadMore,
          ),
        ],
      ),
      GallerySection(
        title: 'Pages',
        children: [
          MonoPagination.pages(
            label: 'Pages of the messages',
            page: _middle,
            pageCount: 12,
            onPageChanged: (page) => setState(() => _middle = page),
          ),
        ],
      ),
      GallerySection(
        title: 'Load more',
        children: [
          MonoPagination.loadMore(
            shown: _shown,
            total: _total,
            loading: _load != null,
            loadingLabel: 'Loading orders',
            countLabel: _count,
            onLoadMore: _loadMore,
          ),
        ],
      ),
    ],
  );
}

/// The pages that show: the first page, the last page, the current page, and the pages next to it. At an end of the list, three
/// pages show. Null is a gap of two or more pages. A gap of one page shows the page, because the sign is not shorter.
List<int?> pageWindow(int page, int count) {
  final near = page <= 1
      ? [1, 2, 3]
      : page >= count
      ? [count - 2, count - 1, count]
      : [page - 1, page, page + 1];
  final shown = {1, ...near, count}.where((page) => page >= 1 && page <= count).toList()..sort();
  return [
    for (final (index, page) in shown.indexed) ...[
      if (index > 0)
        ...switch (page - shown[index - 1]) {
          1 => const <int?>[],
          2 => [page - 1],
          _ => const [null],
        },
      page,
    ],
  ];
}

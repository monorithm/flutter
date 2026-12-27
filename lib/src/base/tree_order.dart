import 'package:flutter/widgets.dart';

/// Sorts [items] by their place in the tree, from the start of the page to its end. [placeOf] gives the element of an item.
///
/// The places on the screen do not give this sequence for a part that does not show: two closed panels are at the same place,
/// and a row that a lazy list keeps out of view has no place. Do not call it during a build.
List<T> inTreeOrder<T>(Iterable<T> items, BuildContext Function(T item) placeOf) {
  final places = <Element, List<T>>{};
  // Only the ancestors of the items are on the way from the root to them.
  final around = <Element>{};
  Element? root;
  for (final item in items) {
    final place = placeOf(item) as Element;
    (places[place] ??= []).add(item);
    var last = place;
    place.visitAncestorElements((element) {
      last = element;
      return around.add(element);
    });
    root ??= last;
  }
  final sorted = <T>[];
  void visit(Element element) {
    sorted.addAll(places[element] ?? const []);
    if (around.contains(element)) element.visitChildren(visit);
  }

  if (root != null) visit(root);
  return sorted;
}

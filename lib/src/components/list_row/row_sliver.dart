import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The rows of a lazy list. It also tells the place of a row that is out of the window.
class RowSliver extends SliverList {
  /// Makes the rows of [delegate].
  const RowSliver({super.key, required super.delegate});

  @override
  RenderSliverList createRenderObject(BuildContext context) =>
      RenderRowSliver(childManager: context as SliverMultiBoxAdaptorElement);
}

/// The render object of a [RowSliver].
class RenderRowSliver extends RenderSliverList {
  /// Makes the layout.
  RenderRowSliver({required super.childManager});

  /// The place of [child] in the list.
  ///
  /// The list keeps the row with the focus, also when it is out of the window. Flutter has an old place for this row, or null
  /// when the row moved. Thus its place comes from the mean height of the rows near the window.
  @override
  double? childScrollOffset(RenderObject child) {
    final data = child.parentData! as SliverMultiBoxAdaptorParentData;
    final (first, last) = (firstChild, lastChild);
    if (!data.keptAlive || first == null || last == null) return super.childScrollOffset(child);
    final (start, end) = (childScrollOffset(first), childScrollOffset(last));
    if (start == null || end == null) return super.childScrollOffset(child);
    final height = (end + paintExtentOf(last) - start) / (indexOf(last) - indexOf(first) + 1);
    return start + (data.index! - indexOf(first)) * height;
  }
}

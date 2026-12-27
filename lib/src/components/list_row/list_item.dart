import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import 'list_scope.dart';

/// An item of a list for a screen reader, with its place: the gap above an outline row, and the width of a plain row in a list
/// with `flush`.
class ListItem extends StatelessWidget {
  /// Puts [child] in the list.
  const ListItem({super.key, required this.isFirst, required this.child});

  /// True for the first item, which has no gap above it.
  final bool isFirst;

  /// The row, or a widget of the app around it.
  final Widget child;

  @override
  Widget build(BuildContext context) => _ItemPlace(
    gap: isFirst ? 0 : ListRowGeometry(context.mono).listGap,
    out: ListScope.outOf(context)?.resolve(Directionality.of(context)) ?? EdgeInsets.zero,
    child: Semantics(container: true, explicitChildNodes: true, role: SemanticsRole.listItem, child: child),
  );
}

class _ItemPlace extends SingleChildRenderObjectWidget {
  const _ItemPlace({required this.gap, required this.out, required super.child});

  final double gap;
  final EdgeInsets out;

  @override
  _RenderItemPlace createRenderObject(BuildContext context) => _RenderItemPlace(gap, out);

  @override
  void updateRenderObject(BuildContext context, _RenderItemPlace renderObject) => renderObject.update(gap, out);
}

class _RenderItemPlace extends RenderShiftedBox {
  _RenderItemPlace(this._gap, this._out) : super(null);

  double _gap;
  EdgeInsets _out;

  void update(double gap, EdgeInsets out) {
    if (gap == _gap && out == _out) return;
    _gap = gap;
    _out = out;
    markNeedsLayout();
  }

  /// The row can be in a widget of the app. Thus the layout looks for it.
  bool get _isOutline {
    bool? found;
    void visit(RenderObject child) {
      if (found != null) return;
      if (child is RenderRowMark) {
        found = child.isOutline;
      } else {
        child.visitChildren(visit);
      }
    }

    visitChildren(visit);
    return found ?? false;
  }

  (BoxConstraints, EdgeInsets) _placeIn(BoxConstraints constraints, {required bool isOutline}) => isOutline
      ? (constraints.deflate(EdgeInsets.only(top: _gap)), EdgeInsets.only(top: _gap))
      : (
          constraints.copyWith(
            minWidth: constraints.minWidth + _out.horizontal,
            maxWidth: constraints.maxWidth + _out.horizontal,
          ),
          -_out,
        );

  @override
  void performLayout() {
    final isOutline = _isOutline;
    _layoutChild(isOutline: isOutline);
    // A `LayoutBuilder` makes the row only in its layout.
    if (_isOutline != isOutline) _layoutChild(isOutline: !isOutline);
  }

  void _layoutChild({required bool isOutline}) {
    final (inner, space) = _placeIn(constraints, isOutline: isOutline);
    final child = this.child!..layout(inner, parentUsesSize: true);
    (child.parentData! as BoxParentData).offset = space.topLeft;
    size = constraints.constrain(space.inflateSize(child.size));
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final (inner, space) = _placeIn(constraints, isOutline: _isOutline);
    return constraints.constrain(space.inflateSize(child!.getDryLayout(inner)));
  }

  @override
  double? computeDryBaseline(covariant BoxConstraints constraints, TextBaseline baseline) {
    final (inner, space) = _placeIn(constraints, isOutline: _isOutline);
    final line = child!.getDryBaseline(inner, baseline);
    return line == null ? null : line + space.top;
  }

  double _widthOf(double Function(double height) widthOf, double height) =>
      widthOf(height) - (_isOutline ? 0 : _out.horizontal);

  double _heightOf(double Function(double width) heightOf, double width) =>
      _isOutline ? heightOf(width) + _gap : heightOf(width + _out.horizontal);

  @override
  double computeMinIntrinsicWidth(double height) => _widthOf(child!.getMinIntrinsicWidth, height);

  @override
  double computeMaxIntrinsicWidth(double height) => _widthOf(child!.getMaxIntrinsicWidth, height);

  @override
  double computeMinIntrinsicHeight(double width) => _heightOf(child!.getMinIntrinsicHeight, width);

  @override
  double computeMaxIntrinsicHeight(double width) => _heightOf(child!.getMaxIntrinsicHeight, width);
}

/// Tells the look of a row to its [ListItem].
class RowMark extends SingleChildRenderObjectWidget {
  /// Marks [child].
  const RowMark({super.key, required this.isOutline, required super.child});

  /// True for a row with an outline.
  final bool isOutline;

  @override
  RenderProxyBox createRenderObject(BuildContext context) => RenderRowMark(isOutline);

  @override
  void updateRenderObject(BuildContext context, covariant RenderRowMark renderObject) =>
      renderObject.isOutline = isOutline;
}

/// The render object of a [RowMark].
class RenderRowMark extends RenderProxyBox {
  /// Marks a row.
  RenderRowMark(this._isOutline);

  bool _isOutline;

  /// True for a row with an outline.
  bool get isOutline => _isOutline;
  set isOutline(bool value) {
    if (value == _isOutline) return;
    _isOutline = value;
    markNeedsLayout();
  }
}

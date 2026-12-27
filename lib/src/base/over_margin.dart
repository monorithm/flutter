import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'shell_scope.dart';

/// A part of a page that goes over the margin to the two edges of the page, for example a photo.
///
/// It does this only with the full width of the content, and when nothing in the page cuts it. In a card, in a column, or in a
/// scroll view that is in the page, it stays in its place. It never goes into the safe area of the device.
class OverMargin extends SingleChildRenderObjectWidget {
  /// Gives [child] the width of the page.
  const OverMargin({super.key, required this.enabled, required super.child});

  /// False: the part stays in its place.
  final bool enabled;

  PageMargin? _marginOf(BuildContext context) => enabled ? PageMargin.maybeOf(context) : null;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderOverMargin(_marginOf(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderOverMargin).margin = _marginOf(context);
}

class _RenderOverMargin extends RenderShiftedBox {
  _RenderOverMargin(this._margin) : super(null);

  PageMargin? _margin;
  set margin(PageMargin? value) {
    if (value?.side == _margin?.side && value?.width == _margin?.width) return;
    _margin = value;
    markNeedsLayout();
  }

  /// The distance that the part goes out at each side.
  double _out = 0;

  /// The way from a press in the margin to the content, while the page looks for the target of this press.
  double _way = 0;

  double _outFor(double width) {
    final margin = _margin;
    if (margin == null || (width - margin.width).abs() > 0.5) return 0;
    for (var around = parent; around != null; around = around.parent) {
      if (around is _PageEdge) return margin.side;
      if (_cuts(around)) return 0;
    }
    return 0;
  }

  static bool _cuts(RenderObject object) => switch (object) {
    RenderAbstractViewport() ||
    RenderClipRect() ||
    RenderClipRRect() ||
    RenderClipRSuperellipse() ||
    RenderClipOval() ||
    RenderClipPath() ||
    RenderPhysicalModel() ||
    RenderPhysicalShape() => true,
    _ => false,
  };

  BoxConstraints _inner(BoxConstraints constraints, double out) =>
      constraints.copyWith(minWidth: constraints.minWidth + 2 * out, maxWidth: constraints.maxWidth + 2 * out);

  Size _outer(BoxConstraints constraints, double out, Size child) =>
      constraints.constrain(Size(child.width - 2 * out, child.height));

  @override
  void performLayout() {
    final out = _out = _outFor(constraints.maxWidth);
    final child = this.child!..layout(_inner(constraints, out), parentUsesSize: true);
    (child.parentData! as BoxParentData).offset = Offset(-out, 0);
    size = _outer(constraints, out, child.size);
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final out = _outFor(constraints.maxWidth);
    return _outer(constraints, out, child!.getDryLayout(_inner(constraints, out)));
  }

  @override
  double? computeDryBaseline(covariant BoxConstraints constraints, TextBaseline baseline) =>
      child!.getDryBaseline(_inner(constraints, _outFor(constraints.maxWidth)), baseline);

  @override
  double computeMinIntrinsicHeight(double width) => child!.getMinIntrinsicHeight(width + 2 * _outFor(width));

  @override
  double computeMaxIntrinsicHeight(double width) => child!.getMaxIntrinsicHeight(width + 2 * _outFor(width));

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => result.addWithPaintOffset(
    offset: (child!.parentData! as BoxParentData).offset + Offset(_way, 0),
    position: position,
    hitTest: (result, position) => child!.hitTest(result, position: position),
  );

  /// Looks for the target of a press in the margin. [hit] looks at the nearest point of the content, and the part gets the
  /// place of the press.
  bool _take(double way, bool Function() hit) {
    if (way.abs() > _out + _inside) return false;
    _way = way;
    final isHit = hit();
    _way = 0;
    return isHit;
  }
}

/// The distance from the edge of the content to a point that is in it.
const double _inside = 0.01;

/// The render object with the margin of a page.
///
/// A box gives no press outside of its own size to its child. Thus a press in the margin goes to the nearest point of the
/// content, but only when an [OverMargin] is there.
abstract interface class _PageEdge {}

double _wayToContent(double x, double width, EdgeInsets margin) =>
    math.max(margin.left, math.min(x, width - margin.right - _inside)) - x;

bool _hitPart<R extends HitTestResult>(double way, R trial, R result, bool Function(R result) hit) {
  if (way == 0) return false;
  hit(trial);
  for (final HitTestEntry(:target) in trial.path) {
    if (target is _RenderOverMargin) return target._take(way, () => hit(result));
  }
  return false;
}

/// The margin around the slivers of a page. An [OverMargin] in them can go over it.
class SliverPagePadding extends SliverPadding {
  /// Puts [padding] around the sliver.
  const SliverPagePadding({super.key, required super.padding, required super.sliver});

  @override
  RenderSliverPadding createRenderObject(BuildContext context) =>
      _RenderSliverPagePadding(padding: padding, textDirection: Directionality.of(context));
}

class _RenderSliverPagePadding extends RenderSliverPadding implements _PageEdge {
  _RenderSliverPagePadding({required super.padding, super.textDirection});

  @override
  bool hitTest(SliverHitTestResult result, {required double mainAxisPosition, required double crossAxisPosition}) {
    final way = _wayToContent(crossAxisPosition, constraints.crossAxisExtent, resolvedPadding!);
    return _hitPart(
          way,
          SliverHitTestResult(),
          result,
          (result) => result.addWithAxisOffset(
            paintOffset: Offset(-way, 0),
            mainAxisOffset: 0,
            crossAxisOffset: -way,
            mainAxisPosition: mainAxisPosition,
            crossAxisPosition: crossAxisPosition,
            hitTest: super.hitTest,
          ),
        ) ||
        super.hitTest(result, mainAxisPosition: mainAxisPosition, crossAxisPosition: crossAxisPosition);
  }
}

/// The margin at the sides of a page that does not scroll. An [OverMargin] in it can go over it.
class PagePadding extends Padding {
  /// Puts [padding] around [child].
  const PagePadding({super.key, required super.padding, required super.child});

  @override
  RenderPadding createRenderObject(BuildContext context) =>
      _RenderPagePadding(padding: padding, textDirection: Directionality.of(context));
}

class _RenderPagePadding extends RenderPadding implements _PageEdge {
  _RenderPagePadding({required super.padding, super.textDirection});

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final way = _wayToContent(position.dx, size.width, padding.resolve(textDirection));
    return _hitPart(
          way,
          BoxHitTestResult(),
          result,
          (result) => result.addWithPaintOffset(
            offset: Offset(-way, 0),
            position: position,
            hitTest: (result, position) => super.hitTest(result, position: position),
          ),
        ) ||
        super.hitTest(result, position: position);
  }
}

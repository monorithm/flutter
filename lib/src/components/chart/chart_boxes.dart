// The layouts of the chart that the widgets of Flutter do not have: two parts side by side or one below the other, a part
// whose height is known before its layout, and a box that scrolls a wide table.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The part that gets the free height.
enum FreeHeight {
  /// The free height stays free.
  none,

  /// The first part.
  first,

  /// The second part.
  second,
}

/// Puts [second] next to [first] when the two have the space, or else below it.
///
/// [first] has [firstWidth] or more, and [second] has the width of its content or more. When the box must be higher than its
/// content, one part gets the free height as its smallest height.
class TwoParts extends MultiChildRenderObjectWidget {
  /// Makes the layout.
  TwoParts({
    super.key,
    this.usualWidth,
    this.firstWidth = double.infinity,
    this.gap = 0,
    this.runGap = 0,
    this.secondGrows = false,
    this.secondFills = true,
    this.matchesHeight = false,
    this.freeHeight = FreeHeight.none,
    required Widget first,
    required Widget second,
  }) : super(children: [first, second]);

  /// The width of the box when its parent gives no limit. Null: the texts on one line give it.
  final double? usualWidth;

  /// The smallest width of the first part for a place side by side. Infinity: the second part is always below.
  final double firstWidth;

  /// The horizontal space.
  final double gap;

  /// The vertical space.
  final double runGap;

  /// Side by side, the second part gets one third of the free width.
  final bool secondGrows;

  /// Below the first part, the second part has the full width.
  final bool secondFills;

  /// Side by side, the first part is as high as the second part or higher.
  final bool matchesHeight;

  /// The part that gets the free height.
  final FreeHeight freeHeight;

  @override
  RenderTwoParts createRenderObject(BuildContext context) => _update(RenderTwoParts(), context);

  @override
  void updateRenderObject(BuildContext context, RenderTwoParts renderObject) => _update(renderObject, context);

  RenderTwoParts _update(RenderTwoParts box, BuildContext context) => box
    .._widget = this
    .._direction = Directionality.of(context)
    ..markNeedsLayout();
}

/// The layout of [TwoParts].
class RenderTwoParts extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, MultiChildLayoutParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, MultiChildLayoutParentData>,
        DebugOverflowIndicatorMixin {
  late TwoParts _widget;
  late TextDirection _direction;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! MultiChildLayoutParentData) child.parentData = MultiChildLayoutParentData();
  }

  /// The widths of the two parts side by side in [width], or null when the second part is below the first.
  (double, double)? _widths(double width) {
    if (_widget.firstWidth.isInfinite) return null;
    final second = lastChild!.getMaxIntrinsicWidth(double.infinity).ceilToDouble();
    final free = width - _widget.firstWidth - _widget.gap - second;
    if (free < 0) return null;
    final wide = second + (_widget.secondGrows ? free / 3 : 0);
    return (width - _widget.gap - wide, wide);
  }

  /// The width of the first part in a box of [width].
  double firstWidthIn(double width) => _widths(width)?.$1 ?? width;

  BoxConstraints _below(double width) =>
      _widget.secondFills ? BoxConstraints.tightFor(width: width) : BoxConstraints(maxWidth: width);

  /// The size of the content, also when it is higher than the box.
  Size _sizeFor(BoxConstraints constraints, Size Function(RenderBox child, BoxConstraints constraints) sizeOf) {
    final width = constraints.hasBoundedWidth ? constraints.maxWidth : computeMaxIntrinsicWidth(double.infinity);
    final least = constraints.minHeight;
    final (first, second) = (firstChild!, lastChild!);
    final fills = _widget.freeHeight;
    final double height;
    if (_widths(width) case (final a, final b)) {
      final other = sizeOf(second, BoxConstraints.tightFor(width: b));
      final needed = math.max(_widget.matchesHeight ? other.height : 0.0, fills == FreeHeight.first ? least : 0.0);
      final own = sizeOf(
        first,
        BoxConstraints(minWidth: a, maxWidth: a, minHeight: _widget.matchesHeight ? needed : 0),
      );
      height = math.max(own.height, other.height);
      _place(first, Offset(_direction == TextDirection.ltr ? 0 : b + _widget.gap, 0));
      _place(second, Offset(_direction == TextDirection.ltr ? a + _widget.gap : 0, 0));
    } else {
      final gap = _widget.runGap;
      // The part that gets the free height is the last one with a size.
      final Size a, b;
      if (fills == FreeHeight.first) {
        b = sizeOf(second, _below(width));
        a = sizeOf(
          first,
          BoxConstraints(minWidth: width, maxWidth: width, minHeight: math.max(least - gap - b.height, 0)),
        );
      } else {
        a = sizeOf(first, BoxConstraints.tightFor(width: width));
        final rest = fills == FreeHeight.second ? math.max(least - gap - a.height, 0.0) : 0.0;
        b = sizeOf(second, _below(width).copyWith(minHeight: rest));
      }
      height = a.height + gap + b.height;
      _place(first, Offset.zero);
      _place(second, Offset(_direction == TextDirection.ltr ? 0 : width - b.width, a.height + gap));
    }
    return Size(width, height);
  }

  void _place(RenderBox child, Offset offset) {
    if (_places) (child.parentData! as MultiChildLayoutParentData).offset = offset;
  }

  bool _places = false;
  Size _content = Size.zero;

  @override
  void performLayout() {
    _places = true;
    _content = _sizeFor(constraints, (child, constraints) {
      child.layout(constraints, parentUsesSize: true);
      return child.size;
    });
    _places = false;
    size = constraints.constrain(_content);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_sizeFor(constraints, (child, constraints) => child.getDryLayout(constraints)));

  double _heightFor(double width) => _sizeFor(
    BoxConstraints(maxWidth: width),
    (child, constraints) => constraints.constrain(
      Size(
        constraints.hasTightWidth
            ? constraints.maxWidth
            : math.min(constraints.maxWidth, child.getMaxIntrinsicWidth(double.infinity)),
        child.getMinIntrinsicHeight(constraints.maxWidth),
      ),
    ),
  ).height;

  @override
  double computeMinIntrinsicHeight(double width) => _heightFor(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _heightFor(width);

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.max(firstChild!.getMinIntrinsicWidth(height), lastChild!.getMinIntrinsicWidth(height));

  @override
  double computeMaxIntrinsicWidth(double height) {
    if (_widget.usualWidth case final width?) return width;
    final (first, second) = (firstChild!.getMaxIntrinsicWidth(height), lastChild!.getMaxIntrinsicWidth(height));
    return _widget.firstWidth.isInfinite
        ? math.max(first, second)
        : math.max(first, _widget.firstWidth) + _widget.gap + second;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
    assert(() {
      if (_content.height > size.height + precisionErrorTolerance) {
        paintOverflowIndicator(
          context,
          offset,
          Offset.zero & size,
          Offset.zero & _content,
          overflowHints: [
            ErrorDescription('The box is lower than the content of the chart.'),
            ErrorHint('Put the chart in a page that scrolls, or give it no limit of its height.'),
          ],
        );
      }
      return true;
    }(), 'It shows the overflow.');
  }
}

/// Tells the height of [child] for a width with no layout. Thus a `LayoutBuilder` below it can be in an `IntrinsicHeight`,
/// for example two charts in one row with the same height.
class KnownHeight extends SingleChildRenderObjectWidget {
  /// Makes the box.
  const KnownHeight({super.key, required this.width, required this.heightFor, required Widget super.child});

  /// The usual width.
  final double width;

  /// The height for a width.
  final double Function(double width) heightFor;

  @override
  RenderKnownHeight createRenderObject(BuildContext context) => RenderKnownHeight(this);

  @override
  void updateRenderObject(BuildContext context, RenderKnownHeight renderObject) => renderObject
    .._widget = this
    ..markNeedsLayout();
}

/// The layout of a [KnownHeight].
class RenderKnownHeight extends RenderProxyBox {
  /// Makes the layout.
  RenderKnownHeight(this._widget);

  KnownHeight _widget;

  double _heightOf(double width) => _widget.heightFor(width.isFinite ? width : _widget.width);

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => _widget.width;

  @override
  double computeMinIntrinsicHeight(double width) => _heightOf(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _heightOf(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final width = constraints.hasBoundedWidth ? constraints.maxWidth : _widget.width;
    return constraints.constrain(Size(width, _heightOf(width)));
  }
}

/// Scrolls [child] along the horizontal axis when its smallest width is larger than the box. In all other cases, the child
/// has the width of the box: its texts first get more lines, and only then it scrolls.
class WideScroller extends StatelessWidget {
  /// Makes the box.
  const WideScroller({super.key, required this.controller, required this.child});

  /// The controller.
  final ScrollController controller;

  /// The content.
  final Widget child;

  @override
  Widget build(BuildContext context) => Scrollable(
    controller: controller,
    axisDirection: textDirectionToAxisDirection(Directionality.of(context)),
    excludeFromSemantics: false,
    viewportBuilder: (context, offset) =>
        _WideViewport(offset: offset, isRtl: Directionality.of(context) == TextDirection.rtl, child: child),
  );
}

class _WideViewport extends SingleChildRenderObjectWidget {
  const _WideViewport({required this.offset, required this.isRtl, required Widget super.child});

  final ViewportOffset offset;
  final bool isRtl;

  @override
  RenderWideViewport createRenderObject(BuildContext context) => RenderWideViewport(offset, isRtl: isRtl);

  @override
  void updateRenderObject(BuildContext context, RenderWideViewport renderObject) => renderObject
    ..offset = offset
    ..isRtl = isRtl;
}

/// The viewport of a [WideScroller].
class RenderWideViewport extends RenderBox
    with RenderObjectWithChildMixin<RenderBox>
    implements RenderAbstractViewport {
  /// Makes the viewport.
  RenderWideViewport(this._offset, {required this._isRtl});

  ViewportOffset _offset;

  /// The scroll position.
  set offset(ViewportOffset value) {
    if (value == _offset) return;
    if (attached) {
      _offset.removeListener(_scrolled);
      value.addListener(_scrolled);
    }
    _offset = value;
    markNeedsLayout();
  }

  bool _isRtl;

  /// The direction.
  set isRtl(bool value) {
    if (value == _isRtl) return;
    _isRtl = value;
    markNeedsLayout();
  }

  void _scrolled() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _offset.addListener(_scrolled);
  }

  @override
  void detach() {
    _offset.removeListener(_scrolled);
    super.detach();
  }

  @override
  bool get isRepaintBoundary => true;

  BoxConstraints _inner(BoxConstraints constraints) => BoxConstraints.tightFor(width: _wide(constraints.maxWidth));

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => child!.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => child!.getMinIntrinsicHeight(_wide(width));

  @override
  double computeMaxIntrinsicHeight(double width) => child!.getMaxIntrinsicHeight(_wide(width));

  /// The child is never narrower than its longest words.
  double _wide(double width) => math.max(width, child!.getMinIntrinsicWidth(double.infinity).ceilToDouble());

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final inner = child!.getDryLayout(_inner(constraints));
    return constraints.constrain(Size(constraints.maxWidth, inner.height));
  }

  double get _most => math.max(child!.size.width - size.width, 0);

  @override
  void performLayout() {
    child!.layout(_inner(constraints), parentUsesSize: true);
    size = constraints.constrain(Size(constraints.maxWidth, child!.size.height));
    if (_offset.hasPixels) {
      final wanted = _offset.pixels.clamp(0.0, _most);
      if (wanted != _offset.pixels) _offset.correctBy(wanted - _offset.pixels);
    }
    _offset
      ..applyViewportDimension(size.width)
      ..applyContentDimensions(0, _most);
  }

  Offset _shift(double pixels) => Offset(_isRtl ? pixels - _most : -pixels, 0);

  Offset get _paintOffset => _shift(_offset.pixels);

  final LayerHandle<ClipRectLayer> _clip = LayerHandle();

  @override
  void paint(PaintingContext context, Offset offset) {
    void content(PaintingContext context, Offset offset) => context.paintChild(child!, offset + _paintOffset);
    if (_most > 0) {
      _clip.layer = context.pushClipRect(needsCompositing, offset, Offset.zero & size, content, oldLayer: _clip.layer);
    } else {
      _clip.layer = null;
      content(context, offset);
    }
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(_paintOffset.dx, _paintOffset.dy, 0, 1);

  @override
  Rect? describeApproximatePaintClip(RenderObject child) => _most > 0 ? Offset.zero & size : null;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => result.addWithPaintOffset(
    offset: _paintOffset,
    position: position,
    hitTest: (result, position) => child!.hitTest(result, position: position),
  );

  @override
  RevealedOffset getOffsetToReveal(RenderObject target, double alignment, {Rect? rect, Axis? axis}) {
    final bounds = MatrixUtils.transformRect(target.getTransformTo(child), rect ?? target.paintBounds);
    final start = _isRtl ? child!.size.width - bounds.right : bounds.left;
    final offset = start - (size.width - bounds.width) * alignment;
    return RevealedOffset(offset: offset, rect: bounds.shift(_shift(offset)));
  }

  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) {
    if (!_offset.allowImplicitScrolling) {
      return super.showOnScreen(descendant: descendant, rect: rect, duration: duration, curve: curve);
    }
    final shown = RenderViewportBase.showInViewport(
      descendant: descendant,
      viewport: this,
      offset: _offset,
      rect: rect,
      duration: duration,
      curve: curve,
    );
    super.showOnScreen(rect: shown, duration: duration, curve: curve);
  }
}

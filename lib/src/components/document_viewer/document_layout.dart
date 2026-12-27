import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A place in the document: a page, and a point of it. [x] and [y] are parts of the width and of the height of the page.
/// [past] is the distance in pixels above the page (below zero) or below it, because the gaps have no zoom.
typedef DocumentPlace = ({int page, double x, double y, double past});

/// What the area shows: the page at its middle, and the pages that are near it.
typedef DocumentRange = ({int index, int first, int last});

/// Puts the pages below each other in an area that scrolls in the two directions.
///
/// The width of the pages follows the zoom. When a page gets a different size, the place at the top of the area stays there.
/// The change of the layout and of the scroll is in the same frame, thus the part below the fingers does not move.
class DocumentLayout extends MultiChildRenderObjectWidget {
  /// Shows the pages [children].
  const DocumentLayout({
    super.key,
    required this.vertical,
    required this.horizontal,
    required this.padding,
    required this.gap,
    required this.maxWidth,
    required this.onView,
    required super.children,
  });

  /// The scroll in the two directions.
  final ViewportOffset vertical, horizontal;

  /// The space around the pages.
  final EdgeInsets padding;

  /// The space between two pages.
  final double gap;

  /// The largest width of a page at 100 %.
  final double maxWidth;

  /// Called after the frame, when [DocumentRange] changes.
  final ValueChanged<DocumentRange> onView;

  @override
  MultiChildRenderObjectElement createElement() => _DocumentLayoutElement(this);

  @override
  RenderDocumentLayout createRenderObject(BuildContext context) => RenderDocumentLayout(
    vertical: vertical,
    horizontal: horizontal,
    padding: padding,
    gap: gap,
    maxWidth: maxWidth,
    onView: onView,
  );

  @override
  void updateRenderObject(BuildContext context, RenderDocumentLayout renderObject) => renderObject
    ..vertical = vertical
    ..horizontal = horizontal
    ..padding = padding
    ..gap = gap
    ..maxWidth = maxWidth
    ..onView = onView;
}

/// Tells the scrollbars of the area that a list in a page is not the area.
class _DocumentLayoutElement extends MultiChildRenderObjectElement with NotifiableElementMixin, ViewportElementMixin {
  _DocumentLayoutElement(super.widget);
}

/// The place of a page in the content.
class DocumentPageData extends ContainerBoxParentData<RenderBox> {}

/// The render object of [DocumentLayout].
class RenderDocumentLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, DocumentPageData>,
        RenderBoxContainerDefaultsMixin<RenderBox, DocumentPageData>
    implements RenderAbstractViewport {
  /// Makes the render object.
  RenderDocumentLayout({
    required this._vertical,
    required this._horizontal,
    required this._padding,
    required this._gap,
    required this._maxWidth,
    required this.onView,
  });

  /// Called after the frame, when the view changes.
  ValueChanged<DocumentRange> onView;

  ViewportOffset _vertical, _horizontal;
  EdgeInsets _padding;
  double _gap, _maxWidth;

  set vertical(ViewportOffset value) {
    if (value == _vertical) return;
    if (attached) _vertical.removeListener(_onScroll);
    _vertical = value;
    if (attached) _vertical.addListener(_onScroll);
    markNeedsLayout();
  }

  set horizontal(ViewportOffset value) {
    if (value == _horizontal) return;
    if (attached) _horizontal.removeListener(_onScroll);
    _horizontal = value;
    if (attached) _horizontal.addListener(_onScroll);
    markNeedsLayout();
  }

  set padding(EdgeInsets value) {
    if (value == _padding) return;
    _padding = value;
    markNeedsLayout();
  }

  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  set maxWidth(double value) {
    if (value == _maxWidth) return;
    _maxWidth = value;
    markNeedsLayout();
  }

  /// The zoom of the last layout or of the next one.
  double get zoom => _zoom;
  double _zoom = 1;
  ({DocumentPlace place, Offset point})? _aim;

  /// The distance that the area scrolled since the last [show], for example with a finger while a zoom moves.
  Offset get moved => _scroll - _shown;
  Offset _shown = Offset.zero;

  /// True after the End key. The end of the document then stays at the bottom of the area while the last pages get their
  /// height, until the next scroll or zoom.
  bool keepsEnd = false;

  /// The places of the pages in the content at the last layout.
  List<Rect> _pages = const [];
  Size _content = Size.zero;
  double _oldWidth = 0, _oldTop = 0;
  DocumentRange? _view;
  bool _tells = false;

  Offset get _scroll => Offset(_horizontal.pixels, _vertical.pixels);

  /// Shows the pages with [zoom], and puts [place] at the [point] of the area.
  void show(double zoom, DocumentPlace place, Offset point) {
    _zoom = zoom;
    _aim = (place: place, point: point);
    _shown = _scroll;
    keepsEnd = false;
    markNeedsLayout();
  }

  /// The place at a [point] of the area, in the nearest page.
  DocumentPlace placeAt(Offset point) {
    final at = point + _scroll;
    var page = 0;
    var nearest = double.infinity;
    for (final (i, box) in _pages.indexed) {
      final distance = math.max(0, math.max(box.top - at.dy, at.dy - box.bottom)).toDouble();
      if (distance >= nearest) continue;
      nearest = distance;
      page = i;
    }
    final box = _pages[page];
    final inside = at.dy.clamp(box.top, box.bottom);
    return (
      page: page,
      x: box.width == 0 ? 0 : (at.dx - box.left) / box.width,
      y: box.height == 0 ? 0 : (inside - box.top) / box.height,
      past: at.dy - inside,
    );
  }

  /// The scroll that puts the start of [page] at the top of the area.
  double startOf(int page) => (_pages[page].top - _padding.top).clamp(0, math.max(0, _content.height - size.height));

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! DocumentPageData) child.parentData = DocumentPageData();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _vertical.addListener(_onScroll);
    _horizontal.addListener(_onScroll);
  }

  @override
  void detach() {
    _vertical.removeListener(_onScroll);
    _horizontal.removeListener(_onScroll);
    super.detach();
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  void _onScroll() {
    keepsEnd = false;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
    _look();
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    final old = _pages;
    // Before the new layout: the place at the top must stay. After Page Down, it is the start of the page.
    final aim =
        _aim ??
        (old.isEmpty
            ? null
            : (place: placeAt(Offset(_oldWidth / 2, _oldTop)), point: Offset(size.width / 2, _padding.top)));
    final isAsked = _aim != null;
    _aim = null;
    final width = math.max(0.0, math.min(size.width - _padding.horizontal, _maxWidth)) * _zoom;
    final all = math.max(size.width, width + _padding.horizontal);
    final pages = <Rect>[];
    var top = _padding.top;
    var child = firstChild;
    while (child != null) {
      child.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
      pages.add(Rect.fromLTWH((all - width) / 2, top, width, child.size.height));
      top += child.size.height + _gap;
      child = childAfter(child);
    }
    final height = top - (pages.isEmpty ? 0 : _gap) + _padding.bottom;
    // A short document is at the middle of the area.
    final free = math.max(0.0, size.height - height) / 2;
    _pages = [for (final page in pages) page.translate(0, free)];
    _content = Size(all, math.max(size.height, height));
    child = firstChild;
    for (final page in _pages) {
      final data = child!.parentData! as DocumentPageData..offset = page.topLeft;
      child = data.nextSibling;
    }
    final most = Offset(_content.width - size.width, _content.height - size.height);
    if (aim != null && _pages.isNotEmpty && (isAsked || size.width != _oldWidth || !_isSame(old, _pages))) {
      final page = _pages[math.min(aim.place.page, _pages.length - 1)];
      final at = page.topLeft + Offset(aim.place.x * page.width, aim.place.y * page.height + aim.place.past);
      // A scroll can come between the call of show and this layout.
      final by = isAsked ? moved : Offset.zero;
      _shown = _limit(at - aim.point, most);
      final to = _limit(_shown + by, most);
      _correct(_horizontal, to.dx);
      _correct(_vertical, to.dy);
    }
    if (keepsEnd) _correct(_vertical, most.dy);
    _oldWidth = size.width;
    _oldTop = _padding.top;
    for (final (offset, extent, end) in [(_vertical, size.height, most.dy), (_horizontal, size.width, most.dx)]) {
      offset.applyViewportDimension(extent);
      // The physics can move the offset into its limits. The pages do not depend on it, thus one more call is sufficient.
      if (!offset.applyContentDimensions(0, end)) offset.applyContentDimensions(0, end);
    }
    _look();
  }

  static bool _isSame(List<Rect> a, List<Rect> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static Offset _limit(Offset scroll, Offset most) =>
      Offset(scroll.dx.clamp(0, math.max(0, most.dx)), scroll.dy.clamp(0, math.max(0, most.dy)));

  static void _correct(ViewportOffset offset, double to) {
    final change = to - offset.pixels;
    if (change.abs() > 0.01) offset.correctBy(change);
  }

  /// Finds the page at the middle, and the pages that are not farther than one height of the area.
  void _look() {
    if (_pages.isEmpty || !hasSize) return;
    final top = _vertical.pixels, height = size.height;
    var index = 0;
    var first = _pages.length - 1, last = 0;
    for (final (i, page) in _pages.indexed) {
      if (page.top <= top + height / 2) index = i;
      if (page.bottom < top - height || page.top > top + 2 * height) continue;
      first = math.min(first, i);
      last = i;
    }
    if (top <= 0) index = 0;
    if (top > 0 && top + height >= _content.height - 1) index = _pages.length - 1;
    final view = (index: index, first: math.min(first, index), last: math.max(last, index));
    if (view == _view) return;
    _view = view;
    if (_tells) return;
    _tells = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _tells = false;
        if (attached) onView(_view!);
      })
      ..ensureVisualUpdate();
  }

  // The painting, the pointer, and the semantics.

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();

  Offset _paintOffsetOf(RenderObject child) => (child.parentData! as DocumentPageData).offset - _scroll;

  @override
  void paint(PaintingContext context, Offset offset) {
    _clip.layer = context.pushClipRect(needsCompositing, offset, Offset.zero & size, (context, offset) {
      var child = firstChild;
      while (child != null) {
        final place = _paintOffsetOf(child);
        if ((place & child.size).overlaps(Offset.zero & size)) context.paintChild(child, offset + place);
        child = childAfter(child);
      }
    }, oldLayer: _clip.layer);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    var child = lastChild;
    while (child != null) {
      final page = child;
      final isHit = result.addWithPaintOffset(
        offset: _paintOffsetOf(page),
        position: position,
        hitTest: (result, position) => page.hitTest(result, position: position),
      );
      if (isHit) return true;
      child = childBefore(child);
    }
    return false;
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    final offset = _paintOffsetOf(child);
    transform.translateByDouble(offset.dx, offset.dy, 0, 1);
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) => Offset.zero & size;

  // The pages out of the area are in the tree, thus a screen reader can go to them.
  @override
  Rect describeSemanticsClip(RenderObject? child) =>
      Rect.fromLTRB(-_content.width, -size.height, _content.width + size.width, 2 * size.height);

  @override
  RevealedOffset getOffsetToReveal(RenderObject target, double alignment, {Rect? rect, Axis? axis}) {
    final box = MatrixUtils.transformRect(target.getTransformTo(this), rect ?? target.paintBounds).shift(_scroll);
    final isHorizontal = axis == Axis.horizontal;
    final to = isHorizontal
        ? box.left - (size.width - box.width) * alignment
        : box.top - (size.height - box.height) * alignment;
    return RevealedOffset(
      offset: to,
      rect: box.shift(isHorizontal ? Offset(-to, -_scroll.dy) : Offset(-_scroll.dx, -to)),
    );
  }

  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) {
    if (descendant == null) return super.showOnScreen(rect: rect, duration: duration, curve: curve);
    final box = MatrixUtils.transformRect(descendant.getTransformTo(this), rect ?? descendant.paintBounds);
    double way(double start, double end, double extent) =>
        start < 0 || end - start > extent ? start : math.max(0.0, end - extent);
    void move(ViewportOffset offset, double by, double most) {
      final to = (offset.pixels + by).clamp(0, math.max(0, most)).toDouble();
      if (to != offset.pixels) offset.moveTo(to, duration: duration == Duration.zero ? null : duration, curve: curve);
    }

    final by = Offset(way(box.left, box.right, size.width), way(box.top, box.bottom, size.height));
    move(_horizontal, by.dx, _content.width - size.width);
    move(_vertical, by.dy, _content.height - size.height);
    super.showOnScreen(rect: box.shift(-by), duration: duration, curve: curve);
  }
}

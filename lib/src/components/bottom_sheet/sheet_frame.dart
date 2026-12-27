import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../app/toast_layer.dart';
import '../../base/bottom_edge.dart';
import 'sheet_engine.dart';
import 'sheet_scroll.dart';
import 'sheet_snap.dart';

/// The parts of a sheet that the frame puts in their places.
enum SheetPart {
  /// The area to drag at the two sides of the handle, at the top edge.
  strip,

  /// The button that resizes the sheet, with its full target.
  handle,

  /// The title and the close button.
  header,

  /// The content that scrolls.
  content,

  /// The part at the bottom edge of the screen.
  footer,
}

/// The sizes of a sheet that do not come from its content.
@immutable
final class SheetSizes {
  /// Makes the sizes.
  const SheetSizes({
    required this.screen,
    required this.maxWidth,
    required this.sideWidth,
    required this.gap,
    required this.half,
    required this.peek,
    required this.row,
    required this.handleTop,
    required this.handleHeight,
    required this.safe,
    required this.beside,
    required this.keyboard,
  });

  /// The height of the screen, for Half.
  final double screen;

  /// The largest width of a bottom sheet.
  final double maxWidth;

  /// The width of a side sheet.
  final double sideWidth;

  /// The space above the sheet at Full, below the top safe area.
  final double gap;

  /// Half as a part of the screen.
  final double half;

  /// The height of Peek.
  final double peek;

  /// The height of one row and of the space above it. This part of the content shows at each snap point.
  final double row;

  /// The space above the handle.
  final double handleTop;

  /// The height of the bar of the handle.
  final double handleHeight;

  /// The safe areas at the top edge and at the two sides of the area of the sheet.
  final EdgeInsets safe;

  /// The parts of the area at the left and at the right that a bottom sheet does not cover.
  final EdgeInsets beside;

  /// The height of the on-screen keyboard.
  final double keyboard;

  @override
  bool operator ==(Object other) =>
      other is SheetSizes &&
      other.screen == screen &&
      other.maxWidth == maxWidth &&
      other.sideWidth == sideWidth &&
      other.gap == gap &&
      other.half == half &&
      other.peek == peek &&
      other.row == row &&
      other.handleTop == handleTop &&
      other.handleHeight == handleHeight &&
      other.safe == safe &&
      other.beside == beside &&
      other.keyboard == keyboard;

  @override
  int get hashCode =>
      Object.hash(screen, maxWidth, sideWidth, gap, half, peek, row, handleTop, handleHeight, safe, beside, keyboard);
}

/// Puts the parts of a sheet in their places and paints its surface. It is as large as the area of the sheet, for example
/// the screen, and a press out of the sheet goes to the widgets below it.
///
/// The sheet has the height of its highest snap point, and it moves down by the part that is not in view. Thus a movement
/// changes no layout.
class SheetFrame extends SlottedMultiChildRenderObjectWidget<SheetPart, RenderBox> {
  /// Makes the frame.
  const SheetFrame({
    super.key,
    required this.engine,
    required this.scroll,
    required this.sizes,
    required this.isSide,
    required this.isPersistent,
    required this.isSingle,
    required this.footerStays,
    required this.surface,
    required this.radius,
    required this.lineColor,
    this.strip,
    this.handle,
    this.header,
    required this.content,
    this.footer,
  });

  /// The place of the sheet.
  final SheetEngine engine;

  /// The scroll of the content.
  final SheetScrollController scroll;

  /// The sizes.
  final SheetSizes sizes;

  /// True for a side sheet at the end edge.
  final bool isSide;

  /// True adds the snap point Peek.
  final bool isPersistent;

  /// True gives one snap point at the height of the content.
  final bool isSingle;

  /// True keeps the footer above the keyboard. False puts it below the keyboard, because there is too little space.
  final bool footerStays;

  /// The fill and the shadow.
  final BoxDecoration surface;

  /// The radius of the top corners of a bottom sheet.
  final double radius;

  /// The color of the lines at the content.
  final Color lineColor;

  /// See [SheetPart.strip].
  final Widget? strip;

  /// See [SheetPart.handle].
  final Widget? handle;

  /// See [SheetPart.header].
  final Widget? header;

  /// See [SheetPart.content].
  final Widget content;

  /// See [SheetPart.footer].
  final Widget? footer;

  @override
  Iterable<SheetPart> get slots => SheetPart.values;

  @override
  Widget? childForSlot(SheetPart slot) => switch (slot) {
    SheetPart.strip => strip,
    SheetPart.handle => handle,
    SheetPart.header => header,
    SheetPart.content => content,
    SheetPart.footer => footer,
  };

  @override
  RenderSheetFrame createRenderObject(BuildContext context) => RenderSheetFrame(
    engine: engine,
    scroll: scroll,
    sizes: sizes,
    isSide: isSide,
    isPersistent: isPersistent,
    isSingle: isSingle,
    footerStays: footerStays,
    surface: surface,
    radius: radius,
    lineColor: lineColor,
    textDirection: Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderSheetFrame renderObject) => renderObject
    ..scroll = scroll
    ..sizes = sizes
    ..isSide = isSide
    ..isPersistent = isPersistent
    ..isSingle = isSingle
    ..footerStays = footerStays
    ..surface = surface
    ..radius = radius
    ..lineColor = lineColor
    ..textDirection = Directionality.of(context);
}

/// The layout and the paint of [SheetFrame].
class RenderSheetFrame extends RenderBox
    with SlottedContainerRenderObjectMixin<SheetPart, RenderBox>
    implements SurfaceOnItsWay {
  /// Makes the render object.
  RenderSheetFrame({
    required this.engine,
    required this.scroll,
    required this._sizes,
    required this._isSide,
    required this._isPersistent,
    required this._isSingle,
    required this._footerStays,
    required this._surface,
    required this._radius,
    required this._lineColor,
    required this._textDirection,
  });

  /// The place of the sheet.
  final SheetEngine engine;

  /// The scroll of the content.
  SheetScrollController scroll;

  SheetSizes _sizes;
  set sizes(SheetSizes value) => _change(value != _sizes, () => _sizes = value);

  bool _isSide;
  set isSide(bool value) => _change(value != _isSide, () => _isSide = value);

  bool _isPersistent;
  set isPersistent(bool value) => _change(value != _isPersistent, () => _isPersistent = value);

  bool _isSingle;
  set isSingle(bool value) => _change(value != _isSingle, () => _isSingle = value);

  bool _footerStays;
  set footerStays(bool value) => _change(value != _footerStays, () => _footerStays = value);

  double _radius;
  set radius(double value) => _change(value != _radius, () => _radius = value);

  TextDirection _textDirection;
  set textDirection(TextDirection value) => _change(value != _textDirection, () => _textDirection = value);

  BoxDecoration _surface;
  set surface(BoxDecoration value) {
    if (value == _surface) return;
    _surface = value;
    _resetPainter();
    markNeedsPaint();
  }

  Color _lineColor;
  set lineColor(Color value) {
    if (value == _lineColor) return;
    _lineColor = value;
    markNeedsPaint();
  }

  void _change(bool isDifferent, VoidCallback apply) {
    if (!isDifferent) return;
    apply();
    _resetPainter();
    markNeedsLayout();
  }

  BoxPainter? _painter;

  void _resetPainter() {
    _painter?.dispose();
    _painter = null;
  }

  double _width = 0;

  /// The left edge of a bottom sheet.
  double _edge = 0;

  /// The parts of the sheet in the safe areas at the left and at the right.
  double _inLeft = 0, _inRight = 0;

  /// The height of the handle and the header.
  double _above = 0;

  /// The height of the footer, and of the keyboard above it or behind it.
  double _below = 0;
  double _contentHeight = 0;

  /// The height of the sheet with all its content and with no keyboard.
  double _natural = 0;
  double _full = 0;

  /// The last value of [SheetScrollController.missing].
  double? _missing;

  RenderBox? _at(SheetPart part) => childForSlot(part);

  double _heightOf(SheetPart part) => _at(part)?.size.height ?? 0;

  double get _keyboard => _sizes.keyboard;

  /// The part of the keyboard that is not in front of the footer.
  double get _lift => _below - _heightOf(SheetPart.footer);

  @override
  Iterable<RenderBox> get children => [for (final part in SheetPart.values) ?_at(part)];

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    engine.addListener(_moved);
  }

  @override
  void detach() {
    engine.removeListener(_moved);
    _resetPainter();
    super.detach();
  }

  void _moved() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    final space = size;
    final safe = _sizes.safe;
    final beside = _sizes.beside;
    final width = math.max(0.0, space.width - beside.horizontal);
    _width = _isSide ? math.min(_sizes.sideWidth, space.width) : math.min(_sizes.maxWidth, width);
    _edge = beside.left + (width - _width) / 2;
    final left = !_isSide
        ? _edge
        : _textDirection == TextDirection.ltr
        ? space.width - _width
        : 0.0;
    _inLeft = math.max(0, safe.left - left);
    _inRight = math.max(0, safe.right - (space.width - left - _width));
    final inner = math.max(0.0, _width - _inLeft - _inRight);
    final loose = BoxConstraints(minWidth: inner, maxWidth: inner);
    _at(SheetPart.handle)?.layout(BoxConstraints(maxWidth: _width), parentUsesSize: true);
    _at(SheetPart.header)?.layout(loose, parentUsesSize: true);
    _at(SheetPart.footer)?.layout(loose, parentUsesSize: true);
    final bar = _at(SheetPart.handle) == null ? 0.0 : _sizes.handleTop + _sizes.handleHeight;
    _at(SheetPart.strip)?.layout(BoxConstraints.tightFor(width: _width, height: bar));
    final footer = _heightOf(SheetPart.footer);
    _above = (_isSide ? safe.top : bar) + _heightOf(SheetPart.header);
    _below = _footerStays ? footer + _keyboard : math.max(footer, _keyboard);
    final top = _isSide ? space.height : math.max(0.0, space.height - safe.top - _sizes.gap);
    final free = math.max(0.0, top - _above - _below);
    final content = _at(SheetPart.content)!;
    if (_isSide) {
      content.layout(loose.tighten(height: free), parentUsesSize: true);
      _contentHeight = free;
      _missing = scroll.missing;
      _natural = _above + free + (_missing ?? 0) + footer;
      _full = top;
      engine.layOut([(snap: engine.snap, x: _width)], side: true);
      return;
    }
    content.layout(loose.copyWith(maxHeight: free), parentUsesSize: true);
    var natural = content.size.height + (scroll.missing ?? 0);
    if (natural < content.size.height - 0.5) {
      // A list that is shorter than its space takes all the space.
      content.layout(loose.copyWith(maxHeight: math.max(0, natural)), parentUsesSize: true);
      natural = content.size.height;
    }
    _missing = scroll.missing;
    _contentHeight = content.size.height;
    _natural = _above + natural + footer;
    final points = sheetPoints(
      screen: _sizes.screen,
      top: top,
      content: _natural,
      half: _sizes.half,
      least: _above + _sizes.row + footer,
      peek: _sizes.peek,
      keyboard: _lift,
      persistent: _isPersistent,
      single: _isSingle,
    );
    _full = points.last.x;
    engine.layOut(points, side: false);
  }

  /// A lazy list found its height, and it does not tell the frame.
  void metricsChanged() {
    final now = scroll.missing, before = _missing;
    if (now == before || (now != null && before != null && (now - before).abs() < 0.5)) return;
    markNeedsLayout();
  }

  // The places. Each one is from the start corner of the area.

  double get _x => engine.x;

  @override
  double get wayUp => _isSide || engine.isClosing || engine.isDragged ? 0 : engine.rest - _x;

  double get _left {
    if (!_isSide) return _edge;
    return _textDirection == TextDirection.ltr ? size.width - _x : _x - _width;
  }

  double get _top => _isSide ? 0 : size.height - _x;

  /// The surface goes down to the bottom edge, also past Full and behind the keyboard.
  Rect get _sheet => Rect.fromLTRB(_left, _top, _left + _width, size.height);

  double get _footerTop {
    final height = _heightOf(SheetPart.footer);
    if (_isSide) return size.height - height - (_footerStays ? _keyboard : 0);
    // The footer stays at the bottom edge. Below the lowest snap point it goes down with the sheet.
    final low = engine.points.isEmpty ? 0.0 : engine.points.first.x;
    return size.height - height - (_footerStays ? _keyboard : 0) + math.max(0, low - _x);
  }

  /// The part of a bottom sheet that the toasts do not cover, at its snap point: a drag and a motion do not change it. Null for
  /// a side sheet, and while the sheet goes out.
  ///
  /// It is the full sheet when all the content shows, for example in a short menu, in each dialog, and at Peek, which has space
  /// for only one row. When the content scrolls, it is the footer: the user can scroll a row out of a toast.
  BottomPart? partFor({required bool isDialog}) {
    if (_isSide || !attached || !hasSize || engine.points.isEmpty || engine.isLeaving) return null;
    final window = getTransformTo(null);
    Rect from(double height) =>
        MatrixUtils.transformRect(window, Rect.fromLTRB(_left, size.height - height, _left + _width, size.height));
    final footer = from(_heightOf(SheetPart.footer) + (_footerStays ? _keyboard : 0));
    final isWhole = isDialog || !_isCut || engine.snap == MonoSheetSnap.peek;
    return BottomPart(isWhole ? from(engine.rest) : footer, footerTop: footer.top);
  }

  /// The part of the content that shows.
  Rect get _view {
    final top = _top + _above;
    final bottom = math.min(top + _contentHeight, math.min(_footerTop, size.height - _keyboard));
    return Rect.fromLTRB(_left, top, _left + _width, math.max(top, bottom));
  }

  Offset _offsetOf(SheetPart part) => switch (part) {
    SheetPart.strip => Offset(_left, _top),
    // With no header, the target of the handle ends where the content starts: it covers no part of the first row of a menu.
    SheetPart.handle => Offset(
      _left + (_width - _at(part)!.size.width) / 2,
      _at(SheetPart.header) == null
          ? _top + _above - _at(part)!.size.height
          : _top + _sizes.handleTop + (_sizes.handleHeight - _at(part)!.size.height) / 2,
    ),
    SheetPart.header => Offset(_left + _inLeft, _top + _above - _heightOf(part)),
    SheetPart.content => Offset(_left + _inLeft, _top + _above),
    SheetPart.footer => Offset(_left + _inLeft, _footerTop),
  };

  SheetPart _partOf(RenderObject child) => SheetPart.values.firstWhere((part) => _at(part) == child);

  /// A part of the content is out of view at the snap point.
  bool get _isCut {
    final shown = _isSide ? size.height : math.min(engine.rest, _full);
    return _natural > shown - _lift + 0.5;
  }

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    final offset = _offsetOf(_partOf(child));
    transform.translateByDouble(offset.dx, offset.dy, 0, 1);
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      child == _at(SheetPart.content) ? _view : Offset.zero & size;

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_x > 0) children.forEach(visitor);
  }

  @override
  bool hitTestSelf(Offset position) => _x > 0 && _sheet.contains(position);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (_x <= 0) return false;
    for (final part in [SheetPart.footer, SheetPart.handle, SheetPart.strip, SheetPart.header, SheetPart.content]) {
      final child = _at(part);
      if (child == null || (part == SheetPart.content && !_view.contains(position))) continue;
      final isHit = result.addWithPaintOffset(
        offset: _offsetOf(part),
        position: position,
        hitTest: (result, position) => child.hitTest(result, position: position),
      );
      // The target of the handle goes past the sheet. When there is nothing to press, a press there goes to the scrim.
      if (isHit) return part != SheetPart.handle || engine.points.length > 1 || _sheet.contains(position);
    }
    return false;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_x <= 0 || engine.opacity <= 0) return;
    // The sheet can be in a part of the screen, for example above a tab bar. It does not go below its area.
    final area = Rect.fromLTRB(-size.width, -size.height, size.width * 2, size.height);
    void clipped(PaintingContext context, Offset offset) =>
        context.pushClipRect(needsCompositing, offset, area, _paintSheet);
    if (engine.opacity < 1) {
      context.pushOpacity(offset, Color.getAlphaFromOpacity(engine.opacity), clipped);
    } else {
      clipped(context, offset);
    }
  }

  void _paintSheet(PaintingContext context, Offset offset) {
    _painter ??= _surface
        .copyWith(borderRadius: _isSide ? BorderRadius.zero : BorderRadius.vertical(top: Radius.circular(_radius)))
        .createBoxPainter(markNeedsPaint);
    // The surface continues below the edge, thus its shadow has no line there.
    final sheet = _isSide ? _sheet : Rect.fromLTRB(_sheet.left, _sheet.top, _sheet.right, _sheet.bottom + _radius);
    _painter!.paint(context.canvas, offset + sheet.topLeft, ImageConfiguration(size: sheet.size));
    final view = _view;
    final content = _at(SheetPart.content)!;
    context.pushClipRect(needsCompositing, offset, view, (context, offset) {
      context.paintChild(content, offset + _offsetOf(SheetPart.content));
    });
    for (final part in [SheetPart.header, SheetPart.footer]) {
      if (_at(part) case final child?) context.paintChild(child, offset + _offsetOf(part));
    }
    if (_isCut) {
      final paint = Paint()..color = _lineColor;
      if (_at(SheetPart.header) != null) {
        context.canvas.drawRect(Rect.fromLTWH(view.left, view.top - 1, _width, 1).shift(offset), paint);
      }
      if (_at(SheetPart.footer) != null) {
        context.canvas.drawRect(Rect.fromLTWH(view.left, _footerTop, _width, 1).shift(offset), paint);
      }
    }
    if (_at(SheetPart.handle) case final handle?) {
      context.paintChild(handle, offset + _offsetOf(SheetPart.handle));
    }
  }

  /// A part of the content that must be in view, for example the control that a screen reader comes to. The sheet moves up to
  /// it, and the page behind the sheet does not move.
  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) {
    final content = _at(SheetPart.content)!;
    if (_isSide || descendant == null || !_isIn(content, descendant)) return;
    final place = MatrixUtils.transformRect(descendant.getTransformTo(content), rect ?? descendant.paintBounds);
    showContent(math.min(place.bottom, _contentHeight));
  }

  /// Moves the sheet up until the content shows down to [bottom].
  void showContent(double bottom) => engine.showHeight(_above + bottom + _below);

  static bool _isIn(RenderObject parent, RenderObject child) {
    for (RenderObject? object = child; object != null; object = object.parent) {
      if (object == parent) return true;
    }
    return false;
  }

  /// True when [object] is in the sheet, thus not in a list or in a menu that opens from the sheet.
  bool has(RenderObject object) => _isIn(this, object);

  /// True when [object] is in the content.
  bool hasInContent(RenderObject object) => _isIn(_at(SheetPart.content)!, object);

  /// The place of [object] in the content: from the top of the part that the content has at Full.
  Rect placeInContent(RenderBox object) =>
      MatrixUtils.transformRect(object.getTransformTo(_at(SheetPart.content)), Offset.zero & object.size);

  /// The height of the content at Full.
  double get contentHeight => _contentHeight;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DoubleProperty('x', _x))
      ..add(EnumProperty('snap', engine.snap));
  }
}

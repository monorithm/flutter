import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../base/text_style.dart';

/// The controls of a bar in one or more lines. A [BarItem] can take the free space of its line, or go to the end side.
class BarFlow extends MultiChildRenderObjectWidget {
  /// Makes the bar.
  const BarFlow({super.key, required this.gap, required super.children});

  /// The space between two controls and between two lines.
  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderBarFlow(gap, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => (renderObject as _RenderBarFlow)
    ..gap = gap
    ..direction = Directionality.of(context);
}

/// The place of a control in a [BarFlow].
class BarItem extends ParentDataWidget<_BarParentData> {
  /// The control gets [basis] and the free space of its line.
  const BarItem.grow({super.key, required double this.basis, required super.child}) : toEnd = false;

  /// The control goes to the end side of its line.
  const BarItem.end({super.key, required super.child}) : basis = null, toEnd = true;

  /// The smallest width of a control that grows.
  final double? basis;

  /// True: the control is at the end side.
  final bool toEnd;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as _BarParentData;
    if (data.basis == basis && data.toEnd == toEnd) return;
    data
      ..basis = basis
      ..toEnd = toEnd;
    renderObject.parent?.markNeedsLayout();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => BarFlow;
}

class _BarParentData extends ContainerBoxParentData<RenderBox> {
  double? basis;
  bool toEnd = false;
}

typedef _BarLine = ({List<RenderBox> items, double width});

class _RenderBarFlow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _BarParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _BarParentData> {
  _RenderBarFlow(this._gap, this._direction);

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  TextDirection _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _BarParentData) child.parentData = _BarParentData();
  }

  static _BarParentData _dataOf(RenderBox child) => child.parentData! as _BarParentData;

  // The dry layout and not the intrinsic width: a Wrap does not count its gaps there.
  double _widthOf(RenderBox child, double most) =>
      math.min(_dataOf(child).basis ?? child.getDryLayout(BoxConstraints(maxWidth: most)).width, most);

  List<_BarLine> _lines(double most) {
    final lines = <_BarLine>[];
    for (final child in getChildrenAsList()) {
      final width = _widthOf(child, most);
      final last = lines.lastOrNull;
      // A sum of parts can be a little more than the line.
      if (last != null && last.width + _gap + width <= most + 0.01) {
        lines.last = (items: last.items..add(child), width: last.width + _gap + width);
      } else {
        lines.add((items: [child], width: width));
      }
    }
    return lines;
  }

  Size _layout(BoxConstraints constraints, ChildLayouter layoutChild, {bool places = false}) {
    final most = constraints.maxWidth.isFinite ? constraints.maxWidth : computeMaxIntrinsicWidth(double.infinity);
    var y = 0.0;
    for (final (index, line) in _lines(most).indexed) {
      if (index > 0) y += _gap;
      final free = math.max(0.0, most - line.width);
      final sizes = [
        for (final item in line.items)
          layoutChild(
            item,
            _dataOf(item).basis == null
                ? BoxConstraints(maxWidth: math.min(most, _widthOf(item, most) + textSlack))
                : BoxConstraints.tightFor(width: _widthOf(item, most) + free),
          ),
      ];
      final height = sizes.fold(0.0, (height, size) => math.max(height, size.height));
      if (places) {
        var x = 0.0;
        for (final (place, item) in line.items.indexed) {
          final size = sizes[place];
          if (_dataOf(item).toEnd) x = most - size.width;
          _dataOf(item).offset = Offset(
            _direction == TextDirection.ltr ? x : most - x - size.width,
            y + (height - size.height) / 2,
          );
          x += size.width + _gap;
        }
      }
      y += height;
    }
    return constraints.constrain(Size(most, y));
  }

  @override
  double computeMinIntrinsicWidth(double height) => getChildrenAsList().fold(
    0,
    (width, child) => math.max(width, _dataOf(child).basis == null ? child.getMinIntrinsicWidth(double.infinity) : 0),
  );

  @override
  double computeMaxIntrinsicWidth(double height) {
    final items = getChildrenAsList();
    return items.fold(math.max(0, items.length - 1) * _gap, (width, item) => width + _widthOf(item, double.infinity));
  }

  @override
  double computeMinIntrinsicHeight(double width) => computeDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) => computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => _layout(constraints, ChildLayoutHelper.dryLayoutChild);

  @override
  void performLayout() => size = _layout(constraints, ChildLayoutHelper.layoutChild, places: true);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// One row: a text, the actions that fit, a menu for the others, and a control at the end side.
///
/// Only when the text, the menu, and the last control do not fit in one row, the last control goes to a second row.
class ActionFit extends MultiChildRenderObjectWidget {
  /// Makes the row.
  ActionFit({
    super.key,
    required this.gap,
    required this.onFit,
    required Widget text,
    required List<Widget> actions,
    required Widget menu,
    required Widget end,
  }) : super(children: [text, ...actions, menu, end]);

  /// The space between two parts.
  final double gap;

  /// Gets the number of actions that fit, after the layout.
  final ValueChanged<int> onFit;

  @override
  MultiChildRenderObjectElement createElement() => _ActionFitElement(this);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderActionFit(gap, onFit, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => (renderObject as _RenderActionFit)
    ..gap = gap
    ..onFit = onFit
    ..direction = Directionality.of(context);
}

/// The hidden parts stay in the row for its layout. A test, for example `find.text`, does not find them.
class _ActionFitElement extends MultiChildRenderObjectElement {
  _ActionFitElement(super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) => visitChildren((child) {
    if ((child.renderObject!.parentData! as _FitParentData).shows) visitor(child);
  });
}

class _FitParentData extends ContainerBoxParentData<RenderBox> {
  bool shows = true;
}

class _RenderActionFit extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FitParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FitParentData> {
  _RenderActionFit(this._gap, this.onFit, this._direction);

  ValueChanged<int> onFit;
  int? _fit;

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  TextDirection _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FitParentData) child.parentData = _FitParentData();
  }

  static _FitParentData _dataOf(RenderBox child) => child.parentData! as _FitParentData;

  /// The number of actions that fit, and true for a second row.
  (int, bool) _fitIn(double width, List<double> widths) {
    final actions = widths.sublist(1, widths.length - 2);
    final menu = widths[widths.length - 2];
    final free = width - widths.first - widths.last - _gap + 0.01;
    double needs(int count) =>
        [...actions.take(count), if (count < actions.length) menu].fold(0.0, (sum, width) => sum + width + _gap);
    for (var count = actions.length; count > 0; count--) {
      // A menu with one action is not better than the action.
      if (count == actions.length - 1) continue;
      if (needs(count) <= free) return (count, false);
    }
    return (0, needs(0) > free);
  }

  Size _layout(BoxConstraints constraints, ChildLayouter layoutChild, {bool places = false}) {
    final width = constraints.maxWidth;
    final children = getChildrenAsList();
    final loose = BoxConstraints(maxWidth: width);
    final sizes = [for (final child in children) layoutChild(child, loose)];
    final (fit, hasTwoRows) = _fitIn(width, [for (final size in sizes) size.width]);
    final last = children.length - 1;
    final hasMenu = fit < children.length - 3;
    final first = [0, for (var index = 1; index <= fit; index++) index, if (hasMenu) last - 1, if (!hasTwoRows) last];
    var height = 0.0;
    for (final index in first) {
      height = math.max(height, sizes[index].height);
    }
    final total = hasTwoRows ? height + _gap + sizes[last].height : height;
    if (places) {
      void put(int index, double x, double y, double row) => _dataOf(children[index])
        ..shows = true
        ..offset = Offset(
          _direction == TextDirection.ltr ? x : width - x - sizes[index].width,
          y + (row - sizes[index].height) / 2,
        );
      for (final child in children) {
        _dataOf(child).shows = false;
      }
      put(0, 0, 0, height);
      var x = width;
      for (final index in first.skip(1).toList().reversed) {
        x -= sizes[index].width;
        put(index, x, 0, height);
        x -= _gap;
      }
      if (hasTwoRows) put(last, width - sizes[last].width, height + _gap, sizes[last].height);
      if (fit != _fit) {
        _fit = fit;
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (attached) onFit(fit);
        });
      }
    }
    return constraints.constrain(Size(width, total));
  }

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      getChildrenAsList().fold(0, (width, child) => width + child.getMaxIntrinsicWidth(double.infinity) + _gap);

  @override
  double computeMinIntrinsicHeight(double width) => computeDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) => computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => _layout(constraints, ChildLayoutHelper.dryLayoutChild);

  @override
  void performLayout() => size = _layout(constraints, ChildLayoutHelper.layoutChild, places: true);

  Iterable<RenderBox> get _shown => getChildrenAsList().where((child) => _dataOf(child).shows);

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in _shown) {
      context.paintChild(child, offset + _dataOf(child).offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => _shown.any(
    (child) => result.addWithPaintOffset(
      offset: _dataOf(child).offset,
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    ),
  );

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) => _shown.forEach(visitor);
}

/// Puts [bar] in the middle of the [StickyPlace] at the top edge of [child]. While the page scrolls, the bar stays at the top
/// of the window until the end of [child].
class StickyBar extends StatelessWidget {
  /// Makes the part. A null [bar] shows only [child].
  const StickyBar({super.key, required this.bar, required this.line, required this.child});

  /// The bar, or null.
  final Widget? bar;

  /// The line at the bottom edge of the bar, while the bar is not in its place.
  final BorderSide line;

  /// The part below the bar.
  final Widget child;

  /// The height that the bar around [context] covers at the top of the scroll view, also the status bar above it. It is 0 with
  /// no bar.
  static double coverOf(BuildContext context) => context.findAncestorRenderObjectOfType<_RenderSticky>()?._cover ?? 0;

  @override
  Widget build(BuildContext context) => _Sticky(
    position: Scrollable.maybeOf(context, axis: Axis.vertical)?.position,
    // A `ListView` takes the padding away from its content, thus this is the view padding.
    safeTop: MediaQuery.viewPaddingOf(context).top,
    line: line,
    bar: bar,
    body: child,
  );
}

/// The part at the top edge of the child of a [StickyBar] that the bar covers at rest. The bar can have less height.
class StickyPlace extends SingleChildRenderObjectWidget {
  /// Makes the place around [child].
  const StickyPlace({super.key, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderStickyPlace();
}

class _RenderStickyPlace extends RenderProxyBox {
  @override
  void performLayout() {
    super.performLayout();
    RenderObject? above = parent;
    while (above != null && above is! _RenderSticky) {
      above = above.parent;
    }
    if (above is _RenderSticky) above._placeHeight = size.height;
  }
}

enum _StickySlot { body, bar }

class _Sticky extends SlottedMultiChildRenderObjectWidget<_StickySlot, RenderBox> {
  const _Sticky({
    required this.position,
    required this.safeTop,
    required this.line,
    required this.bar,
    required this.body,
  });

  final ScrollPosition? position;
  final double safeTop;
  final BorderSide line;
  final Widget? bar;
  final Widget body;

  @override
  Iterable<_StickySlot> get slots => _StickySlot.values;

  @override
  Widget? childForSlot(_StickySlot slot) => switch (slot) {
    _StickySlot.body => body,
    _StickySlot.bar => bar,
  };

  @override
  _RenderSticky createRenderObject(BuildContext context) => _RenderSticky(position, safeTop, line);

  @override
  void updateRenderObject(BuildContext context, _RenderSticky renderObject) => renderObject
    ..position = position
    ..safeTop = safeTop
    ..line = line;
}

class _RenderSticky extends RenderBox with SlottedContainerRenderObjectMixin<_StickySlot, RenderBox> {
  _RenderSticky(this._position, this._safeTop, this._line);

  /// The height of the [StickyPlace].
  double _placeHeight = 0;

  BorderSide _line;
  set line(BorderSide value) {
    if (value == _line) return;
    _line = value;
    markNeedsPaint();
  }

  double _safeTop;
  set safeTop(double value) {
    if (value == _safeTop) return;
    _safeTop = value;
    _onScroll();
  }

  ScrollPosition? _position;
  set position(ScrollPosition? value) {
    if (value == _position) return;
    if (attached) _position?.removeListener(_onScroll);
    _position = value;
    if (attached) _position?.addListener(_onScroll);
    _onScroll();
  }

  RenderBox get _body => childForSlot(_StickySlot.body)!;
  RenderBox? get _bar => childForSlot(_StickySlot.bar);

  void _onScroll() {
    if (_bar == null) return;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _position?.addListener(_onScroll);
  }

  @override
  void detach() {
    _position?.removeListener(_onScroll);
    super.detach();
  }

  @override
  double computeMinIntrinsicWidth(double height) => _body.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) => _body.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => _body.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _body.getMaxIntrinsicHeight(width);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => _body.getDryLayout(constraints);

  @override
  void performLayout() {
    _body.layout(constraints, parentUsesSize: true);
    size = _body.size;
    _bar?.layout(BoxConstraints.tightFor(width: size.width), parentUsesSize: true);
  }

  /// The part of [viewport] below the status bar. It is 0 when an app bar is above the scroll view.
  double _insetOf(RenderAbstractViewport viewport) {
    if (_safeTop == 0 || viewport is! RenderBox) return 0;
    return math.max(0, _safeTop - (viewport as RenderBox).localToGlobal(Offset.zero).dy);
  }

  double get _cover {
    final bar = _bar;
    if (bar == null) return 0;
    final viewport = RenderAbstractViewport.maybeOf(this);
    return bar.size.height + (viewport == null ? 0 : _insetOf(viewport));
  }

  /// The distance from the top edge to the bar at rest.
  double get _rest => math.max(0, (_placeHeight - _bar!.size.height) / 2);

  /// The place of the bar now. A bar of the page at the top of the window, for example an app bar in the same scroll view, is
  /// above it.
  Offset get _place {
    final position = _position;
    final viewport = RenderAbstractViewport.maybeOf(this);
    if (position == null || viewport == null || !position.hasPixels || position.axisDirection != AxisDirection.down) {
      return Offset(0, _rest);
    }
    final top = viewport.getOffsetToReveal(this, 0, axis: Axis.vertical).offset;
    final above = position.pixels - top + _insetOf(viewport);
    return Offset(0, above.clamp(_rest, math.max(_rest, size.height - _bar!.size.height)));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    context.paintChild(_body, offset);
    if (_bar case final bar?) {
      final place = _place;
      context.paintChild(bar, offset + place);
      if (place.dy > _rest) {
        final edge = Offset(0, place.dy + bar.size.height - _line.width) & Size(size.width, _line.width);
        context.canvas.drawRect(edge.shift(offset), Paint()..color = _line.color);
      }
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (_bar case final bar?) {
      final hit = result.addWithPaintOffset(
        offset: _place,
        position: position,
        hitTest: (result, position) => bar.hitTest(result, position: position),
      );
      if (hit) return true;
    }
    return _body.hitTest(result, position: position);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (child != _bar) return;
    transform.translateByDouble(0, _place.dy, 0, 1);
  }
}

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The parts of an app bar.
enum BarPart {
  /// Back, or the control of the sidebar.
  start,

  /// The mark of the product.
  brand,

  /// The title, the breadcrumb, or the switcher.
  content,

  /// The actions.
  end,
}

/// The places of the parts of an app bar. The start and the end keep their width, and the other parts become narrow.
class BarLayout extends MultiChildLayoutDelegate {
  /// Makes the layout.
  BarLayout({required this.gap, required this.centers, required this.direction});

  /// The space between two parts.
  final double gap;

  /// True puts the content at the center of the bar, and next to the center when a side has more actions.
  final bool centers;

  /// The direction of the layout.
  final TextDirection direction;

  @override
  void performLayout(Size size) {
    final tops = <BarPart, double>{};
    double layout(BarPart part, double width) {
      if (!hasChild(part)) return 0;
      final own = layoutChild(part, BoxConstraints.loose(Size(math.max(0, width), size.height)));
      tops[part] = (size.height - own.height) / 2;
      return own.width;
    }

    void place(BarPart part, double start, double width) {
      if (tops[part] case final top?) {
        positionChild(part, Offset(direction == TextDirection.ltr ? start : size.width - start - width, top));
      }
    }

    final start = layout(BarPart.start, size.width);
    final left = hasChild(BarPart.start) ? start + gap : 0.0;
    final end = layout(BarPart.end, size.width - left);
    final right = hasChild(BarPart.end) ? end + gap : 0.0;
    final free = size.width - left - right;
    // The breadcrumb keeps a quarter of the bar next to a long name.
    final kept = hasChild(BarPart.content) ? size.width / 4 + gap : 0;
    final brand = layout(BarPart.brand, free - kept);
    final before = left + (hasChild(BarPart.brand) ? brand + gap : 0);
    final content = layout(BarPart.content, size.width - before - right);
    final center = math.max(before, math.min((size.width - content) / 2, size.width - right - content));
    place(BarPart.start, 0, start);
    place(BarPart.brand, left, brand);
    place(BarPart.content, centers ? center : before, content);
    place(BarPart.end, size.width - end, end);
  }

  @override
  bool shouldRelayout(BarLayout oldDelegate) =>
      gap != oldDelegate.gap || centers != oldDelegate.centers || direction != oldDelegate.direction;
}

/// An action at the end of a bar. The bar ends with the space for an icon button, whose icon has space around it. A wider control,
/// for example a button with a text, gets this [space] after it. The width tells the difference, thus a menu that builds an icon
/// button is also correct.
class BarEndAction extends SingleChildRenderObjectWidget {
  /// Puts the space after [child].
  const BarEndAction({super.key, required this.iconWidth, required this.space, required super.child});

  /// The largest width of an icon button.
  final double iconWidth;

  /// The space around the icon of an icon button, at one side.
  final double space;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBarEndAction(iconWidth, space, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => (renderObject as _RenderBarEndAction)
    ..iconWidth = iconWidth
    ..space = space
    ..direction = Directionality.of(context);
}

class _RenderBarEndAction extends RenderShiftedBox {
  _RenderBarEndAction(this._iconWidth, this._space, this._direction) : super(null);

  double _iconWidth;
  set iconWidth(double value) {
    if (value == _iconWidth) return;
    _iconWidth = value;
    markNeedsLayout();
  }

  double _space;
  set space(double value) {
    if (value == _space) return;
    _space = value;
    markNeedsLayout();
  }

  TextDirection _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  double _spaceFor(Size child) => child.width > _iconWidth + 0.5 ? _space : 0;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final child = this.child!.getDryLayout(constraints);
    return constraints.constrain(Size(child.width + _spaceFor(child), child.height));
  }

  @override
  void performLayout() {
    final child = this.child!..layout(constraints, parentUsesSize: true);
    final space = _spaceFor(child.size);
    size = constraints.constrain(Size(child.size.width + space, child.size.height));
    (child.parentData! as BoxParentData).offset = Offset(_direction == TextDirection.ltr ? 0 : space, 0);
  }
}

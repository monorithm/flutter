import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/list_motion.dart';

/// The scroll of the notifications. The scroll view of the area moves them, or in a low space the one around all parts.
class NotificationScroll {
  /// The scroll view around all parts.
  final ScrollController all = ScrollController(keepScrollOffset: false);

  /// The scroll view that has only the notifications. The area sets it.
  ScrollController? area;

  double _height = double.infinity;
  double? _above;
  _RenderParts? _parts;

  /// True when all parts scroll together.
  bool get _isLow => _above != null;

  /// The scroll view that moves the notifications now. It is null before its first layout.
  ListScroll? get list {
    final view = _isLow ? all : area;
    if (view == null || !view.hasClients || !view.position.hasContentDimensions) return null;
    return (position: view.position, above: _above ?? 0);
  }

  /// Sets the height above the notifications in the scroll view around all parts, or null when this one does not scroll. The
  /// notifications that the user reads keep their place in the view.
  void _setAbove(double? above) {
    if (above == _above) return;
    final old = list;
    _above = above;
    final next = list;
    if (old == null || next == null) return;
    final read = old.position.pixels - old.above;
    if (read > 0) next.position.correctBy(next.above + read - next.position.pixels);
  }

  /// Ends the scroll.
  void dispose() => all.dispose();
}

/// The parts of the list: [top] and [bottom] stay, and the notifications scroll between them.
///
/// In a low window or with a large text size, the parts that stay can take all the space. When less than [minHeight] remains
/// for the notifications, all parts scroll together. The parts keep their state and their focus when this changes.
class NotificationParts extends StatelessWidget {
  /// Puts the parts below each other.
  const NotificationParts({
    super.key,
    required this.scroll,
    required this.top,
    required this.area,
    required this.bottom,
    required this.minHeight,
    required this.maxHeight,
    required this.fills,
  });

  /// The scroll of [area].
  final NotificationScroll scroll;

  /// The part above the notifications.
  final Widget top;

  /// The notifications in their scroll view.
  final Widget area;

  /// The part below the notifications.
  final Widget? bottom;

  /// The smallest height for [area] when only the notifications scroll.
  final double minHeight;

  /// The maximum height of the part that scrolls.
  final double maxHeight;

  /// True: the parts take the height of the container.
  final bool fills;

  @override
  Widget build(BuildContext context) => Actions(
    actions: {ScrollIntent: _ScrollKeys()},
    // The app gets the notifications of the scroll view that moves the list, as from a list with one scroll view. A refresh of
    // the app, for example, follows only a scroll view that is not in a different one.
    child: NotificationListener<ViewportNotificationMixin>(
      onNotification: (_) => !scroll._isLow,
      child: _View(
        scroll: scroll,
        maxHeight: maxHeight,
        child: SingleChildScrollView(
          controller: scroll.all,
          child: _Parts(
            parts: this,
            area: NotificationListener<ViewportNotificationMixin>(
              onNotification: (notification) {
                if (!scroll._isLow) notification.dispatch(context);
                return true;
              },
              child: area,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Page Down and Page Up go to the first scroll view around the focus that has something to scroll.
class _ScrollKeys extends ContextAction<ScrollIntent> {
  final ScrollAction _scroll = ScrollAction();

  static BuildContext _from(BuildContext context) {
    final view = Scrollable.maybeOf(context);
    final hasSpace = view != null && view.position.hasContentDimensions && view.position.maxScrollExtent <= 0;
    return hasSpace ? _from(view.context) : context;
  }

  @override
  bool isEnabled(ScrollIntent intent, [BuildContext? context]) =>
      context != null && _scroll.isEnabled(intent, _from(context));

  @override
  void invoke(ScrollIntent intent, [BuildContext? context]) => _scroll.invoke(intent, _from(context!));
}

/// The container of the scroll view around all parts. It tells the parts its height, because a scroll view does not do it.
class _View extends SingleChildRenderObjectWidget {
  const _View({required this.scroll, required this.maxHeight, required super.child});

  final NotificationScroll scroll;
  final double maxHeight;

  @override
  _RenderView createRenderObject(BuildContext context) => _RenderView(scroll, maxHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderView renderObject) => renderObject.maxHeight = maxHeight;
}

class _RenderView extends RenderProxyBox {
  _RenderView(this._scroll, this._maxHeight);

  final NotificationScroll _scroll;

  double _maxHeight;
  set maxHeight(double value) {
    if (value == _maxHeight) return;
    _maxHeight = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    if (_scroll._height != constraints.maxHeight) {
      _scroll._height = constraints.maxHeight;
      invokeLayoutCallback<BoxConstraints>((_) => _scroll._parts?.markNeedsLayout());
    }
    // The layout of the parts tells if the space is low. It is the same for the two limits, thus there is no third layout.
    bool isLow;
    do {
      isLow = _scroll._isLow;
      child!.layout(
        isLow ? BoxConstraints(maxHeight: _maxHeight).enforce(constraints) : constraints,
        parentUsesSize: true,
      );
    } while (isLow != _scroll._isLow);
    size = child!.size;
  }
}

enum _Part { top, area, bottom }

typedef _Limits = ({double minHeight, double maxHeight, bool fills});

class _Parts extends SlottedMultiChildRenderObjectWidget<_Part, RenderBox> {
  const _Parts({required this.parts, required this.area});

  final NotificationParts parts;
  final Widget area;

  _Limits get _limits => (minHeight: parts.minHeight, maxHeight: parts.maxHeight, fills: parts.fills);

  @override
  Iterable<_Part> get slots => _Part.values;

  @override
  Widget? childForSlot(_Part slot) => switch (slot) {
    _Part.top => parts.top,
    _Part.area => area,
    _Part.bottom => parts.bottom,
  };

  @override
  _RenderParts createRenderObject(BuildContext context) => _RenderParts(parts.scroll, _limits);

  @override
  void updateRenderObject(BuildContext context, _RenderParts renderObject) => renderObject.limits = _limits;
}

class _RenderParts extends RenderBox with SlottedContainerRenderObjectMixin<_Part, RenderBox> {
  _RenderParts(this._scroll, this._limits) {
    _scroll._parts = this;
  }

  final NotificationScroll _scroll;

  _Limits _limits;
  set limits(_Limits value) {
    if (value == _limits) return;
    _limits = value;
    markNeedsLayout();
  }

  @override
  Iterable<RenderBox> get children => [for (final part in _Part.values) ?childForSlot(part)];

  @override
  double computeMinIntrinsicWidth(double height) => _widest((part) => part.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) => _widest((part) => part.getMaxIntrinsicWidth(double.infinity));

  double _widest(double Function(RenderBox part) width) => children.map(width).reduce(math.max);

  @override
  double computeMinIntrinsicHeight(double width) => _height((part) => part.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) => _height((part) => part.getMaxIntrinsicHeight(width));

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final inner = BoxConstraints.tightFor(width: constraints.maxWidth);
    return constraints.constrain(Size(constraints.maxWidth, _height((part) => part.getDryLayout(inner).height)));
  }

  /// The height of all parts with no limit for the space.
  double _height(double Function(RenderBox part) height) {
    final area = childForSlot(_Part.area);
    return children.fold(
      0,
      (sum, part) => sum + (part == area ? math.min(height(part), _limits.maxHeight) : height(part)),
    );
  }

  @override
  void performLayout() {
    final inner = BoxConstraints.tightFor(width: constraints.maxWidth);
    final top = childForSlot(_Part.top)!, area = childForSlot(_Part.area)!, bottom = childForSlot(_Part.bottom);
    top.layout(inner, parentUsesSize: true);
    bottom?.layout(inner, parentUsesSize: true);
    final above = top.size.height;
    final room = math.max(0.0, _scroll._height - above - (bottom?.size.height ?? 0));
    final isLow = room < _limits.minHeight;
    _scroll._setAbove(isLow ? above : null);
    area.layout(
      inner.copyWith(
        minHeight: _limits.fills ? room : 0,
        maxHeight: isLow ? double.infinity : math.min(room, _limits.maxHeight),
      ),
      // In a low space, a change of the notifications also changes the scroll view around all parts.
      parentUsesSize: true,
    );
    var end = 0.0;
    for (final part in children) {
      (part.parentData! as BoxParentData).offset = Offset(0, end);
      end += part.size.height;
    }
    size = constraints.constrain(Size(constraints.maxWidth, end));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final part in children) {
      context.paintChild(part, offset + (part.parentData! as BoxParentData).offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => children.any(
    (part) => result.addWithPaintOffset(
      offset: (part.parentData! as BoxParentData).offset,
      position: position,
      hitTest: (result, position) => part.hitTest(result, position: position),
    ),
  );
}

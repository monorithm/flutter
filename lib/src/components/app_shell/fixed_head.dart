import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/text_style.dart';
import '../../theme/mono_theme.dart';

/// The head of a page above content that has its own scroll view. The head stays at the top edge.
///
/// The on-screen keyboard can leave too little space for a text field below the head, for example on a phone in landscape. Then
/// the head does not show until the keyboard goes away. A head with the focus shows always.
class FixedHead extends StatefulWidget {
  /// Shows [head] above [child].
  const FixedHead({super.key, required this.head, required this.child});

  /// The head, with the space around it.
  final Widget head;

  /// The content.
  final Widget child;

  @override
  State<FixedHead> createState() => _FixedHeadState();
}

class _FixedHeadState extends State<FixedHead> {
  bool _hasFocus = false;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    // A Scaffold makes the page smaller, and it does not tell the page about the keyboard.
    final isTyping = keyboard > 0 || View.of(context).viewInsets.bottom > 0;
    // A field with its label, and the actions of a form below it.
    final least = 4 * context.mono.size.controlMd * math.max(1, textFactorOf(context));
    return _HeadLayout(
      covered: keyboard,
      least: isTyping && !_hasFocus ? least : null,
      head: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onFocusChange: (hasFocus) => setState(() => _hasFocus = hasFocus),
        child: widget.head,
      ),
      child: widget.child,
    );
  }
}

enum _Slot { head, content }

class _HeadLayout extends SlottedMultiChildRenderObjectWidget<_Slot, RenderBox> {
  const _HeadLayout({required this.covered, required this.least, required this.head, required this.child});

  final double covered;
  final double? least;
  final Widget head;
  final Widget child;

  @override
  Iterable<_Slot> get slots => _Slot.values;

  @override
  Widget childForSlot(_Slot slot) => switch (slot) {
    _Slot.head => head,
    _Slot.content => child,
  };

  @override
  _RenderHeadLayout createRenderObject(BuildContext context) => _RenderHeadLayout(covered, least);

  @override
  void updateRenderObject(BuildContext context, _RenderHeadLayout renderObject) => renderObject
    ..covered = covered
    ..least = least;
}

class _RenderHeadLayout extends RenderBox with SlottedContainerRenderObjectMixin<_Slot, RenderBox> {
  _RenderHeadLayout(this._covered, this._least);

  /// The height at the bottom edge that the keyboard covers.
  double _covered;
  set covered(double value) {
    if (value == _covered) return;
    _covered = value;
    markNeedsLayout();
  }

  /// The least height for the content. With less, the head does not show. Null: the head shows always.
  double? _least;
  set least(double? value) {
    if (value == _least) return;
    _least = value;
    markNeedsLayout();
  }

  bool _hasHead = true;

  Iterable<RenderBox> get _shown => [if (_hasHead) childForSlot(_Slot.head)!, childForSlot(_Slot.content)!];

  @override
  void performLayout() {
    size = constraints.biggest;
    final head = childForSlot(_Slot.head)!..layout(BoxConstraints.tightFor(width: size.width), parentUsesSize: true);
    final least = _least;
    _hasHead = least == null || size.height - _covered - head.size.height >= least;
    final top = _hasHead ? math.min(head.size.height, size.height) : 0.0;
    final content = childForSlot(_Slot.content)!..layout(BoxConstraints.tight(Size(size.width, size.height - top)));
    (content.parentData! as BoxParentData).offset = Offset(0, top);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in _shown) {
      context.paintChild(child, offset + (child.parentData! as BoxParentData).offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => _shown.any(
    (child) => result.addWithPaintOffset(
      offset: (child.parentData! as BoxParentData).offset,
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    ),
  );

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) => _shown.forEach(visitor);
}

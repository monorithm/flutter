import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/focus_ring.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/text_style.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'texts.dart';

/// The header of the full-screen editor: Cancel, the label, and Done.
class ScreenHeader extends StatelessWidget {
  /// Makes the header. It adds the safe areas at the top and at the two sides.
  const ScreenHeader({
    super.key,
    required this.label,
    required this.texts,
    required this.onCancel,
    required this.onDone,
    this.isLow = false,
  });

  /// The label of the field.
  final String label;

  /// The words.
  final EditorTexts texts;

  /// Closes the editor and keeps the text of before.
  final VoidCallback onCancel;

  /// Closes the editor and gives the text to the field.
  final VoidCallback onDone;

  /// True when the window has little height, for example a phone in landscape with the keyboard. The header then has one line.
  final bool isLow;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = RichTextEditorGeometry(mono);
    final safe = MediaQuery.viewPaddingOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: mono.color.lineSubtle, width: geometry.toolbarLine),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: geometry.headerPadding)
            .add(safe.copyWith(bottom: geometry.toolbarLine)),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: geometry.headerHeight - geometry.toolbarLine),
          child: Center(
            heightFactor: 1,
            child: _HeaderLayout(
              gap: mono.space.x1,
              isLow: isLow,
              cancel: _action(context, texts.cancel, onCancel, isMain: false),
              label: ExcludeSemantics(
                child: DirectedText(
                  label,
                  align: TextAlign.center,
                  maxLines: isLow ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  textScaler: titleScalerOf(context),
                  style: textStyleOf(
                    context,
                    MonoTextSize.title3,
                    color: mono.color.fgStrong,
                    weight: mono.fontWeight.strong,
                  ),
                ),
              ),
              done: _action(context, texts.done, onDone, isMain: true),
            ),
          ),
        ),
      ),
    );
  }

  Widget _action(BuildContext context, String name, VoidCallback onPressed, {required bool isMain}) {
    final mono = context.mono;
    final geometry = RichTextEditorGeometry(mono);
    return Pressable(
      source: 'rich-text-editor',
      // The surface gives the moment close.
      moment: null,
      onPressed: onPressed,
      builder: (context, press) => FocusRing(
        show: press.ring,
        radius: geometry.actionRadius,
        form: FocusRingForm.inside,
        child: SmoothBox(
          duration: mono.duration.fast,
          decoration: BoxDecoration(
            color: press.pressed
                ? mono.color.pressed
                : mono.color.hover.withValues(alpha: press.hovered ? mono.color.hover.a : 0),
            borderRadius: BorderRadius.circular(geometry.actionRadius),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: mono.size.controlMd, minWidth: mono.size.targetMin),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: geometry.actionPadding),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: DirectedText(
                  name,
                  style: textStyleOf(
                    context,
                    MonoTextSize.body,
                    // On the pressed fill, the accent text has a low contrast.
                    color: !isMain
                        ? mono.color.fg2
                        : press.pressed
                        ? mono.color.fgStrong
                        : mono.color.accentText,
                    weight: isMain ? mono.fontWeight.strong : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _Slot { cancel, label, done }

/// The places of the three parts of the header.
///
/// - The two actions get their own widths first. Thus they are fully in the window with each label and each text size.
/// - A label that fits is on one line in the center. It moves to a side only when an action is there.
/// - A longer label has two lines between the actions. It needs a third of the width, and never less than its longest word.
/// - Else the label is below the actions. In a low window, it stays between them.
class _HeaderLayout extends SlottedMultiChildRenderObjectWidget<_Slot, RenderBox> {
  const _HeaderLayout({
    required this.gap,
    required this.isLow,
    required this.cancel,
    required this.label,
    required this.done,
  });

  final double gap;
  final bool isLow;
  final Widget cancel, label, done;

  @override
  Iterable<_Slot> get slots => _Slot.values;

  @override
  Widget childForSlot(_Slot slot) => switch (slot) {
    _Slot.cancel => cancel,
    _Slot.label => label,
    _Slot.done => done,
  };

  @override
  _RenderHeader createRenderObject(BuildContext context) =>
      _RenderHeader(gap: gap, isLow: isLow, direction: Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, _RenderHeader renderObject) => renderObject
    ..gap = gap
    ..isLow = isLow
    ..direction = Directionality.of(context);
}

class _RenderHeader extends RenderBox with SlottedContainerRenderObjectMixin<_Slot, RenderBox> {
  _RenderHeader({required this._gap, required this._isLow, required this._direction});

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  bool _isLow;
  set isLow(bool value) {
    if (value == _isLow) return;
    _isLow = value;
    markNeedsLayout();
  }

  TextDirection _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  // The sequence is also that of a screen reader.
  @override
  Iterable<RenderBox> get children => [for (final slot in _Slot.values) ?childForSlot(slot)];

  @override
  void performLayout() {
    final [cancel, label, done] = children.toList();
    final width = constraints.maxWidth;
    double own(RenderBox part) => part.getMaxIntrinsicWidth(double.infinity);
    // An action that is wider than its half gets the space that the other action does not use.
    final half = math.max(0.0, (width - _gap) / 2);
    cancel.layout(BoxConstraints(maxWidth: math.max(half, width - _gap - own(done))), parentUsesSize: true);
    done.layout(BoxConstraints(maxWidth: math.max(half, width - _gap - cancel.size.width)), parentUsesSize: true);

    final before = cancel.size.width + _gap, after = done.size.width + _gap;
    final free = math.max(0.0, width - before - after);
    final isBetween =
        _isLow || own(label) <= free || free >= width / 3 && free >= label.getMinIntrinsicWidth(double.infinity);
    label.layout(BoxConstraints(maxWidth: isBetween ? free : width), parentUsesSize: true);

    final line = [cancel, done, if (isBetween) label].map((part) => part.size.height).reduce(math.max);
    final center = (width - label.size.width) / 2;
    void place(RenderBox part, double start, double top) => (part.parentData! as BoxParentData).offset = Offset(
      _direction == TextDirection.ltr ? start : width - start - part.size.width,
      top,
    );
    place(cancel, 0, (line - cancel.size.height) / 2);
    place(done, width - done.size.width, (line - done.size.height) / 2);
    place(
      label,
      isBetween ? center.clamp(before, before + free - label.size.width) : center,
      isBetween ? (line - label.size.height) / 2 : line,
    );
    size = constraints.constrain(Size(width, isBetween ? line : line + label.size.height + 2 * _gap));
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

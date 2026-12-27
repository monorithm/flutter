import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import '../button/button_look.dart';
import '../icon_button/icon_button.dart';
import '../progress/spinner.dart';

/// The parts of a message that have space in the frame.
enum _Space {
  /// Only the action, or only the spinner.
  small,

  /// The text, and the action with its name.
  text,

  /// All parts, also the sign.
  all,
}

/// Brings the result of the layout to the builder of the message.
class _MessageConstraints extends BoxConstraints {
  _MessageConstraints(super.size, this.space) : super.tight();

  final _Space space;

  @override
  bool operator ==(Object other) => super == other && other is _MessageConstraints && other.space == space;

  @override
  int get hashCode => Object.hash(super.hashCode, space);
}

enum _Slot { text, action, message }

/// Builds a message with the parts that have space in the frame.
///
/// Its layout measures a real [text] and a real [action], thus each option of the user for a text has its effect. The two do not
/// show, and they have no focus and no semantics.
class _Message extends SlottedMultiChildRenderObjectWidget<_Slot, RenderBox> {
  const _Message({required this.signSize, this.actionGap = 0, required this.text, this.action, required this.builder});

  /// The height of the sign or of the spinner.
  final double signSize;

  /// The gap between [text] and [action].
  final double actionGap;

  final Widget text;
  final Widget? action;

  /// Makes the parts that show.
  final List<Widget> Function(_Space space) builder;

  @override
  Iterable<_Slot> get slots => _Slot.values;

  @override
  Widget? childForSlot(_Slot slot) {
    final action = this.action;
    return switch (slot) {
      _Slot.text => SelectionContainer.disabled(child: text),
      _Slot.action => action == null ? null : SelectionContainer.disabled(child: ExcludeFocus(child: action)),
      _Slot.message => LayoutBuilder(
        builder: (context, constraints) {
          final geometry = ImageFrameGeometry(context.mono);
          final parts = builder((constraints as _MessageConstraints).space);
          return Padding(
            padding: EdgeInsets.all(parts.length > 1 ? geometry.messagePadding : 0),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: geometry.messageGap, children: parts),
          );
        },
      ),
    };
  }

  @override
  SlottedRenderObjectElement<_Slot, RenderBox> createElement() => _MessageElement(this);

  @override
  _RenderMessage createRenderObject(BuildContext context) =>
      _RenderMessage(ImageFrameGeometry(context.mono), signSize, actionGap);

  @override
  void updateRenderObject(BuildContext context, _RenderMessage renderObject) =>
      renderObject.update(ImageFrameGeometry(context.mono), signSize, actionGap);
}

class _MessageElement extends SlottedRenderObjectElement<_Slot, RenderBox> {
  _MessageElement(super.widget);

  /// A test of an app finds only the parts that show.
  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) => visitChildren((child) {
    if (child.slot == _Slot.message) visitor(child);
  });
}

class _RenderMessage extends RenderBox with SlottedContainerRenderObjectMixin<_Slot, RenderBox> {
  _RenderMessage(this._geometry, this._signSize, this._actionGap);

  ImageFrameGeometry _geometry;
  double _signSize;
  double _actionGap;

  void update(ImageFrameGeometry geometry, double signSize, double actionGap) {
    _geometry = geometry;
    _signSize = signSize;
    _actionGap = actionGap;
    markNeedsLayout();
  }

  RenderBox get _message => childForSlot(_Slot.message)!;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    final padding = 2 * _geometry.messagePadding;
    final width = math.max(0.0, size.width - padding);
    double height(RenderBox part) {
      part.layout(BoxConstraints(maxWidth: width), parentUsesSize: true);
      // A word that is wider than the frame.
      return part.getMinIntrinsicWidth(double.infinity) > width ? double.infinity : part.size.height;
    }

    var all = padding + height(childForSlot(_Slot.text)!);
    if (childForSlot(_Slot.action) case final action?) all += _actionGap + height(action);
    final space = size.width < _geometry.compactBelowWidth || all > size.height
        ? _Space.small
        : all + _geometry.messageGap + _signSize > size.height
        ? _Space.text
        : _Space.all;
    _message.layout(_MessageConstraints(size, space));
  }

  @override
  void paint(PaintingContext context, Offset offset) => context.paintChild(_message, offset);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) => visitor(_message);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      _message.hitTest(result, position: position);
}

Widget _text(BuildContext context, String text) => Text(
  text,
  textAlign: TextAlign.center,
  style: textStyleOf(context, MonoTextSize.caption, color: context.mono.color.fgMuted),
);

/// The message of an image that cannot load: a sign, a text, and an action. A frame with no space for the text shows only
/// the action, with its name for a screen reader and in a tooltip.
class FailedMessage extends StatelessWidget {
  /// Makes the message.
  const FailedMessage({
    super.key,
    required this.text,
    required this.action,
    required this.onRetry,
    required this.focusNode,
  });

  /// The problem.
  final String text;

  /// The name of the action.
  final String action;

  /// The action.
  final VoidCallback onRetry;

  /// The focus of the action.
  final FocusNode focusNode;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = ImageFrameGeometry(mono);
    final height = buttonHeight(mono, MonoButtonSize.sm);
    // The gap goes to the look of the button, and not to its target.
    final gap = geometry.messageGap - (math.max(height, mono.size.targetMin) - height) / 2;
    final message = _text(context, text);
    MonoButton button([FocusNode? focusNode]) =>
        MonoButton(size: MonoButtonSize.sm, focusNode: focusNode, onPressed: onRetry, child: Text(action));
    return _Message(
      signSize: geometry.signSize,
      actionGap: gap,
      text: message,
      action: button(),
      builder: (space) => [
        if (space == _Space.all) const _FailedSign(),
        if (space == _Space.small)
          // The target of the action can be higher than the frame.
          Flexible(
            child: MonoIconButton(
              label: action,
              icon: const MonoIcon(MonoIcons.retry),
              variant: MonoIconButtonVariant.secondary,
              size: MonoButtonSize.sm,
              focusNode: focusNode,
              onPressed: onRetry,
            ),
          )
        else
          Column(spacing: gap, children: [message, button(focusNode)]),
      ],
    );
  }
}

/// The message of an image that the system prepares: a spinner and a text. The spinner tells the text to a screen reader.
class ProcessingMessage extends StatelessWidget {
  /// Makes the message.
  const ProcessingMessage({super.key, required this.text});

  /// The activity.
  final String text;

  @override
  Widget build(BuildContext context) {
    final size = ImageFrameGeometry(context.mono).spinnerSize;
    final message = _text(context, text);
    return _Message(
      signSize: size,
      text: message,
      builder: (space) => [
        MonoSpinner(label: text, size: size, color: context.mono.color.fgMuted),
        if (space == _Space.all) ExcludeSemantics(child: message),
      ],
    );
  }
}

/// The icon of an image with a line through it.
class _FailedSign extends StatelessWidget {
  const _FailedSign();

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final size = ImageFrameGeometry(mono).signSize;
    return ExcludeSemantics(
      child: CustomPaint(
        foregroundPainter: _LinePainter(mono.color.fgMuted),
        child: MonoIcon(MonoIcons.image, size: size, color: mono.color.fgMuted),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // The grid of the icons: 24, with a line of 1.75.
    final unit = size.width / 24;
    canvas.drawLine(
      Offset(3 * unit, 3 * unit),
      Offset(21 * unit, 21 * unit),
      Paint()
        ..color = color
        ..strokeWidth = 1.75 * unit
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_LinePainter oldDelegate) => oldDelegate.color != color;
}

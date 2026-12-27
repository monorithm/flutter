import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import '../tokens/geometry.g.dart';
import '../tokens/tokens.g.dart';
import 'directed_text.dart';
import 'dismiss.dart';
import 'follow_opener.dart';
import 'motion.dart';
import 'text_style.dart';

/// The content of a tip, and the values of the place of its control.
@immutable
final class TipContent {
  /// Makes the content.
  const TipContent({
    required this.text,
    this.keys,
    this.above = true,
    required this.link,
    required this.textScaler,
    this.groups = const [],
  });

  /// The name or one short fact.
  final String text;

  /// The key of the control, for example "Ctrl B".
  final String? keys;

  /// True: the tip is above the control when there is space.
  final bool above;

  /// The theme, the direction, and the language of the control.
  final OpenerLink link;

  /// The text size at the control.
  final TextScaler textScaler;

  /// The surfaces that contain the control. A press on the tip is a press in them, thus they stay open.
  final List<Object> groups;

  @override
  bool operator ==(Object other) =>
      other is TipContent &&
      other.text == text &&
      other.keys == keys &&
      other.above == above &&
      other.link == link &&
      other.textScaler == textScaler &&
      listEquals(other.groups, groups);

  @override
  int get hashCode => Object.hash(text, keys, above, link, textScaler, Object.hashAll(groups));
}

/// A tip next to its control. It follows the control in each frame, for example at a scroll, and it has no semantics.
class TipView extends StatefulWidget {
  /// Shows [content] next to [box].
  const TipView({
    super.key,
    required this.content,
    required this.leaves,
    required this.box,
    required this.onPointer,
    required this.onLost,
    required this.onGone,
  });

  /// The text and its look.
  final TipContent content;

  /// True starts the exit.
  final bool leaves;

  /// Gives the box of the control, or null when it is not in the tree.
  final ValueGetter<RenderBox?> box;

  /// Tells that the pointer comes onto the tip, or goes out of it.
  final ValueChanged<bool> onPointer;

  /// Called when the control is out of view.
  final VoidCallback onLost;

  /// Called at the end of the exit.
  final VoidCallback onGone;

  @override
  State<TipView> createState() => _TipViewState();
}

class _TipViewState extends State<TipView> with TickerProviderStateMixin {
  late final AnimationController _enter = _controller();
  late final AnimationController _exit = _controller()
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onGone();
    });
  late final CurvedAnimation _enters = CurvedAnimation(parent: _enter, curve: context.mono.easing.easeOut);
  late final CurvedAnimation _exits = CurvedAnimation(parent: _exit, curve: context.mono.easing.easeIn);

  AnimationController _controller() => AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _enter.duration ??= context.mono.duration.fast;
    if (_enter.isDismissed) _enter.forward();
    if (widget.leaves) _leave();
  }

  @override
  void didUpdateWidget(TipView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.leaves) _leave();
  }

  void _leave() {
    if (!_exit.isDismissed) return;
    _exit
      ..duration = context.mono.duration.press
      ..forward();
  }

  @override
  void dispose() {
    _enters.dispose();
    _exits.dispose();
    _enter.dispose();
    _exit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = TooltipGeometry(mono);
    final content = widget.content;
    final padding = MediaQuery.maybeViewPaddingOf(context) ?? EdgeInsets.zero;
    final keyboard = MediaQuery.maybeViewInsetsOf(context)?.bottom ?? 0;
    Widget tip = MouseRegion(
      onEnter: (_) => widget.onPointer(true),
      onExit: (_) => widget.onPointer(false),
      child: Listener(
        behavior: HitTestBehavior.opaque,
        child: FadeTransition(
          opacity: _enters,
          child: FadeTransition(
            opacity: ReverseAnimation(_exits),
            child: FollowOpener(link: content.link, child: _TipLook(content)),
          ),
        ),
      ),
    );
    for (final group in content.groups) {
      tip = OutsidePress(group: group, child: tip);
    }
    // A press on the tip does not take the focus from a text field.
    tip = TextFieldTapRegion(child: tip);
    return _TipPlace(
      box: widget.box,
      above: content.above,
      gap: geometry.tipOffset,
      edge: mono.space.x1,
      maxWidth: geometry.tipMaxWidth,
      window: padding.copyWith(bottom: math.max(padding.bottom, keyboard)),
      pixelRatio: MediaQuery.maybeDevicePixelRatioOf(context) ?? 1,
      enter: _enters,
      offset: reducedMotionOf(context) ? 0 : geometry.openOffset,
      scale: reducedMotionOf(context) ? 1 : mono.scale.menuIn,
      leaves: widget.leaves,
      onLost: widget.onLost,
      child: ExcludeSemantics(child: tip),
    );
  }
}

class _TipLook extends StatelessWidget {
  const _TipLook(this.content);

  final TipContent content;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = TooltipGeometry(mono);
    final color = mono.color.bg;
    return DecoratedBox(
      decoration: BoxDecoration(color: mono.color.fgStrong, borderRadius: BorderRadius.circular(mono.radius.sm)),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: geometry.tipPaddingInline, vertical: geometry.tipPaddingBlock),
        // The key goes to the next line when it does not fit next to the text.
        child: Wrap(
          spacing: geometry.keysGap,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DirectedText(
              content.text,
              textScaler: content.textScaler,
              style: textStyleOf(context, MonoTextSize.caption, color: color),
            ),
            if (content.keys case final keys?)
              Text(
                keys,
                textScaler: content.textScaler,
                textDirection: TextDirection.ltr,
                style: textStyleOf(
                  context,
                  MonoTextSize.caption,
                  color: color.withValues(alpha: mono.opacity.hint),
                  code: true,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The side and the place of a tip.
@immutable
final class TipSpot {
  /// Makes the place.
  const TipSpot({required this.at, required this.above, required this.covers});

  /// The top left corner of the tip.
  final Offset at;

  /// True: the tip is above its control.
  final bool above;

  /// True when there is no space on the two sides: the tip is then on its control.
  final bool covers;
}

/// The place of a tip of [size] at [anchor]: above it at its center, or below it. The tip stays in [view].
TipSpot placeTip({
  required Rect anchor,
  required Size size,
  required Rect view,
  required bool above,
  required double gap,
  required double edge,
}) {
  final spaceAbove = anchor.top - view.top;
  final spaceBelow = view.bottom - anchor.bottom;
  final need = size.height + gap + edge;
  final (own, other) = above ? (spaceAbove, spaceBelow) : (spaceBelow, spaceAbove);
  // With no space on the two sides, the tip takes the side with more space.
  final isAbove = own >= math.min(need, other) ? above : !above;
  final center = anchor.center.dx;
  final inside = math.max(view.left + edge, math.min(center - size.width / 2, view.right - edge - size.width));
  final at = isAbove ? anchor.top - gap - size.height : anchor.bottom + gap;
  // A control as high as the window has no space above it and below it: the tip is then on the control.
  final top = math.max(spaceAbove, spaceBelow) < need
      ? math.max(view.top + edge, math.min(at, view.bottom - edge - size.height))
      : at;
  // A control can be partly out of the window, for example in a row that scrolls. The tip then stays at the control.
  return TipSpot(
    at: Offset(math.max(center - size.width, math.min(inside, center)), top),
    above: isAbove,
    covers: top != at,
  );
}

class _TipPlace extends SingleChildRenderObjectWidget {
  const _TipPlace({
    required this.box,
    required this.above,
    required this.gap,
    required this.edge,
    required this.maxWidth,
    required this.window,
    required this.pixelRatio,
    required this.enter,
    required this.offset,
    required this.scale,
    required this.leaves,
    required this.onLost,
    required super.child,
  });

  final ValueGetter<RenderBox?> box;
  final bool above;
  final double gap;
  final double edge;
  final double maxWidth;
  final EdgeInsets window;
  final double pixelRatio;
  final Animation<double> enter;
  final double offset;
  final double scale;
  final bool leaves;
  final VoidCallback onLost;

  @override
  _RenderTipPlace createRenderObject(BuildContext context) => _RenderTipPlace(this);

  @override
  void updateRenderObject(BuildContext context, _RenderTipPlace renderObject) => renderObject.values = this;
}

/// Reads the place of the control while it paints, after the layout of the frame. Thus the tip and the control move together.
class _RenderTipPlace extends RenderBox with RenderObjectWithChildMixin<RenderBox> {
  _RenderTipPlace(this._values);

  _TipPlace _values;
  set values(_TipPlace values) {
    if (attached && _values.enter != values.enter) {
      _values.enter.removeListener(markNeedsPaint);
      values.enter.addListener(markNeedsPaint);
    }
    _values = values;
    markNeedsLayout();
  }

  final LayerHandle<TransformLayer> _transform = LayerHandle<TransformLayer>();
  TipSpot? _spot;
  bool _isLost = false;
  int? _frame;

  void _follow() {
    // No new frame starts for this: the tip moves only when something else moves.
    _frame = SchedulerBinding.instance.scheduleFrameCallback((_) {
      _follow();
      markNeedsPaint();
    }, scheduleNewFrame: false);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _values.enter.addListener(markNeedsPaint);
    _follow();
  }

  @override
  void detach() {
    _values.enter.removeListener(markNeedsPaint);
    if (_frame case final frame?) SchedulerBinding.instance.cancelFrameCallbackWithId(frame);
    super.detach();
  }

  @override
  void dispose() {
    _transform.layer = null;
    super.dispose();
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  void performLayout() {
    size = constraints.biggest;
    child!.layout(
      BoxConstraints(
        maxWidth: math.max(0, math.min(_values.maxWidth, size.width - _values.window.horizontal - 2 * _values.edge)),
      ),
      parentUsesSize: true,
    );
  }

  /// The box of the control in this layer, and its part that shows. Null when it is not in this layer.
  Rect? _anchor() {
    final box = _values.box();
    if (box == null || !box.attached || !box.hasSize) return null;
    var rect = Offset.zero & box.size;
    var visible = rect;
    RenderObject node = box;
    while (node != parent) {
      final above = node.parent;
      if (above == null) return null;
      final matrix = Matrix4.identity();
      above.applyPaintTransform(node, matrix);
      rect = MatrixUtils.transformRect(matrix, rect);
      visible = MatrixUtils.transformRect(matrix, visible);
      final clip = above.describeApproximatePaintClip(node);
      if (clip != null) visible = visible.intersect(clip);
      // A list gives a row that it only keeps a transform of zero, and each number is then NaN: it is not larger than zero.
      if (!(visible.width > 0 && visible.height > 0)) return null;
      node = above;
    }
    return rect.overlaps(Offset.zero & size) ? rect : null;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final anchor = _anchor();
    if (anchor == null) {
      _spot = null;
      if (_isLost) return;
      _isLost = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (attached) _values.onLost();
      });
      return;
    }
    final spot = placeTip(
      anchor: anchor,
      size: child!.size,
      view: _values.window.deflateRect(Offset.zero & size),
      above: _values.above,
      gap: _values.gap,
      edge: _values.edge,
    );
    // On a full pixel of the screen, the text is sharp.
    double sharp(double value) => (value * _values.pixelRatio).roundToDouble() / _values.pixelRatio;
    _spot = TipSpot(at: Offset(sharp(spot.at.dx), sharp(spot.at.dy)), above: spot.above, covers: spot.covers);
    _transform.layer = context.pushTransform(
      needsCompositing,
      offset,
      _matrix,
      _paintChild,
      oldLayer: _transform.layer,
    );
  }

  void _paintChild(PaintingContext context, Offset offset) => context.paintChild(child!, offset);

  /// The entrance starts nearer to the control, at a smaller scale.
  Matrix4 get _matrix {
    final spot = _spot;
    if (spot == null) return Matrix4.identity();
    final start = 1 - _values.enter.value;
    final scale = 1 - (1 - _values.scale) * start;
    final origin = Offset(child!.size.width / 2, spot.above ? child!.size.height : 0);
    final at = spot.at + origin + Offset(0, (spot.above ? 1 : -1) * _values.offset * start);
    return Matrix4.translationValues(at.dx, at.dy, 0)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-origin.dx, -origin.dy, 0, 1);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) => transform.multiply(_matrix);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final spot = _spot;
    // During its exit, and on its control, the tip takes no press: the press is for the control.
    if (spot == null || spot.covers || _values.leaves) return false;
    // The gap to the control is a part of the tip. Thus the pointer can go across it.
    final box = spot.at & child!.size;
    final area = Rect.fromLTRB(
      box.left,
      box.top - (spot.above ? 0 : _values.gap),
      box.right,
      box.bottom + (spot.above ? _values.gap : 0),
    );
    if (!area.contains(position)) return false;
    return result.addWithPaintOffset(
      offset: spot.at,
      position: position,
      hitTest: (result, local) =>
          child!.hitTest(result, position: Offset(local.dx, clampDouble(local.dy, 0, child!.size.height - 1))),
    );
  }
}

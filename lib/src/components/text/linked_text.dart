import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/field_value.dart';
import '../../base/last_input.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/tab_order.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/tokens.g.dart';

/// The style of a link in a text with [style]: the accent text color and an underline, thus the color is not the only sign.
TextStyle linkStyle(MonoTokens mono, TextStyle style, {Color? color}) {
  final ink = color ?? mono.color.accentText;
  return style.copyWith(color: ink, decoration: TextDecoration.underline, decorationColor: ink);
}

/// The opacity of a link.
double linkOpacity(MonoTokens mono, PressState state) => !state.enabled
    ? mono.opacity.disabled
    : state.pressed
    ? mono.opacity.linkPressed
    : 1;

/// The place of a link in a text.
@immutable
final class LinkPart {
  /// A link from [start] to [end].
  const LinkPart({required this.start, required this.end, required this.label, required this.onPressed});

  /// The index of its first code unit in the text.
  final int start;

  /// The index after its last code unit.
  final int end;

  /// Its name.
  final String label;

  /// Its action.
  final VoidCallback? onPressed;
}

/// A text whose links get the focus of a keyboard, and continue on the next line.
///
/// A span with a recognizer gets no focus, and a widget in a text does not break over two lines. Thus the text paints the
/// links, and a control with no look is above the lines of each link.
class LinkedText extends StatefulWidget {
  /// Shows [text]. [links] tells the places of its links.
  const LinkedText({
    super.key,
    required this.source,
    required this.text,
    this.links = const [],
    required this.direction,
    required this.align,
    this.maxLines,
    this.scaler,
    this.locale,
    this.semanticLabel,
  });

  /// The component that emits the moments.
  final String source;

  /// The text with its styles. Its children are the parts, in the sequence of the text.
  final TextSpan text;

  /// The links, in the sequence of the text.
  final List<LinkPart> links;

  /// The direction of the text.
  final TextDirection direction;

  /// The place in the line.
  final TextAlign align;

  /// The maximum number of lines.
  final int? maxLines;

  /// The scaler, when it is not the one of the page.
  final TextScaler? scaler;

  /// The language of the text.
  final Locale? locale;

  /// A different text for a screen reader.
  final String? semanticLabel;

  @override
  State<LinkedText> createState() => _LinkedTextState();
}

class _LinkedTextState extends State<LinkedText> {
  final List<_LinkMark> _marks = [];
  int? _focused;
  bool _showsAll = false;

  /// A link got the focus from a key.
  bool _hasKeyFocus = false;
  bool _holdsWatch = false;

  bool get _hasLimit => widget.maxLines != null && widget.links.isNotEmpty;

  /// The paragraph gives its links to a screen reader, but it cannot tell which one has the focus, and it gives no link after the
  /// ellipsis. Then a screen reader gets the full text, and then the links as controls.
  bool get _givesControls => widget.links.isNotEmpty && (_hasLimit || _hasKeyFocus);

  @override
  void initState() {
    super.initState();
    _update();
  }

  @override
  void didUpdateWidget(LinkedText old) {
    super.didUpdateWidget(old);
    _update();
  }

  void _update() {
    while (_marks.length > widget.links.length) {
      _marks.removeLast().dispose();
    }
    if (_focused case final index? when index >= widget.links.length) {
      _focused = null;
      _showsAll = false;
      _hasKeyFocus = false;
    }
    for (var i = _marks.length; i < widget.links.length; i++) {
      _marks.add(_LinkMark(onPressed: () => _press(i)));
    }
    if (_hasLimit != _holdsWatch) {
      _holdsWatch = _hasLimit;
      _holdsWatch ? PressWatch.hold() : PressWatch.release();
    }
  }

  @override
  void dispose() {
    for (final mark in _marks) {
      mark.dispose();
    }
    if (_holdsWatch) PressWatch.release();
    super.dispose();
  }

  /// The press of a screen reader.
  void _press(int index) {
    final action = widget.links[index].onPressed;
    if (action == null) return;
    emitMoment(context, MonoMoment.press, source: widget.source);
    action();
  }

  void _focusChanged(int index, bool focused) {
    if (focused) {
      _focused = index;
      if (LastInput.isKey && !_hasKeyFocus) setState(() => _hasKeyFocus = true);
      if (_hasLimit && LastInput.isKey && !_showsAll) {
        setState(() => _showsAll = true);
        // The link has its place only after the lines open. The scroll of Tab came before that.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final node = FocusManager.instance.primaryFocus;
          if (mounted && _focused == index && node != null) showFocused(node);
        });
      }
    } else if (_focused == index) {
      _focused = null;
      if (_hasKeyFocus && mounted) setState(() => _hasKeyFocus = false);
      // The lines close after the press, or the control below moves away from the pointer.
      if (_showsAll) {
        afterPress(() {
          if (mounted && _focused == null) setState(() => _showsAll = false);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final links = widget.links;
    final givesControls = _givesControls;
    var text = widget.text;
    if (links.isNotEmpty && !givesControls) text = _withActions(text);
    final paragraph = Text.rich(
      // The style is on the text widget, which adds the option for bold text of the user.
      TextSpan(text: text.text, semanticsLabel: text.semanticsLabel, children: text.children),
      style: text.style,
      textDirection: widget.direction,
      textAlign: widget.align,
      maxLines: _showsAll ? null : widget.maxLines,
      overflow: widget.maxLines == null || _showsAll ? null : TextOverflow.ellipsis,
      textScaler: widget.scaler,
      locale: widget.locale,
      semanticsLabel: widget.semanticLabel,
    );
    if (links.isEmpty) return paragraph;
    final mono = context.mono;
    return Semantics(
      container: givesControls,
      explicitChildNodes: givesControls,
      label: givesControls ? widget.text.toPlainText(includePlaceholders: false) : null,
      textDirection: widget.direction,
      child: FocusTraversalGroup(
        policy: OrderedTraversalPolicy(),
        child: _LinkLayout(
          parts: links,
          marks: List.of(_marks),
          ring: (color: mono.color.ring, width: mono.focus.ringWidth, offset: mono.focus.ringOffset),
          radius: mono.radius.xs,
          children: [
            ExcludeSemantics(excluding: givesControls, child: paragraph),
            for (final (index, link) in links.indexed)
              ExcludeSemantics(
                key: ValueKey(index),
                excluding: !givesControls,
                child: FocusTraversalOrder(
                  order: NumericFocusOrder(index.toDouble()),
                  child: Pressable(
                    source: widget.source,
                    role: PressRole.link,
                    target: false,
                    label: link.label,
                    onPressed: link.onPressed,
                    onFocusChange: (focused) => _focusChanged(index, focused),
                    builder: (context, state) => Smooth<double>(
                      value: linkOpacity(mono, state),
                      lerp: lerpDouble,
                      builder: (context, opacity, _) =>
                          _LinkLook(mark: _marks[index], opacity: opacity, ring: state.ring),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Gives each link its action for a screen reader. A pointer does not come to the text, because the control of the link is
  /// above it.
  TextSpan _withActions(TextSpan text) {
    var start = text.text?.length ?? 0;
    var next = 0;
    final children = <InlineSpan>[];
    for (final child in text.children ?? const <InlineSpan>[]) {
      final part = next < widget.links.length ? widget.links[next] : null;
      if (child is TextSpan && part != null && part.start == start) {
        children.add(
          TextSpan(
            text: child.text,
            style: child.style,
            children: child.children,
            semanticsLabel: child.semanticsLabel,
            locale: child.locale,
            recognizer: part.onPressed == null ? null : _marks[next].recognizer,
          ),
        );
        next++;
      } else {
        children.add(child);
      }
      start += child.toPlainText(includeSemanticsLabels: false).length;
    }
    return TextSpan(text: text.text, style: text.style, children: children);
  }
}

/// What the layout, the paint, and the control of one link tell to each other.
class _LinkMark {
  _LinkMark({required VoidCallback onPressed}) : recognizer = TapGestureRecognizer()..onTap = onPressed;

  final TapGestureRecognizer recognizer;

  /// The boxes of its lines, in the text. The list is empty for a link after the ellipsis.
  List<Rect> boxes = const [];
  double opacity = 1;
  bool ring = false;

  void dispose() => recognizer.dispose();
}

typedef _Ring = ({Color color, double width, double offset});

class _LinkLayout extends MultiChildRenderObjectWidget {
  const _LinkLayout({
    required this.parts,
    required this.marks,
    required this.ring,
    required this.radius,
    required super.children,
  });

  final List<LinkPart> parts;
  final List<_LinkMark> marks;
  final _Ring ring;
  final double radius;

  @override
  _RenderLinkLayout createRenderObject(BuildContext context) => _RenderLinkLayout(parts, marks, ring, radius);

  @override
  void updateRenderObject(BuildContext context, _RenderLinkLayout renderObject) =>
      renderObject.update(parts, marks, ring, radius);
}

class _LinkParentData extends ContainerBoxParentData<RenderBox> {}

/// Puts the control of each link above its lines.
class _RenderLinkLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _LinkParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _LinkParentData> {
  _RenderLinkLayout(this._parts, this._marks, this._ring, this._radius);

  List<LinkPart> _parts;
  List<_LinkMark> _marks;
  _Ring _ring;
  double _radius;

  void update(List<LinkPart> parts, List<_LinkMark> marks, _Ring ring, double radius) {
    final isSame =
        parts.length == _parts.length &&
        parts.indexed.every((each) => each.$2.start == _parts[each.$1].start && each.$2.end == _parts[each.$1].end);
    _parts = parts;
    if (!isSame || !listEquals(marks, _marks)) {
      _marks = marks;
      markNeedsLayout();
    }
    if (ring != _ring || radius != _radius) {
      _ring = ring;
      _radius = radius;
      markNeedsPaint();
    }
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _LinkParentData) child.parentData = _LinkParentData();
  }

  static RenderParagraph? _paragraphIn(RenderObject child) {
    if (child is RenderParagraph) return child;
    RenderParagraph? found;
    child.visitChildren((inner) => found ??= _paragraphIn(inner));
    return found;
  }

  @override
  void performLayout() {
    final text = firstChild!..layout(constraints, parentUsesSize: true);
    size = text.size;
    final paragraph = _paragraphIn(text)!;
    var child = childAfter(text);
    for (final (index, part) in _parts.indexed) {
      if (child == null) break;
      final mark = _marks[index]
        ..boxes = _lines(paragraph.getBoxesForSelection(TextSelection(baseOffset: part.start, extentOffset: part.end)));
      final area = mark.boxes.isEmpty
          // A link after the ellipsis keeps a place, thus the focus of a keyboard and a screen reader can go to it.
          ? Rect.fromLTWH(0, math.max(0, size.height - 1), size.width, 1)
          : mark.boxes.reduce((all, box) => all.expandToInclude(box));
      child.layout(BoxConstraints.tight(area.size));
      (child.parentData! as _LinkParentData).offset = area.topLeft;
      child = childAfter(child);
    }
  }

  /// One box for each line. A text with more than one font has more than one box in a line.
  static List<Rect> _lines(List<TextBox> boxes) {
    final lines = <Rect>[];
    for (final box in boxes) {
      final rect = box.toRect();
      if (rect.width <= 0) continue;
      if (lines.isNotEmpty) {
        final last = lines.last;
        final sameLine = rect.center.dy > last.top && rect.center.dy < last.bottom;
        final touches = rect.left <= last.right + 0.5 && rect.right >= last.left - 0.5;
        if (sameLine && touches) {
          lines.last = last.expandToInclude(rect);
          continue;
        }
      }
      lines.add(rect);
    }
    return lines;
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => firstChild!.getDryLayout(constraints);

  @override
  double? computeDryBaseline(covariant BoxConstraints constraints, TextBaseline baseline) =>
      firstChild!.getDryBaseline(constraints, baseline);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => firstChild!.getDistanceToActualBaseline(baseline);

  @override
  double computeMinIntrinsicWidth(double height) => firstChild!.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) => firstChild!.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => firstChild!.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => firstChild!.getMaxIntrinsicHeight(width);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    var child = childAfter(firstChild!);
    for (final mark in _marks) {
      if (child == null) break;
      if (mark.boxes.any((box) => box.contains(position))) {
        final link = child;
        return result.addWithPaintOffset(
          offset: (link.parentData! as _LinkParentData).offset,
          position: position,
          hitTest: (result, position) => link.hitTest(result, position: position),
        );
      }
      child = childAfter(child);
    }
    return firstChild!.hitTest(result, position: position);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final dim = [
      for (final mark in _marks)
        if (mark.opacity < 1) mark,
    ];
    if (dim.isNotEmpty) context.canvas.saveLayer(null, Paint());
    context.paintChild(firstChild!, offset);
    if (dim.isNotEmpty) {
      // Takes a part of the opacity of the words of these links, and of no other words.
      for (final mark in dim) {
        final paint = Paint()
          ..blendMode = BlendMode.dstOut
          ..color = Color.fromRGBO(0, 0, 0, 1 - mark.opacity); // ignore-rule: only the opacity counts
        for (final box in mark.boxes) {
          context.canvas.drawRect(box.shift(offset), paint);
        }
      }
      context.canvas.restore();
    }
    for (var child = childAfter(firstChild!); child != null; child = childAfter(child)) {
      context.paintChild(child, offset + (child.parentData! as _LinkParentData).offset);
    }
    final paint = Paint()..color = _ring.color;
    for (final mark in _marks) {
      if (!mark.ring) continue;
      for (final box in mark.boxes) {
        final inner = RRect.fromRectAndRadius(box.shift(offset), Radius.circular(_radius)).inflate(_ring.offset);
        context.canvas.drawDRRect(inner.inflate(_ring.width), inner, paint);
      }
    }
  }
}

/// Tells the look of a link to the text, which paints it.
class _LinkLook extends LeafRenderObjectWidget {
  const _LinkLook({required this.mark, required this.opacity, required this.ring});

  final _LinkMark mark;
  final double opacity;
  final bool ring;

  @override
  _RenderLinkLook createRenderObject(BuildContext context) => _RenderLinkLook()..update(mark, opacity, ring);

  @override
  void updateRenderObject(BuildContext context, _RenderLinkLook renderObject) =>
      renderObject.update(mark, opacity, ring);
}

class _RenderLinkLook extends RenderBox {
  void update(_LinkMark mark, double opacity, bool ring) {
    if (mark.opacity == opacity && mark.ring == ring) return;
    mark
      ..opacity = opacity
      ..ring = ring;
    // It also marks the text above it, because no repaint boundary is between them.
    markNeedsPaint();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => constraints.biggest;
}

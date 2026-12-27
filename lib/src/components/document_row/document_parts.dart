import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The parts of a document row.
enum DocumentPart {
  /// The page with the type.
  page,

  /// The file name.
  name,

  /// The details, the amount of an upload, or a message.
  line,

  /// The actions.
  actions,
}

typedef _Rules = ({
  double gap,
  double textGap,
  double minTextWidth,
  bool isMessage,
  bool wraps,
  TextDirection direction,
});

/// The places of the parts of a document row: the page, the name with a line below it, and the actions.
///
/// - The actions are next to the texts. With less room than [minTextWidth] for the texts, they go below all other parts.
/// - A message goes below the name and the actions, with the full width, when the row is less high then, or when one of its words
///   has no room next to the actions.
class DocumentParts extends SlottedMultiChildRenderObjectWidget<DocumentPart, RenderBox> {
  /// Puts the parts in their places.
  const DocumentParts({
    super.key,
    required this.gap,
    required this.textGap,
    required this.minTextWidth,
    required this.isMessage,
    required this.wraps,
    required this.page,
    required this.name,
    required this.line,
    required this.actions,
  });

  /// The gap between the page, the texts, and the actions.
  final double gap;

  /// The gap between the name and the line.
  final double textGap;

  /// The width that the texts need next to the actions.
  final double minTextWidth;

  /// True when [line] is a message. It is never cut.
  final bool isMessage;

  /// True when the text of the user is so large that each text wraps. Each word then needs its room next to the actions.
  final bool wraps;

  /// The page with the type.
  final Widget page;

  /// The file name.
  final Widget name;

  /// The line below the name.
  final Widget line;

  /// The actions, or null.
  final Widget? actions;

  @override
  Iterable<DocumentPart> get slots => DocumentPart.values;

  @override
  Widget? childForSlot(DocumentPart slot) => switch (slot) {
    DocumentPart.page => page,
    DocumentPart.name => name,
    DocumentPart.line => line,
    DocumentPart.actions => actions,
  };

  _Rules _rulesOf(BuildContext context) => (
    gap: gap,
    textGap: textGap,
    minTextWidth: minTextWidth,
    isMessage: isMessage,
    wraps: wraps,
    direction: Directionality.of(context),
  );

  @override
  SlottedContainerRenderObjectMixin<DocumentPart, RenderBox> createRenderObject(BuildContext context) =>
      _RenderDocumentParts(_rulesOf(context));

  @override
  void updateRenderObject(
    BuildContext context,
    SlottedContainerRenderObjectMixin<DocumentPart, RenderBox> renderObject,
  ) => (renderObject as _RenderDocumentParts).rules = _rulesOf(context);
}

/// The size of the row, the width that the name gets, and the place of each part from the start side.
typedef _Places = ({Size size, double nameWidth, Map<DocumentPart, Rect> parts});

class _RenderDocumentParts extends RenderBox with SlottedContainerRenderObjectMixin<DocumentPart, RenderBox> {
  _RenderDocumentParts(this._rules);

  _Rules _rules;
  set rules(_Rules value) {
    if (value == _rules) return;
    _rules = value;
    markNeedsLayout();
  }

  RenderBox get _page => childForSlot(DocumentPart.page)!;
  RenderBox get _name => childForSlot(DocumentPart.name)!;
  RenderBox get _line => childForSlot(DocumentPart.line)!;
  RenderBox? get _actions => childForSlot(DocumentPart.actions);

  @override
  Iterable<RenderBox> get children => [for (final part in DocumentPart.values) ?childForSlot(part)];

  /// The longest word of a text that wraps, or three letters and the extension of a name that can be cut.
  static double _least(RenderBox text) => text.getMinIntrinsicWidth(double.infinity);

  _Places _arrange(double width, ChildLayouter layout) {
    final (:gap, :textGap, :minTextWidth, :isMessage, :wraps, direction: _) = _rules;
    final page = layout(_page, const BoxConstraints());
    final actionsBox = _actions;
    final actions = actionsBox == null ? null : layout(actionsBox, BoxConstraints(maxWidth: width));
    // The width of the texts with nothing next to them, and next to the actions.
    final start = page.width + gap;
    final full = math.max(0.0, width - start);
    final next = actions == null ? full : full - gap - actions.width;
    // The sum of some widths can have a small error.
    bool hasRoom(double width) => next + 0.01 >= width;
    final needed = [
      minTextWidth,
      if (wraps) ...[_least(_name), _least(_line)],
    ].reduce(math.max);
    final isBelow = actions != null && !hasRoom(needed);

    // With very little room, the name also uses the gap, thus its extension stays. An action has a blank edge of its own.
    final nameWidth = actions == null || isBelow ? full : math.max(next, math.min(next + gap, _least(_name)));
    final name = layout(_name, BoxConstraints(maxWidth: nameWidth));

    var isMessageBelow = false;
    if (actions != null && !isBelow && isMessage && !wraps) {
      double heightIn(double width) => _line.getDryLayout(BoxConstraints(maxWidth: width)).height;
      final nextHeight = math.max(page.height, name.height + textGap + heightIn(next));
      final belowHeight = math.max(name.height, actions.height) + textGap + heightIn(full);
      isMessageBelow = !hasRoom(_least(_line)) || belowHeight < nextHeight;
    }
    final line = layout(_line, BoxConstraints(maxWidth: isBelow || isMessageBelow ? full : next));

    // The first line has the name. Above a message, it also has the actions, and the page is next to it.
    final first = isMessageBelow ? math.max(name.height, actions!.height) : name.height;
    final texts = first + textGap + line.height;
    var height = math.max(page.height, texts);
    if (actions != null && !isBelow) height = math.max(height, actions.height);
    final top = (height - texts) / 2;
    final actionsTop = switch (actions) {
      null => 0.0,
      _ when isBelow => height + gap,
      _ when isMessageBelow => top + (first - actions.height) / 2,
      _ => (height - actions.height) / 2,
    };
    return (
      size: Size(width, isBelow ? actionsTop + actions.height : height),
      nameWidth: nameWidth,
      parts: {
        DocumentPart.page: Offset(0, isMessageBelow ? 0 : (height - page.height) / 2) & page,
        DocumentPart.name: Offset(start, top + (first - name.height) / 2) & name,
        DocumentPart.line: Offset(start, top + first + textGap) & line,
        if (actions != null) DocumentPart.actions: Offset(width - actions.width, actionsTop) & actions,
      },
    );
  }

  @override
  void performLayout() {
    final places = _arrange(constraints.maxWidth, ChildLayoutHelper.layoutChild);
    size = constraints.constrain(places.size);
    for (final MapEntry(key: part, value: place) in places.parts.entries) {
      (childForSlot(part)!.parentData! as BoxParentData).offset = Offset(
        _rules.direction == TextDirection.ltr ? place.left : places.size.width - place.right,
        place.top,
      );
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_arrange(constraints.maxWidth, ChildLayoutHelper.dryLayoutChild).size);

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) {
    final places = _arrange(constraints.maxWidth, ChildLayoutHelper.dryLayoutChild);
    final line = _name.getDryBaseline(BoxConstraints(maxWidth: places.nameWidth), baseline);
    return line == null ? null : line + places.parts[DocumentPart.name]!.top;
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final line = _name.getDistanceToActualBaseline(baseline);
    return line == null ? null : line + (_name.parentData! as BoxParentData).offset.dy;
  }

  /// Only a message and a large text have words that need their room. Each other text can be cut.
  @override
  double computeMinIntrinsicWidth(double height) {
    final (:gap, :isMessage, :wraps, textGap: _, minTextWidth: _, direction: _) = _rules;
    final texts = math.max(wraps ? _least(_name) : 0, wraps || isMessage ? _least(_line) : 0);
    return math.max(
      _page.getMinIntrinsicWidth(double.infinity) + gap + texts,
      _actions == null ? 0 : _least(_actions!),
    );
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    double widthOf(RenderBox part) => part.getMaxIntrinsicWidth(double.infinity);
    final (:gap, :minTextWidth, textGap: _, isMessage: _, wraps: _, direction: _) = _rules;
    final texts = [minTextWidth, widthOf(_name), widthOf(_line)].reduce(math.max);
    return widthOf(_page) + gap + texts + (_actions == null ? 0 : gap + widthOf(_actions!));
  }

  @override
  double computeMinIntrinsicHeight(double width) => computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _arrange(width, ChildLayoutHelper.dryLayoutChild).size.height;

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children) {
      context.paintChild(child, offset + (child.parentData! as BoxParentData).offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => children.any(
    (child) => result.addWithPaintOffset(
      offset: (child.parentData! as BoxParentData).offset,
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    ),
  );
}

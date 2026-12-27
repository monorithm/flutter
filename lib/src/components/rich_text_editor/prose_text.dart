import 'dart:math' as math;
import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../prose/prose_look.dart';
import '../prose/prose_model.dart';
import 'document.dart';

/// What a screen reader can do in the text of the editor.
@immutable
final class ProseTextActions {
  /// Makes the actions. Null: the action is not available.
  const ProseTextActions({
    required this.label,
    this.hint = '',
    this.focused = false,
    this.readOnly = false,
    this.enabled = true,
    this.invalid = false,
    this.required = false,
    this.onSelect,
    this.onReplace,
    this.onMove,
    this.onFocus,
    this.onCopy,
    this.onCut,
    this.onPaste,
  });

  /// The name of the text box.
  final String label;

  /// The help, the error, and what a key does.
  final String hint;

  /// The text has the focus.
  final bool focused;

  /// The user can only read and select the text.
  final bool readOnly;

  /// The state of the field.
  final bool enabled, invalid, required;

  /// Moves the selection.
  final ValueChanged<TextSelection>? onSelect;

  /// Replaces the text.
  final ValueChanged<String>? onReplace;

  /// Moves the caret by a character or by a word.
  final void Function({required bool forward, required bool extend, required bool byWord})? onMove;

  /// Moves the focus to the text.
  final VoidCallback? onFocus;

  /// The actions of the clipboard.
  final VoidCallback? onCopy, onCut, onPaste;
}

/// Shows a formatted text: its blocks with the look of [ProseLook], the selection, and the places for the handles.
///
/// It has the width of its place and the height of its blocks. A screen reader gets it as a text box when [actions] is set.
class ProseText extends LeafRenderObjectWidget {
  /// Shows [document].
  const ProseText({
    super.key,
    required this.document,
    required this.look,
    this.selection = const TextSelection.collapsed(offset: -1),
    this.selectionFill,
    this.selectionLine,
    this.composing = TextRange.empty,
    this.startHandle,
    this.endHandle,
    this.actions,
  });

  /// The text.
  final ProseDocument document;

  /// The styles and the sizes.
  final ProseLook look;

  /// The selection.
  final TextSelection selection;

  /// The fill of the selected text. Null does not show the selection.
  final Color? selectionFill;

  /// The line below the selected text.
  final Color? selectionLine;

  /// The part that the input method composes.
  final TextRange composing;

  /// The places of the handles of the selection.
  final LayerLink? startHandle, endHandle;

  /// The actions of a screen reader. Null: the text is not a text box.
  final ProseTextActions? actions;

  @override
  RenderProseText createRenderObject(BuildContext context) => RenderProseText(this);

  @override
  void updateRenderObject(BuildContext context, RenderProseText renderObject) => renderObject.update(this);
}

/// The layout and the painting of a [ProseText], and the places of its characters.
class RenderProseText extends RenderBox with RelayoutWhenSystemFontsChangeMixin {
  /// Makes the render object of [ProseText].
  RenderProseText(this._widget);

  ProseText _widget;
  List<BlockLayout> _layouts = const [];

  /// The text on the screen.
  ProseDocument get document => _widget.document;

  /// Takes the new values of the widget.
  void update(ProseText next) {
    final old = _widget;
    _widget = next;
    if (!identical(old.document, next.document) || old.look != next.look || old.composing != next.composing) {
      markNeedsLayout();
      markNeedsSemanticsUpdate();
    } else {
      markNeedsPaint();
      if (old.selection != next.selection || old.actions != next.actions) markNeedsSemanticsUpdate();
    }
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  bool get alwaysNeedsCompositing => _widget.startHandle != null;

  @override
  void systemFontsDidChange() {
    super.systemFontsDidChange();
    _clear();
  }

  void _clear() {
    for (final layout in _layouts) {
      layout.dispose();
    }
    _layouts = const [];
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  List<BlockLayout> _lay(double width, {List<BlockLayout> old = const []}) {
    final blocks = document.blocks;
    final places = itemPlaces(blocks);
    // A block that did not change keeps its layout. The same block can be in the text two times.
    final kept = Map<ProseBlock, BlockLayout>.identity();
    for (final layout in old) {
      if (kept.containsKey(layout.block)) {
        layout.dispose();
      } else {
        kept[layout.block] = layout;
      }
    }
    final out = <BlockLayout>[];
    for (var i = 0; i < blocks.length; i++) {
      final composing = _composingIn(i);
      final before = kept.remove(blocks[i]);
      if (before != null && before.isFor(blocks[i], _widget.look, width, places[i], composing)) {
        out.add(before);
        continue;
      }
      final layout = BlockLayout(blocks[i], _widget.look, width, place: places[i], composing: composing);
      final scroll = before?.scroll ?? (i < old.length && old[i].block.kind == ProseKind.code ? old[i].scroll : 0);
      if (scroll > 0) layout.scroll = math.min(scroll, layout.maxScroll);
      before?.dispose();
      out.add(layout);
    }
    for (final layout in kept.values) {
      layout.dispose();
    }
    return out;
  }

  TextRange _composingIn(int index) {
    final range = _widget.composing;
    if (!range.isValid || range.isCollapsed) return TextRange.empty;
    final start = document.starts[index], length = document.blocks[index].text.length;
    if (range.end <= start || range.start > start + length) return TextRange.empty;
    return TextRange(start: math.max(0, range.start - start), end: math.min(length, range.end - start));
  }

  double _place(List<BlockLayout> layouts) {
    var top = 0.0;
    BlockLayout? before;
    for (final layout in layouts) {
      if (before != null) {
        final isInList = before.block.kind.isItem && layout.block.kind.isItem;
        final isNewList = layout.block.level == 0 && layout.block.start != null;
        top += isInList && !isNewList ? _widget.look.itemGap : _widget.look.blockGap;
      }
      layout.top = top;
      top += layout.height;
      before = layout;
    }
    return top;
  }

  T _measured<T>(double width, T Function(double height, List<BlockLayout> layouts) read) {
    final layouts = _lay(width);
    final result = read(_place(layouts), layouts);
    for (final layout in layouts) {
      layout.dispose();
    }
    return result;
  }

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => _measured(
    double.maxFinite,
    (_, layouts) => layouts.fold(
      0,
      (most, layout) => math.max(most, layout.textOffset.dx + layout.painter.maxIntrinsicWidth.ceilToDouble()),
    ),
  );

  @override
  double computeMinIntrinsicHeight(double width) => _measured(width, (height, _) => height);

  @override
  double computeMaxIntrinsicHeight(double width) => computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(Size(constraints.maxWidth, computeMinIntrinsicHeight(constraints.maxWidth)));

  @override
  void performLayout() {
    assert(constraints.hasBoundedWidth, 'A formatted text needs a width.');
    _layouts = _lay(constraints.maxWidth, old: _layouts);
    size = constraints.constrain(Size(constraints.maxWidth, _place(_layouts)));
  }

  @override
  bool hitTestSelf(Offset position) => true;

  // The places of the characters. All of them are in the coordinates of this box.

  BlockLayout _layoutAt(int position) => _layouts[document.blockAt(position)];

  /// The height of a line of the text.
  double get lineHeight => _layouts.first.painter.preferredLineHeight;

  /// The direction of the block at [position].
  TextDirection directionAt(int position) => _layoutAt(position).direction;

  /// The place of the character that is nearest to [point].
  TextPosition positionAt(Offset point) {
    var index = _layouts.length - 1;
    for (var i = 0; i < _layouts.length - 1; i++) {
      // The space between two blocks belongs to the nearest one.
      if (point.dy < (_layouts[i].top + _layouts[i].height + _layouts[i + 1].top) / 2) {
        index = i;
        break;
      }
    }
    final layout = _layouts[index];
    final own = point - Offset(0, layout.top) - layout.origin;
    final position = layout.painter.getPositionForOffset(own);
    return TextPosition(offset: document.starts[index] + position.offset, affinity: position.affinity);
  }

  TextPosition _own(TextPosition position, int index) =>
      TextPosition(offset: position.offset - document.starts[index], affinity: position.affinity);

  /// The line of the caret at [position]: its rectangle with a width of zero.
  Rect caretAt(TextPosition position) {
    final index = document.blockAt(position.offset);
    final layout = _layouts[index];
    final own = _own(position, index);
    final line = layout.painter.preferredLineHeight;
    final place = layout.painter.getOffsetForCaret(own, Rect.fromLTWH(0, 0, 0, line));
    final full = layout.painter.getFullHeightForCaret(own, Rect.zero);
    // The caret has the height of the letters, in the middle of the line.
    return (place + layout.origin + Offset(0, layout.top)) & Size(0, full > 0 ? full : line);
  }

  /// The boxes of the selected text. An empty block has a narrow box.
  List<Rect> boxesFor(TextSelection selection) {
    if (!selection.isValid || selection.isCollapsed) return const [];
    return [
      for (var i = document.blockAt(selection.start); i <= document.blockAt(selection.end); i++)
        ..._boxesIn(i, selection).map((box) => box.shift(Offset(0, _layouts[i].top))),
    ];
  }

  Iterable<Rect> _boxesIn(int index, TextSelection selection) {
    final layout = _layouts[index];
    final start = document.starts[index], length = document.blocks[index].text.length;
    final from = math.max(0, selection.start - start), to = math.min(length, selection.end - start);
    if (length == 0) {
      if (selection.end <= start) return const [];
      final width = layout.painter.preferredLineHeight / 4;
      final x = layout.direction == TextDirection.ltr ? 0.0 : layout.painter.width - width;
      return [Rect.fromLTWH(x, 0, width, layout.painter.preferredLineHeight).shift(layout.origin)];
    }
    if (to <= from) return const [];
    return layout.painter
        .getBoxesForSelection(
          TextSelection(baseOffset: from, extentOffset: to),
          boxHeightStyle: BoxHeightStyle.strut,
        )
        .map((box) => box.toRect().shift(layout.origin));
  }

  /// The word at [position], in its block.
  TextRange wordAt(TextPosition position) {
    final index = document.blockAt(position.offset);
    final start = document.starts[index];
    final range = _layouts[index].painter.getWordBoundary(_own(position, index));
    return TextRange(start: start + range.start, end: start + range.end);
  }

  /// The line on the screen at [position].
  TextRange lineAt(TextPosition position) {
    final index = document.blockAt(position.offset);
    final start = document.starts[index];
    final range = _layouts[index].painter.getLineBoundary(_own(position, index));
    return TextRange(start: start + range.start, end: start + range.end);
  }

  /// The next place of a word in a direction. At the end of a block, it goes to the next block.
  int wordFrom(int position, {required bool forward}) {
    final index = document.blockAt(position);
    final start = document.starts[index];
    final painter = _layouts[index].painter;
    final own = position - start;
    if (forward) {
      if (own == document.blocks[index].text.length) return math.min(position + 1, document.length);
      final next = painter.wordBoundaries.moveByWordBoundary.getTrailingTextBoundaryAt(own);
      return start + (next ?? document.blocks[index].text.length);
    }
    if (own == 0) return math.max(0, position - 1);
    return start + (painter.wordBoundaries.moveByWordBoundary.getLeadingTextBoundaryAt(own - 1) ?? 0);
  }

  /// The place on the line above or below, at the distance [x] from the left edge. Null: there is no such line.
  TextPosition? lineFrom(TextPosition position, double x, {required bool down}) {
    final index = document.blockAt(position.offset);
    final layout = _layouts[index];
    final own = layout.painter.getOffsetForCaret(_own(position, index), Rect.zero).dy + 1;
    final next = own + (down ? layout.painter.preferredLineHeight : -layout.painter.preferredLineHeight);
    if (next > 0 && next < layout.painter.height) {
      final place = layout.painter.getPositionForOffset(Offset(x - layout.origin.dx, next));
      return TextPosition(offset: document.starts[index] + place.offset, affinity: place.affinity);
    }
    final other = index + (down ? 1 : -1);
    if (other < 0 || other >= _layouts.length) return null;
    final block = _layouts[other];
    final y = down ? 1.0 : block.painter.height - 1;
    final place = block.painter.getPositionForOffset(Offset(x - block.origin.dx, y));
    return TextPosition(offset: document.starts[other] + place.offset, affinity: place.affinity);
  }

  // The scroll of a code block that is wider than the text.

  /// The code block at [point] that can scroll, as the number of its block.
  int? codeAt(Offset point) {
    for (var i = 0; i < _layouts.length; i++) {
      final layout = _layouts[i];
      if (point.dy >= layout.top && point.dy < layout.top + layout.height) return layout.maxScroll > 0 ? i : null;
    }
    return null;
  }

  /// Scrolls a code block by [delta]. The result is false when it did not move.
  bool scrollCode(int index, double delta) {
    if (index >= _layouts.length) return false;
    final layout = _layouts[index];
    final next = (layout.scroll + delta).clamp(0.0, layout.maxScroll);
    if (next == layout.scroll) return false;
    layout.scroll = next;
    markNeedsPaint();
    return true;
  }

  /// Scrolls the code block of [position] until the caret shows in it.
  void showInCode(TextPosition position) {
    final layout = _layoutAt(position.offset);
    if (layout.maxScroll == 0) return;
    final x = caretAt(position).left;
    final pad = _widget.look.codePadding.left;
    final index = document.blockAt(position.offset);
    if (x < pad) scrollCode(index, x - pad);
    if (x > size.width - pad) scrollCode(index, x - size.width + pad);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas;
    final visible = canvas.getLocalClipBounds();
    final fill = _widget.selectionFill;
    final selection = _widget.selection;
    for (var i = 0; i < _layouts.length; i++) {
      final layout = _layouts[i];
      final place = offset + Offset(0, layout.top);
      if (place.dy > visible.bottom || place.dy + layout.height < visible.top) continue;
      layout.paint(
        canvas,
        place,
        below: fill == null || !selection.isValid || selection.isCollapsed || selection.start > document.endOf(i)
            ? null
            : () => _paintSelection(canvas, place, i, fill),
      );
    }
    _paintHandleLinks(context, offset);
  }

  void _paintSelection(Canvas canvas, Offset place, int index, Color fill) {
    final paint = Paint()..color = fill;
    final line = Paint()..color = _widget.selectionLine ?? fill;
    for (final box in _boxesIn(index, _widget.selection)) {
      final rect = box.shift(place);
      canvas.drawRect(rect, paint);
      if (_widget.selectionLine == null) continue;
      canvas.drawRect(Rect.fromLTRB(rect.left, rect.bottom - 1, rect.right, rect.bottom), line);
    }
  }

  void _paintHandleLinks(PaintingContext context, Offset offset) {
    final selection = _widget.selection;
    if (!selection.isValid) return;
    void link(LayerLink? link, int position, TextAffinity affinity) {
      if (link == null) return;
      final caret = caretAt(TextPosition(offset: position, affinity: affinity));
      final place = Offset(caret.left.clamp(0, size.width), caret.bottom.clamp(0, size.height));
      context.pushLayer(LeaderLayer(link: link, offset: place + offset), (_, _) {}, Offset.zero);
    }

    link(_widget.startHandle, selection.start, TextAffinity.downstream);
    link(_widget.endHandle, selection.end, selection.isCollapsed ? TextAffinity.downstream : TextAffinity.upstream);
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    final actions = _widget.actions;
    if (actions == null) return;
    config
      ..isSemanticBoundary = true
      ..isTextField = true
      ..isMultiline = true
      ..isReadOnly = actions.readOnly
      ..isEnabled = actions.enabled
      ..isFocused = actions.focused
      ..isRequired = actions.required
      ..validationResult = actions.invalid ? SemanticsValidationResult.invalid : SemanticsValidationResult.none
      ..label = actions.label
      ..hint = actions.hint
      ..value = document.text
      ..textDirection = _widget.look.direction;
    if (actions.onFocus case final focus?) {
      config
        ..onFocus = focus
        ..onTap = focus;
    }
    if (actions.onSelect case final select? when actions.focused) config.onSetSelection = select;
    if (actions.onReplace case final replace? when actions.focused) {
      config.onSetText = replace;
    }
    final selection = _widget.selection;
    if (actions.focused && selection.isValid) {
      config.textSelection = selection;
      if (actions.onMove case final move?) {
        if (selection.extentOffset > 0) {
          config
            ..onMoveCursorBackwardByCharacter = ((extend) => move(forward: false, extend: extend, byWord: false))
            ..onMoveCursorBackwardByWord = ((extend) => move(forward: false, extend: extend, byWord: true));
        }
        if (selection.extentOffset < document.length) {
          config
            ..onMoveCursorForwardByCharacter = ((extend) => move(forward: true, extend: extend, byWord: false))
            ..onMoveCursorForwardByWord = ((extend) => move(forward: true, extend: extend, byWord: true));
        }
      }
      if (!selection.isCollapsed) {
        if (actions.onCopy case final copy?) config.onCopy = copy;
        if (actions.onCut case final cut?) config.onCut = cut;
      }
      if (actions.onPaste case final paste?) config.onPaste = paste;
    }
  }
}

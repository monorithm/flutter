import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
// The checks need the base of the controls, which is not a part of the API.
// ignore_for_file: implementation_imports
import 'package:monorithm_ui/src/base/held_size.dart';
import 'package:monorithm_ui/src/base/pressable.dart';

/// Looks for the defects of a layout in the part of a page that shows: a text that is cut or that is on a different text, and
/// a control with no name, with a small target, in a bad place, or below a different control.
///
/// Call [examine] at each scroll position. A part is correct when it is correct at one position or more.
class PageCheck {
  /// Examines a page in a window of the size [window].
  PageCheck(this.tester, {required this.window, required this.safe, required this.minTarget});

  /// The tester of the page.
  final WidgetTester tester;

  /// The size of the window.
  final Size window;

  /// The parts of the window with no control.
  final EdgeInsets safe;

  /// The minimum height and width of a control.
  final double minTarget;

  final Map<Object, String> _defects = {};
  final Set<Object> _correct = {};

  /// One line for each defect: its kind, the part of the page, and the numbers.
  List<String> get defects => {
    for (final MapEntry(:key, :value) in _defects.entries)
      if (!_correct.contains(key)) value,
  }.toList();

  /// Writes the result for [part]. The names and the numbers take time, thus only a defect asks for them.
  void _tell(String kind, Object part, String Function() name, {required bool isCorrect, String Function()? numbers}) {
    final key = (kind, part);
    if (isCorrect) {
      _correct.add(key);
    } else {
      _defects.putIfAbsent(key, () => '$kind: ${name()}${numbers == null ? '' : ', ${numbers()}'}');
    }
  }

  /// Examines the parts that show now.
  void examine() {
    final view = tester.binding.renderViews.first;
    final texts = <(RenderBox, Rect, String Function())>[];
    void visit(RenderObject node) {
      if (node is RenderParagraph) _text(node, texts);
      // An icon and a second text have no semantics, but they show.
      if (node is RenderExcludeSemantics) {
        node.visitChildren(visit);
      } else {
        node.visitChildrenForSemantics(visit);
      }
    }

    view.visitChildren(visit);
    _pairs('A text on a text', texts, 3);
    _controls();
    _names(view.owner!.semanticsOwner!.rootSemanticsNode!);
  }

  void _text(RenderParagraph paragraph, List<(RenderBox, Rect, String Function())> shown) {
    final text = paragraph.text.toPlainText(includeSemanticsLabels: false);
    if (text.trim().isEmpty || !paragraph.hasSize || paragraph.size.isEmpty) return;
    // A text that only keeps the size of a control does not show.
    if (_elementOf(paragraph).findAncestorWidgetOfExactType<HiddenContent>() != null) return;
    String part() => '"${text.length > 40 ? '${text.substring(0, 40)}...' : text}" in ${_placeOf(paragraph)}';
    _tell('A text with an ellipsis', paragraph, part, isCorrect: !paragraph.didExceedMaxLines);
    final need = paragraph.textSize;
    _tell(
      'A text out of its box',
      paragraph,
      part,
      isCorrect: need.height <= paragraph.size.height + 1 && need.width <= paragraph.size.width + 1,
      numbers: () => '$need in ${paragraph.size}',
    );
    // Flutter measures a text with a direction mark at its end too narrow, thus a part must not give a text only this width.
    _tell(
      'A text that breaks in a box of its own width',
      paragraph,
      part,
      isCorrect:
          paragraph.constraints.maxWidth < paragraph.getMaxIntrinsicWidth(double.infinity) - 0.02 ||
          need.height <= paragraph.getMinIntrinsicHeight(double.infinity) + 1,
      numbers: () => '$need in ${paragraph.constraints.maxWidth}',
    );
    // Only the words: a space at the end of a line can be out of the box.
    final words = [
      for (final word in RegExp(r'\S+').allMatches(text))
        for (final box in paragraph.getBoxesForSelection(TextSelection(baseOffset: word.start, extentOffset: word.end)))
          box.toRect(),
    ];
    if (words.isEmpty) return;
    final (rect, cut) = _shown(paragraph, words.reduce((all, word) => all.expandToInclude(word)).deflate(1));
    if (rect == null) return;
    _tell('A cut text', paragraph, part, isCorrect: cut == null, numbers: () => cut!);
    shown.add((paragraph, rect, part));
  }

  void _controls() {
    final controls = <(RenderBox, Rect, String Function())>[];
    for (final element
        in find.byWidgetPredicate((widget) => widget is Pressable || widget is EditableText).evaluate()) {
      final box = element.renderObject;
      if (box is! RenderBox || !box.hasSize || box.size.isEmpty || !_isShown(box)) continue;
      final widget = element.widget;
      final control = widget is Pressable ? widget : null;
      String part() => '${control == null ? 'a field' : '"${control.label ?? _textIn(box)}"'} in ${_placeOf(box)}';
      final (rect, cut) = _shown(box, Offset.zero & box.size);
      if (rect == null) continue;
      _tell('A cut control', element, part, isCorrect: cut == null, numbers: () => cut!);
      final full = MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
      final isInX = full.left >= safe.left - 0.5 && full.right <= window.width - safe.right + 0.5;
      final isInY = full.top >= safe.top - 0.5 && full.bottom <= window.height - safe.bottom + 0.5;
      _tell(
        'A control out of the safe area',
        element,
        part,
        isCorrect: (isInX || _scrolls(element, Axis.horizontal)) && (isInY || _scrolls(element, Axis.vertical)),
        numbers: () => '$full',
      );
      controls.add((box, rect, part));
      if (control == null || control.role == PressRole.link) continue;
      _tell(
        'A small target',
        element,
        part,
        isCorrect: full.width >= minTarget - 0.01 && full.height >= minTarget - 0.01,
        numbers: () => '${full.size}',
      );
      // A control that ignores a press does it for a reason: it does not show, or its editor is read only.
      if (_ignoresPress(box)) continue;
      final isFull = (rect.width - full.width).abs() < 1 && (rect.height - full.height).abs() < 1;
      if (!isFull || !(Offset.zero & window).contains(full.center)) continue;
      final hits = tester.hitTestOnBinding(full.center).path.map((entry) => entry.target).whereType<RenderObject>();
      _tell('A covered control', element, part, isCorrect: hits.any((hit) => _isIn(hit, box)), numbers: () => '$full');
    }
    _pairs('A control on a control', controls, 3);
  }

  void _pairs(String kind, List<(RenderBox, Rect, String Function())> parts, double least) {
    for (final (index, (box, rect, part)) in parts.indexed) {
      for (final (otherBox, otherRect, other) in parts.skip(index + 1)) {
        final both = rect.intersect(otherRect);
        if (both.width < least || both.height < least) {
          _correct.add((kind, (box, otherBox)));
          continue;
        }
        // A control can be on a large one, for example an action on a video.
        final isInside = parts.first.$1 is! RenderParagraph && (both == rect || both == otherRect);
        if (isInside || _isIn(box, otherBox) || _isIn(otherBox, box)) continue;
        _tell(kind, (box, otherBox), () => '${part()} and ${other()}', isCorrect: false, numbers: () => '${both.size}');
      }
    }
  }

  void _names(SemanticsNode node) {
    node.visitChildren((child) {
      _names(child);
      return true;
    });
    if (node.isMergedIntoParent || node.isInvisible) return;
    final data = node.getSemanticsData();
    if (data.flagsCollection.isHidden || !data.hasAction(SemanticsAction.tap)) return;
    final hasName = data.label.isNotEmpty || data.tooltip.isNotEmpty || data.value.isNotEmpty;
    _tell(
      'A control with no name',
      node.id,
      () => 'node ${node.id}',
      isCorrect: hasName,
      numbers: () => '${node.rect}',
    );
  }

  /// The part of [rect] that shows in the window, and what cuts it on an axis with no scroll.
  (Rect?, String?) _shown(RenderObject box, Rect rect) {
    var visible = rect;
    String? cut;
    final scrolls = <Axis>{};
    for (var node = box; node.parent != null && node.parent is! RenderView; node = node.parent!) {
      final above = node.parent!;
      final step = Matrix4.identity();
      above.applyPaintTransform(node, step);
      visible = MatrixUtils.transformRect(step, visible);
      if (above is RenderAbstractViewport) {
        // The grid of a table scrolls on the two axes, and it is not a widget with a scroll position around it.
        final position = above is RenderViewportBase || '${above.runtimeType}' == '_RenderSingleChildViewport'
            ? Scrollable.maybeOf(_elementOf(above))?.position
            : null;
        scrolls.addAll(position == null ? Axis.values : [position.axis]);
      }
      final clip = above.describeApproximatePaintClip(node);
      if (clip == null) continue;
      final x = math.max(clip.left - visible.left, visible.right - clip.right);
      final y = math.max(clip.top - visible.top, visible.bottom - clip.bottom);
      visible = visible.intersect(clip);
      if (visible.width <= 0 || visible.height <= 0) return (null, null);
      if ((x > 1 && !scrolls.contains(Axis.horizontal)) || (y > 1 && !scrolls.contains(Axis.vertical))) {
        cut ??= '${above.runtimeType} cuts ${math.max(0, x).round()} x ${math.max(0, y).round()}';
      }
    }
    return visible.overlaps(Offset.zero & window) ? (visible, cut) : (null, null);
  }

  bool _isShown(RenderObject box) {
    for (var node = box; node.parent != null; node = node.parent!) {
      final above = node.parent!;
      if (above is RenderExcludeSemantics) continue;
      var isShown = false;
      above.visitChildrenForSemantics((child) => isShown = isShown || child == node);
      if (!isShown) return false;
    }
    return true;
  }

  static bool _ignoresPress(RenderObject box) {
    for (RenderObject? part = box; part != null; part = part.parent) {
      if (part is RenderIgnorePointer && part.ignoring) return true;
      if (part is RenderAbsorbPointer && part.absorbing) return true;
    }
    return false;
  }

  bool _scrolls(Element element, Axis axis) {
    for (var scroll = Scrollable.maybeOf(element); scroll != null; scroll = Scrollable.maybeOf(scroll.context)) {
      final position = scroll.position;
      if (position.axis == axis && position.hasContentDimensions && position.maxScrollExtent > 0) return true;
    }
    return false;
  }

  static bool _isIn(RenderObject node, RenderObject above) {
    for (RenderObject? part = node; part != null; part = part.parent) {
      if (part == above) return true;
    }
    return false;
  }

  static String _textIn(RenderObject node) {
    if (node is RenderParagraph) return node.text.toPlainText();
    var text = '';
    node.visitChildren((child) => text = text.isEmpty ? _textIn(child) : text);
    return text;
  }

  static Element _elementOf(RenderObject node) => (node.debugCreator! as DebugCreator).element;

  /// The two nearest components around [node].
  static String _placeOf(RenderObject node) {
    final names = <String>[];
    _elementOf(node).visitAncestorElements((above) {
      final name = '${above.widget.runtimeType}'.replaceFirst(RegExp('<.*'), '');
      if (name.startsWith('Mono') && !const {'MonoText', 'MonoTheme', 'MonoApp'}.contains(name)) names.add(name);
      return names.length < 2;
    });
    return names.isEmpty ? 'the page' : names.join(' in ');
  }
}

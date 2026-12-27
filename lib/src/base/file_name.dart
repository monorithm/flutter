import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../l10n/direction.dart';
import 'directed_text.dart';

final RegExp _extension = RegExp(r'^(.+)(\.[^.\s]{1,8})$', dotAll: true);

/// The extension of a file name with no dot, in capital letters: "PDF". A name with no extension gives an empty text.
String fileType(String name) => (_extension.firstMatch(name)?.group(2) ?? '.').substring(1).toUpperCase();

/// The types of the images. The app decides how its viewer shows them, for example a HEIC photo on a system that cannot read it.
/// An SVG file can hold a script, thus it is not here.
const Set<String> _images = {'JPG', 'JPEG', 'PNG', 'WEBP', 'GIF', 'AVIF', 'HEIC', 'HEIF'};

/// Tells if the viewer opens a file of [type], for example "PDF". It opens PDF files and images.
bool isViewable(String type) => type == 'PDF' || _images.contains(type);

/// True when the text size of the user is more than 130 %. The texts of a file then wrap, and nothing is cut.
bool wrapsFileTexts(BuildContext context) => MediaQuery.textScalerOf(context).scale(10) > 13;

/// A file name on one line. A name with too little space is cut in the middle, thus its last characters and its extension stay.
///
/// - With a text size of more than 130 %, the name wraps, and it is not cut.
/// - A screen reader reads the full name, and a copy of the name gives the full name.
/// - The name has its own direction.
class FileName extends StatelessWidget {
  /// Shows [name].
  const FileName(this.name, {super.key, required this.style});

  /// The name with its extension.
  final String name;

  /// The style.
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    if (wrapsFileTexts(context)) return DirectedText(name, style: style);
    final Widget line = _MiddleCut(
      name: name,
      child: Text(name, style: style, textDirection: directionOf(name, Directionality.of(context)), maxLines: 1),
    );
    return Semantics(
      label: name,
      excludeSemantics: true,
      child: SelectionContainer.maybeOf(context) == null ? line : _FullCopy(name: name, child: line),
    );
  }
}

/// The number of characters that stay before the extension: "2026" in "statement...2026.pdf".
const int _kept = 4;

/// The number of characters that stay before the three dots, while there is space.
const int _shown = 3;

/// A name with this number of characters or less is never cut.
const int _short = 5;

/// The forms of [name] from the longest one to the shortest one. The three dots show the place of the cut.
@visibleForTesting
List<String> cutsOf(String name) {
  final match = _extension.firstMatch(name);
  final letters = (match?.group(1) ?? name).characters.toList();
  final extension = match?.group(2) ?? '';
  if (letters.length <= _short) return [name];
  String cut(int start, int end) {
    final last = letters.length - end;
    // A letter at the cut keeps the form that it has in the word.
    final before = start > 0 && _joins(letters[start - 1], letters[start]) ? _joiner : '';
    final after = end > 0 && _joins(letters[last - 1], letters[last]) ? _joiner : '';
    return '${letters.take(start).join()}$before\u2026$after${letters.skip(last).join()}$extension';
  }

  final kept = letters.length > _kept + _shown ? _kept : 0;
  return [
    name,
    for (var start = letters.length - kept - 1; start >= _shown; start--) cut(start, kept),
    for (var end = kept - 1; end >= 0; end--) cut(_shown, end),
    for (var start = _shown - 1; start >= 0; start--) cut(start, 0),
  ];
}

/// A letter of the Arabic script, which joins the letters of a word, or the line that makes a word longer.
final RegExp _arabic = RegExp(r'^(?:(?=\p{L})\p{Script=Arabic}|\u0640)', unicode: true);

/// The letters that do not join the letter after them, for example alef, dal, reh, and waw.
final RegExp _notNext = RegExp(
  r'^[\u0621-\u0625\u0627\u0629\u062F-\u0632\u0648\u0671-\u0677\u0688-\u0699\u06C0\u06C3-\u06CB\u06CD\u06CF\u06D2\u06D3'
  r'\u06D5\u06EE\u06EF\u0759-\u075B\u076B\u076C\u0771\u0773\u0774\u0778\u0779]',
);

/// The letters that do not join the letter before them.
final RegExp _notBefore = RegExp(r'^[\u0621\u0674]');

/// A letter next to this mark has the form that it has in a word.
const String _joiner = '\u200d';

bool _joins(String before, String next) =>
    _arabic.hasMatch(before) &&
    !_notNext.hasMatch(before) &&
    !before.contains('\u200c') &&
    _arabic.hasMatch(next) &&
    !_notBefore.hasMatch(next);

class _MiddleCut extends SingleChildRenderObjectWidget {
  const _MiddleCut({required this.name, required super.child});

  final String name;

  @override
  _RenderMiddleCut createRenderObject(BuildContext context) => _RenderMiddleCut(name);

  @override
  void updateRenderObject(BuildContext context, _RenderMiddleCut renderObject) => renderObject.name = name;
}

/// Gives the paragraph below it the longest form of the name that has the space.
class _RenderMiddleCut extends RenderProxyBox {
  _RenderMiddleCut(this._name);

  String _name;
  set name(String name) {
    if (_name == name) return;
    _name = name;
    _cuts = null;
    markNeedsLayout();
  }

  List<String>? _cuts;
  List<String> get cuts => _cuts ??= cutsOf(_name);

  /// In a selection area, the paragraph has a parent of its own.
  RenderParagraph get _paragraph {
    RenderObject? found = child;
    while (found is! RenderParagraph) {
      RenderObject? next;
      found!.visitChildren((child) => next ??= child);
      found = next;
    }
    return found;
  }

  /// The style of the paragraph, which has the options of the user already.
  TextSpan _span(String text) => TextSpan(text: text, style: _styleOf(_paragraph.text));

  static TextStyle? _styleOf(InlineSpan span) {
    // A Text puts its span in a span with the style.
    var style = span.style;
    span.visitChildren((child) {
      style = style?.merge(child.style) ?? child.style;
      return true;
    });
    return style;
  }

  double _widthOf(String text) {
    final paragraph = _paragraph;
    // ignore-rule: the style of the paragraph has the options of the user
    final painter = TextPainter(
      text: _span(text),
      textDirection: paragraph.textDirection,
      textScaler: paragraph.textScaler,
      strutStyle: paragraph.strutStyle,
      textHeightBehavior: paragraph.textHeightBehavior,
      locale: paragraph.locale,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  String _fit(double width) {
    if (width.isInfinite || _widthOf(cuts.first) <= width) return cuts.first;
    var (low, high) = (0, cuts.length - 1);
    while (low < high) {
      final middle = (low + high) ~/ 2;
      _widthOf(cuts[middle]) <= width ? high = middle : low = middle + 1;
    }
    return cuts[low];
  }

  @override
  double computeMaxIntrinsicWidth(double height) => _widthOf(cuts.first).ceilToDouble();

  /// The name keeps three characters, the dots, and its end.
  @override
  double computeMinIntrinsicWidth(double height) =>
      cuts.length == 1 ? computeMaxIntrinsicWidth(height) : _widthOf(cuts[math.max(1, cuts.length - _shown - 1)]);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final height = child!.getMinIntrinsicHeight(double.infinity);
    return constraints.constrain(Size(_widthOf(_fit(constraints.maxWidth)), height));
  }

  @override
  void performLayout() {
    final shown = _fit(constraints.maxWidth);
    final paragraph = _paragraph;
    if (paragraph.text.toPlainText() != shown) {
      invokeLayoutCallback<BoxConstraints>((_) => paragraph.text = _span(shown));
    }
    super.performLayout();
  }
}

/// A copy of the name gives the full name, not the name with the cut.
class _FullCopy extends StatefulWidget {
  const _FullCopy({required this.name, required this.child});

  final String name;
  final Widget child;

  @override
  State<_FullCopy> createState() => _FullCopyState();
}

class _FullCopyState extends State<_FullCopy> {
  late final _FullCopyDelegate _delegate = _FullCopyDelegate(widget.name);

  @override
  void didUpdateWidget(_FullCopy oldWidget) {
    super.didUpdateWidget(oldWidget);
    _delegate.name = widget.name;
  }

  @override
  void dispose() {
    _delegate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SelectionContainer(delegate: _delegate, child: widget.child);
}

class _FullCopyDelegate extends StaticSelectionContainerDelegate {
  _FullCopyDelegate(this.name);

  String name;

  @override
  SelectedContent? getSelectedContent() {
    final content = super.getSelectedContent();
    if (content == null) return null;
    // A part of the name that has no cut stays as it is.
    return content.plainText.contains('\u2026') ? SelectedContent(plainText: name) : content;
  }
}

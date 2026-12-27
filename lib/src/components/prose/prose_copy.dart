import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'prose_look.dart';

/// Keeps the blocks and the items apart in a copy of the text. It has an effect only in a selection area of the app.
class ProseCopy extends StatefulWidget {
  /// Puts [before] before the copy of [child]. The [marker] of an item comes only with the start of its text.
  const ProseCopy({super.key, required String this.before, this.marker = '', required this.child});

  /// The full text: its copy does not start with an empty line.
  const ProseCopy.all({super.key, required this.child}) : before = null, marker = '';

  /// The line breaks between this part and the part before it.
  final String? before;

  /// The sign of an item, for example "- ".
  final String marker;

  /// The text.
  final Widget child;

  @override
  State<ProseCopy> createState() => _ProseCopyState();
}

class _ProseCopyState extends State<ProseCopy> {
  _CopyDelegate? _delegate;

  @override
  void dispose() {
    _delegate?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (SelectionContainer.maybeOf(context) == null) return widget.child;
    final delegate = _delegate ??= _CopyDelegate();
    delegate
      ..before = widget.before
      ..marker = widget.marker;
    return SelectionContainer(delegate: delegate, child: widget.child);
  }
}

final RegExp _firstBreaks = RegExp(r'^\n+');

class _CopyDelegate extends StaticSelectionContainerDelegate {
  String? before;
  String marker = '';

  /// A block is in two containers of the prose. When a new text comes, the second one tells the selection area only after the
  /// frame. The selection area then waits for the next frame, and Flutter does not ask for one: the first long press of the user
  /// selects nothing.
  @override
  void add(Selectable selectable) {
    super.add(selectable);
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  @override
  SelectedContent? getSelectedContent() {
    final content = super.getSelectedContent();
    if (content == null || content.plainText.isEmpty) return content;
    if (before == null) return SelectedContent(plainText: content.plainText.replaceFirst(_firstBreaks, ''));
    final text = content.plainText.replaceAll(codeGap, '');
    final range = getSelection();
    final isFromStart = range != null && math.min(range.startOffset, range.endOffset) == 0;
    return SelectedContent(plainText: '$before${isFromStart ? marker : ''}$text');
  }
}

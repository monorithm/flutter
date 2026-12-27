import 'package:flutter/semantics.dart' show OrdinalSortKey, SemanticsRole;
import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/directed_text.dart';
import '../../base/file_name.dart';
import '../../base/focus_after.dart';
import '../../base/focus_ring.dart';
import '../../base/group_name.dart';
import '../../base/kept_focus.dart';
import '../../base/last_input.dart';
import '../../base/spinner.dart';
import '../../base/text_style.dart';
import '../../base/value_track.dart';
import '../../icons/icon_data.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/direction.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import '../icon_button/icon_button.dart';
import '../list_row/list_item.dart';
import '../list_row/list_scope.dart';
import 'document_page.dart';
import 'document_parts.dart';
import 'upload_line.dart';

enum _State { ready, uploading, examining, refused, failed }

/// One file in a list, with its type, its size, its state, and its actions.
///
/// Each constructor is one state. The app shows a different constructor when the state changes: [MonoDocumentRow.uploading],
/// then [MonoDocumentRow.examining], and then the row of a file that is ready. Give each row of one file the same key.
///
/// ```dart
/// MonoDocumentList(
///   label: 'Statements',
///   children: [
///     MonoDocumentRow(
///       name: 'payout-statement-october-2026.pdf',
///       size: 240000,
///       details: '3 pages',
///       onView: _open,
///       onDownload: _download,
///     ),
///     MonoDocumentRow.uploading(name: 'note.pdf', size: 240000, uploaded: 96000, onCancel: _cancel),
///   ],
/// )
/// ```
class MonoDocumentRow extends StatefulWidget {
  /// Makes the row of a file that is ready.
  const MonoDocumentRow({
    super.key,
    required this.name,
    this.type,
    this.size,
    this.details,
    this.onView,
    this.onDownload,
  }) : _state = _State.ready,
       uploaded = 0,
       error = null,
       onCancel = null,
       onRetry = null,
       onRemove = null;

  /// Makes the row of a file during its upload. It shows a bar, the percentage, and the amount.
  const MonoDocumentRow.uploading({
    super.key,
    required this.name,
    this.type,
    required int this.size,
    required this.uploaded,
    this.onCancel,
  }) : _state = _State.uploading,
       details = null,
       error = null,
       onView = null,
       onDownload = null,
       onRetry = null,
       onRemove = null;

  /// Makes the row of a file while the system examines it. The user cannot open the file.
  const MonoDocumentRow.examining({super.key, required this.name, this.type})
    : _state = _State.examining,
      size = null,
      uploaded = 0,
      details = null,
      error = null,
      onView = null,
      onDownload = null,
      onCancel = null,
      onRetry = null,
      onRemove = null;

  /// Makes the row of a file that the app cannot use. [error] tells the problem and the types that the user can use.
  const MonoDocumentRow.refused({super.key, required this.name, this.type, required String this.error, this.onRemove})
    : _state = _State.refused,
      size = null,
      uploaded = 0,
      details = null,
      onView = null,
      onDownload = null,
      onCancel = null,
      onRetry = null;

  /// Makes the row of an upload that failed. The default [error] tells that the upload did not complete.
  const MonoDocumentRow.failed({super.key, required this.name, this.type, this.error, this.onRetry, this.onRemove})
    : _state = _State.failed,
      size = null,
      uploaded = 0,
      details = null,
      onView = null,
      onDownload = null,
      onCancel = null;

  final _State _state;

  /// The file name with its extension. A long name is cut in the middle.
  final String name;

  /// The type, for example "PDF", or a word in the language of the user. The default is the extension of the name.
  final String? type;

  /// The size in bytes. 1 KB is 1000 bytes.
  final int? size;

  /// The bytes that the server has.
  final int uploaded;

  /// One more fact, for example "3 pages".
  final String? details;

  /// The problem.
  final String? error;

  /// Opens the file in the viewer of the app. The action shows only for PDF files and for images: JPG, JPEG, PNG, WebP, GIF,
  /// AVIF, HEIC, and HEIF. The app decides how its viewer shows each type, for example a HEIC photo on a system that cannot
  /// read it.
  final VoidCallback? onView;

  /// Downloads the file.
  final VoidCallback? onDownload;

  /// Stops the upload.
  final VoidCallback? onCancel;

  /// Starts a failed upload again.
  final VoidCallback? onRetry;

  /// Removes the file from the list.
  final VoidCallback? onRemove;

  @override
  State<MonoDocumentRow> createState() => _MonoDocumentRowState();
}

/// The focus of a row. The row gets it only when it has no action.
class _RowNode extends FocusNode {
  _RowNode() : super(debugLabel: 'document row', skipTraversal: true);

  /// Gives the focus to the first action, or to the row.
  void enter() => (readingOrder(traversalDescendants).firstOrNull ?? this).requestFocus();
}

class _MonoDocumentRowState extends State<MonoDocumentRow> {
  final _RowNode _row = _RowNode();
  bool _changed = false;
  bool _showsRing = false;

  @override
  void didUpdateWidget(MonoDocumentRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget._state != widget._state) _changed = true;
    if (!_row.hasFocus) return;
    // The action with the focus can go away, usually with a new state. The row then keeps the focus.
    final focused = FocusManager.instance.primaryFocus!;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final stays = (focused.context?.mounted ?? false) && focused.hasPrimaryFocus;
      if (mounted && !stays) _row.enter();
    });
  }

  @override
  void dispose() {
    _row.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = DocumentRowGeometry(mono);
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context);
    final wraps = wrapsFileTexts(context);
    final name = widget.name;
    final state = widget._state;
    final type = widget.type ?? fileType(name);
    final caption = textStyleOf(context, MonoTextSize.caption, color: color.fgMuted, tabular: true);

    final facts = [
      type,
      if (widget.size case final size?) formats.fileSize(size),
      ?widget.details,
    ].where((fact) => fact.isNotEmpty);
    final details = facts.join(' \u00b7 ');
    final problem = widget.error ?? words.documentRowFailed;
    // The words for a change of the state. The amount of an upload is not in them.
    final spoken = switch (state) {
      _State.ready => [words.documentRowReady, if (details.isNotEmpty) details].join('. '),
      _State.uploading => words.documentRowUploadingName(name),
      _State.examining => words.documentRowExamining,
      _State.refused || _State.failed => problem,
    };
    if (_changed) {
      _changed = false;
      announce(context, state == _State.uploading ? spoken : '$name. $spoken');
    }

    // With a larger text, each line wraps. Else its end can be cut, and only a message has more than one line.
    Widget oneLine(String text, [String? spoken]) => Text(
      text,
      semanticsLabel: spoken,
      style: caption,
      maxLines: wraps ? null : 1,
      overflow: wraps ? null : TextOverflow.ellipsis,
    );
    final line = switch (state) {
      _State.ready => oneLine(facts.map(isolate).join(' \u00b7 '), details),
      _State.uploading => _upload(context, spoken, caption, wraps: wraps),
      _State.examining => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: geometry.spinnerGap,
        children: [
          Spinner(size: geometry.spinnerSize, color: color.fgMuted),
          Flexible(child: oneLine(words.documentRowExamining)),
        ],
      ),
      // The message can be below the actions, but a screen reader gets it first.
      _State.refused || _State.failed => Semantics(
        sortKey: const OrdinalSortKey(0),
        child: DirectedText(problem, style: caption.copyWith(color: color.dangerText)),
      ),
    };
    final hasProblem = state == _State.refused || state == _State.failed;
    final canView = isViewable(type.toUpperCase()) || isViewable(fileType(name));
    final actions = [
      if (state == _State.ready && widget.onView != null && canView)
        _action(words.documentRowViewName(name), MonoIcons.view, widget.onView!),
      if (state == _State.ready && widget.onDownload != null)
        _action(words.documentRowDownloadName(name), MonoIcons.download, widget.onDownload!),
      if (state == _State.uploading && widget.onCancel != null)
        _action(words.documentRowCancelName(name), MonoIcons.close, widget.onCancel!),
      if (state == _State.failed && widget.onRetry != null)
        _action(words.documentRowRetryName(name), MonoIcons.retry, widget.onRetry!),
      if (hasProblem && widget.onRemove != null)
        MonoButton(
          key: const ValueKey('remove'),
          variant: MonoButtonVariant.ghost,
          size: MonoButtonSize.sm,
          semanticLabel: words.documentRowRemoveName(name),
          onPressed: widget.onRemove,
          child: Text(words.documentRowRemove),
        ),
    ];

    final out = ListScope.outOf(context);
    // When the row goes away, a place near it gets the focus.
    return FocusAfter(
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: name,
        child: Focus(
          focusNode: _row,
          includeSemantics: false,
          onFocusChange: (_) => setState(() => _showsRing = _row.hasPrimaryFocus && LastInput.isKey),
          child: RowMark(
            isOutline: false,
            child: Padding(
              // In a list with `flush`, the row goes out of the list by this space, but not at a side with a control of the app.
              padding: out ?? EdgeInsets.zero,
              child: FocusRing(
                show: _showsRing,
                radius: mono.radius.md,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: out == null ? geometry.rowPaddingInline : 0,
                    vertical: geometry.rowPaddingBlock,
                  ),
                  child: DocumentParts(
                    gap: geometry.rowGap,
                    textGap: geometry.textGap,
                    // With a text size of 200 %, the texts get 224 px. Up to 130 %, the name can be cut to three dots and a letter.
                    minTextWidth: wraps ? 9 * 16 * textFactorOf(context) - 64 : 24 * textFactorOf(context),
                    isMessage: hasProblem,
                    wraps: wraps,
                    page: DocumentPage(type: type, hasProblem: hasProblem),
                    // The row has the name for a screen reader.
                    name: ExcludeSemantics(
                      child: FileName(
                        name,
                        style: textStyleOf(
                          context,
                          MonoTextSize.body,
                          weight: mono.fontWeight.strong,
                          color: color.fgStrong,
                        ),
                      ),
                    ),
                    line: line,
                    actions: actions.isEmpty
                        ? null
                        : Semantics(
                            sortKey: const OrdinalSortKey(1),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: state == _State.ready ? geometry.rowGap : 0,
                              children: actions,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _action(String label, MonoIconData icon, VoidCallback onPressed) =>
      MonoIconButton(key: ValueKey(icon.name), label: label, icon: MonoIcon(icon), onPressed: onPressed);

  Widget _upload(BuildContext context, String label, TextStyle style, {required bool wraps}) {
    final geometry = DocumentRowGeometry(context.mono);
    final formats = MonoFormats.of(context);
    final total = widget.size!;
    // The server can have each byte, but the upload is complete only when the app shows the next state.
    final fraction = total > 0 ? (widget.uploaded / total).clamp(0, 0.99).toDouble() : 0.0;
    final percent = total > 0 ? (widget.uploaded * 100 ~/ total).clamp(0, 99) : 0;
    final (:done, total: all) = formats.fileProgress(widget.uploaded, total);
    final amount = MonoLocalizations.of(context).documentRowAmount(formats.percent(percent / 100), done, all);
    final text = DirectedText(
      amount,
      style: style,
      maxLines: wraps ? null : 1,
      overflow: wraps ? null : TextOverflow.ellipsis,
    );
    final bar = ValueTrack(value: fraction, height: geometry.barHeight);
    return Semantics(
      container: true,
      excludeSemantics: true,
      role: SemanticsRole.progressBar,
      // The role needs a number, thus the amount is a part of the name.
      label: '$label, $amount',
      value: '$percent%',
      minValue: '0',
      maxValue: '100',
      child: wraps
          ? Padding(
              padding: EdgeInsets.only(top: context.mono.space.x1),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: geometry.barGap,
                children: [bar, text],
              ),
            )
          : UploadLine(barWidth: geometry.barWidth, gap: geometry.barGap, bar: bar, text: text),
    );
  }
}

/// The rows of some files, with a line between two rows.
///
/// When the app removes the row that has the focus, the focus goes to the next row, or to the previous one. After the last
/// row, it goes to the next control of the page.
class MonoDocumentList extends StatefulWidget {
  /// Makes a list of [children]. Give each child a key.
  const MonoDocumentList({super.key, required this.label, this.flush = false, required this.children});

  /// The name of the list for a screen reader, for example "Statements".
  final String label;

  /// True puts the content of each row at the edge of the list, thus it is in line with a heading above it, for example with the
  /// title of a card. The line between two rows has the same width. Only the focus ring of a row goes out of the list, by 4 px.
  final bool flush;

  /// The rows. Each child is a [MonoDocumentRow], or a builder of one, for example a `ValueListenableBuilder` for the bytes of
  /// one upload. To remove a file, remove its child.
  final List<Widget> children;

  @override
  State<MonoDocumentList> createState() => _MonoDocumentListState();
}

class _MonoDocumentListState extends State<MonoDocumentList> {
  final FocusNode _list = FocusNode(debugLabel: 'document list', canRequestFocus: false, skipTraversal: true);

  @override
  void didUpdateWidget(MonoDocumentList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_list.hasFocus) return;
    // The rows as they are on the screen now. The nodes have the sequence in which the rows came.
    final rows = readingOrder(_list.descendants.whereType<_RowNode>()).cast<_RowNode>();
    final index = rows.indexWhere((row) => row.hasFocus);
    if (index < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      bool isThere(_RowNode row) => row.context?.mounted ?? false;
      if (!mounted || isThere(rows[index])) return;
      (rows.skip(index + 1).where(isThere).firstOrNull ?? rows.take(index).where(isThere).lastOrNull)?.enter();
    });
  }

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = DocumentRowGeometry(mono);
    final line = BorderSide(color: mono.color.lineSubtle, width: geometry.rowLine);
    return ListName(
      widget.label,
      builder: (context, name) => Semantics(
        container: true,
        explicitChildNodes: true,
        role: SemanticsRole.list,
        label: name,
        child: Focus(
          focusNode: _list,
          includeSemantics: false,
          child: ListScope(
            out: widget.flush ? EdgeInsetsDirectional.symmetric(horizontal: geometry.rowPaddingInline) : null,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, row) in widget.children.indexed)
                  DecoratedBox(
                    // The item moves with its row. A global key can be in the tree only one time, thus the item has a key of its own.
                    key: row.key == null ? null : ValueKey(('item', row.key)),
                    decoration: BoxDecoration(border: index == 0 ? null : Border(top: line)),
                    child: Padding(
                      padding: EdgeInsets.only(top: index == 0 ? 0 : line.width),
                      child: ListItem(isFirst: true, child: row),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

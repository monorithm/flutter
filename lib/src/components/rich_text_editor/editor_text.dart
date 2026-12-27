import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/bottom_edge.dart';
import '../../base/written_text.dart';
import '../../l10n/direction.dart';
import '../../theme/mono_theme.dart';
import '../prose/prose_look.dart';
import '../prose/prose_model.dart';
import 'clipboard.dart';
import 'document.dart';
import 'editor_model.dart';
import 'prose_text.dart';
import 'shortcuts.dart';
import 'text_input.dart';
import 'touch_selection.dart';

/// The text of the editor that the user changes: input, caret, selection, keys, clipboard, and scroll.
class EditorText extends StatefulWidget {
  /// Shows the text of [model].
  const EditorText({
    super.key,
    required this.model,
    required this.focusNode,
    required this.label,
    this.hint = '',
    this.placeholder,
    this.padding = EdgeInsets.zero,
    this.minHeight = 0,
    this.maxHeight = double.infinity,
    this.fills = false,
    this.footer,
    this.autofocus = false,
    this.enabled = true,
    this.readOnly = false,
    this.invalid = false,
    this.required = false,
    this.keepsSelection = false,
    this.clipboard,
    this.scrollController,
    this.onEscape,
    this.onTapOutside,
    this.onSelectionChanged,
    this.onPointer,
  });

  /// The text, its selection, and its history.
  final EditorModel model;

  /// The focus of the text.
  final FocusNode focusNode;

  /// The name of the text box for a screen reader.
  final String label;

  /// The description for a screen reader.
  final String hint;

  /// An example that shows while the text is empty.
  final String? placeholder;

  /// The space around the text. It scrolls with the text.
  final EdgeInsetsGeometry padding;

  /// The height of the box. It grows with the text between the two.
  final double minHeight, maxHeight;

  /// True: the box has the full height of its place, as in the full-screen editor.
  final bool fills;

  /// A line below the text that scrolls with it. In a box that is higher than the text, it is at the bottom edge.
  final Widget? footer;

  /// Takes the focus at the start.
  final bool autofocus;

  /// False: the user cannot change the text, and the focus does not go to it.
  final bool enabled;

  /// True: the user can only read, select, and copy the text.
  final bool readOnly;

  /// The states of the field for a screen reader.
  final bool invalid, required;

  /// True shows the selection while the focus is in the toolbar.
  final bool keepsSelection;

  /// Reads and writes the formats on the clipboard.
  final MonoRichTextClipboard? clipboard;

  /// The scroll of the box.
  final ScrollController? scrollController;

  /// Escape, when no menu is open.
  final VoidCallback? onEscape;

  /// A press out of the text and out of its toolbar.
  final TapRegionCallback? onTapOutside;

  /// Called after each frame in which the selection or its place changed.
  final VoidCallback? onSelectionChanged;

  /// Tells the kind of the pointer at each press on the text.
  final ValueChanged<PointerDeviceKind>? onPointer;

  @override
  State<EditorText> createState() => EditorTextState();
}

/// The state of [EditorText]. The toolbar and the menus use it.
class EditorTextState extends State<EditorText>
    with EditorInput<EditorText>, AutomaticKeepAliveClientMixin
    implements UndoManagerClient, WrittenText {
  static const Duration _blink = Duration(milliseconds: 500); // ignore-rule: the caret of the systems, not a motion
  static const double _caretWidth = 2;

  final GlobalKey _textKey = GlobalKey();
  final GlobalKey _boxKey = GlobalKey();
  final ValueNotifier<bool> _caretShows = ValueNotifier(false);
  final ValueNotifier<Offset?> _floating = ValueNotifier(null);
  Offset _floatingStart = Offset.zero;
  Timer? _blinks;
  ScrollController? _ownScroll;
  double? _goalX;
  bool _revealWaits = false;
  bool _comesBack = false;
  bool _hadFocus = false;
  late final TouchSelection _touch = TouchSelection(this);

  ScrollController get _scroll => widget.scrollController ?? (_ownScroll ??= ScrollController());

  @override
  EditorModel get model => widget.model;

  @override
  RenderProseText get textBox => _textKey.currentContext!.findRenderObject()! as RenderProseText;

  /// The place of the text in the tree.
  BuildContext get textContext => _textKey.currentContext!;

  /// The part of the text that shows, in the coordinates of the window.
  Rect get visibleBox {
    final box = _boxKey.currentContext!.findRenderObject()! as RenderBox;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// The selection.
  TextSelection get selection => model.value.selection;

  @override
  Rect get caretLine => textBox.caretAt(selection.isValid ? selection.extent : const TextPosition(offset: 0));

  @override
  bool get isReadOnly => !canWrite;

  @override
  RenderBox? get box => _boxKey.currentContext?.findRenderObject() as RenderBox?;

  @override
  Rect? get lineOfCaret {
    final view = box;
    if (view == null || !view.hasSize) return null;
    final line = MatrixUtils.transformRect(textBox.getTransformTo(view), caretLine);
    // The box shows the line only after its scroll.
    final bottom = math.max(0.0, view.size.height - line.height);
    return Offset(line.left, line.top.clamp(0, bottom)) & line.size;
  }

  /// True when the user can change the text.
  bool get canWrite => widget.enabled && !widget.readOnly;

  /// The handles, the magnifier, and the edit menu.
  TouchSelection get touch => _touch;

  @override
  bool get wantKeepAlive => widget.focusNode.hasFocus;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
    model.addListener(_onModel);
    _scroll.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(EditorText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_onFocus);
      widget.focusNode.addListener(_onFocus);
      _onFocus();
    }
    if (oldWidget.model != widget.model) {
      oldWidget.model.removeListener(_onModel);
      model.addListener(_onModel);
      syncInput();
    }
    if (oldWidget.scrollController != widget.scrollController) {
      (oldWidget.scrollController ?? _ownScroll)?.removeListener(_onScroll);
      _scroll.addListener(_onScroll);
    }
    if (oldWidget.enabled != widget.enabled || oldWidget.readOnly != widget.readOnly) {
      if (!canWrite) closeInput();
      if (canWrite && widget.focusNode.hasFocus) openInput();
      _restartCaret();
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    model.removeListener(_onModel);
    _scroll.removeListener(_onScroll);
    if (UndoManager.client == this) UndoManager.client = null;
    _touch.dispose();
    closeInput();
    _blinks?.cancel();
    _caretShows.dispose();
    _floating.dispose();
    _ownScroll?.dispose();
    super.dispose();
  }

  // The focus.

  void _onFocus() {
    final hasFocus = widget.focusNode.hasFocus;
    if (hasFocus == _hadFocus) return;
    _hadFocus = hasFocus;
    updateKeepAlive();
    if (hasFocus) {
      if (canWrite) openInput();
      if (defaultTargetPlatform == TargetPlatform.iOS) UndoManager.client = this;
      // The caret starts at the end of the text.
      if (!selection.isValid) model.select(TextSelection.collapsed(offset: model.value.document.length));
      reveal();
    } else {
      closeInput();
      if (UndoManager.client == this) UndoManager.client = null;
      _touch.hide();
    }
    _restartCaret();
    setState(() {});
    // The selection stays, but its menu shows only with the focus.
    afterFrame();
  }

  /// Moves the focus to the text and opens the on-screen keyboard.
  void focusText() {
    if (!widget.enabled) return;
    if (widget.focusNode.hasFocus) {
      if (canWrite) openInput();
    } else {
      widget.focusNode.requestFocus();
    }
  }

  // The caret.

  void _restartCaret() {
    _blinks?.cancel();
    _blinks = null;
    final shows = widget.focusNode.hasFocus && canWrite && selection.isValid && selection.isCollapsed;
    _caretShows.value = shows;
    if (!shows || EditableText.debugDeterministicCursor) return;
    _blinks = Timer.periodic(_blink, (_) {
      if (_floating.value == null) _caretShows.value = !_caretShows.value;
    });
  }

  @override
  void updateFloatingCursor(RawFloatingCursorPoint point) {
    if (!selection.isValid) return;
    switch (point.state) {
      case FloatingCursorDragState.Start:
        _floatingStart = caretLine.center;
        _floating.value = _floatingStart;
        _caretShows.value = true;
      case FloatingCursorDragState.Update:
        final at = _floatingStart + (point.offset ?? Offset.zero);
        final size = textBox.size;
        _floating.value = Offset(at.dx.clamp(0, size.width), at.dy.clamp(0, size.height));
        model.select(TextSelection.fromPosition(textBox.positionAt(_floating.value!)));
        _caretShows.value = true;
        reveal();
      case FloatingCursorDragState.End:
        _floating.value = null;
        _restartCaret();
    }
  }

  // The changes of the text and of the selection.

  void _onModel() {
    syncInput();
    _restartCaret();
    if (UndoManager.client == this) UndoManager.setUndoState(canUndo: model.canUndo, canRedo: model.canRedo);
    setState(() {});
    afterFrame();
  }

  @override
  bool get mayPaste => _touch.offersPaste;

  @override
  void afterInput() {
    _goalX = null;
    _touch.hide();
    reveal();
  }

  /// Gives the new places of the selection to the handles and to the menus.
  void afterFrame() {
    if (_placeWaits) return;
    _placeWaits = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _placeWaits = false;
      if (!mounted || !textBox.hasSize) return;
      _touch.update();
      widget.onSelectionChanged?.call();
    });
  }

  bool _placeWaits = false;

  /// Changes the text with a key or with a menu.
  void change(EditorValue next, {ChangeKind kind = ChangeKind.step}) {
    if (!canWrite) return;
    model.change(next, kind: kind);
    _goalX = null;
    reveal();
  }

  /// Moves the selection.
  void select(TextSelection next, {bool reveals = true, bool keepsGoal = false}) {
    if (!keepsGoal) _goalX = null;
    model.select(next);
    if (reveals) reveal();
  }

  void _onScroll() => afterFrame();

  /// The on-screen keyboard or the toolbar above it opens, or the window turns.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final covered = BottomEdge.of(context);
    final width = MediaQuery.sizeOf(context).width;
    if (covered == _covered && width == _width) return;
    _covered = covered;
    _width = width;
    if (widget.focusNode.hasFocus) reveal(comesBack: false);
    afterFrame();
  }

  double _covered = 0, _width = 0;

  /// Scrolls the text and the pages around it until the caret is above the keyboard and above the toolbar.
  ///
  /// A lazy list keeps the row of this editor while the user scrolls to a different place. A change of the text or of the
  /// selection then comes back to the caret. With [comesBack] false, the list stays, for example when the keyboard closes.
  void reveal({bool comesBack = true}) {
    _comesBack |= comesBack;
    if (_revealWaits) return;
    _revealWaits = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final comesBack = _comesBack;
      _revealWaits = _comesBack = false;
      if (!mounted || !textBox.hasSize || !selection.isValid) return;
      textBox.showInCode(selection.extent);
      if (_placeOfCaret.isFinite) {
        _revealCaret();
      } else if (comesBack) {
        textBox.showOnScreen(rect: caretLine);
      }
      if (SchedulerBinding.instance.hasScheduledFrame) _follow(_placeOfCaret, 0);
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  Offset get _placeOfCaret => textBox.localToGlobal(caretLine.topLeft);

  /// Keeps the caret in view while a surface around the text moves, for example a sheet that goes up. It ends when nothing
  /// moves on the screen, or when the caret stays at its place for two frames. Thus it does not work against the user.
  void _follow(Offset before, int still) => SchedulerBinding.instance.addPostFrameCallback((_) {
    if (_revealWaits || !mounted || !widget.focusNode.hasFocus || !textBox.hasSize || !selection.isValid) return;
    final place = _placeOfCaret;
    // The text came back into the view of its list.
    final arrives = place.isFinite && !before.isFinite;
    final moves = arrives || (place - before).distance >= 1;
    if (!moves && still == 2) return;
    if (moves) _revealCaret();
    if (SchedulerBinding.instance.hasScheduledFrame) _follow(_placeOfCaret, moves ? 0 : still + 1);
  });

  void _revealCaret() {
    final caret = caretLine;
    final gap = caret.height / 2;
    var scrollable = Scrollable.maybeOf(_textKey.currentContext!);
    RenderBox? outer;
    while (scrollable != null) {
      final position = scrollable.position;
      final view = scrollable.context.findRenderObject();
      if (position.axis == Axis.vertical && view is RenderBox && view.hasSize) {
        // The text can scroll in the frame after the scroll of the box around it, thus read the place each time.
        final line = MatrixUtils.transformRect(textBox.getTransformTo(view), caret);
        final covered = BottomEdge.coveredOf(context, view);
        final bottom = view.size.height - math.min(covered, view.size.height - caret.height);
        final move = line.top < gap
            ? line.top - gap
            : line.bottom > bottom - gap
            ? math.min(line.bottom - bottom + gap, line.top - gap)
            : 0.0;
        final to = (position.pixels + move).clamp(position.minScrollExtent, position.maxScrollExtent);
        if ((to - position.pixels).abs() >= 1) position.jumpTo(to);
        outer = view;
      }
      scrollable = Scrollable.maybeOf(scrollable.context);
    }
    // A sheet that shows only a part of its content goes up to the caret and the toolbar below it.
    if (outer case final view?) {
      final line = MatrixUtils.transformRect(textBox.getTransformTo(view), caret);
      final bars = math.max(0.0, BottomEdge.of(context) - MediaQuery.viewInsetsOf(context).bottom);
      view.parent?.showOnScreen(
        descendant: view,
        rect: Rect.fromLTRB(line.left, line.top, line.right, line.bottom + gap + bars),
      );
    }
  }

  // The keys.

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    final isCommand = keyboard.isControlPressed || keyboard.isMetaPressed;
    // The input method uses the plain keys while it composes a word. A phone can compose each word, thus a shortcut operates.
    if (isComposing && !isCommand) return WrittenText.pass(event);
    final isPlain = !isCommand && !keyboard.isAltPressed;
    if (event.logicalKey == LogicalKeyboardKey.escape && isPlain) {
      if (_touch.hideMenu()) return KeyEventResult.handled;
      final onEscape = widget.onEscape;
      if (onEscape == null) return KeyEventResult.ignored;
      onEscape();
      return KeyEventResult.handled;
    }
    if (!canWrite) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.tab && isPlain && model.value.isInList) {
      change(model.value.moveItems(back: keyboard.isShiftPressed));
      return KeyEventResult.handled;
    }
    for (final format in EditorFormat.values) {
      if (!EditorShortcut.of(format).accepts(event)) continue;
      model.toggle(format);
      reveal();
      return KeyEventResult.handled;
    }
    if (EditorShortcut.redo.accepts(event)) {
      _undo(model.redo);
      return KeyEventResult.handled;
    }
    // A browser gives the text of this shortcut through the input method.
    if (!kIsWeb && EditorShortcut.pastePlain.accepts(event)) {
      unawaited(paste(plain: true));
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  late final Map<Type, Action<Intent>> _actions = {
    DoNothingAndStopPropagationTextIntent: _ForSystem(() => isConnected),
    DeleteCharacterIntent: _action<DeleteCharacterIntent>(
      (intent) => _delete(intent.forward ? model.value.deleteForward() : model.value.deleteBack()),
    ),
    DeleteToNextWordBoundaryIntent: _action<DeleteToNextWordBoundaryIntent>(
      (intent) => _deleteTo(textBox.wordFrom(selection.extentOffset, forward: intent.forward)),
    ),
    DeleteToLineBreakIntent: _action<DeleteToLineBreakIntent>((intent) {
      final line = textBox.lineAt(selection.extent);
      final to = intent.forward ? line.end : line.start;
      _deleteTo(to == selection.extentOffset ? to + (intent.forward ? 1 : -1) : to);
    }),
    ExtendSelectionByCharacterIntent: _action<ExtendSelectionByCharacterIntent>((intent) {
      if (intent.collapseSelection && !selection.isCollapsed) {
        return select(TextSelection.collapsed(offset: intent.forward ? selection.end : selection.start));
      }
      _move(intent, TextPosition(offset: _characterFrom(selection.extentOffset, forward: intent.forward)));
    }),
    ExtendSelectionToNextWordBoundaryIntent: _action<ExtendSelectionToNextWordBoundaryIntent>(_moveByWord),
    ExtendSelectionToNextWordBoundaryOrCaretLocationIntent:
        _action<ExtendSelectionToNextWordBoundaryOrCaretLocationIntent>(_moveByWord),
    ExtendSelectionToNextParagraphBoundaryIntent: _action<ExtendSelectionToNextParagraphBoundaryIntent>(
      _moveByParagraph,
    ),
    ExtendSelectionToNextParagraphBoundaryOrCaretLocationIntent:
        _action<ExtendSelectionToNextParagraphBoundaryOrCaretLocationIntent>(_moveByParagraph),
    ExtendSelectionToLineBreakIntent: _action<ExtendSelectionToLineBreakIntent>(
      (intent) => _move(intent, _lineEnd(forward: intent.forward)),
    ),
    ExpandSelectionToLineBreakIntent: _action<ExpandSelectionToLineBreakIntent>(
      (intent) => _expandTo(_lineEnd(forward: intent.forward)),
    ),
    ExpandSelectionToDocumentBoundaryIntent: _action<ExpandSelectionToDocumentBoundaryIntent>(
      (intent) => _expandTo(_documentEnd(forward: intent.forward)),
    ),
    ExtendSelectionToDocumentBoundaryIntent: _action<ExtendSelectionToDocumentBoundaryIntent>(
      (intent) => _move(intent, _documentEnd(forward: intent.forward)),
    ),
    ScrollToDocumentBoundaryIntent: _action<ScrollToDocumentBoundaryIntent>((intent) {
      if (!_scroll.hasClients) return;
      final position = _scroll.position;
      position.jumpTo(intent.forward ? position.maxScrollExtent : position.minScrollExtent);
    }),
    ExtendSelectionVerticallyToAdjacentLineIntent: _action<ExtendSelectionVerticallyToAdjacentLineIntent>(
      (intent) => _moveLines(intent, 1),
    ),
    ExtendSelectionVerticallyToAdjacentPageIntent: _action<ExtendSelectionVerticallyToAdjacentPageIntent>((intent) {
      _moveLines(intent, math.max(1, box!.size.height * 0.8 ~/ textBox.lineHeight));
    }),
    SelectAllTextIntent: _action<SelectAllTextIntent>((_) => selectAll()),
    CopySelectionTextIntent: _action<CopySelectionTextIntent>((intent) {
      unawaited(intent.collapseSelection ? cut() : copy());
    }),
    PasteTextIntent: _action<PasteTextIntent>((_) => unawaited(paste())),
    UndoTextIntent: _action<UndoTextIntent>((_) => _undo(model.undo)),
    RedoTextIntent: _action<RedoTextIntent>((_) => _undo(model.redo)),
    TransposeCharactersIntent: _action<TransposeCharactersIntent>((_) => _transpose()),
    // The arrow keys move the caret, not the focus.
    DirectionalFocusIntent: DirectionalFocusAction.forTextField(),
  };

  Action<T> _action<T extends Intent>(void Function(T intent) work) => CallbackAction<T>(
    onInvoke: (intent) {
      if (selection.isValid) work(intent);
      return null;
    },
  );

  void _delete(EditorValue next) => change(next, kind: ChangeKind.deleting);

  void _deleteTo(int place) {
    if (!selection.isCollapsed) return _delete(model.value.deleteSelection());
    final at = selection.extentOffset;
    final to = place.clamp(0, model.value.document.length);
    if (to == at - 1 && model.value.document.isBreak(to)) return _delete(model.value.joinBackward());
    if (to == at) return at == 0 ? _delete(model.value.deleteBack()) : null;
    _delete(model.value.replace(math.min(at, to), math.max(at, to), const []));
  }

  int _characterFrom(int position, {required bool forward}) {
    final document = model.value.document;
    final index = document.blockAt(position);
    final text = document.blocks[index].text, own = position - document.starts[index];
    if (forward) {
      final after = text.substring(own);
      return after.isEmpty ? math.min(position + 1, document.length) : position + after.characters.first.length;
    }
    return own == 0 ? math.max(0, position - 1) : position - text.substring(0, own).characters.last.length;
  }

  void _moveByWord(DirectionalCaretMovementIntent intent) =>
      _move(intent, TextPosition(offset: textBox.wordFrom(selection.extentOffset, forward: intent.forward)));

  void _moveByParagraph(DirectionalCaretMovementIntent intent) {
    final document = model.value.document;
    final at = selection.extentOffset;
    final index = document.blockAt(at);
    final start = document.starts[index], end = document.endOf(index);
    final to = intent.forward
        ? (at == end ? document.endOf(math.min(index + 1, document.blocks.length - 1)) : end)
        : (at == start ? document.starts[math.max(index - 1, 0)] : start);
    _move(intent, TextPosition(offset: to));
  }

  TextPosition _lineEnd({required bool forward}) {
    final line = textBox.lineAt(selection.extent);
    return forward ? TextPosition(offset: line.end, affinity: TextAffinity.upstream) : TextPosition(offset: line.start);
  }

  TextPosition _documentEnd({required bool forward}) => TextPosition(offset: forward ? model.value.document.length : 0);

  void _move(DirectionalCaretMovementIntent intent, TextPosition to, {bool keepsGoal = false}) {
    final base = selection.baseOffset, from = selection.extentOffset;
    final TextSelection next;
    if (intent.collapseSelection) {
      next = TextSelection.fromPosition(to);
    } else if (intent.collapseAtReversal && (from - base) * (to.offset - base) < 0) {
      next = TextSelection.collapsed(offset: base);
    } else {
      next = selection.copyWith(extentOffset: to.offset, affinity: to.affinity);
    }
    select(next, keepsGoal: keepsGoal);
  }

  void _expandTo(TextPosition to) {
    final isBefore = to.offset <= selection.start;
    if (!isBefore && to.offset < selection.end) return;
    select(TextSelection(baseOffset: isBefore ? selection.end : selection.start, extentOffset: to.offset));
  }

  void _moveLines(DirectionalCaretMovementIntent intent, int lines) {
    final x = _goalX ??= caretLine.left;
    var position = selection.extent;
    TextPosition? next;
    for (var i = 0; i < lines; i++) {
      next = textBox.lineFrom(position, x, down: intent.forward);
      if (next == null) break;
      position = next;
    }
    // On the first line, the key up goes to the start of the text, and on the last line, the key down goes to the end.
    if (next == null && lines == 1) position = _documentEnd(forward: intent.forward);
    _move(intent, position, keepsGoal: next != null);
  }

  void _transpose() {
    final value = model.value;
    final document = value.document;
    if (!selection.isCollapsed) return;
    final index = document.blockAt(selection.end);
    final start = document.starts[index], text = document.blocks[index].text;
    var at = selection.end - start;
    if (at == 0 || text.characters.length < 2) return;
    if (at < text.length) at += text.substring(at).characters.first.length;
    final second = text.substring(0, at).characters.last;
    final first = text.substring(0, at - second.length).characters.last;
    final from = start + at - second.length - first.length;
    change(
      value.replace(from, start + at, [
        ...sliceRuns(document.blocks[index].runs, at - second.length, at),
        ...sliceRuns(document.blocks[index].runs, from - start, at - second.length),
      ]),
    );
  }

  void _undo(VoidCallback step) {
    if (!canWrite) return;
    step();
    _goalX = null;
    reveal();
  }

  @override
  void performSelector(String selectorName) {
    final intent = intentForMacOSSelector(selectorName);
    final context = primaryFocus?.context;
    if (intent != null && context != null) Actions.maybeInvoke(context, intent);
  }

  // The history of the system: a gesture with three fingers on an iPhone.

  @override
  void handlePlatformUndo(UndoDirection direction) => direction == UndoDirection.undo ? undo() : redo();

  @override
  void undo() => _undo(model.undo);

  @override
  void redo() => _undo(model.redo);

  @override
  bool get canUndo => canWrite && model.canUndo;

  @override
  bool get canRedo => canWrite && model.canRedo;

  // The clipboard.

  /// Selects all the text.
  void selectAll() => select(TextSelection(baseOffset: 0, extentOffset: model.value.document.length), reveals: false);

  /// Copies the selected text.
  Future<void> copy() => copySelection(model.value, widget.clipboard);

  /// Copies the selected text and removes it.
  Future<void> cut() async {
    if (!canWrite || selection.isCollapsed) return;
    final copied = copySelection(model.value, widget.clipboard);
    change(model.value.deleteSelection());
    await copied;
  }

  /// Puts the text of the clipboard in place of the selection. [plain] takes no format.
  Future<void> paste({bool plain = false}) async {
    if (!canWrite) return;
    final blocks = plain || model.value.isInCode ? null : await readFormats(widget.clipboard);
    final text = blocks == null ? await readText() : null;
    if (!mounted || !canWrite || !selection.isValid) return;
    if (blocks != null) {
      change(model.value.isInCode ? model.value.insert(plainText(blocks)) : pasteBlocks(model.value, blocks));
    } else if (text != null) {
      change(insertPlain(model.value, text, isPaste: !plain));
    }
  }

  // The pointer.

  @override
  void showToolbar() => _touch.showMenu();

  void _scrollCode(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final delta = event.scrollDelta;
    final isShift = HardwareKeyboard.instance.isShiftPressed;
    final x = delta.dx != 0 ? delta.dx : (isShift ? delta.dy : 0.0);
    if (x == 0 || delta.dy.abs() > x.abs()) return;
    final code = textBox.codeAt(textBox.globalToLocal(event.position));
    if (code == null) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) => textBox.scrollCode(code, x));
  }

  int? _draggedCode;

  Widget _codeGestures(Widget child) => RawGestureDetector(
    excludeFromSemantics: true,
    gestures: {
      _CodeScroll: GestureRecognizerFactoryWithHandlers<_CodeScroll>(
        () => _CodeScroll(isOnCode: (position) => textBox.codeAt(textBox.globalToLocal(position)) != null),
        (recognizer) => recognizer
          ..onStart = ((details) => _draggedCode = textBox.codeAt(textBox.globalToLocal(details.globalPosition)))
          ..onUpdate = (details) {
            if (_draggedCode case final code?) textBox.scrollCode(code, -details.delta.dx);
          },
      ),
    },
    child: child,
  );

  void _onTapOutside(PointerDownEvent event) {
    if (widget.onTapOutside case final own?) return own(event);
    // On a phone, a finger can scroll the page and the text keeps the focus, as in the fields of the system.
    final isPhone = defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android;
    if (isPhone && event.kind == PointerDeviceKind.touch) return;
    widget.focusNode.unfocus();
  }

  void _moveBySemantics({required bool forward, required bool extend, required bool byWord}) {
    final at = selection.extentOffset;
    final to = byWord ? textBox.wordFrom(at, forward: forward) : _characterFrom(at, forward: forward);
    select(extend ? selection.copyWith(extentOffset: to) : TextSelection.collapsed(offset: to));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final mono = context.mono;
    final look = ProseLook.of(context);
    final value = model.value;
    final hasFocus = widget.focusNode.hasFocus;
    final canSelect = widget.enabled;
    final caret = _CaretPainter(
      box: () => textBox,
      position: selection.isValid ? selection.extent : null,
      shows: _caretShows,
      floating: _floating,
      color: mono.color.accent,
      width: _caretWidth,
      value: value,
      look: look,
    );
    Widget text = Stack(
      children: [
        ProseText(
          key: _textKey,
          document: value.document,
          look: look,
          selection: selection,
          selectionFill: hasFocus || widget.keepsSelection ? mono.color.accentSoft : null,
          selectionLine: mono.color.accent,
          composing: composing,
          startHandle: _touch.startLink,
          endHandle: _touch.endLink,
          actions: ProseTextActions(
            label: widget.label,
            hint: widget.hint,
            focused: hasFocus,
            enabled: widget.enabled,
            readOnly: widget.readOnly,
            invalid: widget.invalid,
            required: widget.required,
            onFocus: canSelect ? focusText : null,
            onSelect: canSelect ? select : null,
            onReplace: canWrite
                ? (text) => change(
                    EditorValue(ProseDocument(readPlain(text)))
                        .select(TextSelection.collapsed(offset: ProseDocument(readPlain(text)).length)),
                  )
                : null,
            onMove: canSelect ? _moveBySemantics : null,
            onCopy: canSelect ? () => unawaited(copy()) : null,
            onCut: canWrite ? () => unawaited(cut()) : null,
            onPaste: canWrite ? () => unawaited(paste()) : null,
          ),
        ),
        if (value.document.isBlank && widget.placeholder != null)
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Text(
                  widget.placeholder!,
                  style: look.base.copyWith(color: mono.color.fgMuted),
                  textDirection: directionOf(widget.placeholder!, look.direction),
                  strutStyle: StrutStyle.fromTextStyle(look.base, forceStrutHeight: true),
                ),
              ),
            ),
          ),
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(child: CustomPaint(painter: caret)),
          ),
        ),
      ],
    );
    text = Padding(padding: widget.padding, child: _codeGestures(text));
    return TextFieldTapRegion(
      onTapOutside: hasFocus ? _onTapOutside : null,
      child: Actions(
        actions: canSelect ? _actions : const {},
        child: TextMark(
          text: this,
          child: Focus(
            focusNode: widget.focusNode,
            autofocus: widget.autofocus,
            canRequestFocus: widget.enabled,
            includeSemantics: false,
            onKeyEvent: _onKey,
            child: MouseRegion(
              cursor: widget.enabled ? SystemMouseCursors.text : MouseCursor.defer,
              child: Listener(
                onPointerSignal: _scrollCode,
                onPointerDown: (event) => widget.onPointer?.call(event.kind),
                child: _touch.gestures(
                  enabled: widget.enabled,
                  child: CompositedTransformTarget(
                    link: _touch.boxLink,
                    child: ConstrainedBox(
                      key: _boxKey,
                      constraints: BoxConstraints(
                        minHeight: widget.minHeight,
                        maxHeight: math.max(widget.minHeight, widget.maxHeight),
                      ),
                      child: widget.fills
                          ? SizedBox.expand(child: _scroller(text))
                          : Align(alignment: Alignment.topCenter, heightFactor: 1, child: _scroller(text)),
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

  Widget _scroller(Widget child) {
    Widget scroll(Widget content) => SingleChildScrollView(controller: _scroll, primary: false, child: content);
    final footer = widget.footer;
    if (footer == null) return scroll(child);
    return LayoutBuilder(
      builder: (context, constraints) => scroll(
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.minHeight),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [child, footer],
          ),
        ),
      ),
    );
  }
}

/// The keys of a text field on macOS go to the system first, while the input method is connected.
class _ForSystem extends Action<DoNothingAndStopPropagationTextIntent> {
  _ForSystem(this.isConnected);

  final ValueGetter<bool> isConnected;

  @override
  bool isEnabled(DoNothingAndStopPropagationTextIntent intent) => isConnected();

  @override
  bool consumesKey(DoNothingAndStopPropagationTextIntent intent) => false;

  @override
  void invoke(DoNothingAndStopPropagationTextIntent intent) {}
}

/// A horizontal drag that starts on a wide code block scrolls the block.
class _CodeScroll extends HorizontalDragGestureRecognizer {
  _CodeScroll({required this.isOnCode})
    : super(supportedDevices: {PointerDeviceKind.touch, PointerDeviceKind.trackpad, PointerDeviceKind.stylus});

  final bool Function(Offset position) isOnCode;

  @override
  bool isPointerAllowed(PointerEvent event) => isOnCode(event.position) && super.isPointerAllowed(event);
}

class _CaretPainter extends CustomPainter {
  _CaretPainter({
    required this.box,
    required this.position,
    required this.shows,
    required this.floating,
    required this.color,
    required this.width,
    required this.value,
    required this.look,
  }) : super(repaint: Listenable.merge([shows, floating]));

  final RenderProseText Function() box;
  final TextPosition? position;
  final ValueNotifier<bool> shows;
  final ValueNotifier<Offset?> floating;
  final Color color;
  final double width;
  final EditorValue value;
  final ProseLook look;

  @override
  void paint(Canvas canvas, Size size) {
    final position = this.position;
    if (!shows.value || position == null) return;
    var line = box().caretAt(position);
    if (floating.value case final point?) line = line.shift(point - line.center);
    final rect = Rect.fromLTWH(
      (line.left - width / 2).clamp(0, math.max(0, size.width - width)),
      line.top,
      width,
      line.height,
    );
    canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(width / 2)), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_CaretPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.position != position ||
      oldDelegate.color != color ||
      oldDelegate.look != look;
}

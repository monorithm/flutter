import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/text_selection.dart';
import 'document.dart';
import 'editor_text.dart';

/// The selection with a pointer: the taps and the drags, the handles, the magnifier, and the edit menu.
class TouchSelection {
  /// Makes the selection of [_editor].
  TouchSelection(this._editor);

  final EditorTextState _editor;

  /// The place of the box, of the handles, and of the text.
  final LayerLink boxLink = LayerLink(), startLink = LayerLink(), endLink = LayerLink();

  final ValueNotifier<bool> _startShows = ValueNotifier(false);
  final ValueNotifier<bool> _endShows = ValueNotifier(false);
  final ClipboardStatusNotifier _clipboard = ClipboardStatusNotifier();
  SelectionOverlay? _overlay;
  SystemContextMenuController? _systemMenu;
  bool _hasHandles = false;
  bool _hasMenu = false;
  bool _isSystemMenu = false;
  Offset? _menuPoint;
  Offset _dragShift = Offset.zero;
  EdgeDraggingAutoScroller? _scroller;
  Offset? _dragPoint;

  // A drag with a mouse starts here. After a double press it selects words, and after a triple press, blocks.
  TextRange _dragFrom = TextRange.empty;
  int _taps = 1;
  bool _wasFocused = false;
  bool _movesCaret = false;

  static bool get _isApple =>
      defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS;

  static bool get _isAndroid =>
      defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.fuchsia;

  static bool _isPrecise(PointerDeviceKind? kind) =>
      kind == PointerDeviceKind.mouse || kind == PointerDeviceKind.trackpad;

  /// True while the edit menu is open.
  bool get hasMenu => _hasMenu;

  /// True while the menu of the system has Paste, and for a short time after it closes. The system gives the text of its Paste
  /// as a text of the keyboard.
  bool get offersPaste => _offersPaste;
  bool _offersPaste = false;
  Timer? _pasteEnds;

  void _endPaste() {
    _pasteEnds?.cancel();
    // ignore-rule: a time of the system, not a motion
    if (_offersPaste) _pasteEnds = Timer(const Duration(seconds: 1), () => _offersPaste = false);
  }

  /// Ends the use.
  void dispose() {
    hide();
    _overlay?.dispose();
    _overlay = null;
    _systemMenu?.dispose();
    _startShows.dispose();
    _endShows.dispose();
    _clipboard.dispose();
  }

  /// The place of the text at [global]. A press can come after a key and before the next frame. The user then sees the text
  /// before the change, thus the place moves with the letters after the change.
  TextPosition _positionAt(Offset global) {
    final box = _editor.textBox;
    final at = box.positionAt(box.globalToLocal(global));
    final (shown, next) = (box.document, _editor.model.value.document);
    if (identical(shown, next)) return at;
    return TextPosition(offset: movedOffset(at.offset, shown.text, next.text), affinity: at.affinity);
  }

  Rect _global(Rect rect) => MatrixUtils.transformRect(_editor.textBox.getTransformTo(null), rect);

  // The gestures.

  /// Gives the gestures of a text to [child].
  Widget gestures({required bool enabled, required Widget child}) => !enabled
      ? child
      : TextSelectionGestureDetector(
          behavior: HitTestBehavior.translucent,
          onTapDown: _onTapDown,
          onSingleTapUp: _onTapUp,
          onSingleTapCancel: _onCancel,
          onDoubleTapDown: _onDoubleTapDown,
          onTripleTapDown: _onTripleTapDown,
          onSingleLongTapStart: _onLongPress,
          onSingleLongTapMoveUpdate: _onLongPressMove,
          onSingleLongTapEnd: (_) => _endTouchDrag(),
          onSingleLongTapCancel: _onCancel,
          onSecondaryTapDown: _onSecondaryDown,
          onSecondaryTap: _onSecondaryTap,
          onDragSelectionStart: _onDragStart,
          onDragSelectionUpdate: _onDragUpdate,
          onDragSelectionEnd: _onDragEnd,
          child: child,
        );

  void _select(TextSelection next, {bool reveals = false}) => _editor.select(next, reveals: reveals);

  void _onTapDown(TapDragDownDetails details) {
    _wasFocused = _editor.widget.focusNode.hasFocus;
    if (!_isPrecise(details.kind)) return;
    _hideAll();
    final at = _positionAt(details.globalPosition);
    if (HardwareKeyboard.instance.isShiftPressed && _editor.selection.isValid) {
      _select(_editor.selection.copyWith(extentOffset: at.offset, affinity: at.affinity));
    } else if (details.consecutiveTapCount == 1) {
      _select(TextSelection.fromPosition(at));
    }
    _editor.focusText();
  }

  void _onTapUp(TapDragUpDetails details) {
    if (_isPrecise(details.kind)) return;
    final at = _positionAt(details.globalPosition);
    final selection = _editor.selection;
    if (_isApple) {
      // On an iPhone, a tap puts the caret at the edge of a word. A tap on the caret or on the selection opens the menu.
      final word = _editor.textBox.wordAt(at);
      final edge = at.offset <= word.start || at.offset - word.start < (word.end - word.start) / 2
          ? word.start
          : word.end;
      final next = TextSelection.collapsed(offset: details.kind == PointerDeviceKind.touch ? edge : at.offset);
      final isSame = selection.isValid && selection.isCollapsed && selection.extentOffset == next.extentOffset;
      final isIn =
          selection.isValid && !selection.isCollapsed && at.offset >= selection.start && at.offset <= selection.end;
      if (_wasFocused && (isSame || isIn)) {
        _editor.focusText();
        return _hasMenu ? _hideMenuOnly() : showMenu();
      }
      _hideAll();
      _select(next);
    } else {
      _hideAll();
      _select(TextSelection.fromPosition(at));
      // Android shows a handle at the caret.
      if (details.kind == PointerDeviceKind.touch && !_editor.model.value.document.isBlank) _hasHandles = true;
    }
    _editor
      ..focusText()
      ..reveal()
      ..afterFrame();
  }

  TextRange _unitAt(TextPosition at, int taps) {
    if (taps < 2) return TextRange.collapsed(at.offset);
    if (taps == 2) return _editor.textBox.wordAt(at);
    final document = _editor.model.value.document;
    final index = document.blockAt(at.offset);
    return TextRange(start: document.starts[index], end: document.endOf(index));
  }

  void _selectUnit(Offset global, int taps, PointerDeviceKind? kind) {
    final unit = _unitAt(_positionAt(global), taps);
    _select(TextSelection(baseOffset: unit.start, extentOffset: unit.end));
    _editor.focusText();
    if (_isPrecise(kind)) return;
    _hasHandles = true;
    showMenu();
  }

  void _onDoubleTapDown(TapDragDownDetails details) => _selectUnit(details.globalPosition, 2, details.kind);

  void _onTripleTapDown(TapDragDownDetails details) => _selectUnit(details.globalPosition, 3, details.kind);

  // The drag of a mouse selects. The drag of a finger moves the caret.

  void _onDragStart(TapDragStartDetails details) {
    _taps = details.consecutiveTapCount;
    final at = _positionAt(details.globalPosition);
    if (_isPrecise(details.kind)) {
      final selection = _editor.selection;
      _dragFrom = HardwareKeyboard.instance.isShiftPressed && selection.isValid
          ? TextRange.collapsed(selection.baseOffset)
          : _unitAt(at, _taps);
      return;
    }
    final selection = _editor.selection;
    _movesCaret = false;
    if (!_wasFocused || !selection.isValid || !selection.isCollapsed) return;
    // On an iPhone, only a drag that starts at the caret moves it.
    final caret = _global(_editor.caretLine).inflate(24);
    if (_isApple && !caret.contains(details.globalPosition)) return;
    _movesCaret = true;
    _hideMenuOnly();
    _moveCaretTo(details.globalPosition);
  }

  void _onDragUpdate(TapDragUpdateDetails details) {
    if (_isPrecise(details.kind)) {
      _dragPoint = details.globalPosition;
      _selectTo(details.globalPosition);
      _scrollAtEdge(details.globalPosition);
    } else if (_movesCaret) {
      _dragPoint = details.globalPosition;
      _moveCaretTo(details.globalPosition);
      _scrollAtEdge(details.globalPosition);
    }
  }

  void _onDragEnd(TapDragEndDetails details) {
    _stopScroll();
    if (_movesCaret) _endMagnifier();
    _movesCaret = false;
  }

  void _selectTo(Offset global) {
    final unit = _unitAt(_positionAt(global), _taps);
    final isBefore = unit.start < _dragFrom.start;
    _select(
      TextSelection(
        baseOffset: isBefore ? _dragFrom.end : _dragFrom.start,
        extentOffset: isBefore
            ? unit.start
            : unit.end < _dragFrom.end
            ? _dragFrom.end
            : unit.end,
      ),
    );
  }

  void _moveCaretTo(Offset global) {
    _select(TextSelection.fromPosition(_positionAt(global)));
    _showMagnifier(global);
  }

  // The long press.

  void _onLongPress(LongPressStartDetails details) {
    _wasFocused = _editor.widget.focusNode.hasFocus;
    _hideAll();
    _editor.focusText();
    if (_isApple && _wasFocused && _editor.canWrite) {
      _taps = 1;
      _moveCaretTo(details.globalPosition);
      return;
    }
    _taps = 2;
    final word = _unitAt(_positionAt(details.globalPosition), 2);
    _dragFrom = word;
    _select(TextSelection(baseOffset: word.start, extentOffset: word.end));
    _showMagnifier(details.globalPosition);
  }

  void _onLongPressMove(LongPressMoveUpdateDetails details) {
    _dragPoint = details.globalPosition;
    if (_taps == 1) {
      _moveCaretTo(details.globalPosition);
    } else {
      _selectTo(details.globalPosition);
      _showMagnifier(details.globalPosition);
    }
    _scrollAtEdge(details.globalPosition);
  }

  /// The system takes the finger away, for example for a call. There is no end of the drag then.
  void _onCancel() {
    _stopScroll();
    _endMagnifier();
    _movesCaret = false;
  }

  void _endTouchDrag() {
    _stopScroll();
    _endMagnifier();
    _hasHandles = true;
    showMenu();
  }

  // The secondary button of a mouse opens the edit menu.

  void _onSecondaryDown(TapDownDetails details) {
    _menuPoint = details.globalPosition;
    final at = _positionAt(details.globalPosition);
    final selection = _editor.selection;
    final isIn =
        selection.isValid && !selection.isCollapsed && at.offset >= selection.start && at.offset <= selection.end;
    if (isIn) return;
    final unit = _unitAt(at, _isApple ? 2 : 1);
    _select(TextSelection(baseOffset: unit.start, extentOffset: unit.end));
  }

  void _onSecondaryTap() {
    final point = _menuPoint;
    _editor.focusText();
    showMenu(at: point);
  }

  // The scroll at the edge of the box.

  void _scrollAtEdge(Offset global) {
    final scrollable = Scrollable.maybeOf(_editor.textContext);
    if (scrollable == null) return;
    if (_scroller?.scrollable != scrollable) {
      _scroller?.stopAutoScroll();
      _scroller = EdgeDraggingAutoScroller(
        scrollable,
        velocityScalar: 20,
        onScrollViewScrolled: () {
          final point = _dragPoint;
          if (point == null) return;
          _onScrolled?.call(point);
          _scrollAtEdge(point);
        },
      );
    }
    _scroller!.startAutoScrollIfNecessary(
      Rect.fromCenter(center: global, width: 1, height: _editor.textBox.lineHeight),
    );
  }

  /// What a scroll at the edge does with the point of the pointer.
  void Function(Offset point)? get _onScrolled => _onHandleScrolled ?? (_movesCaret ? _moveCaretTo : _selectTo);
  void Function(Offset point)? _onHandleScrolled;

  void _stopScroll() {
    _scroller?.stopAutoScroll();
    _dragPoint = null;
    _onHandleScrolled = null;
  }

  // The handles.

  SelectionOverlay _makeOverlay() => SelectionOverlay(
    context: _editor.context,
    startHandleType: TextSelectionHandleType.left,
    lineHeightAtStart: 0,
    startHandlesVisible: _startShows,
    onStartHandleDragStart: (details) => _onHandleStart(details, isStart: true),
    onStartHandleDragUpdate: (details) => _onHandleUpdate(details, isStart: true),
    onStartHandleDragEnd: _onHandleEnd,
    endHandleType: TextSelectionHandleType.right,
    lineHeightAtEnd: 0,
    endHandlesVisible: _endShows,
    onEndHandleDragStart: (details) => _onHandleStart(details, isStart: false),
    onEndHandleDragUpdate: (details) => _onHandleUpdate(details, isStart: false),
    onEndHandleDragEnd: _onHandleEnd,
    selectionEndpoints: const [TextSelectionPoint(Offset.zero, TextDirection.ltr)],
    selectionControls: EntrySelectionControls.instance,
    // The menu is not the old one of the overlay.
    // ignore: deprecated_member_use
    selectionDelegate: null,
    clipboardStatus: _clipboard,
    startHandleLayerLink: startLink,
    endHandleLayerLink: endLink,
    toolbarLayerLink: boxLink,
    // The place at the start of the press: the text under the handle then stays at the same distance from the finger.
    dragStartBehavior: DragStartBehavior.down,
    onSelectionHandleTapped: () => _hasMenu ? _hideMenuOnly() : showMenu(),
    magnifierConfiguration: EntryMagnifier.configuration,
  );

  Rect _caretOf({required bool isStart}) {
    final selection = _editor.selection;
    return _editor.textBox.caretAt(
      isStart || selection.isCollapsed
          ? TextPosition(offset: selection.start)
          : TextPosition(offset: selection.end, affinity: TextAffinity.upstream),
    );
  }

  void _onHandleStart(DragStartDetails details, {required bool isStart}) {
    _hideMenuOnly();
    _dragShift = _global(_caretOf(isStart: isStart)).center - details.globalPosition;
    _onHandleScrolled = (point) => _moveHandle(point, isStart: isStart);
    _showMagnifier(details.globalPosition);
  }

  void _onHandleUpdate(DragUpdateDetails details, {required bool isStart}) {
    _dragPoint = details.globalPosition;
    _moveHandle(details.globalPosition, isStart: isStart);
    _scrollAtEdge(details.globalPosition + _dragShift);
  }

  void _moveHandle(Offset global, {required bool isStart}) {
    final selection = _editor.selection;
    final at = _positionAt(global + _dragShift);
    if (selection.isCollapsed) {
      _select(TextSelection.fromPosition(at));
    } else if (isStart ? at.offset < selection.end : at.offset > selection.start) {
      // A handle does not go past the other one.
      _select(
        isStart
            ? TextSelection(baseOffset: selection.end, extentOffset: at.offset)
            : TextSelection(baseOffset: selection.start, extentOffset: at.offset),
      );
    }
    _showMagnifier(global);
  }

  void _onHandleEnd(DragEndDetails details) {
    _stopScroll();
    _endMagnifier();
    if (!_editor.selection.isCollapsed) showMenu();
  }

  // The magnifier.

  void _showMagnifier(Offset global) {
    // The handles and the lens go to their new places after the layout.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_editor.mounted || !_editor.selection.isValid) return;
      final caret = _global(_editor.caretLine);
      final text = _editor.textBox;
      final info = MagnifierInfo(
        globalGesturePosition: global,
        caretRect: caret,
        fieldBounds: _editor.visibleBox,
        currentLineBoundaries: _global(Rect.fromLTWH(0, _editor.caretLine.top, text.size.width, caret.height)),
      );
      final overlay = _overlay ??= _makeOverlay();
      if (_lens) {
        overlay.updateMagnifier(info);
      } else if (_wantsLens) {
        _lens = true;
        overlay.showMagnifier(info);
      }
    });
    _wantsLens = true;
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  bool _lens = false;
  bool _wantsLens = false;

  void _endMagnifier() {
    _wantsLens = false;
    if (!_lens) return;
    _lens = false;
    _overlay?.hideMagnifier();
  }

  // The edit menu.

  /// Opens the edit menu next to the selection, or at the place of the mouse.
  void showMenu({Offset? at}) {
    _menuPoint = at;
    _wantsMenu = true;
    unawaited(_clipboard.update());
    _editor.afterFrame();
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  bool _wantsMenu = false;

  /// Closes the edit menu. The result is false when no menu is open.
  bool hideMenu() {
    if (!_hasMenu) return false;
    _hideMenuOnly();
    return true;
  }

  void _hideMenuOnly() {
    _wantsMenu = false;
    if (!_hasMenu) return;
    _hasMenu = false;
    _overlay?.hideToolbar();
    if (_isSystemMenu) {
      unawaited(_systemMenu!.hide());
      _endPaste();
    }
    _isSystemMenu = false;
  }

  void _hideAll() {
    _hideMenuOnly();
    _hasHandles = false;
    _overlay?.hideHandles();
  }

  /// Closes the menu and removes the handles: the user types, or the focus is not in the text.
  void hide() {
    _hideAll();
    _endMagnifier();
    _stopScroll();
    _pasteEnds?.cancel();
    _offersPaste = false;
  }

  List<ContextMenuButtonItem> get _items {
    final selection = _editor.selection;
    final canWrite = _editor.canWrite;
    final isAll = selection.start == 0 && selection.end == _editor.model.value.document.length;
    void run(Future<void> Function() work) {
      _hideMenuOnly();
      unawaited(work());
    }

    return [
      if (!selection.isCollapsed && canWrite)
        ContextMenuButtonItem(type: ContextMenuButtonType.cut, onPressed: () => run(_editor.cut)),
      if (!selection.isCollapsed)
        ContextMenuButtonItem(type: ContextMenuButtonType.copy, onPressed: () => run(_editor.copy)),
      if (canWrite && _clipboard.value != ClipboardStatus.notPasteable)
        ContextMenuButtonItem(type: ContextMenuButtonType.paste, onPressed: () => run(_editor.paste)),
      if (!isAll)
        ContextMenuButtonItem(
          type: ContextMenuButtonType.selectAll,
          onPressed: () {
            _hideMenuOnly();
            _editor.selectAll();
            _hasHandles = true;
            showMenu();
          },
        ),
    ];
  }

  /// The place of the selection that shows, in the coordinates of the window. Null: it is out of the box.
  Rect? get selectedArea {
    final selection = _editor.selection;
    if (!selection.isValid) return null;
    final boxes = selection.isCollapsed ? [_editor.caretLine] : _editor.textBox.boxesFor(selection);
    if (boxes.isEmpty) return null;
    final all = _global(boxes.reduce((a, b) => a.expandToInclude(b)));
    final visible = _editor.visibleBox;
    // In a row that a lazy list keeps out of its view, each number is NaN.
    if (!(all.bottom > visible.top && all.top < visible.bottom)) return null;
    return Rect.fromLTRB(
      all.left,
      all.top < visible.top ? visible.top : all.top,
      all.right,
      all.bottom > visible.bottom ? visible.bottom : all.bottom,
    );
  }

  /// Moves the handles and the menu to the new places. The editor calls it after a layout.
  void update() {
    final selection = _editor.selection;
    if (!selection.isValid) return hide();
    if (_hasHandles) _placeHandles(selection);
    if (!_wantsMenu && !_hasMenu) return;
    final area = _menuPoint == null ? selectedArea : _menuPoint! & Size.zero;
    if (area == null || _items.isEmpty) return _hideMenuOnly();
    final opens = _wantsMenu;
    _wantsMenu = false;
    if (_showSystemMenu(area)) return;
    if (!opens && _menuPoint != null) return;
    _hasMenu = true;
    final anchors = TextSelectionToolbarAnchors(
      primaryAnchor: area.topCenter,
      secondaryAnchor: _menuPoint == null ? area.bottomCenter : null,
    );
    // The new menu takes the place of the old one.
    (_overlay ??= _makeOverlay()).showToolbar(
      context: _editor.context,
      contextMenuBuilder: (context) => TextFieldTapRegion(
        child: TextMenu(anchors: anchors, items: _items),
      ),
    );
  }

  /// The menu of an iPhone. Its Paste does not ask for a permission.
  bool _showSystemMenu(Rect area) {
    if (!_editor.isConnected || !SystemContextMenu.isSupported(_editor.context)) return false;
    final words = WidgetsLocalizations.of(_editor.context);
    final controller = _systemMenu ??= SystemContextMenuController(
      onSystemHide: () {
        _hasMenu = _isSystemMenu = false;
        _endPaste();
      },
    );
    final items = _items;
    _hasMenu = _isSystemMenu = true;
    _pasteEnds?.cancel();
    _offersPaste = items.any((item) => item.type == ContextMenuButtonType.paste);
    unawaited(
      controller.showWithItems(area, [
        for (final item in items)
          switch (item.type) {
            // The editor copies the text itself, thus the formats stay.
            ContextMenuButtonType.cut => IOSSystemContextMenuItemDataCustom(
              title: words.cutButtonLabel,
              onPressed: item.onPressed!,
            ),
            ContextMenuButtonType.copy => IOSSystemContextMenuItemDataCustom(
              title: words.copyButtonLabel,
              onPressed: item.onPressed!,
            ),
            ContextMenuButtonType.paste => const IOSSystemContextMenuItemDataPaste(),
            _ => const IOSSystemContextMenuItemDataSelectAll(),
          },
      ]),
    );
    return true;
  }

  void _placeHandles(TextSelection selection) {
    if (selection.isCollapsed && !_isAndroid) {
      _overlay?.hideHandles();
      return;
    }
    final overlay = _overlay ??= _makeOverlay();
    final text = _editor.textBox;
    final start = _caretOf(isStart: true), end = _caretOf(isStart: false);
    // A left handle is on the left side of its text on Android. On an iPhone it is the handle at the start: the two blocks can
    // have different directions.
    final isStartLtr = text.directionAt(selection.start) == TextDirection.ltr;
    final isEndLtr = text.directionAt(selection.end) == TextDirection.ltr;
    overlay
      ..startHandleType = selection.isCollapsed
          ? TextSelectionHandleType.collapsed
          : isStartLtr || !_isAndroid
          ? TextSelectionHandleType.left
          : TextSelectionHandleType.right
      ..endHandleType = selection.isCollapsed
          ? TextSelectionHandleType.collapsed
          : isEndLtr || !_isAndroid
          ? TextSelectionHandleType.right
          : TextSelectionHandleType.left
      ..lineHeightAtStart = start.height
      ..lineHeightAtEnd = end.height
      ..selectionEndpoints = [
        TextSelectionPoint(start.bottomLeft, isStartLtr ? TextDirection.ltr : TextDirection.rtl),
        TextSelectionPoint(end.bottomLeft, isEndLtr ? TextDirection.ltr : TextDirection.rtl),
      ];
    final visible = _editor.visibleBox.inflate(1);
    _startShows.value = visible.contains(_global(start).bottomLeft);
    _endShows.value = visible.contains(_global(end).bottomLeft);
    overlay.showHandles();
  }
}

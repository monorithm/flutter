import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// True in a browser. `EditableText` then leaves the menu of a selection to the browser. A browser opens its menu for a right
/// click, but it knows no text for the long press of a finger. A test can replace the value.
@visibleForTesting
bool browserOwnsMenu = kIsWeb;

/// An [EditableText] that also shows its menu for a finger in a browser. The menu of the browser stays for a mouse.
class FingerMenuText extends EditableText {
  /// Makes the text with [menu] as its menu.
  FingerMenuText({
    super.key,
    required this.isFinger,
    required this.menu,
    required super.controller,
    required super.focusNode,
    required super.style,
    required super.cursorColor,
    required super.backgroundCursorColor,
    super.readOnly,
    super.autofocus,
    super.obscureText,
    super.textDirection,
    super.textAlign,
    super.locale,
    super.cursorRadius,
    super.showCursor,
    super.selectionColor,
    super.minLines,
    super.maxLines,
    super.keyboardType,
    super.keyboardAppearance,
    super.textInputAction,
    super.textCapitalization,
    super.autocorrect,
    super.enableSuggestions,
    super.autofillHints,
    super.autofillClient,
    super.smartDashesType,
    super.smartQuotesType,
    super.enableIMEPersonalizedLearning,
    super.inputFormatters,
    super.showSelectionHandles,
    super.selectionControls,
    super.magnifierConfiguration,
    super.onSelectionChanged,
    super.onSelectionHandleTapped,
    super.onChanged,
    super.onSubmitted,
    super.onEditingComplete,
    super.onTapOutside,
    super.scrollController,
    super.scrollPadding,
    super.rendererIgnoresPointer,
    super.dragStartBehavior,
    super.mouseCursor,
  }) : super(contextMenuBuilder: _isOwn ? null : menu);

  /// True when the last press on the text was a finger or a pen, and not a right click.
  final bool Function() isFinger;

  /// Makes the menu.
  final EditableTextContextMenuBuilder menu;

  /// The menu of the package shows next to the menu of the browser. An app that turns the menu of the browser off gets the menu
  /// of `EditableText`.
  static bool get _isOwn => browserOwnsMenu && BrowserContextMenu.enabled;

  /// Tests find a text with `find.byType(EditableText)`, and `enterText` of a test does this for each field of an app.
  @override
  Type get runtimeType => EditableText;

  @override
  EditableTextState createState() => FingerMenuTextState();
}

/// The state of a [FingerMenuText].
class FingerMenuTextState extends EditableTextState {
  late final ContextMenuController _menu = ContextMenuController(onRemove: _onClosed);
  ScrollPosition? _page;
  bool _waitsForEnd = false;

  FingerMenuText get _text => widget as FingerMenuText;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(EditableText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode == widget.focusNode) return;
    oldWidget.focusNode.removeListener(_onFocus);
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    _endWait();
    _close();
    super.dispose();
  }

  void _onFocus() {
    if (!widget.focusNode.hasFocus) _close();
  }

  // After a right click, the menu of a finger is again at the selection and not at the place of the click.
  @override
  TextSelectionToolbarAnchors get contextMenuAnchors {
    if (!FingerMenuText._isOwn) return super.contextMenuAnchors;
    final (:startGlyphHeight, :endGlyphHeight) = getGlyphHeights();
    final anchors = TextSelectionToolbarAnchors.fromSelection(
      renderBox: renderEditable,
      startGlyphHeight: startGlyphHeight,
      endGlyphHeight: endGlyphHeight,
      selectionEndpoints: renderEditable.getEndpointsForSelection(textEditingValue.selection),
    );
    return switch (defaultTargetPlatform) {
      TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.fuchsia => anchors,
      // The list of a computer opens at one point: below the selected text, and not on it.
      _ => TextSelectionToolbarAnchors(primaryAnchor: anchors.secondaryAnchor ?? anchors.primaryAnchor),
    };
  }

  // These actions are parts of a phone, and a page in a browser has no access to them.
  @override
  bool get lookUpEnabled => !FingerMenuText._isOwn && super.lookUpEnabled;

  @override
  bool get searchWebEnabled => !FingerMenuText._isOwn && super.searchWebEnabled;

  @override
  bool get shareEnabled => !FingerMenuText._isOwn && super.shareEnabled;

  @override
  bool showToolbar() {
    if (!FingerMenuText._isOwn) return super.showToolbar();
    if (_menu.isShown || !_text.isFinger() || !textEditingValue.selection.isValid) return false;
    clipboardStatus.update();
    _menu.show(
      context: context,
      debugRequiredFor: widget,
      // A press on the menu is not a press outside of the text.
      contextMenuBuilder: (context) => TapRegion(
        groupId: SelectableRegion,
        child: TextFieldTapRegion(child: mounted && _isInPage ? _text.menu(context, this) : const SizedBox.shrink()),
      ),
    );
    _page = Scrollable.maybeOf(context)?.position?..addListener(_follow);
    FocusManager.instance.addEarlyKeyEventHandler(_onKey);
    return true;
  }

  @override
  void hideToolbar([bool hideHandles = true]) {
    _close();
    super.hideToolbar(hideHandles);
  }

  @override
  void toggleToolbar([bool hideHandles = true]) {
    if (!FingerMenuText._isOwn) return super.toggleToolbar(hideHandles);
    _menu.isShown ? hideToolbar(hideHandles) : showToolbar();
  }

  void _close() => _menu.remove();

  void _onClosed() {
    _page?.removeListener(_follow);
    _page = null;
    FocusManager.instance.removeEarlyKeyEventHandler(_onKey);
  }

  /// Escape closes only the menu, and not the dialog around the text.
  KeyEventResult _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.escape) return KeyEventResult.ignored;
    _close();
    return KeyEventResult.handled;
  }

  /// False when the page scrolled the text away.
  bool get _isInPage {
    Rect place(RenderBox box) => MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
    final page = Scrollable.maybeOf(context)?.context.findRenderObject();
    return page is! RenderBox || place(page).overlaps(place(renderEditable));
  }

  /// Puts the menu again next to the selection, after the frame that gives the text its new place.
  void _follow() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_menu.isShown) _menu.markNeedsBuild();
  });

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    _follow();
  }

  /// Keeps the menu next to the selection. While a finger drags a handle, the menu is away.
  void followSelection(TextSelection selection, SelectionChangedCause? cause) {
    if (!FingerMenuText._isOwn) return;
    if (cause == SelectionChangedCause.drag && _text.isFinger()) {
      _close();
      if (_waitsForEnd) return;
      _waitsForEnd = true;
      GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    } else {
      _follow();
    }
  }

  void _onPointer(PointerEvent event) {
    if (event is! PointerUpEvent && event is! PointerCancelEvent) return;
    _endWait();
    if (widget.focusNode.hasFocus && !textEditingValue.selection.isCollapsed) showToolbar();
  }

  void _endWait() {
    if (_waitsForEnd) GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    _waitsForEnd = false;
  }
}

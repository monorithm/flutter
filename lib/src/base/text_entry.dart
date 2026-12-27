import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../l10n/direction.dart';
import '../theme/mono_theme.dart';
import '../theme/theme_defaults.dart';
import '../tokens/tokens.g.dart';
import 'directed_text.dart';
import 'finger_menu.dart';
import 'text_selection.dart';
import 'text_style.dart';
import 'written_text.dart';

/// A text that the user edits, with no frame and no semantics of a field: the caret, the selection, the handles, the menu,
/// and the keyboard. Each field with a text uses it in its `FieldBox`.
class TextEntry extends StatefulWidget {
  /// Edits the text of [controller].
  const TextEntry({
    super.key,
    required this.controller,
    required this.focusNode,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.obscureText = false,
    this.placeholder,
    this.placeholderLines,
    this.style,
    this.minLines,
    this.maxLines = 1,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.autofillHints,
    this.inputFormatters,
    this.textAlign = TextAlign.start,
    this.textDirection,
    this.locale,
    this.onChanged,
    this.onSubmitted,
    this.onEditingComplete,
    this.onTap,
    this.onAutofill,
    this.onTapOutside,
    this.scrollController,
    this.scrollPadding = const EdgeInsets.all(20),
    this.copyText,
    this.frame,
  });

  /// The width of the caret, and the gap of 1 px that RenderEditable adds. A text needs this space next to its own width.
  static const double caretSpace = 3;

  /// The text and the selection.
  final TextEditingController controller;

  /// The focus of the text.
  final FocusNode focusNode;

  /// False: the user cannot change the text. The text keeps the focus that it has.
  final bool enabled;

  /// True: the user can select the text and not change it.
  final bool readOnly;

  /// True takes the focus at the start.
  final bool autofocus;

  /// True hides the characters, for a password.
  final bool obscureText;

  /// An example of the text. It shows while the text is empty.
  final String? placeholder;

  /// The most lines of the placeholder in a text with more lines. A longer one ends with an ellipsis. Null has no limit.
  final int? placeholderLines;

  /// The style. The default is the body text.
  final TextStyle? style;

  /// The minimum number of lines.
  final int? minLines;

  /// The maximum number of lines. Null: no maximum.
  final int? maxLines;

  /// The keyboard of a phone.
  final TextInputType? keyboardType;

  /// The action key of the keyboard.
  final TextInputAction? textInputAction;

  /// The capital letters that the keyboard starts with.
  final TextCapitalization textCapitalization;

  /// True: the keyboard corrects the text.
  final bool autocorrect;

  /// True: the keyboard proposes words.
  final bool enableSuggestions;

  /// The meaning of the text for the system, see [AutofillHints]. Null: the system finds it by itself. Only an empty list turns the
  /// autofill off.
  final Iterable<String>? autofillHints;

  /// The changes of the text during the input.
  final List<TextInputFormatter>? inputFormatters;

  /// The place of the text in the layout.
  final TextAlign textAlign;

  /// The direction. The default is the direction of the first strong letter of the text, else that of the layout.
  final TextDirection? textDirection;

  /// The language of the text, when it is not the language of the page.
  final Locale? locale;

  /// Called for each change by the user.
  final ValueChanged<String>? onChanged;

  /// Called for the action key and for Enter in a text with one line.
  final ValueChanged<String>? onSubmitted;

  /// Called before [onSubmitted]. A function here keeps the focus in the text.
  final VoidCallback? onEditingComplete;

  /// Called for a press on the text or on its box, after the caret moved.
  final VoidCallback? onTap;

  /// Gets a text of the autofill of the system in place of the entry, for example to select an option.
  final ValueChanged<String>? onAutofill;

  /// Called for a press at a different place.
  final TapRegionCallback? onTapOutside;

  /// The scroll of a text with more than one line.
  final ScrollController? scrollController;

  /// The space around the caret when the page scrolls to it.
  final EdgeInsets scrollPadding;

  /// Changes the text that goes to the clipboard, for example an amount with a hyphen as its minus sign.
  final String Function(String text)? copyText;

  /// Puts the text in the box of the field. A press in the box operates as a press on the text. The box must keep its
  /// place in the tree when it changes its look.
  final Widget Function(BuildContext context, Widget entry)? frame;

  @override
  State<TextEntry> createState() => TextEntryState();
}

/// The state of a [TextEntry].
class TextEntryState extends State<TextEntry> implements TextSelectionGestureDetectorBuilderDelegate {
  @override
  final GlobalKey<EditableTextState> editableTextKey = GlobalKey<EditableTextState>();

  @override
  bool get forcePressEnabled => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  bool get selectionEnabled => widget.enabled;

  late final _EntryGestures _gestures = _EntryGestures(this);
  late final _EntryAutofill _autofill = _EntryAutofill(this);
  final ValueNotifier<bool> _showsHandles = ValueNotifier(false);
  late final EntrySelectionControls _controls = EntrySelectionControls(
    directionOf: () => editableTextKey.currentState?.renderEditable.textDirection,
    showsHandles: _showsHandles,
    onSpokenCopy: _onSpokenCopy,
  );

  /// Opens the on-screen keyboard, and moves the focus to the text.
  void requestKeyboard() => editableTextKey.currentState?.requestKeyboard();

  // A method and not a closure: EditableText removes the handles and the magnifier when this function changes.
  void _onHandleTapped() => editableTextKey.currentState?.toggleToolbar();

  /// The handles show only for touch and a pen, and not for a change with the keyboard.
  void _onSelection(TextSelection selection, SelectionChangedCause? cause) {
    final shows =
        _gestures.shouldShowSelectionToolbar &&
        _gestures.shouldShowSelectionHandles &&
        cause != SelectionChangedCause.keyboard &&
        widget.enabled &&
        widget.controller.text.isNotEmpty &&
        !(selection.isCollapsed && (widget.readOnly || defaultTargetPlatform == TargetPlatform.iOS));
    if (shows != _showsHandles.value) setState(() => _showsHandles.value = shows);
    if (cause == SelectionChangedCause.longPress) editableTextKey.currentState?.bringIntoView(selection.extent);
    if (editableTextKey.currentState case final FingerMenuTextState text) text.followSelection(selection, cause);
    // On a computer, the menu of an old selection goes away when the user selects a different text.
    if (cause == SelectionChangedCause.drag && !_isPhone) editableTextKey.currentState?.hideToolbar();
  }

  static bool get _isPhone => switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.fuchsia => true,
    _ => false,
  };

  /// The menu of the system copies the text itself. Thus the package draws the menu when the copy is a different text.
  Widget _menu(BuildContext context, EditableTextState state) {
    if (widget.copyText == null) return entryContextMenu(context, state);
    return TextMenu(
      anchors: state.contextMenuAnchors,
      items: [
        for (final item in state.contextMenuButtonItems)
          switch (item.kind) {
            ContextMenuButtonKind.copy => item.copyWith(
              onPressed: () => _copy(SelectionChangedCause.toolbar, cuts: false),
            ),
            ContextMenuButtonKind.cut => item.copyWith(
              onPressed: () => _copy(SelectionChangedCause.toolbar, cuts: true),
            ),
            _ => item,
          },
      ],
    );
  }

  /// The text for the clipboard in place of the selection. Null: the selection itself.
  String? get _otherCopy {
    final change = widget.copyText;
    final value = editableTextKey.currentState?.textEditingValue;
    if (change == null || value == null || widget.obscureText) return null;
    final TextEditingValue(:selection, :text) = value;
    if (!selection.isValid || selection.isCollapsed) return null;
    final selected = selection.textInside(text);
    final copied = change(selected);
    return copied == selected ? null : copied;
  }

  static void _writeCopy(String text) => Clipboard.setData(ClipboardData(text: text));

  /// Copies the selection, then gives the text of [TextEntry.copyText] to the clipboard.
  void _copy(SelectionChangedCause cause, {required bool cuts}) {
    final state = editableTextKey.currentState;
    if (state == null) return;
    final other = _otherCopy;
    cuts ? state.cutSelection(cause) : state.copySelection(cause);
    if (other != null) _writeCopy(other);
  }

  /// A screen reader copies or cuts the selection directly after this call. The different text replaces it.
  void _onSpokenCopy() {
    if (_otherCopy case final other?) scheduleMicrotask(() => _writeCopy(other));
  }

  late final Map<Type, Action<Intent>> _copyActions = {
    CopySelectionTextIntent: CallbackAction<CopySelectionTextIntent>(
      onInvoke: (intent) {
        _copy(intent.cause, cuts: intent.collapseSelection);
        return null;
      },
    ),
  };

  @override
  void dispose() {
    _showsHandles.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final layout = Directionality.of(context);
    final style = widget.style ?? textStyleOf(context, MonoTextSize.body, locale: widget.locale);
    return TextFieldTapRegion(
      child: ListenableBuilder(
        listenable: Listenable.merge([widget.controller, widget.focusNode]),
        builder: (context, _) {
          final TextEditingValue(:text, composing: TextRange(isValid: isComposing)) = widget.controller.value;
          // An empty text has no sequence. A text with only digits goes from left to right.
          final direction = widget.textDirection ?? (text.isEmpty ? layout : directionOf(text));
          final isStart = widget.textAlign == TextAlign.start;
          final editable = FingerMenuText(
            key: editableTextKey,
            isFinger: _gestures.isFinger,
            controller: widget.controller,
            focusNode: widget.focusNode,
            readOnly: widget.readOnly || !widget.enabled,
            autofocus: widget.autofocus,
            obscureText: widget.obscureText,
            style: style,
            textDirection: direction,
            textAlign: isStart
                ? layout == TextDirection.ltr
                      ? TextAlign
                            .left // ignore-rule: The start side of the layout, not of the text.
                      : TextAlign
                            .right // ignore-rule: As above.
                : widget.textAlign,
            locale: widget.locale,
            cursorColor: mono.color.accent,
            backgroundCursorColor: mono.color.fgMuted,
            cursorRadius: const Radius.circular(1),
            selectionColor: widget.focusNode.hasFocus ? ThemeDefaults.selectionOf(mono) : null,
            minLines: widget.minLines,
            maxLines: widget.maxLines,
            keyboardType: widget.keyboardType,
            keyboardAppearance: mono.brightness,
            textInputAction: widget.textInputAction,
            textCapitalization: widget.textCapitalization,
            autocorrect: widget.autocorrect,
            enableSuggestions: widget.enableSuggestions,
            // For EditableText, null turns the autofill off, and an empty list does not.
            autofillHints: switch (widget.autofillHints) {
              null => const [],
              final hints => hints.isEmpty ? null : hints,
            },
            autofillClient: widget.onAutofill == null ? null : _autofill,
            smartDashesType: widget.autocorrect ? null : SmartDashesType.disabled,
            smartQuotesType: widget.autocorrect ? null : SmartQuotesType.disabled,
            enableIMEPersonalizedLearning: !widget.obscureText,
            inputFormatters: widget.inputFormatters,
            showSelectionHandles: _showsHandles.value,
            selectionControls: _controls,
            menu: _menu,
            magnifierConfiguration: EntryMagnifier.configuration,
            onSelectionChanged: _onSelection,
            onSelectionHandleTapped: _onHandleTapped,
            onChanged: widget.onChanged,
            onSubmitted: widget.onSubmitted,
            onEditingComplete: widget.onEditingComplete,
            onTapOutside: widget.onTapOutside,
            scrollController: widget.scrollController,
            scrollPadding: widget.scrollPadding,
            // The gesture detector around this text gets the pointer, not the render object.
            rendererIgnoresPointer: true,
            dragStartBehavior: DragStartBehavior.start,
            mouseCursor: SystemMouseCursors.text,
          );
          // The box of a text with more lines is as high as its placeholder.
          final edge = widget.maxLines == 1 ? 0.0 : null;
          final placeholderLines = widget.maxLines == 1 ? 1 : widget.placeholderLines;
          final entry = Stack(
            children: [
              if (text.isEmpty && widget.placeholder != null)
                PositionedDirectional(
                  key: const ValueKey('placeholder'),
                  top: edge,
                  bottom: edge,
                  start: edge,
                  end: edge,
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: Text(
                        widget.placeholder!,
                        style: style.copyWith(color: mono.color.fgMuted),
                        textDirection: widget.textDirection ?? directionOf(widget.placeholder!),
                        textAlign: sideOf(TextAlign.start, layout),
                        locale: widget.locale,
                        maxLines: placeholderLines,
                        overflow: placeholderLines == null ? null : TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              RepaintBoundary(
                key: const ValueKey('text'),
                child: Transform.translate(
                  // EditableText keeps a space for the caret at the right edge, also when the text starts there.
                  offset: Offset(isStart && layout == TextDirection.rtl ? TextEntry.caretSpace : 0, 0),
                  child: Focus(
                    canRequestFocus: false,
                    skipTraversal: true,
                    includeSemantics: false,
                    onKeyEvent: (_, event) => WrittenText.pass(event),
                    child: Actions(
                      actions: {
                        if (widget.copyText != null) ..._copyActions,
                        // On macOS, the input method can also send the action of Escape.
                        if (isComposing && defaultTargetPlatform != TargetPlatform.android)
                          DismissIntent: DoNothingAction(),
                      },
                      child: editable,
                    ),
                  ),
                ),
              ),
            ],
          );
          return _gestures.buildGestureDetector(
            behavior: HitTestBehavior.translucent,
            child: widget.frame?.call(context, entry) ?? entry,
          );
        },
      ),
    );
  }
}

class _EntryGestures extends TextSelectionGestureDetectorBuilder {
  _EntryGestures(this._entry) : super(delegate: _entry);

  final TextEntryState _entry;
  bool _isRightClick = false;

  /// True when the last press was a finger or a pen.
  bool isFinger() => shouldShowSelectionToolbar && !_isRightClick;

  @override
  void onSecondaryTapDown(TapDownDetails details) {
    _isRightClick = true;
    super.onSecondaryTapDown(details);
  }

  @override
  void onTapDown(TapDragDownDetails details) {
    _isRightClick = false;
    super.onTapDown(details);
  }

  @override
  void onSingleTapUp(TapDragUpDetails details) {
    super.onSingleTapUp(details);
    _entry.widget.onTap?.call();
  }
}

/// Takes the autofill of the system before the text gets it.
class _EntryAutofill implements AutofillClient {
  _EntryAutofill(this._entry);

  final TextEntryState _entry;

  EditableTextState get _text => _entry.editableTextKey.currentState!;

  @override
  String get autofillId => _text.autofillId;

  @override
  TextInputConfiguration get textInputConfiguration => _text.textInputConfiguration;

  @override
  void autofill(TextEditingValue newEditingValue) => _entry.widget.onAutofill?.call(newEditingValue.text);
}

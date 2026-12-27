import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../l10n/direction.dart';
import '../theme/mono_theme.dart';
import '../tokens/tokens.g.dart';
import 'directed_text.dart';
import 'text_selection.dart';
import 'text_style.dart';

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
    this.onTapOutside,
    this.scrollController,
    this.scrollPadding = const EdgeInsets.all(20),
  });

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

  /// The meaning of the text for the system, see [AutofillHints].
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

  /// Called for a press at a different place.
  final TapRegionCallback? onTapOutside;

  /// The scroll of a text with more than one line.
  final ScrollController? scrollController;

  /// The space around the caret when the page scrolls to it.
  final EdgeInsets scrollPadding;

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

  late final TextSelectionGestureDetectorBuilder _gestures = TextSelectionGestureDetectorBuilder(delegate: this);
  bool _showsHandles = false;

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
        widget.controller.text.isNotEmpty &&
        !(selection.isCollapsed && defaultTargetPlatform == TargetPlatform.iOS);
    if (shows != _showsHandles) setState(() => _showsHandles = shows);
    if (cause == SelectionChangedCause.longPress) editableTextKey.currentState?.bringIntoView(selection.extent);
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
          final text = widget.controller.text;
          final direction = widget.textDirection ?? directionOf(text, layout);
          final isStart = widget.textAlign == TextAlign.start;
          final editable = EditableText(
            key: editableTextKey,
            controller: widget.controller,
            focusNode: widget.focusNode,
            readOnly: widget.readOnly || !widget.enabled,
            autofocus: widget.autofocus,
            obscureText: widget.obscureText,
            style: style,
            textDirection: direction,
            textAlign: isStart
                ? layout == TextDirection.ltr
                      ? TextAlign.left
                      : TextAlign.right
                : widget.textAlign,
            locale: widget.locale,
            cursorColor: mono.color.accent,
            backgroundCursorColor: mono.color.fgMuted,
            cursorRadius: const Radius.circular(1),
            selectionColor: widget.focusNode.hasFocus ? mono.color.accent.withValues(alpha: 0.3) : null,
            minLines: widget.minLines,
            maxLines: widget.maxLines,
            keyboardType: widget.keyboardType,
            keyboardAppearance: mono.brightness,
            textInputAction: widget.textInputAction,
            textCapitalization: widget.textCapitalization,
            autocorrect: widget.autocorrect,
            enableSuggestions: widget.enableSuggestions,
            autofillHints: widget.autofillHints,
            inputFormatters: widget.inputFormatters,
            showSelectionHandles: _showsHandles,
            selectionControls: EntrySelectionControls.instance,
            contextMenuBuilder: entryContextMenu,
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
          return Stack(
            children: [
              if (text.isEmpty && widget.placeholder != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: DirectedText(
                        widget.placeholder!,
                        style: style.copyWith(color: mono.color.fgMuted),
                        maxLines: widget.maxLines == 1 ? 1 : null,
                        overflow: widget.maxLines == 1 ? TextOverflow.ellipsis : null,
                      ),
                    ),
                  ),
                ),
              _gestures.buildGestureDetector(
                behavior: HitTestBehavior.translucent,
                child: RepaintBoundary(child: editable),
              ),
            ],
          );
        },
      ),
    );
  }
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/announcer.dart';
import '../../base/bottom_edge.dart';
import '../../base/directed_text.dart';
import '../../base/field_frame.dart';
import '../../base/field_value.dart';
import '../../base/last_input.dart';
import '../../base/pressable.dart';
import '../../base/spoken.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../form/form_controller.dart';
import '../prose/prose_look.dart';
import '../prose/prose_model.dart';
import '../prose/prose_read.dart';
import 'clipboard.dart';
import 'document.dart';
import 'editor_model.dart';
import 'editor_text.dart';
import 'footer.dart';
import 'prose_text.dart';
import 'screen.dart';
import 'selection_menu.dart';
import 'texts.dart';
import 'toolbar.dart';

export 'clipboard.dart' show MonoRichTextClipboard;

/// The number of the characters of a [MonoRichTextEditor].
@immutable
final class MonoRichTextEditorDetail {
  /// Makes the detail.
  const MonoRichTextEditorDetail({required this.count, required this.overLimit});

  /// The characters that the reader sees. The marks of the formats are not in this number.
  final int count;

  /// True when the text is longer than the limit. Disable the button that saves the text.
  final bool overLimit;

  @override
  bool operator ==(Object other) =>
      other is MonoRichTextEditorDetail && other.count == count && other.overLimit == overLimit;

  @override
  int get hashCode => Object.hash(count, overLimit);
}

/// Texts of the app in place of the texts of [MonoRichTextEditor]. Each null keeps the text of the language.
@immutable
final class MonoRichTextEditorMessages {
  /// Makes the texts.
  const MonoRichTextEditorMessages({
    this.bold,
    this.italic,
    this.strike,
    this.code,
    this.bullets,
    this.numbers,
    this.quote,
    this.codeBlock,
    this.paragraph,
    this.toolbar,
    this.selectionMenu,
    this.undo,
    this.redo,
    this.more,
    this.formatOn,
    this.formatOff,
    this.count,
    this.countOf,
    this.overLimit,
    this.leave,
    this.leaveScreen,
    this.edit,
    this.cancel,
    this.done,
    this.discardTitle,
    this.discardDetail,
    this.discard,
    this.keepEditing,
  });

  /// The names of the text formats.
  final String? bold, italic, strike, code;

  /// The names of the block formats, and of a block with no format.
  final String? bullets, numbers, quote, codeBlock, paragraph;

  /// The names of the toolbar and of the menu at the selection.
  final String? toolbar, selectionMenu;

  /// The actions of the history, and the button that opens them in a narrow toolbar.
  final String? undo, redo, more;

  /// What a screen reader tells after a format starts or ends, from the name of the format.
  final String Function(String format)? formatOn, formatOff;

  /// The number of the characters. The text has the digits of the language, and the second value is for the plural.
  final String Function(String count, int amount)? count;

  /// The number of the characters and their limit.
  final String Function(String count, String limit)? countOf;

  /// The error of a text that is too long: the number of the characters that are too many.
  final String Function(String over, int amount)? overLimit;

  /// How to go out of the text, and out of the full-screen editor, with a keyboard.
  final String? leave, leaveScreen;

  /// The name of the button that opens the full-screen editor, from the label of the field.
  final String Function(String label)? edit;

  /// The actions of the full-screen editor.
  final String? cancel, done;

  /// The question before a changed text goes away, what occurs then, and the two answers.
  final String? discardTitle, discardDetail, discard, keepEditing;
}

/// A field for a long text with eight formats: bold, italic, strikethrough, inline code, two lists, quote, and code block.
///
/// The value is Markdown with only these formats. Each format has a button, a keyboard shortcut, and marks to type, for
/// example `**` for bold. All other formats, images, and links of a pasted text become plain text.
///
/// ```dart
/// MonoRichTextEditor(
///   label: 'Description',
///   initialValue: '**Cotton**, by the yard.',
///   onChanged: (markdown) => save(markdown),
/// )
/// ```
///
/// In a window with a width of less than 768, the field shows the text, and a press opens a full-screen editor. Its text is a
/// draft: Done gives it to the field.
///
/// Use a plain text field for a title, a name, or a comment. Show the saved text with a component that knows only the eight
/// formats. The server must keep only these formats.
class MonoRichTextEditor extends StatefulWidget {
  /// Makes the field. [label] shows above the box at all times.
  const MonoRichTextEditor({
    super.key,
    required this.label,
    this.optional = false,
    this.optionalLabel,
    this.help,
    this.error,
    this.disabledReason,
    this.enabled = true,
    this.readOnly = false,
    this.isRequired = false,
    this.value,
    this.initialValue,
    this.onChanged,
    this.onDetailChanged,
    this.placeholder,
    this.limit,
    this.validator,
    this.name,
    this.form,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
    this.semanticLabel,
    this.clipboard,
    this.messages,
  });

  /// The name of the field.
  final String label;

  /// True shows the mark for a field that is not necessary.
  final bool optional;

  /// A different text of the mark.
  final String? optionalLabel;

  /// The help below the box. An error replaces it.
  final String? help;

  /// The error of the app. A new error shows when the focus leaves the field.
  final String? error;

  /// The cause of the disabled state. It replaces the help.
  final String? disabledReason;

  /// False disables the field.
  final bool enabled;

  /// True: the user can only read, select, and copy the text.
  final bool readOnly;

  /// True: a screen reader tells that the field is necessary. It adds no check. Use it together with a [validator], for example
  /// `MonoValidators.notEmpty`.
  final bool isRequired;

  /// The Markdown of the app. Null: the field keeps its own text. A change from a text to null empties the field.
  final String? value;

  /// The Markdown at the start and after a reset of the form.
  final String? initialValue;

  /// Called with the Markdown at each change of the text.
  final ValueChanged<String>? onChanged;

  /// Called with the number of the characters at each change of the text, directly after [onChanged].
  ///
  /// It is also called after the frame when the first text, a text of the app, or a new [limit] gives a different number or
  /// state.
  final ValueChanged<MonoRichTextEditorDetail>? onDetailChanged;

  /// An example that shows while the field is empty.
  final String? placeholder;

  /// The largest number of characters that the reader sees. The editor never cuts the text: a longer text is not valid.
  final int? limit;

  /// Examines the Markdown when the form sends its data. A text is the error.
  final String? Function(String value)? validator;

  /// The name of the Markdown in the data of the form.
  final String? name;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// The focus of the text. On a phone, it is the focus of the button that opens the full-screen editor.
  final FocusNode? focusNode;

  /// True takes the focus at the start.
  final bool autofocus;

  /// Called when the focus comes into the field or its full-screen editor, and when it goes out of the two.
  final ValueChanged<bool>? onFocusChange;

  /// A different name for a screen reader.
  final String? semanticLabel;

  /// Reads and writes the formats on the clipboard of the system. Null: a text from a different app has no formats.
  final MonoRichTextClipboard? clipboard;

  /// Texts of the app in place of those of the language.
  final MonoRichTextEditorMessages? messages;

  @override
  State<MonoRichTextEditor> createState() => _MonoRichTextEditorState();
}

class _MonoRichTextEditorState extends State<MonoRichTextEditor> with FieldValue<String, MonoRichTextEditor> {
  late final EditorModel _model = EditorModel(value)
    ..onChanged = _onChanged
    ..onFormat = _onFormat;
  final GlobalKey<EditorTextState> _text = GlobalKey();
  final GlobalKey<EditorToolbarState> _toolbar = GlobalKey();
  final GlobalKey<SelectionMenuState> _menu = GlobalKey();
  final FocusNode _area = FocusNode(debugLabel: 'rich text editor', canRequestFocus: false, skipTraversal: true);
  final OverlayPortalController _keyboardBar = OverlayPortalController();
  FocusNode? _ownNode;

  bool _isPhone = false;
  bool _isOpen = false;
  // The focus is in the field, and the focus is in its text.
  bool _isInside = false, _isInText = false;
  // The last focus that the app got.
  bool _toldFocus = false;
  // The user left the field with a press. The error and the layout change after its end.
  bool _isHeld = false;
  bool _hovered = false;
  // The errors on the screen.
  String? _appError;
  bool _tellsOver = false;
  String? _shown;
  int _over = 0;
  // The last state that the app got. An empty text at the start is not news.
  MonoRichTextEditorDetail _told = const MonoRichTextEditorDetail(count: 0, overLimit: false);

  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'text'));

  bool get _canWrite => widget.enabled && !widget.readOnly;

  EditorTexts get _texts => EditorTexts.of(context, widget.messages);

  @override
  FieldConfig<String> configOf(MonoRichTextEditor widget) => FieldConfig(
    source: 'rich-text-editor',
    label: widget.label,
    empty: '',
    value: widget.value,
    initialValue: widget.initialValue,
    onChanged: widget.onChanged,
    name: widget.name,
    form: engineOf(widget.form),
    enabled: widget.enabled,
    readOnly: widget.readOnly,
    error: widget.error,
    validator: widget.validator,
    isUnchecked: widget.isRequired && widget.validator == null,
  );

  @override
  FocusNode? get fieldFocusNode => _node;

  /// A new error of the app waits while the user types. An error of the form, after the user sends it, shows at once. All
  /// changes wait for the end of the press that leaves the field.
  @override
  String? get shownError {
    if (_isHeld) return _shown;
    if (!widget.enabled) return _shown = null;
    final app = super.shownError;
    final waits = _isInside && !_isPhone;
    _appError = widget.error != null && waits ? _appError : app;
    _tellsOver = _over > 0 && !widget.readOnly && (_tellsOver || !waits);
    return _shown = _appError ?? (_tellsOver ? _texts.overLimit(context, _over) : null);
  }

  int _overOf(int count) => widget.limit == null ? 0 : math.max(0, count - widget.limit!);

  void _tellDetail(int count, {bool always = false}) {
    final tell = widget.onDetailChanged;
    final detail = MonoRichTextEditorDetail(count: count, overLimit: _overOf(count) > 0);
    if (tell == null || (detail == _told && !always)) return;
    _told = detail;
    tell(detail);
  }

  /// Tells the state of a text that the user did not write.
  void _tellDetailLater() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _tellDetail(_model.count);
  });

  @override
  void initState() {
    super.initState();
    PressWatch.hold();
    _over = _overOf(_model.count);
    _tellDetailLater();
    _area.addListener(_onFocus);
    _node.addListener(_onFocus);
  }

  @override
  void didChangeDependencies() {
    _chooseLayout();
    super.didChangeDependencies();
  }

  @override
  void didUpdateWidget(MonoRichTextEditor oldWidget) {
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownNode)?.removeListener(_onFocus);
      _node.addListener(_onFocus);
    }
    // The text of the app comes first: the error and the count are about it.
    super.didUpdateWidget(oldWidget);
    _model.show(value);
    _over = _overOf(_model.count);
    _tellDetailLater();
    _chooseLayout();
    // The error can be a different one with the new text.
    tellError();
  }

  @override
  void dispose() {
    PressWatch.release();
    _node.removeListener(_onFocus);
    _area.dispose();
    _ownNode?.dispose();
    _model.dispose();
    super.dispose();
  }

  /// rich-text-editor/layout-change: the layout changes only while the user is not in the field.
  void _chooseLayout() {
    if (_isInside || _isHeld || _isOpen) return;
    _isPhone = !widget.readOnly && MonoWindow.of(context).layout == MonoLayout.phone;
  }

  void _onFocus() {
    final isInside = _area.hasFocus, isInText = _node.hasFocus && !_isPhone;
    if (isInside == _isInside && isInText == _isInText) return;
    final leaves = _isInside && !isInside;
    // The nodes cannot change while they tell their changes.
    if (isInText || leaves) scheduleMicrotask(() => mounted ? _node.skipTraversal = false : null);
    if (isInside) _isHeld = false;
    setState(() {
      _isInside = isInside;
      _isInText = isInText;
    });
    _tellFocus();
    if (leaves) {
      _isHeld = true;
      _model.endAnswers();
      afterPress(() {
        if (!mounted || !_isHeld) return;
        _isHeld = false;
        _chooseLayout();
        // An error that waited emits its moment now.
        tellError();
        setState(() {});
      });
    }
  }

  /// Tells the app about the focus. The full-screen editor is a part of the field.
  void _tellFocus() {
    final hasFocus = _isInside || _isOpen;
    if (hasFocus == _toldFocus) return;
    _toldFocus = hasFocus;
    widget.onFocusChange?.call(hasFocus);
  }

  void _onFormat(EditorFormat format, {required bool on}) => announce(context, _texts.changed(format, on: on));

  void _onChanged(String text) => _give(text, _model.count);

  void _give(String text, int count) {
    final over = _overOf(count);
    if (over > 0 && _over == 0 && !_isOpen) announce(context, _texts.overLimit(context, over));
    _over = over;
    change(text);
    _tellDetail(count, always: true);
  }

  @override
  String? errorOf(String value) {
    final over = _overOf(_model.count);
    return super.errorOf(value) ?? (over > 0 ? _texts.overLimit(context, over) : null);
  }

  @override
  void reset() {
    super.reset();
    _model.load(value);
    _over = _overOf(_model.count);
    _tellsOver = false;
    _tellDetail(_model.count);
  }

  void _onEscape() {
    if (_menu.currentState?.hide() ?? false) return;
    // Tab then goes past the text one time.
    _node.skipTraversal = true;
    _toolbar.currentState?.takeFocus();
  }

  Future<void> _openScreen() async {
    final isOfApp = widget.error != null;
    setState(() => _isOpen = true);
    _tellFocus();
    final text = await showEditorScreen(
      context: context,
      text: value,
      label: widget.label,
      semanticLabel: widget.semanticLabel,
      optional: widget.optional,
      optionalLabel: widget.optionalLabel,
      help: widget.help,
      error: isOfApp ? _appError : null,
      textError: isOfApp ? null : _appError,
      placeholder: widget.placeholder,
      limit: widget.limit,
      isRequired: widget.isRequired,
      messages: widget.messages,
      clipboard: widget.clipboard,
    );
    if (!mounted) return;
    // The full-screen editor already told a text that is too long.
    if (text != null) _give(text, proseLength(parseProse(text)));
    _isOpen = false;
    _model.show(value);
    _over = _overOf(_model.count);
    _chooseLayout();
    tellError();
    setState(() {});
    _node.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tellFocus();
    });
  }

  ({String label, String? hint}) _spoken() => spokenField(
    context,
    label: widget.semanticLabel ?? widget.label,
    optional: widget.optional,
    optionalLabel: widget.optionalLabel,
    isRequired: widget.isRequired,
    enabled: widget.enabled,
    error: shownError,
    help: widget.help,
    disabledReason: widget.disabledReason,
  );

  @override
  Widget build(BuildContext context) {
    final error = shownError;
    // The toolbar above the keyboard covers this height. The page then can scroll to the end of the field.
    final covered = _isAbove(context) ? EditorToolbar.heightOf(context.mono) : 0.0;
    return Padding(
      padding: EdgeInsets.only(bottom: covered),
      child: FieldFrame(
        label: widget.label,
        optional: widget.optional,
        optionalLabel: widget.optionalLabel,
        help: widget.help,
        error: error,
        disabledReason: widget.disabledReason,
        enabled: widget.enabled,
        onLabelPressed: () => _isPhone ? _node.requestFocus() : _text.currentState?.focusText(),
        child: Focus(
          focusNode: _area,
          includeSemantics: false,
          child: _isPhone ? _phone(context, hasError: error != null) : _editor(context, hasError: error != null),
        ),
      ),
    );
  }

  Widget _box(BuildContext context, {required bool hasError, required bool focused, required Widget child}) => FieldBox(
    focused: focused,
    hovered: _hovered,
    invalid: hasError,
    enabled: widget.enabled,
    minHeight: 0,
    padding: EdgeInsets.all(RichTextEditorGeometry(context.mono).boxBorder),
    child: child,
  );

  EdgeInsets _textPadding(RichTextEditorGeometry geometry) => EdgeInsets.fromLTRB(
    geometry.textPaddingInline,
    geometry.textPaddingTop,
    geometry.textPaddingInline,
    geometry.textPaddingBottom,
  );

  Widget _footer(BuildContext context) {
    final mono = context.mono;
    final geometry = RichTextEditorGeometry(mono);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: mono.color.lineSubtle, width: geometry.footerLine),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          geometry.footerPaddingInline,
          geometry.footerPaddingBlock + geometry.footerLine,
          geometry.footerPaddingInline,
          geometry.footerPaddingBlock,
        ),
        // The selection stays for the time when the focus comes back. It shows only while the user is in the field.
        child: EditorFooter(
          model: _model,
          texts: _texts,
          limit: widget.limit,
          showsFormats: !_isPhone && (_isInside || _isHeld),
        ),
      ),
    );
  }

  /// The largest height of the text: 480, or half of the window on a touch device.
  double _maxHeight(BuildContext context) => context.mono.density == MonoDensity.touch
      ? MediaQuery.sizeOf(context).height / 2
      : RichTextEditorGeometry(context.mono).textMaxHeight;

  /// rich-text-editor/keyboard-toolbar: the toolbar goes above the on-screen keyboard while the user writes.
  bool _isAbove(BuildContext context) => _isInText && _canWrite && MediaQuery.viewInsetsOf(context).bottom > 0;

  Widget _editor(BuildContext context, {required bool hasError}) {
    final mono = context.mono;
    final geometry = RichTextEditorGeometry(mono);
    final texts = _texts;
    final spoken = _spoken();
    final hasLimit = widget.limit != null && !widget.readOnly;
    final isAbove = _isAbove(context);
    if (isAbove != _keyboardBar.isShowing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) isAbove ? _keyboardBar.show() : _keyboardBar.hide();
      });
    }
    EditorToolbar toolbar(ToolbarPlace place) => EditorToolbar(
      key: _toolbar,
      model: _model,
      texts: texts,
      place: place,
      enabled: widget.enabled,
      onPressed: () => _text.currentState?.focusText(),
    );
    // The text about the keys comes and goes with the keyboard.
    final text = ListenableBuilder(
      listenable: LastInput.instance,
      builder: (context, _) => EditorText(
        key: _text,
        model: _model,
        focusNode: _node,
        autofocus: widget.autofocus,
        enabled: widget.enabled,
        readOnly: widget.readOnly,
        label: spoken.label,
        hint:
            joinSpoken(context, [
              spoken.hint,
              if (hasLimit) texts.count(context, _model.count, widget.limit),
              if (_canWrite && LastInput.hasKeyboard) texts.leave,
            ]) ??
            '',
        placeholder: widget.placeholder,
        padding: _textPadding(geometry),
        minHeight: geometry.textMinHeight,
        maxHeight: _maxHeight(context),
        invalid: hasError || (_over > 0 && _canWrite),
        required: widget.isRequired,
        keepsSelection: _isInside,
        clipboard: widget.clipboard,
        onEscape: _canWrite ? _onEscape : null,
        onPointer: (kind) => _menu.currentState?.pressedBy(kind),
        onSelectionChanged: () => _menu.currentState?.update(),
      ),
    );
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: _box(
        context,
        hasError: hasError,
        focused: _isInside,
        child: OverlayPortal(
          controller: _keyboardBar,
          overlayLocation: OverlayChildLocation.rootOverlay,
          overlayChildBuilder: (context) => PositionedDirectional(
            start: 0,
            end: 0,
            bottom: MediaQuery.viewInsetsOf(context).bottom,
            child: TextFieldTapRegion(child: isAbove ? toolbar(ToolbarPlace.keyboard) : const SizedBox.shrink()),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!widget.readOnly && !isAbove) TextFieldTapRegion(child: toolbar(ToolbarPlace.field)),
              BottomEdge(
                barsAboveKeyboard: isAbove ? EditorToolbar.heightOf(mono) : 0,
                child: _canWrite
                    ? SelectionMenu(key: _menu, text: _text, model: _model, texts: texts, child: text)
                    : text,
              ),
              if (!widget.readOnly) TextFieldTapRegion(child: _footer(context)),
            ],
          ),
        ),
      ),
    );
  }

  /// rich-text-editor/screen: the field of a phone shows the text, and a press opens the full-screen editor.
  Widget _phone(BuildContext context, {required bool hasError}) {
    final geometry = RichTextEditorGeometry(context.mono);
    final look = ProseLook.of(context);
    final spoken = _spoken();
    final document = _model.value.document;
    final placeholder = widget.placeholder;
    return Pressable(
      source: 'rich-text-editor',
      // The surface gives the moment open.
      moment: null,
      onPressed: widget.enabled ? () => unawaited(_openScreen()) : null,
      focusNode: _node,
      autofocus: widget.autofocus,
      label: _texts.edit(spoken.label),
      value: document.text,
      hint: joinSpoken(context, [
        spoken.hint,
        if (widget.limit != null) _texts.count(context, _model.count, widget.limit),
      ]),
      target: false,
      builder: (context, press) => _box(
        context,
        hasError: hasError,
        focused: press.ring,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: geometry.textMinHeight, maxHeight: _maxHeight(context)),
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: 1,
                // The full-screen editor shows the rest of a long text.
                child: SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  primary: false,
                  child: Padding(
                    padding: _textPadding(geometry),
                    child: document.isBlank && placeholder != null
                        ? SizedBox(
                            width: double.infinity,
                            child: DirectedText(
                              placeholder,
                              style: look.base.copyWith(color: context.mono.color.fgMuted),
                            ),
                          )
                        : ProseText(document: document, look: look),
                  ),
                ),
              ),
            ),
            _footer(context),
          ],
        ),
      ),
    );
  }
}

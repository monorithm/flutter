import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/last_input.dart';
import '../../base/modal_surface.dart';
import '../../base/spoken.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../dialog/dialog.dart';
import '../prose/prose_write.dart';
import 'document.dart';
import 'editor_model.dart';
import 'editor_text.dart';
import 'footer.dart';
import 'rich_text_editor.dart';
import 'screen_header.dart';
import 'selection_menu.dart';
import 'texts.dart';
import 'toolbar.dart';

/// Opens the full-screen editor of a phone. The result is the new text, or null when the text of before stays.
///
/// [error] is of the app and stays. [textError] is of the form, about [text]: it goes away with the first change.
Future<String?> showEditorScreen({
  required BuildContext context,
  required String text,
  required String label,
  String? semanticLabel,
  bool optional = false,
  String? optionalLabel,
  String? help,
  String? error,
  String? textError,
  String? placeholder,
  int? limit,
  bool isRequired = false,
  MonoRichTextEditorMessages? messages,
  MonoRichTextClipboard? clipboard,
}) {
  final mono = context.mono;
  final focus = FocusNode(debugLabel: 'full-screen editor');
  return showModalSurface<String>(
    context: context,
    source: 'rich-text-editor',
    initialFocusNode: focus,
    motion: ModalMotion(
      enter: mono.duration.fast,
      exit: mono.duration.press,
      enterCurve: mono.easing.easeOut,
      exitCurve: mono.easing.easeIn,
    ),
    builder: (context, animation) => FadeTransition(
      opacity: animation,
      // rich-text-editor/density: the sizes for touch, also in a narrow window with a mouse.
      child: MonoTheme(
        density: MonoDensity.touch,
        child: _Screen(
          text: text,
          label: label,
          semanticLabel: semanticLabel,
          optional: optional,
          optionalLabel: optionalLabel,
          help: help,
          error: error,
          textError: textError,
          placeholder: placeholder,
          limit: limit,
          isRequired: isRequired,
          messages: messages,
          clipboard: clipboard,
          focusNode: focus,
        ),
      ),
    ),
  ).whenComplete(() => WidgetsBinding.instance.addPostFrameCallback((_) => focus.dispose()));
}

class _Screen extends StatefulWidget {
  const _Screen({
    required this.text,
    required this.label,
    required this.semanticLabel,
    required this.optional,
    required this.optionalLabel,
    required this.help,
    required this.error,
    required this.textError,
    required this.placeholder,
    required this.limit,
    required this.isRequired,
    required this.messages,
    required this.clipboard,
    required this.focusNode,
  });

  final String text;
  final String label;
  final String? semanticLabel, optionalLabel, help, error, textError, placeholder;
  final int? limit;
  final bool optional, isRequired;
  final MonoRichTextEditorMessages? messages;
  final MonoRichTextClipboard? clipboard;
  final FocusNode focusNode;

  @override
  State<_Screen> createState() => _ScreenState();
}

class _ScreenState extends State<_Screen> {
  /// Below this height without the keyboard, the header has one line. If not, the text gets no space.
  static const double _lowWindow = 320;

  late final EditorModel _draft = EditorModel(widget.text)
    ..onChanged = _onChanged
    ..onFormat = _onFormat;
  late final String _clean = cleanProse(widget.text);
  final GlobalKey<EditorTextState> _text = GlobalKey();
  final GlobalKey<EditorToolbarState> _toolbar = GlobalKey();
  final GlobalKey<SelectionMenuState> _menu = GlobalKey();
  bool _hasChange = false;
  int _over = 0;
  bool _asks = false;

  EditorTexts get _texts => EditorTexts.of(context, widget.messages);

  int get _overNow => widget.limit == null ? 0 : math.max(0, _draft.count - widget.limit!);

  @override
  void initState() {
    super.initState();
    _over = _overNow;
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    _draft.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (!widget.focusNode.hasFocus) return;
    // The node cannot change while it tells its change.
    scheduleMicrotask(() => mounted ? widget.focusNode.skipTraversal = false : null);
  }

  void _onFormat(EditorFormat format, {required bool on}) => announce(context, _texts.changed(format, on: on));

  void _onChanged(String text) {
    final over = _overNow;
    if (over > 0 && _over == 0) announce(context, _texts.overLimit(context, over));
    setState(() {
      _hasChange = text != widget.text && text != _clean;
      _over = over;
    });
  }

  void _close([String? text]) => Navigator.of(context).pop(text);

  void _onEscape() {
    if (_menu.currentState?.hide() ?? false) return;
    if (!_hasChange) return _close();
    widget.focusNode.skipTraversal = true;
    _toolbar.currentState?.takeFocus();
  }

  /// Cancel and Back: a changed text does not go away with no question.
  Future<void> _leave() async {
    if (!_hasChange) return _close();
    if (_asks) return;
    _asks = true;
    final texts = _texts;
    final discards = await showMonoDialog(
      context: context,
      variant: MonoDialogVariant.destructive,
      title: texts.discardTitle,
      description: texts.discardDetail,
      confirmLabel: texts.discard,
      cancelLabel: texts.keep,
    );
    _asks = false;
    if (mounted && discards) _close();
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = RichTextEditorGeometry(mono);
    final texts = _texts;
    final insets = MediaQuery.viewInsetsOf(context), safe = MediaQuery.viewPaddingOf(context);
    final bottom = math.max(insets.bottom, safe.bottom);
    final error =
        widget.error ?? (_hasChange ? null : widget.textError) ?? (_over > 0 ? texts.overLimit(context, _over) : null);
    final name = widget.semanticLabel ?? widget.label;
    final spoken = spokenField(
      context,
      label: name,
      optional: widget.optional,
      optionalLabel: widget.optionalLabel,
      isRequired: widget.isRequired,
      error: error,
      help: widget.help,
    );
    // The text and the controls stay out of the safe areas at the sides, for example of a camera. The fills go to the edge.
    final sides = EdgeInsets.symmetric(horizontal: geometry.screenTextPaddingInline)
        .add(safe.copyWith(top: 0, bottom: 0));
    return PopScope(
      canPop: !_hasChange,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_leave());
      },
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        scopesRoute: true,
        namesRoute: true,
        label: name,
        child: ColoredBox(
          color: mono.color.bg,
          child: Column(
            children: [
              ScreenHeader(
                label: widget.label,
                texts: texts,
                isLow: MediaQuery.sizeOf(context).height - insets.bottom < _lowWindow,
                onCancel: () => unawaited(_leave()),
                onDone: () => _close(_hasChange ? _draft.markdown : null),
              ),
              Expanded(
                child: SelectionMenu(
                  key: _menu,
                  text: _text,
                  model: _draft,
                  texts: texts,
                  child: ListenableBuilder(
                    listenable: LastInput.instance,
                    builder: (context, _) => EditorText(
                      key: _text,
                      model: _draft,
                      focusNode: widget.focusNode,
                      label: spoken.label,
                      hint:
                          joinSpoken(context, [
                            spoken.hint,
                            if (widget.limit != null) texts.count(context, _draft.count, widget.limit),
                            if (LastInput.hasKeyboard) texts.leaveScreen,
                          ]) ??
                          '',
                      placeholder: widget.placeholder,
                      fills: true,
                      invalid: error != null,
                      required: widget.isRequired,
                      clipboard: widget.clipboard,
                      keepsSelection: true,
                      // The user stays in the text until the editor closes.
                      onTapOutside: (_) {},
                      onEscape: _onEscape,
                      onPointer: (kind) => _menu.currentState?.pressedBy(kind),
                      onSelectionChanged: () => _menu.currentState?.update(),
                      padding: sides.add(EdgeInsets.only(top: geometry.screenTextPaddingTop)),
                      footer: Padding(
                        padding: sides.add(
                          EdgeInsets.only(top: geometry.screenFooterGap, bottom: geometry.screenTextPaddingBottom),
                        ),
                        child: EditorFooter(model: _draft, texts: texts, limit: widget.limit),
                      ),
                    ),
                  ),
                ),
              ),
              TextFieldTapRegion(
                child: EditorToolbar(
                  key: _toolbar,
                  model: _draft,
                  texts: texts,
                  place: ToolbarPlace.screen,
                  onPressed: () => _text.currentState?.focusText(),
                ),
              ),
              // The area of the keyboard has the fill of the toolbar. If not, the page behind shows while the keyboard moves.
              SizedBox(
                height: bottom,
                width: double.infinity,
                child: ColoredBox(color: mono.color.raised),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

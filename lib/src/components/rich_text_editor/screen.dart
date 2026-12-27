import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/directed_text.dart';
import '../../base/focus_ring.dart';
import '../../base/modal_surface.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/spoken.dart';
import '../../base/text_style.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import '../prose/prose_write.dart';
import 'document.dart';
import 'editor_model.dart';
import 'editor_text.dart';
import 'footer.dart';
import 'rich_text_editor.dart';
import 'selection_menu.dart';
import 'texts.dart';
import 'toolbar.dart';

/// Opens the full-screen editor of a phone. The result is the new text, or null when the text of before stays.
Future<String?> showEditorScreen({
  required BuildContext context,
  required String text,
  required String label,
  String? hint,
  String? placeholder,
  int? limit,
  bool isRequired = false,
  bool invalid = false,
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
          hint: hint,
          placeholder: placeholder,
          limit: limit,
          isRequired: isRequired,
          invalid: invalid,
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
    required this.hint,
    required this.placeholder,
    required this.limit,
    required this.isRequired,
    required this.invalid,
    required this.messages,
    required this.clipboard,
    required this.focusNode,
  });

  final String text;
  final String label;
  final String? hint;
  final String? placeholder;
  final int? limit;
  final bool isRequired, invalid;
  final MonoRichTextEditorMessages? messages;
  final MonoRichTextClipboard? clipboard;
  final FocusNode focusNode;

  @override
  State<_Screen> createState() => _ScreenState();
}

class _ScreenState extends State<_Screen> {
  late final EditorModel _draft = EditorModel(widget.text)
    ..onChanged = _onChanged
    ..onFormat = _onFormat;
  late final String _clean = cleanProse(widget.text);
  final GlobalKey<EditorTextState> _text = GlobalKey();
  final GlobalKey<EditorToolbarState> _toolbar = GlobalKey();
  final GlobalKey<SelectionMenuState> _menu = GlobalKey();
  bool _hasChange = false;
  bool _wasOver = false;
  bool _asks = false;

  EditorTexts get _texts => EditorTexts.of(context, widget.messages);

  @override
  void initState() {
    super.initState();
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
    final limit = widget.limit;
    final over = limit == null ? 0 : math.max(0, _draft.count - limit);
    if (over > 0 && !_wasOver) announce(context, _texts.overLimit(context, over));
    setState(() {
      _hasChange = text != widget.text && text != _clean;
      _wasOver = over > 0;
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
    final discards = await _askDiscard(context, _texts);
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
    final spoken = spokenField(
      context,
      label: widget.label,
      isRequired: widget.isRequired,
      error: widget.invalid ? widget.hint : null,
      help: widget.hint,
    );
    final side = geometry.screenTextPaddingInline;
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
        label: widget.label,
        child: ColoredBox(
          color: mono.color.bg,
          child: Column(
            children: [
              _Header(
                label: widget.label,
                texts: texts,
                onCancel: () => unawaited(_leave()),
                onDone: () => _close(_hasChange ? _draft.markdown : null),
              ),
              Expanded(
                child: SelectionMenu(
                  key: _menu,
                  text: _text,
                  model: _draft,
                  texts: texts,
                  child: EditorText(
                    key: _text,
                    model: _draft,
                    focusNode: widget.focusNode,
                    label: spoken.label,
                    hint: joinSpoken(context, [
                      spoken.hint,
                      if (widget.limit != null) texts.count(context, _draft.count, widget.limit),
                      texts.leaveScreen,
                    ])!,
                    placeholder: widget.placeholder,
                    fills: true,
                    invalid: widget.invalid || _wasOver,
                    required: widget.isRequired,
                    clipboard: widget.clipboard,
                    keepsSelection: true,
                    // The user stays in the text until the editor closes.
                    onTapOutside: (_) {},
                    onEscape: _onEscape,
                    onPointer: (kind) => _menu.currentState?.pressedBy(kind),
                    onSelectionChanged: () => _menu.currentState?.update(),
                    padding: EdgeInsets.fromLTRB(side, geometry.screenTextPaddingTop, side, 0),
                    footer: Padding(
                      padding: EdgeInsets.fromLTRB(
                        side,
                        geometry.screenFooterGap,
                        side,
                        geometry.screenTextPaddingBottom,
                      ),
                      child: EditorFooter(model: _draft, texts: texts, limit: widget.limit),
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

/// Cancel, the label, and Done. The label is in the center, and a long label does not go below the buttons.
class _Header extends StatelessWidget {
  const _Header({required this.label, required this.texts, required this.onCancel, required this.onDone});

  final String label;
  final EditorTexts texts;
  final VoidCallback onCancel, onDone;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = RichTextEditorGeometry(mono);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: mono.color.lineSubtle, width: geometry.toolbarLine),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: geometry.headerPadding)
            .add(EdgeInsets.only(top: MediaQuery.viewPaddingOf(context).top, bottom: geometry.toolbarLine)),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: geometry.headerHeight - geometry.toolbarLine),
          child: Center(
            heightFactor: 1,
            child: Table(
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              columnWidths: const {
                0: IntrinsicColumnWidth(flex: 1),
                1: IntrinsicColumnWidth(),
                2: IntrinsicColumnWidth(flex: 1),
              },
              children: [
                TableRow(
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _action(context, texts.cancel, onCancel, isMain: false),
                    ),
                    ExcludeSemantics(
                      child: Center(
                        heightFactor: 1,
                        child: DirectedText(
                          label,
                          style: textStyleOf(
                            context,
                            MonoTextSize.title3,
                            color: mono.color.fgStrong,
                            weight: mono.fontWeight.strong,
                          ),
                        ),
                      ),
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: _action(context, texts.done, onDone, isMain: true),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _action(BuildContext context, String name, VoidCallback onPressed, {required bool isMain}) {
    final mono = context.mono;
    final geometry = RichTextEditorGeometry(mono);
    return Pressable(
      source: 'rich-text-editor',
      // The surface gives the moment close.
      moment: null,
      onPressed: onPressed,
      builder: (context, press) => FocusRing(
        show: press.ring,
        radius: geometry.actionRadius,
        form: FocusRingForm.inside,
        child: SmoothBox(
          duration: mono.duration.fast,
          decoration: BoxDecoration(
            color: press.pressed
                ? mono.color.pressed
                : mono.color.hover.withValues(alpha: press.hovered ? mono.color.hover.a : 0),
            borderRadius: BorderRadius.circular(geometry.actionRadius),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: mono.size.controlMd, minWidth: mono.size.targetMin),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: geometry.actionPadding),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: DirectedText(
                  name,
                  style: textStyleOf(
                    context,
                    MonoTextSize.body,
                    // On the pressed fill, the accent text has a low contrast.
                    color: !isMain
                        ? mono.color.fg2
                        : press.pressed
                        ? mono.color.fgStrong
                        : mono.color.accentText,
                    weight: isMain ? mono.fontWeight.strong : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Asks before a changed text goes away. True: the text goes away.
Future<bool> _askDiscard(BuildContext context, EditorTexts texts) async {
  final mono = context.mono;
  final keep = FocusNode(debugLabel: 'keep editing');
  final result = await showModalSurface<bool>(
    context: context,
    source: 'dialog',
    initialFocusNode: keep,
    motion: ModalMotion(
      enter: mono.duration.fast,
      exit: mono.duration.press,
      enterCurve: mono.easing.easeOut,
      exitCurve: mono.easing.easeIn,
    ),
    builder: (context, animation) {
      final mono = context.mono;
      return _NodeOwner(
        node: keep,
        child: FadeTransition(
          opacity: animation,
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(mono.space.x4) + MediaQuery.viewInsetsOf(context),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: DialogGeometry(mono).containerWidth),
                child: Semantics(
                  container: true,
                  explicitChildNodes: true,
                  scopesRoute: true,
                  namesRoute: true,
                  label: texts.discardTitle,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: mono.color.raised,
                      borderRadius: BorderRadius.circular(mono.radius.lg),
                      boxShadow: mono.shadow.overlay,
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(mono.space.x5),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: DialogGeometry(mono).phoneFooterGap,
                          children: [
                            ExcludeSemantics(
                              child: Padding(
                                padding: EdgeInsets.only(bottom: mono.space.x2),
                                child: DirectedText(
                                  texts.discardTitle,
                                  style: textStyleOf(
                                    context,
                                    MonoTextSize.title3,
                                    color: mono.color.fgStrong,
                                    weight: mono.fontWeight.strong,
                                  ),
                                ),
                              ),
                            ),
                            MonoButton(
                              block: true,
                              variant: MonoButtonVariant.destructive,
                              onPressed: () => Navigator.of(context).pop(true),
                              child: Text(texts.discard),
                            ),
                            MonoButton(
                              block: true,
                              focusNode: keep,
                              onPressed: () => Navigator.of(context).pop(false),
                              child: Text(texts.keep),
                            ),
                          ],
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
    },
  );
  return result ?? false;
}

/// Disposes of [node] when the question is out of the tree, after its exit motion.
class _NodeOwner extends StatefulWidget {
  const _NodeOwner({required this.node, required this.child});

  final FocusNode node;
  final Widget child;

  @override
  State<_NodeOwner> createState() => _NodeOwnerState();
}

class _NodeOwnerState extends State<_NodeOwner> {
  @override
  void dispose() {
    widget.node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

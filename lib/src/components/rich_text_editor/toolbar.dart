import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:flutter/widgets.dart';

import '../../base/anchored_surface.dart';
import '../../base/directed_text.dart';
import '../../base/focus_ring.dart';
import '../../base/motion.dart';
import '../../base/name_tip.dart';
import '../../base/pressable.dart';
import '../../base/roving.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../icons/icon_data.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'document.dart';
import 'editor_model.dart';
import 'shortcuts.dart';
import 'texts.dart';

/// The place of the toolbar: at the top of the box, above the on-screen keyboard, or in the full-screen editor.
enum ToolbarPlace {
  /// At the top of the box.
  field,

  /// Above the on-screen keyboard of a tablet.
  keyboard,

  /// Below the text of the full-screen editor.
  screen,
}

/// The toolbar of the editor: the text formats, the block formats, and the history. Tab goes into it one time.
class EditorToolbar extends StatefulWidget {
  /// Makes the toolbar of [model].
  const EditorToolbar({
    super.key,
    required this.model,
    required this.texts,
    required this.place,
    this.enabled = true,
    required this.onPressed,
  });

  /// The text.
  final EditorModel model;

  /// The names.
  final EditorTexts texts;

  /// The place.
  final ToolbarPlace place;

  /// False for a disabled field: no key and no press gets to the toolbar.
  final bool enabled;

  /// Runs before each action: the focus goes back to the text.
  final VoidCallback onPressed;

  /// The height above the on-screen keyboard.
  static double heightOf(MonoTokens mono) => RichTextEditorGeometry(mono).keyboardToolbarHeight;

  @override
  State<EditorToolbar> createState() => EditorToolbarState();
}

/// The state of [EditorToolbar].
class EditorToolbarState extends State<EditorToolbar> {
  final FocusNode _node = FocusNode(debugLabel: 'formats', canRequestFocus: false, skipTraversal: true);
  final MonoOverlayController _more = MonoOverlayController();

  @override
  void dispose() {
    _node.dispose();
    _more.dispose();
    super.dispose();
  }

  /// Moves the focus to the button that the Tab key goes to.
  void takeFocus() =>
      _node.descendants.where((node) => node.canRequestFocus && !node.skipTraversal).firstOrNull?.requestFocus();

  void _press(EditorFormat format) {
    widget.onPressed();
    pressFormat(context, widget.model, format);
  }

  void _step(VoidCallback step) {
    widget.onPressed();
    step();
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = RichTextEditorGeometry(mono);
    final isField = widget.place == ToolbarPlace.field;
    final texts = widget.texts, model = widget.model;
    final side = mono.size.controlMd;
    final separator = Container(
      width: geometry.separatorWidth,
      height: isField ? geometry.separatorHeight : geometry.keyboardSeparatorHeight,
      margin: EdgeInsets.symmetric(horizontal: geometry.separatorMargin),
      color: mono.color.line,
    );
    final padding = isField ? geometry.toolbarPadding : geometry.keyboardToolbarPadding;

    Widget format(EditorFormat format) {
      final isAvailable = !model.formats.blocked.contains(format);
      return RovingItem(
        key: ValueKey(format),
        enabled: isAvailable,
        builder: (context, node, tabStop) => FormatButton(
          format: format,
          texts: texts,
          formats: model.formats,
          focusNode: node,
          skipTraversal: !tabStop,
          isQuiet: isField,
          onPressed: () => _press(format),
        ),
      );
    }

    Widget step(
      String name,
      MonoIconData icon,
      EditorShortcut shortcut, {
      required bool enabled,
      required VoidCallback run,
    }) => RovingItem(
      key: ValueKey(icon),
      enabled: enabled,
      builder: (context, node, tabStop) => EditorButton(
        name: name,
        icon: icon,
        shortcut: shortcut.text,
        focusNode: node,
        skipTraversal: !tabStop,
        isQuiet: isField,
        moment: MonoMoment.press,
        onPressed: enabled ? () => _step(run) : null,
      ),
    );

    Widget bar(BuildContext context, BoxConstraints constraints) {
      // rich-text-editor/overflow: ten buttons, two lines, and the gaps between them.
      final lines = 2 * (geometry.separatorWidth + 2 * geometry.separatorMargin);
      final full = 2 * padding + 10 * side + lines + 11 * geometry.toolbarGap;
      final isNarrow = isField && constraints.maxWidth < full;
      final history = isNarrow
          ? [_More(key: const ValueKey('more'), controller: _more, model: model, texts: texts, onPressed: _step)]
          : [
              step(texts.undo, MonoIcons.undo, EditorShortcut.undo, enabled: model.canUndo, run: model.undo),
              step(texts.redo, MonoIcons.redo, EditorShortcut.redo, enabled: model.canRedo, run: model.redo),
            ];
      final marks = EditorFormat.letters.map(format), blocks = EditorFormat.blocks.map(format);
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        primary: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: constraints.maxWidth),
          child: Padding(
            // Out of the box, the buttons start next to the safe area, for example of a camera.
            padding: isField
                ? EdgeInsets.all(padding)
                : EdgeInsets.symmetric(horizontal: padding)
                      .add(MediaQuery.viewPaddingOf(context).copyWith(top: 0, bottom: 0)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: geometry.toolbarGap,
              // Above the keyboard, the formats come first.
              children: isField
                  ? [...history, separator, ...marks, separator, ...blocks]
                  : [...marks, separator, ...blocks, separator, ...history],
            ),
          ),
        ),
      );
    }

    final line = BorderSide(color: isField ? mono.color.lineSubtle : mono.color.line, width: geometry.toolbarLine);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: texts.toolbar,
      child: IgnorePointer(
        ignoring: !widget.enabled,
        child: ExcludeFocus(
          excluding: !widget.enabled,
          child: Focus(
            focusNode: _node,
            includeSemantics: false,
            child: ListenableBuilder(
              listenable: model,
              builder: (context, _) => RovingGroup(
                axis: Axis.horizontal,
                visitsDisabled: true,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: isField ? null : mono.color.raised,
                    border: isField ? Border(bottom: line) : Border(top: line),
                  ),
                  child: Padding(
                    padding: isField
                        ? EdgeInsets.only(bottom: geometry.toolbarLine)
                        : EdgeInsets.only(top: geometry.toolbarLine),
                    child: isField
                        ? LayoutBuilder(builder: bar)
                        : ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: geometry.keyboardToolbarHeight - geometry.toolbarLine,
                            ),
                            child: Center(heightFactor: 1, child: LayoutBuilder(builder: bar)),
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
}

/// A press on a format, with its moment.
void pressFormat(BuildContext context, EditorModel model, EditorFormat format) {
  final on = model.toggle(format);
  if (on == null) return;
  emitMoment(context, MonoMoment.select, variant: on ? 'on' : 'off', source: 'rich-text-editor');
}

/// The button of a format, in the toolbar and in the menu at the selection.
class FormatButton extends StatelessWidget {
  /// Makes the button of [format].
  const FormatButton({
    super.key,
    required this.format,
    required this.texts,
    required this.formats,
    this.focusNode,
    this.canRequestFocus = true,
    this.skipTraversal = false,
    this.isQuiet = true,
    required this.onPressed,
  });

  /// The format.
  final EditorFormat format;

  /// The names.
  final EditorTexts texts;

  /// The formats of the selection.
  final FormatState formats;

  /// The focus of the toolbar.
  final FocusNode? focusNode;

  /// The place in the order of the focus.
  final bool canRequestFocus, skipTraversal;

  /// True: the icon has the secondary text color.
  final bool isQuiet;

  /// The action.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final on = formats.on.contains(format);
    return EditorButton(
      name: texts.nameOf(format),
      icon: iconOf(format),
      shortcut: EditorShortcut.of(format).text,
      on: on,
      state: texts.state(on: on),
      focusNode: focusNode,
      canRequestFocus: canRequestFocus,
      skipTraversal: skipTraversal,
      isQuiet: isQuiet,
      onPressed: formats.blocked.contains(format) ? null : onPressed,
    );
  }
}

/// A button with an icon that keeps the focus in the text.
class EditorButton extends StatelessWidget {
  /// Makes a button with a name and an icon.
  const EditorButton({
    super.key,
    required this.name,
    required this.icon,
    this.shortcut,
    this.on,
    this.state,
    this.focusNode,
    this.canRequestFocus = true,
    this.skipTraversal = false,
    this.isQuiet = true,
    this.moment,
    this.expanded,
    required this.onPressed,
  });

  /// The name.
  final String name;

  /// The icon.
  final MonoIconData icon;

  /// The keys, in the tooltip.
  final String? shortcut;

  /// True: the selection has the format. Null for a button with no state.
  final bool? on;

  /// The state in words.
  final String? state;

  /// The focus of the toolbar.
  final FocusNode? focusNode;

  /// The place in the order of the focus.
  final bool canRequestFocus, skipTraversal;

  /// True: the icon has the secondary text color.
  final bool isQuiet;

  /// The moment of a press.
  final MonoMoment? moment;

  /// The state of a button that opens a menu.
  final bool? expanded;

  /// The action. Null: the button is not available.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final side = mono.size.controlMd;
    final radius = isQuiet ? mono.radius.sm : mono.radius.md;
    return Pressable(
      source: 'rich-text-editor',
      onPressed: onPressed,
      moment: moment,
      label: name,
      selected: on,
      value: state,
      expanded: expanded,
      focusNode: focusNode,
      canRequestFocus: canRequestFocus,
      skipTraversal: skipTraversal,
      // rich-text-editor/toolbar-keys: the text keeps the focus and its selection.
      focusOnPress: false,
      target: false,
      builder: (context, press) {
        final isOn = on ?? false;
        final fill = press.pressed
            ? mono.color.pressed
            : isOn
            ? mono.color.selected
            : press.hovered
            ? mono.color.hover
            : null;
        return NameTip(
          text: name,
          keys: shortcut,
          hovered: press.hovered,
          focused: press.focused,
          byKey: press.ring,
          child: FocusRing(
            show: press.ring,
            radius: radius,
            form: FocusRingForm.inside,
            child: SmoothBox(
              duration: mono.duration.fast,
              decoration: BoxDecoration(
                color: fill ?? mono.color.hover.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(radius),
              ),
              child: SizedBox.square(
                dimension: side,
                child: Center(
                  child: Opacity(
                    opacity: press.enabled ? 1 : mono.opacity.disabled,
                    child: MonoIcon(
                      icon,
                      size: mono.size.icon,
                      color: isOn || press.hovered
                          ? mono.color.fgStrong
                          : isQuiet
                          ? mono.color.fg2
                          : mono.color.fg,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The history of a toolbar that is too narrow for its three groups.
class _More extends StatelessWidget {
  const _More({super.key, required this.controller, required this.model, required this.texts, required this.onPressed});

  final MonoOverlayController controller;
  final EditorModel model;
  final EditorTexts texts;
  final void Function(VoidCallback step) onPressed;

  void _run(VoidCallback step) {
    controller.close();
    onPressed(step);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => AnchoredSurface(
      controller: controller,
      source: 'menu',
      gap: MenuGeometry(context.mono).menuOffset,
      minWidth: MenuGeometry(context.mono).menuMinWidth,
      surface: _surface,
      child: RovingItem(
        builder: (context, node, tabStop) => EditorButton(
          name: texts.more,
          icon: MonoIcons.more,
          expanded: controller.isOpen,
          focusNode: node,
          skipTraversal: !tabStop,
          onPressed: () => controller.isOpen ? controller.close() : controller.open(),
        ),
      ),
    ),
  );

  Widget _surface(BuildContext context) {
    final mono = context.mono;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: mono.color.raised,
        borderRadius: BorderRadius.circular(mono.radius.md),
        boxShadow: mono.shadow.overlay,
      ),
      child: Padding(
        padding: EdgeInsets.all(MenuGeometry(mono).menuPadding),
        child: ListenableBuilder(
          listenable: model,
          builder: (context, _) => RovingGroup(
            axis: Axis.vertical,
            visitsDisabled: true,
            child: Semantics(
              role: SemanticsRole.menu,
              container: true,
              explicitChildNodes: true,
              label: texts.more,
              // The surface is as wide as its longest item.
              child: IntrinsicWidth(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _item(context, texts.undo, MonoIcons.undo, EditorShortcut.undo, model.canUndo ? model.undo : null),
                    _item(context, texts.redo, MonoIcons.redo, EditorShortcut.redo, model.canRedo ? model.redo : null),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, String name, MonoIconData icon, EditorShortcut shortcut, VoidCallback? step) {
    final mono = context.mono;
    final geometry = MenuGeometry(mono);
    return RovingItem(
      enabled: step != null,
      builder: (context, node, tabStop) => Pressable(
        source: 'rich-text-editor',
        semanticsRole: SemanticsRole.menuItem,
        label: name,
        focusNode: node,
        skipTraversal: !tabStop,
        target: false,
        onPressed: step == null ? null : () => _run(step),
        builder: (context, press) => DecoratedBox(
          decoration: BoxDecoration(
            color: press.pressed
                ? mono.color.pressed
                : press.hovered || press.focused
                ? mono.color.hover
                : null,
            borderRadius: BorderRadius.circular(mono.radius.sm),
          ),
          child: Opacity(
            opacity: press.enabled ? 1 : mono.opacity.disabled,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: math.max(mono.size.controlMd, mono.size.targetMin)),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: geometry.itemPadding),
                child: Row(
                  children: [
                    MonoIcon(icon, size: mono.size.icon, color: mono.color.fg2),
                    SizedBox(width: geometry.iconGap),
                    Expanded(child: DirectedText(name, style: textStyleOf(context, MonoTextSize.body))),
                    SizedBox(width: geometry.shortcutGap),
                    if (mono.density == MonoDensity.pointer)
                      Text(shortcut.text, style: textStyleOf(context, MonoTextSize.caption, color: mono.color.fgMuted)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/bottom_edge.dart';
import '../../base/directed_text.dart';
import '../../base/field_frame.dart';
import '../../base/focus_ring.dart';
import '../../base/press_keys.dart';
import '../../base/pressable.dart';
import '../../base/spoken.dart';
import '../../base/text_entry.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/icon_data.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/scripts.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// The character of a key that types, or null. A space is not one of them: it presses a button.
String? typedCharacter(KeyEvent event) {
  final character = event.character;
  final keyboard = HardwareKeyboard.instance;
  if (keyboard.isControlPressed || keyboard.isMetaPressed || character == null) return null;
  return character.trim().isEmpty || character.codeUnitAt(0) < 0x20 || character == '\u007f' ? null : character;
}

/// Tells if an input method changes a part of the text, for example for Japanese.
extension Composition on TextEditingValue {
  /// True while the text has a part that the user did not confirm.
  bool get isComposing => composing.isValid && !composing.isCollapsed;
}

/// The box of a search: the search icon, the text, and the buttons at the end side.
class SearchBox extends StatelessWidget {
  /// Makes the box around [child].
  const SearchBox({
    super.key,
    this.focused = false,
    this.hovered = false,
    this.invalid = false,
    this.enabled = true,
    this.end = const [],
    required this.child,
  });

  /// True shows the focus ring.
  final bool focused;

  /// True while a mouse is on the box.
  final bool hovered;

  /// True for a field with an error.
  final bool invalid;

  /// False for a disabled field.
  final bool enabled;

  /// The buttons.
  final List<Widget> end;

  /// The text.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = ComboboxGeometry(mono);
    return FieldBox(
      focused: focused,
      hovered: hovered,
      invalid: invalid,
      enabled: enabled,
      padding: EdgeInsetsDirectional.only(
        start: geometry.fieldBorder + geometry.fieldIconInset,
        end: geometry.fieldBorder + (end.isEmpty ? geometry.fieldPadding : geometry.fieldEnd),
      ),
      start: ExcludeSemantics(child: MonoIcon(MonoIcons.search, color: mono.color.fgMuted)),
      end: end.isEmpty ? null : Row(mainAxisSize: MainAxisSize.min, children: end),
      child: Padding(
        padding: EdgeInsetsDirectional.only(start: geometry.fieldPadding - TextFieldGeometry(mono).addOnGap),
        child: child,
      ),
    );
  }
}

/// A button of a [SearchBox]. The focus stays in the text after a press.
class SearchBoxButton extends StatelessWidget {
  /// Makes the button with its name.
  const SearchBoxButton({
    super.key,
    this.source = 'combobox',
    required this.icon,
    required this.name,
    this.tip,
    this.takesFocus = false,
    this.focusNode,
    this.expanded,
    this.onPressed,
  });

  /// The id of the contract.
  final String source;

  /// The icon.
  final MonoIconData icon;

  /// The name for a screen reader.
  final String name;

  /// The text of the tip. Null: the [name].
  final String? tip;

  /// True: Tab goes to the button.
  final bool takesFocus;

  /// The focus of a button with [takesFocus].
  final FocusNode? focusNode;

  /// Tells if the surface of the button is open. Null: it opens nothing.
  final bool? expanded;

  /// The action. Null disables the button.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = ComboboxGeometry(mono);
    return Pressable(
      source: source,
      label: name,
      tip: tip ?? name,
      moment: null,
      value: switch (expanded) {
        final open? => spokenOpen(context, open: open),
        null => null,
      },
      expanded: expanded,
      focusNode: focusNode,
      canRequestFocus: takesFocus,
      focusOnPress: false,
      onPressed: onPressed,
      builder: (context, state) => SizedBox(
        width: math.max(mono.size.controlSm, mono.size.targetMin),
        height: mono.size.controlSm,
        child: FocusRing(
          show: state.ring,
          radius: geometry.buttonRadius,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: state.hovered || state.pressed ? mono.color.hover : null,
              borderRadius: BorderRadius.circular(geometry.buttonRadius),
            ),
            child: Center(
              child: MonoIcon(icon, color: state.hovered || state.pressed ? mono.color.fg : mono.color.fg2),
            ),
          ),
        ),
      ),
    );
  }
}

/// The text of a search. It wraps, because a name is never cut.
class SearchEntry extends StatelessWidget {
  /// Edits the text of [controller].
  const SearchEntry({
    super.key,
    this.entryKey,
    required this.controller,
    required this.focusNode,
    this.autofocus = false,
    this.placeholder,
    this.placeholderLines,
    this.enabled = true,
    this.valueLocale,
    this.autofillHints,
    this.onAutofill,
    this.onChanged,
    required this.onKeyEvent,
    required this.onAction,
    this.onTap,
    required this.frame,
  });

  /// The key of the entry.
  final Key? entryKey;

  /// The text.
  final TextEditingController controller;

  /// The focus of the text.
  final FocusNode focusNode;

  /// True gives the focus to the text at the start.
  final bool autofocus;

  /// An example of the text.
  final String? placeholder;

  /// The most lines of the placeholder. Null has no limit.
  final int? placeholderLines;

  /// False for a disabled field.
  final bool enabled;

  /// The language of the text, when it is a name with its own language.
  final Locale? valueLocale;

  /// The data for the autofill of the system.
  final Iterable<String>? autofillHints;

  /// Gets the text of the autofill.
  final ValueChanged<String>? onAutofill;

  /// Called for each change by the user.
  final ValueChanged<String>? onChanged;

  /// Gets the keys before the text. A key of an input method does not come here.
  final FocusOnKeyEventCallback onKeyEvent;

  /// Called for the action key of the keyboard on the screen.
  final VoidCallback onAction;

  /// Called for a press on the box.
  final VoidCallback? onTap;

  /// Makes the box around the text.
  final Widget Function(BuildContext context, Widget entry) frame;

  static final Set<LogicalKeyboardKey> _keysOfList = {
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.pageDown,
    LogicalKeyboardKey.pageUp,
    ...pressKeysInText,
    LogicalKeyboardKey.escape,
    LogicalKeyboardKey.tab,
  };

  @override
  Widget build(BuildContext context) {
    final locale = valueLocale;
    final layout = Directionality.of(context);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: (node, event) {
        if (!controller.value.isComposing) return onKeyEvent(node, event);
        // The key is for the input method, and not for the list, the text, or a dialog.
        return _keysOfList.contains(event.logicalKey) ? KeyEventResult.skipRemainingHandlers : KeyEventResult.ignored;
      },
      child: TextEntry(
        key: entryKey,
        controller: controller,
        focusNode: focusNode,
        autofocus: autofocus,
        enabled: enabled,
        placeholder: placeholder,
        placeholderLines: placeholderLines,
        minLines: 1,
        maxLines: null,
        inputFormatters: [FilteringTextInputFormatter.singleLineFormatter],
        keyboardType: TextInputType.text,
        textInputAction: TextInputAction.search,
        autocorrect: false,
        autofillHints: autofillHints,
        onAutofill: onAutofill,
        locale: locale,
        textDirection: locale == null ? null : localeDirection(locale),
        onChanged: onChanged,
        onEditingComplete: onAction,
        onTap: onTap,
        frame: (context, entry) => Directionality(textDirection: layout, child: frame(context, entry)),
      ),
    );
  }
}

/// The field on a phone: a button that looks like the box of the field. A press opens the full-screen search.
class SearchFieldButton extends StatelessWidget {
  /// Makes the button.
  const SearchFieldButton({
    super.key,
    required this.label,
    required this.value,
    this.valueName,
    this.valueLocale,
    this.hint,
    required this.isOpen,
    required this.focused,
    required this.focusNode,
    this.autofocus = false,
    required this.onKeyEvent,
    required this.onPressed,
    required this.text,
    this.textColor,
    required this.frame,
  });

  /// The name for a screen reader.
  final String label;

  /// The value for a screen reader. The button adds the word open or closed.
  final String value;

  /// The part of [value] that has the language [valueLocale].
  final String? valueName;

  /// The language of the text, when it is a name with its own language.
  final Locale? valueLocale;

  /// The description for a screen reader.
  final String? hint;

  /// True while the search is open.
  final bool isOpen;

  /// True while the focus is in the field or in its search.
  final bool focused;

  /// The focus of the field.
  final FocusNode focusNode;

  /// True gives the focus to the field at the start.
  final bool autofocus;

  /// Gets the keys.
  final FocusOnKeyEventCallback onKeyEvent;

  /// Opens the search. Null disables the button.
  final VoidCallback? onPressed;

  /// The text in the box.
  final String text;

  /// The color of [text]. Null: the color of a value.
  final Color? textColor;

  /// Makes the box around the text.
  final Widget Function(BuildContext context, Widget text, {required bool focused}) frame;

  @override
  Widget build(BuildContext context) => Actions(
    actions: {
      ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => onPressed?.call()),
      ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(onInvoke: (_) => onPressed?.call()),
    },
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: onPressed,
      child: ListenableBuilder(
        listenable: focusNode,
        builder: (context, _) => SpokenButton(
          label: voiced(label),
          value: voiced(
            joinSpoken(context, [value, spokenOpen(context, open: isOpen)])!,
            part: valueName,
            locale: valueLocale,
          ),
          hint: hint,
          expanded: isOpen,
          focused: focusNode.hasPrimaryFocus,
          onPressed: onPressed,
          onFocus: focusNode.requestFocus,
          hasParts: true,
          child: frame(
            context,
            focused: focused || focusNode.hasPrimaryFocus,
            Focus(
              focusNode: focusNode,
              autofocus: autofocus,
              onKeyEvent: onKeyEvent,
              includeSemantics: false,
              child: ExcludeSemantics(
                child: DirectedText(
                  text,
                  style: textStyleOf(context, MonoTextSize.body, color: textColor, locale: valueLocale),
                  locale: valueLocale,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The icon at the end of a [SearchFieldButton]. The complete box is the button.
class SearchFieldChevron extends StatelessWidget {
  /// Shows the icon.
  const SearchFieldChevron({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: context.mono.size.controlSm,
    child: Center(child: MonoIcon(MonoIcons.chevron, color: context.mono.color.fg2)),
  );
}

/// The layout of a search with its own bar, on the full screen or in a layer: the [bar] at the top, then the [panel]. A long
/// text scrolls in the bar, thus the panel always has half of the height that the keyboard does not cover.
class SearchScreen extends StatelessWidget {
  /// Puts [bar] above [panel].
  const SearchScreen({super.key, required this.bar, required this.panel, this.fills = true});

  /// The [SearchBar].
  final Widget bar;

  /// The panel with the options.
  final Widget panel;

  /// False in a layer next to the field: the layer is only as high as its content, and the keyboard does not cover it.
  final bool fills;

  @override
  Widget build(BuildContext context) {
    final covered = fills ? BottomEdge.of(context) : 0.0;
    // One line of a large text and its box.
    final least = 2 * context.mono.size.targetMin;
    return LayoutBuilder(
      builder: (context, space) => Column(
        mainAxisSize: fills ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: math.max(least, (space.maxHeight - covered) / 2)),
            child: bar,
          ),
          Flexible(fit: fills ? FlexFit.tight : FlexFit.loose, child: panel),
        ],
      ),
    );
  }
}

/// Ends the [text] and the [focus] of a full-screen search after its [exit]: until then, its screen can build again, also when the
/// app removed the field. Null: the search did not open.
void endSearch(Future<void>? exit, TextEditingController text, FocusNode focus) {
  void end() {
    text.dispose();
    focus.dispose();
  }

  exit == null ? end() : unawaited(exit.whenComplete(end));
}

/// The bar at the top of a full-screen search: a button that closes the search, and the text.
class SearchBar extends StatelessWidget {
  /// Makes the bar.
  const SearchBar({
    super.key,
    required this.label,
    this.placeholder,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onKeyEvent,
    required this.onAction,
    required this.closeLabel,
    this.onClose,
    this.end,
  });

  /// The name of the text for a screen reader.
  final String label;

  /// An example of the text.
  final String? placeholder;

  /// The text.
  final TextEditingController controller;

  /// The focus of the text.
  final FocusNode focusNode;

  /// Called for each change by the user.
  final ValueChanged<String> onChanged;

  /// Gets the keys before the text.
  final FocusOnKeyEventCallback onKeyEvent;

  /// Called for the action key of the keyboard.
  final VoidCallback onAction;

  /// The name of the button that closes the search.
  final String closeLabel;

  /// Closes the search. Null: the bar has no button for it.
  final VoidCallback? onClose;

  /// The content after the box, for example a button "Done".
  final Widget? end;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = ComboboxGeometry(mono);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: mono.color.lineSubtle, width: geometry.fieldBorder),
        ),
      ),
      child: Padding(
        // The line has its own space.
        padding: EdgeInsets.all(geometry.screenPadding).copyWith(bottom: geometry.screenPadding + geometry.fieldBorder),
        child: Row(
          spacing: geometry.screenPadding,
          children: [
            if (onClose != null)
              SearchBoxButton(icon: MonoIcons.back, name: closeLabel, takesFocus: true, onPressed: onClose),
            Expanded(
              child: ListenableBuilder(
                listenable: focusNode,
                builder: (context, _) => SpokenEntry(
                  label: label,
                  enabled: true,
                  onTap: focusNode.requestFocus,
                  onFocus: focusNode.requestFocus,
                  child: SearchEntry(
                    controller: controller,
                    focusNode: focusNode,
                    placeholder: placeholder,
                    // The options need the space, also with the largest text of a phone.
                    placeholderLines: 2,
                    onChanged: onChanged,
                    onKeyEvent: onKeyEvent,
                    onAction: onAction,
                    frame: (context, entry) => SearchBox(focused: focusNode.hasFocus, child: entry),
                  ),
                ),
              ),
            ),
            ?end,
          ],
        ),
      ),
    );
  }
}

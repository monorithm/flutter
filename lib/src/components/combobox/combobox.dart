import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/anchored_surface.dart';
import '../../base/directed_text.dart';
import '../../base/field_frame.dart';
import '../../base/field_surface.dart';
import '../../base/field_value.dart';
import '../../base/last_input.dart';
import '../../base/option_autofill.dart';
import '../../base/spoken.dart';
import '../../base/text_entry.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../form/form_controller.dart';
import 'combobox_messages.dart';
import 'combobox_option.dart';
import 'option_search.dart';
import 'search_box.dart';
import 'search_panel.dart';

export 'combobox_messages.dart';
export 'combobox_option.dart';

/// A field that selects one option from many, with a search.
///
/// Give [options] for a list that the app has, or [onSearch] for a list that a server has. On a phone, the search has the
/// full screen. For 15 options or less, a `MonoSelect` is better.
///
/// ```dart
/// MonoCombobox<String>(
///   label: 'City',
///   options: const [
///     MonoComboboxOption(value: 'lisbon', label: 'Lisbon'),
///     MonoComboboxOption(value: 'porto', label: 'Porto'),
///   ],
///   onChanged: (city) => save(city),
/// )
/// ```
class MonoCombobox<T extends Object> extends StatefulWidget {
  /// Makes a field.
  const MonoCombobox({
    super.key,
    required this.label,
    this.options = const [],
    this.suggestions,
    this.onSearch,
    this.placeholder,
    this.help,
    this.error,
    this.disabledReason,
    this.optional = false,
    this.optionalLabel,
    this.isRequired = false,
    this.value,
    this.initialValue,
    this.onChanged,
    this.enabled = true,
    this.validator,
    this.name,
    this.form,
    this.autofillHints = const [],
    this.messages = const MonoComboboxMessages(),
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
    this.onOpenChanged,
  });

  /// The label above the field.
  final String label;

  /// The options that the app has. The values are different. With [onSearch], they give the names of the values that the app
  /// knows.
  final List<MonoComboboxOption<T>> options;

  /// The recent and the suggested options. They show in groups before the user types.
  final List<MonoComboboxGroup<T>>? suggestions;

  /// The search on a server. It starts 200 ms after the last key.
  final MonoComboboxSearch<T>? onSearch;

  /// An example of a search, for example "Search a city".
  final String? placeholder;

  /// One line below the field. The path of the selected option replaces it.
  final String? help;

  /// The problem and its correction. It replaces [help].
  final String? error;

  /// The cause of the disabled state. It replaces [help].
  final String? disabledReason;

  /// The mark for a field that is not necessary.
  final bool optional;

  /// A different text of the mark.
  final String? optionalLabel;

  /// True tells a screen reader that the field is necessary. The form does not examine it: use [validator].
  final bool isRequired;

  /// The value of the app. Null: the field keeps its own value. A value with no option shows as its text.
  final T? value;

  /// The value at the start and after a reset of the form.
  final T? initialValue;

  /// Called one time for each change. Null: the user removed the value.
  final ValueChanged<T?>? onChanged;

  /// False disables the field. It keeps the focus that it has.
  final bool enabled;

  /// Examines the value when the form sends its data. A text is the error.
  final String? Function(T? value)? validator;

  /// The name in the data of the form.
  final String? name;

  /// The form of a combobox that is not below its form.
  final MonoFormController? form;

  /// The data of the field for the autofill of the system, for example `AutofillHints.countryName`. The autofill selects the
  /// option with the same value or the same name, and never one that is not available.
  final Iterable<String> autofillHints;

  /// Different texts for this field, for example for a search of persons. The other texts come from `MonoLocalizations`.
  final MonoComboboxMessages messages;

  /// The focus of the field.
  final FocusNode? focusNode;

  /// True gives the focus to the field at the start. The list stays closed.
  final bool autofocus;

  /// Called when the focus comes into the field or its search, and when it goes out of the two.
  final ValueChanged<bool>? onFocusChange;

  /// Called when the list opens and when it closes.
  final ValueChanged<bool>? onOpenChanged;

  @override
  State<MonoCombobox<T>> createState() => _MonoComboboxState<T>();
}

class _MonoComboboxState<T extends Object> extends State<MonoCombobox<T>> with FieldValue<T?, MonoCombobox<T>> {
  final MonoOverlayController _surface = MonoOverlayController();
  final OptionSearch<T> _search = OptionSearch<T>();
  final TextEditingController _text = TextEditingController();
  final GlobalKey<TextEntryState> _entry = GlobalKey<TextEntryState>();

  /// The text and the focus of the full-screen search.
  final TextEditingController _screenText = TextEditingController();
  final FocusNode _screenNode = FocusNode(debugLabel: 'full-screen search');
  FocusNode? _ownNode;

  /// The last option that the user selected. An answer of a server is not in the options of the app.
  MonoComboboxOption<T>? _picked;

  /// The text of the field while the list is closed.
  String _shownName = '';

  /// The characters that open the search.
  String _start = '';
  bool _usesScreen = false;
  bool _isHovered = false;

  /// True only in the first build. In a wider window, for example of a foldable phone, a different part takes the focus, and
  /// the keyboard must not open by itself.
  late bool _takesFocus = widget.autofocus;

  /// The text now and the text before the last change.
  TextEditingValue _now = TextEditingValue.empty, _before = TextEditingValue.empty;

  /// True: an input method removed its last character. The value stays until the next key that is not part of a composition,
  /// or until the focus goes away. Then an empty field has no value.
  bool _waitsForKey = false;

  @override
  FocusNode get fieldFocusNode => widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'combobox'));

  @override
  FieldConfig<T?> configOf(MonoCombobox<T> widget) => FieldConfig(
    source: 'combobox',
    label: widget.label,
    empty: null,
    value: widget.value,
    initialValue: widget.initialValue,
    onChanged: widget.onChanged,
    name: widget.name,
    enabled: widget.enabled,
    error: widget.error,
    validator: widget.validator,
    form: engineOf(widget.form),
  );

  /// The option of the value, with the newest name that the app gives.
  MonoComboboxOption<T>? get _selected {
    final value = this.value;
    if (value == null) return null;
    // The app can give a new name after the answer of the server.
    final all = [
      ...widget.options,
      for (final group in widget.suggestions ?? const <Never>[]) ...group.options,
      ..._search.answers,
      ?_picked,
    ];
    return all.where((option) => option.value == value).firstOrNull ??
        MonoComboboxOption(value: value, label: textOfValue(value));
  }

  @override
  void initState() {
    super.initState();
    LastInput.instance.hold();
    _surface.addListener(_onSurface);
    _text.addListener(_onTextValue);
    WidgetsBinding.instance.addPostFrameCallback((_) => _takesFocus = false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setSource();
  }

  @override
  void didUpdateWidget(MonoCombobox<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _setSource();
    if (!isEnabled && _surface.isOpen) WidgetsBinding.instance.addPostFrameCallback((_) => _surface.close());
  }

  @override
  void dispose() {
    LastInput.instance.release();
    _surface.dispose();
    _search.dispose();
    _text.dispose();
    _screenText.dispose();
    _screenNode.dispose();
    _ownNode?.dispose();
    super.dispose();
  }

  void _setSource() => _search.setSource(
    options: widget.options,
    suggestions: widget.suggestions,
    onSearch: widget.onSearch,
    times: context.mono.duration,
  );

  // The text.

  static void _write(TextEditingController controller, String text) => controller.value = TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: text.length),
  );

  /// At rest, the field shows the name of the selected option.
  void _showName() {
    _shownName = _selected?.label ?? '';
    if (_text.text != _shownName) _write(_text, _shownName);
  }

  void _onTextValue() {
    _before = _now;
    _now = _text.value;
  }

  void _onText(String text) {
    if (!isEnabled) return;
    if (_before.isComposing || _now.isComposing) {
      _waitsForKey = text.isEmpty;
    } else if (text.isEmpty || _waitsForKey) {
      _erase();
    }
    if (_surface.isOpen) {
      _search.type(text);
    } else {
      _open(text);
    }
  }

  /// A key that is not part of a composition comes, or the focus goes away.
  void _endWait() {
    if (_waitsForKey && _text.text.isEmpty) _erase();
    _waitsForKey = false;
  }

  /// An empty text has no value. A key that types gives no moment, also for the last letter.
  void _erase() {
    _waitsForKey = false;
    change(null);
  }

  static final Set<LogicalKeyboardKey> _endsWait = {
    LogicalKeyboardKey.backspace,
    LogicalKeyboardKey.delete,
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.escape,
    LogicalKeyboardKey.tab,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.pageUp,
    LogicalKeyboardKey.pageDown,
  };

  void _change(MonoComboboxOption<T>? option) {
    _waitsForKey = false;
    if (option?.value == value) return;
    // The app can keep its value, thus the name stays.
    _picked = option ?? _picked;
    emitMoment(context, MonoMoment.select, source: 'combobox');
    change(option?.value);
  }

  void _clear() {
    _write(_text, '');
    if (_surface.isOpen) _search.type('');
    _change(null);
    fieldFocusNode.requestFocus();
  }

  void _onAutofill(String text) {
    if (!isEnabled) return;
    final option = optionForAutofill(
      widget.options.where((option) => option.enabled),
      text,
      valueOf: (option) => option.value,
      namesOf: (option) => [option.label, ...option.keywords],
    );
    if (option != null) _change(option);
    _surface.close();
    _showName();
  }

  // The list.

  void _open([String start = '']) {
    if (!isEnabled) return;
    // The focus comes back to the field at the close, also after a press.
    fieldFocusNode.requestFocus();
    _start = start;
    _surface.open();
  }

  void _onSurface() {
    if (_surface.isOpen) {
      _usesScreen = MonoWindow.of(context).opensSheets;
      if (_usesScreen) _write(_screenText, _start);
      // After a press, an option with the selected fill looks like the value. Thus the first option is active only for a key
      // and for a screen reader.
      final needsActive = LastInput.isKey || MediaQuery.accessibleNavigationOf(context);
      _search.open(query: _start, selected: value, firstIsActive: needsActive);
      _start = '';
    } else {
      _search.close();
      _showName();
    }
    setState(() {});
  }

  void _onFocus(bool focused) {
    if (!focused && !_usesScreen) {
      _endWait();
      _surface.close();
      _showName();
    }
    widget.onFocusChange?.call(focused);
  }

  void _choose(MonoComboboxOption<T> option) {
    if (!isEnabled || !option.enabled || !_surface.isOpen) return;
    final isNew = option.value != value;
    if (!_usesScreen || !isNew) {
      _change(option);
      return _surface.close();
    }
    emitMoment(context, MonoMoment.select, source: 'combobox');
    _surface.close();
    // The app can open a dialog for the new value. The field must have the focus before that.
    afterFocusMoves(() {
      if (!mounted) return;
      _picked = option;
      change(option.value);
    });
  }

  /// Enter, and the action key of the keyboard on the screen.
  void _enter() {
    if (!isEnabled) return;
    if (!_surface.isOpen) {
      if (!_usesScreen) form?.submitFrom(this);
      return;
    }
    if (_search.hasFailed) return _search.retry();
    final active = _search.active;
    if (active != null && !_search.isStale) _choose(active);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !isEnabled) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isAltPressed) return KeyEventResult.ignored;
    if (_endsWait.contains(key)) _endWait();
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      if (event is KeyDownEvent) _enter();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) return _escape(event);
    if (key == LogicalKeyboardKey.tab && _surface.isOpen && !_usesScreen) {
      leaveByTab(_surface, fieldFocusNode, forward: !keyboard.isShiftPressed);
      return KeyEventResult.handled;
    }
    if (keyboard.isShiftPressed) return KeyEventResult.ignored;
    final isArrow = key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.arrowUp;
    if (!_surface.isOpen) {
      if (isArrow) _open();
      return isArrow ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    final result = _search.onKey(event);
    // The arrow keys never move the caret.
    return isArrow ? KeyEventResult.handled : result;
  }

  KeyEventResult _escape(KeyEvent event) {
    if (_surface.isOpen) {
      _surface.close();
    } else if (event is KeyRepeatEvent || !fieldFocusNode.hasPrimaryFocus) {
      // The key closed the list, and the user holds it. Or the full-screen search fades out.
    } else if (_text.text.isEmpty && value == null) {
      return KeyEventResult.ignored;
    } else {
      _clear();
    }
    return KeyEventResult.handled;
  }

  static final Set<LogicalKeyboardKey> _presses = {
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.space,
    LogicalKeyboardKey.select,
    LogicalKeyboardKey.gameButtonA,
  };

  /// The keys of the field on a phone. A key that types opens the search with its character.
  KeyEventResult _onButtonKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !isEnabled) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) return _escape(event);
    // The key selected an option, and the user holds it. It does not open the search again.
    if (event is KeyRepeatEvent && _presses.contains(key)) return KeyEventResult.handled;
    if (!_surface.isOpen && (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.arrowUp)) {
      _open();
      return KeyEventResult.handled;
    }
    final character = typedCharacter(event);
    if (character == null) return KeyEventResult.ignored;
    if (!_surface.isOpen) {
      _open(character);
    } else {
      // The next key comes before the search has the focus.
      _write(_screenText, _screenText.text + character);
      _search.type(_screenText.text);
    }
    return KeyEventResult.handled;
  }

  // The look.

  Widget _panel({bool fills = false}) => SearchPanel<T>(
    search: _search,
    source: 'combobox',
    label: widget.label,
    isSelected: (value) => value == this.value,
    onChosen: _choose,
    messages: widget.messages,
    fills: fills,
  );

  bool _hasDifferentValues() {
    final values = {for (final option in widget.options) option.value};
    return values.length == widget.options.length;
  }

  @override
  Widget build(BuildContext context) {
    assert(_hasDifferentValues(), 'Two options of the combobox "${widget.label}" have equal values.');
    final geometry = ComboboxGeometry(context.mono);
    final selected = _selected;
    if (!_surface.isOpen) {
      _usesScreen = MonoWindow.of(context).opensSheets;
      if (_shownName != (selected?.label ?? '')) _showName();
    }
    final help = selected?.path ?? widget.help;
    return FieldFrame(
      label: widget.label,
      optional: widget.optional,
      optionalLabel: widget.optionalLabel,
      help: help,
      error: shownError,
      disabledReason: widget.disabledReason,
      enabled: isEnabled,
      onLabelPressed: () => _usesScreen ? fieldFocusNode.requestFocus() : _entry.currentState?.requestKeyboard(),
      child: FieldSurface(
        controller: _surface,
        source: 'combobox',
        label: widget.label,
        keepsFocus: true,
        fieldNode: fieldFocusNode,
        modalFocusNode: _screenNode,
        matchesWidth: true,
        maxHeight: geometry.listMaxHeight,
        gap: geometry.listGap,
        onOpenChanged: widget.onOpenChanged,
        onFocusChange: _onFocus,
        // The surface has the width of the box or more. The zero gives it the width of the box.
        surface: (context) => ConstrainedBox(constraints: const BoxConstraints(maxWidth: 0), child: _panel()),
        screen: _screen,
        builder: (context, focused) {
          final spoken = spokenField(
            context,
            label: widget.label,
            optional: widget.optional,
            optionalLabel: widget.optionalLabel,
            isRequired: widget.isRequired,
            enabled: isEnabled,
            error: shownError,
            help: help,
            disabledReason: widget.disabledReason,
          );
          return MouseRegion(
            onEnter: (_) => setState(() => _isHovered = true),
            onExit: (_) => setState(() => _isHovered = false),
            child: _usesScreen
                ? _button(context, spoken, focused: focused, selected: selected)
                : _input(context, spoken, focused: focused, selected: selected),
          );
        },
      ),
    );
  }

  Widget _screen(BuildContext context) => SearchScreen(
    bar: SearchBar(
      label: widget.label,
      placeholder: widget.placeholder,
      controller: _screenText,
      focusNode: _screenNode,
      onChanged: _search.type,
      onKeyEvent: _onKey,
      onAction: _enter,
      closeLabel: widget.messages.close ?? MonoLocalizations.of(context).comboboxClose,
      onClose: _surface.close,
    ),
    panel: _panel(fills: true),
  );

  Widget _box({required bool focused, required List<Widget> end, required Widget child}) => SearchBox(
    focused: focused,
    hovered: _isHovered,
    invalid: shownError != null,
    enabled: isEnabled,
    end: end,
    child: child,
  );

  Widget _input(
    BuildContext context,
    ({String label, String? hint}) spoken, {
    required bool focused,
    required MonoComboboxOption<T>? selected,
  }) {
    final words = MonoLocalizations.of(context);
    return ListenableBuilder(
      listenable: _text,
      builder: (context, _) {
        // A query has the language of the page.
        final locale = _text.text == selected?.label ? selected?.locale : null;
        return SpokenEntry(
          label: spoken.label,
          hint: spoken.hint,
          enabled: isEnabled,
          isRequired: widget.isRequired,
          isInvalid: shownError != null,
          expanded: _surface.isOpen,
          valueLocale: locale,
          onTap: () {
            _entry.currentState?.requestKeyboard();
            if (!_surface.isOpen) _open();
          },
          onFocus: fieldFocusNode.requestFocus,
          child: SearchEntry(
            entryKey: _entry,
            controller: _text,
            focusNode: fieldFocusNode,
            autofocus: _takesFocus,
            placeholder: widget.placeholder,
            enabled: isEnabled,
            valueLocale: locale,
            autofillHints: widget.autofillHints,
            onAutofill: _onAutofill,
            onChanged: _onText,
            onKeyEvent: _onKey,
            onAction: _enter,
            onTap: () {
              if (!_surface.isOpen) _open();
            },
            frame: (context, entry) => _box(
              focused: focused,
              end: [
                if (isEnabled && _text.text.isNotEmpty)
                  SearchBoxButton(
                    icon: MonoIcons.close,
                    name: widget.messages.clear ?? words.comboboxClear,
                    onPressed: _clear,
                  ),
                SearchBoxButton(
                  icon: MonoIcons.chevron,
                  name: widget.messages.open ?? words.comboboxOpen,
                  onPressed: isEnabled
                      ? () {
                          fieldFocusNode.requestFocus();
                          _surface.isOpen ? _surface.close() : _open();
                        }
                      : null,
                ),
              ],
              child: entry,
            ),
          ),
        );
      },
    );
  }

  /// The field on a phone. A press opens the search.
  Widget _button(
    BuildContext context,
    ({String label, String? hint}) spoken, {
    required bool focused,
    required MonoComboboxOption<T>? selected,
  }) {
    final mono = context.mono;
    final text = selected?.label ?? widget.placeholder ?? '';
    final locale = selected?.locale;
    return OptionAutofill(
      hints: widget.autofillHints,
      text: selected?.label ?? '',
      enabled: isEnabled,
      onAutofill: _onAutofill,
      child: Actions(
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => _open()),
          ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(onInvoke: (_) => _open()),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: isEnabled ? _open : null,
          child: ListenableBuilder(
            listenable: fieldFocusNode,
            builder: (context, _) => SpokenButton(
              label: voiced(spoken.label),
              value: voiced(
                joinSpoken(context, [text, spokenOpen(context, open: _surface.isOpen)])!,
                part: selected?.label,
                locale: locale,
              ),
              hint: spoken.hint,
              expanded: _surface.isOpen,
              focused: fieldFocusNode.hasPrimaryFocus,
              onPressed: isEnabled ? _open : null,
              onFocus: fieldFocusNode.requestFocus,
              hasParts: true,
              child: _box(
                focused: focused || fieldFocusNode.hasPrimaryFocus,
                end: [
                  if (isEnabled && selected != null)
                    SearchBoxButton(
                      icon: MonoIcons.close,
                      name: widget.messages.clear ?? MonoLocalizations.of(context).comboboxClear,
                      takesFocus: true,
                      onPressed: _clear,
                    ),
                  SizedBox(
                    width: mono.size.controlSm,
                    child: Center(child: MonoIcon(MonoIcons.chevron, color: mono.color.fg2)),
                  ),
                ],
                child: Focus(
                  focusNode: fieldFocusNode,
                  autofocus: _takesFocus,
                  onKeyEvent: _onButtonKey,
                  includeSemantics: false,
                  child: ExcludeSemantics(
                    child: DirectedText(
                      text,
                      style: textStyleOf(
                        context,
                        MonoTextSize.body,
                        color: selected == null ? mono.color.fgMuted : null,
                        locale: locale,
                      ),
                      locale: locale,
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

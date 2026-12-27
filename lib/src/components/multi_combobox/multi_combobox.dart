import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/anchored_surface.dart';
import '../../base/announcer.dart';
import '../../base/check_mark.dart';
import '../../base/field_frame.dart';
import '../../base/field_surface.dart';
import '../../base/field_value.dart';
import '../../base/group_name.dart';
import '../../base/last_input.dart';
import '../../base/option_autofill.dart';
import '../../base/press_keys.dart';
import '../../base/spoken.dart';
import '../../base/tab_steps.dart';
import '../../base/text_entry.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../icons/icons.g.dart';
import '../../l10n/direction.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import '../combobox/combobox_messages.dart';
import '../combobox/combobox_option.dart';
import '../combobox/option_search.dart';
import '../combobox/search_box.dart';
import '../combobox/search_panel.dart';
import '../form/form_controller.dart';
import 'chip_flow.dart';
import 'value_chip.dart';

/// A field that selects more than one option from many, with a search. Each selected value is a chip in the field, and the
/// list stays open after a selection.
///
/// Give [options] for a list that the app has, or [onSearch] for a list that a server has. On a phone, the search has the full
/// screen. For some options that are all in view, a list of `MonoCheckbox` is better. For one option, use a `MonoCombobox`.
///
/// ```dart
/// MonoMultiCombobox<String>(
///   label: 'Delivery regions',
///   options: const [
///     MonoComboboxOption(value: 'north', label: 'North'),
///     MonoComboboxOption(value: 'coast', label: 'Coast'),
///   ],
///   onChanged: (regions) => save(regions),
/// )
/// ```
class MonoMultiCombobox<T extends Object> extends StatefulWidget {
  /// Makes a field.
  const MonoMultiCombobox({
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
    this.initialValue = const [],
    this.onChanged,
    this.maxChips = 3,
    this.enabled = true,
    this.validator,
    this.name,
    this.form,
    this.messages = const MonoComboboxMessages(),
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
    this.onOpenChanged,
  }) : assert(maxChips > 0, 'The box shows one chip or more');

  /// The label above the field.
  final String label;

  /// The options that the app has. The values are different. With [onSearch], they give the names of the values that the app
  /// knows.
  final List<MonoComboboxOption<T>> options;

  /// The recent and the suggested options. They show in groups before the user types.
  final List<MonoComboboxGroup<T>>? suggestions;

  /// The search on a server. It starts 200 ms after the last key.
  final MonoComboboxSearch<T>? onSearch;

  /// An example of a search, for example "Search the regions". It shows while no value is selected.
  final String? placeholder;

  /// One line below the field.
  final String? help;

  /// The problem and its correction. It replaces [help].
  final String? error;

  /// The cause of the disabled state. It replaces [help].
  final String? disabledReason;

  /// The mark for a field that is not necessary.
  final bool optional;

  /// A different text of the mark.
  final String? optionalLabel;

  /// True: a screen reader tells that the field is necessary. It adds no check. Use it together with a [validator], for example
  /// `MonoValidators.notEmpty`.
  final bool isRequired;

  /// The values of the app, in the sequence of the selection. Null: the field keeps its own values. A change from values to
  /// null empties the field. A value with no option shows as its text.
  final List<T>? value;

  /// The values at the start and after a reset of the form.
  final List<T> initialValue;

  /// Called one time for each value that the user adds or removes, with all the values. The app can keep the list and change it.
  final ValueChanged<List<T>>? onChanged;

  /// The number of chips in the box. The other values show as a number, for example "+ 2 more".
  final int maxChips;

  /// False disables the field. It keeps the focus that it has.
  final bool enabled;

  /// Examines the values when the form sends its data. A text is the error.
  final String? Function(List<T> values)? validator;

  /// The name in the data of the form. The form gets the list of the values, and nothing when no value is selected.
  final String? name;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// Different texts for the list of this field, for example for a search of persons. The other texts, and the texts of the
  /// chips, come from `MonoLocalizations`. The field has no button that clears it, and the button Done closes the search of a
  /// phone, thus `clear` and `close` have no effect.
  final MonoComboboxMessages messages;

  /// The focus of the field.
  final FocusNode? focusNode;

  /// True gives the focus to the field at the start. The list stays closed.
  final bool autofocus;

  /// Called when the focus comes into the field or its search, and when it goes out of the two.
  final ValueChanged<bool>? onFocusChange;

  /// Called when the list opens and when it closes.
  ///
  /// It also tells the close when the app removes the field while the list is open, for example together with its page.
  final ValueChanged<bool>? onOpenChanged;

  @override
  State<MonoMultiCombobox<T>> createState() => _MonoMultiComboboxState<T>();
}

/// A value with a chip.
typedef _Chip<T> = ({T value, String name, Locale? locale});

/// The values. Two lists with the same values are equal, thus a new list of the app is not a change.
@immutable
class _Values<T> extends UnmodifiableListView<T> {
  _Values(Iterable<T> items) : super(List.of(items));

  @override
  bool operator ==(Object other) => other is List<T> && listEquals(other, this);

  @override
  int get hashCode => Object.hashAll(this);
}

class _MonoMultiComboboxState<T extends Object> extends State<MonoMultiCombobox<T>>
    with FieldValue<List<T>, MonoMultiCombobox<T>> {
  final MonoOverlayController _surface = MonoOverlayController();
  final OptionSearch<T> _search = OptionSearch<T>();
  final TextEditingController _text = TextEditingController();
  final GlobalKey<TextEntryState> _entry = GlobalKey<TextEntryState>();

  /// The text and the focus of the full-screen search.
  final TextEditingController _screenText = TextEditingController();
  final FocusNode _screenNode = FocusNode(debugLabel: 'full-screen search');

  /// The end of the last full-screen search.
  Future<void>? _exit;
  FocusNode? _ownNode;

  /// The focus of each chip, and of its remove button.
  final Map<T, FocusNode> _chips = {};
  final Map<T, FocusNode> _removes = {};

  /// The options that the user selected. An answer of a server is not in the options of the app. An option stays after its value
  /// goes away, because the app can keep the value or bring it back.
  final Map<T, MonoComboboxOption<T>> _picked = {};

  /// True: the text stays when the list closes.
  bool _keepsText = false;
  bool _usesScreen = false;
  bool _isHovered = false;

  /// The key that moved the focus from a chip to the text. While the user holds it, it does nothing in the text.
  LogicalKeyboardKey? _held;

  /// True only in the first build. In a wider window, for example of a foldable phone, a different part takes the focus, and
  /// the keyboard must not open by itself.
  late bool _takesFocus = widget.autofocus;

  @override
  FocusNode get fieldFocusNode => widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'multi-combobox'));

  @override
  FieldConfig<List<T>> configOf(MonoMultiCombobox<T> widget) => FieldConfig(
    source: 'multi-combobox',
    label: widget.label,
    empty: _Values(const []),
    value: widget.value == null ? null : _Values(widget.value!),
    initialValue: _Values(widget.initialValue),
    // The app can change each list that it gets.
    onChanged: (values) => widget.onChanged?.call([...values]),
    name: widget.name,
    enabled: widget.enabled,
    error: widget.error,
    validator: widget.validator == null ? null : (values) => widget.validator!([...values]),
    isUnchecked: widget.isRequired && widget.validator == null,
    form: engineOf(widget.form),
  );

  List<T> get _values => value;

  @override
  Object? get formValue => _values.isEmpty ? null : [..._values];

  TextEditingController get _query => _usesScreen ? _screenText : _text;

  /// The selected options, with the newest names that the app gives. A value with no option shows as its text.
  List<MonoComboboxOption<T>> get _selected {
    final values = _values.toSet();
    // An answer of a server goes away with the next search. The names of the selected values stay.
    for (final option in _search.answers) {
      if (values.contains(option.value)) _picked[option.value] = option;
    }
    final known = {..._picked};
    // The last name wins: the app can give a new name after the answer of the server.
    for (final options in [for (final group in widget.suggestions ?? const <Never>[]) group.options, widget.options]) {
      for (final option in options) {
        if (values.contains(option.value)) known[option.value] = option;
      }
    }
    return [for (final value in _values) known[value] ?? MonoComboboxOption(value: value, label: textOfValue(value))];
  }

  /// The names of [options]. Two options with the same label also have their path and their detail.
  List<String> _namesOf(List<MonoComboboxOption<T>> options) {
    final count = <String, int>{};
    for (final MonoComboboxOption(:label) in options) {
      count[label] = (count[label] ?? 0) + 1;
    }
    return [
      for (final MonoComboboxOption(:label, :path, :detail) in options)
        count[label] == 1 ? label : joinSpoken(context, [label, path, detail]) ?? '',
    ];
  }

  @override
  void initState() {
    super.initState();
    LastInput.instance.hold();
    _surface.addListener(_onSurface);
    WidgetsBinding.instance.addPostFrameCallback((_) => _takesFocus = false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setSource();
  }

  @override
  void didUpdateWidget(MonoMultiCombobox<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _setSource();
    if (isEnabled) return;
    if (_surface.isOpen) WidgetsBinding.instance.addPostFrameCallback((_) => _surface.close());
    // The remove buttons go away.
    if (_isInChips) fieldFocusNode.requestFocus();
  }

  @override
  void reset() {
    super.reset();
    _setText('');
  }

  @override
  void dispose() {
    LastInput.instance.release();
    _surface.dispose();
    _search.dispose();
    _text.dispose();
    endSearch(_exit, _screenText, _screenNode);
    _ownNode?.dispose();
    for (final node in _chips.values.followedBy(_removes.values)) {
      node.dispose();
    }
    super.dispose();
  }

  void _setSource() => _search.setSource(
    options: widget.options,
    suggestions: widget.suggestions,
    onSearch: widget.onSearch,
    times: context.mono.duration,
  );

  // The chips.

  bool get _isInChips => _chips.values.followedBy(_removes.values).any((node) => node.hasFocus);

  /// The values with a chip.
  List<T> get _shown => _values.take(widget.maxChips).toList();

  FocusNode _nodeOf(Map<T, FocusNode> nodes, T value) =>
      nodes[value] ??= FocusNode(debugLabel: 'multi-combobox chip $value');

  void _dropNodes() {
    for (final nodes in [_chips, _removes]) {
      nodes.removeWhere((value, node) {
        final isGone = !_values.contains(value) && !(node.context?.mounted ?? false);
        if (isGone) node.dispose();
        return isGone;
      });
    }
  }

  /// Moves the focus from the text to the last chip.
  void _toChips() {
    _keepsText = true;
    _surface.close();
    _nodeOf(_chips, _shown.last).requestFocus();
  }

  KeyEventResult _onChipKey(T value, KeyEvent event) {
    if (event is KeyUpEvent || !isEnabled) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isAltPressed || keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final shown = _shown;
    final index = shown.indexOf(value);
    void moveTo(int index) {
      final next = shown.elementAtOrNull(math.max(0, index));
      (next == null ? fieldFocusNode : _nodeOf(_chips, next)).requestFocus();
    }

    final (before, after) = _arrows;
    if (key == before) {
      moveTo(index - 1);
    } else if (key == after) {
      moveTo(index + 1);
    } else if (key == LogicalKeyboardKey.backspace || key == LogicalKeyboardKey.delete) {
      // A key that the user holds removes only one value.
      if (event is! KeyDownEvent) return KeyEventResult.handled;
      _held = key;
      final next = shown.elementAtOrNull(index + 1) ?? (index > 0 ? shown[index - 1] : null);
      (next == null ? fieldFocusNode : _nodeOf(_chips, next)).requestFocus();
      _remove(value);
    } else if (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.arrowUp) {
      _open();
    } else if (pressKeys.contains(key)) {
      _held = key;
      fieldFocusNode.requestFocus();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// The arrow key that goes to the chip before, and the one that goes to the chip after.
  (LogicalKeyboardKey, LogicalKeyboardKey) get _arrows => Directionality.of(context) == TextDirection.ltr
      ? (LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowRight)
      : (LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.arrowLeft);

  // The values.

  void _change(List<T> next, String news, MonoComboboxOption<T> option) {
    emitMoment(context, MonoMoment.select, source: 'multi-combobox');
    // A screen reader hears only the full-screen search while it is open.
    final place = _usesScreen && _surface.isOpen ? _screenNode.context : null;
    announce(place ?? context, news, part: option.label, locale: option.locale);
    change(_Values(next));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _dropNodes();
    });
  }

  void _add(MonoComboboxOption<T> option) {
    _picked[option.value] = option;
    final name = _namesOf([..._selected, option]).last;
    _change([..._values, option.value], MonoLocalizations.of(context).multiComboboxAdded(name), option);
  }

  void _remove(T value) {
    final index = _values.indexOf(value);
    if (index < 0) return;
    final options = _selected;
    final news = MonoLocalizations.of(context).multiComboboxRemoved(_namesOf(options)[index]);
    _change(
      [
        for (final other in _values)
          if (other != value) other,
      ],
      news,
      options[index],
    );
  }

  void _toggle(MonoComboboxOption<T> option) {
    if (!isEnabled || !option.enabled || !_surface.isOpen) return;
    _values.contains(option.value) ? _remove(option.value) : _add(option);
    // The next key replaces the text.
    final query = _query;
    query.selection = TextSelection(baseOffset: 0, extentOffset: query.text.length);
  }

  void _onRemovePressed(T value) {
    if (!isEnabled) return;
    fieldFocusNode.requestFocus();
    _remove(value);
  }

  // The text.

  void _setText(String text) {
    for (final controller in [_text, _screenText]) {
      if (controller.text == text) continue;
      controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
    if (_surface.isOpen) _search.type(text);
  }

  void _onText(String text) {
    if (!isEnabled) return;
    _surface.isOpen ? _search.type(text) : _open();
  }

  // The list.

  void _open([String? start]) {
    if (!isEnabled) return;
    fieldFocusNode.requestFocus();
    if (start != null) _setText(start);
    _surface.open();
  }

  void _onSurface() {
    if (_surface.isOpen) {
      _usesScreen = MonoWindow.of(context).opensSheets;
      final query = _query.text;
      final needsActive = LastInput.isKey || MediaQuery.accessibleNavigationOf(context);
      _search.open(query: query, firstIsActive: needsActive);
      _keepsText = false;
    } else {
      _search.close();
      if (!_keepsText) _setText('');
      _keepsText = false;
    }
    setState(() {});
  }

  void _onFocus(bool focused) {
    if (!focused && !_usesScreen) {
      // The focus system calls its listeners now, and a close changes a focus node.
      scheduleMicrotask(() {
        if (!mounted) return;
        _surface.close();
        _setText('');
      });
    }
    widget.onFocusChange?.call(focused);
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
    if (active != null && !_search.isStale) _toggle(active);
  }

  /// Tab closes the open list, and the focus goes to the next control.
  bool _onStep({required bool isForward, required bool Function() goOn}) {
    if (!_surface.isOpen || !fieldFocusNode.hasPrimaryFocus) return goOn();
    leaveByTab(_surface, fieldFocusNode, forward: isForward);
    return true;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !isEnabled) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (event is KeyRepeatEvent && key == _held) return KeyEventResult.handled;
    _held = null;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isAltPressed) return KeyEventResult.ignored;
    // When the list is closed, only Enter sends the form.
    final isEnter = key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter;
    if (isEnter || _surface.isOpen && pressKeysInText.contains(key)) {
      if (event is KeyDownEvent) _enter();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) return _escape(event);
    if (keyboard.isShiftPressed) return KeyEventResult.ignored;
    final query = _query;
    if (key == LogicalKeyboardKey.backspace) {
      if (query.text.isNotEmpty || _values.isEmpty) return KeyEventResult.ignored;
      // A key that the user holds removes only text.
      if (event is KeyDownEvent && !_hasScreenKeyboard) _remove(_values.last);
      return KeyEventResult.handled;
    }
    if (key == _arrows.$1 && !_usesScreen && _values.isNotEmpty) {
      // The chips are at the start side of the text. In a right-to-left layout, this is the end of a text such as "coast".
      final isTurned = Directionality.of(context) == TextDirection.rtl && directionOf(query.text) == TextDirection.ltr;
      final edge = isTurned ? query.text.length : 0;
      final TextSelection(:isCollapsed, :extentOffset) = query.selection;
      if (!isCollapsed || (extentOffset != edge && query.text.isNotEmpty)) return KeyEventResult.ignored;
      _toChips();
      return KeyEventResult.handled;
    }
    final isArrow = key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.arrowUp;
    if (!_surface.isOpen) {
      if (isArrow) _open();
      return isArrow ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    final result = _search.onKey(event);
    // The arrow keys never move the caret.
    return isArrow ? KeyEventResult.handled : result;
  }

  /// True while the keyboard is on the screen of an Android device. It does not tell that the user holds a key: it presses the
  /// key again and again, also when the text is empty. Thus it removes only text, and the chips have their buttons. The bar
  /// of tools for a hardware keyboard is lower.
  bool get _hasScreenKeyboard {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    final view = View.of(context);
    return view.viewInsets.bottom / view.devicePixelRatio > 120;
  }

  /// The first Escape closes the list, and the text stays. The second one removes the text, and the values stay.
  KeyEventResult _escape(KeyEvent event) {
    if (_surface.isOpen) {
      _keepsText = true;
      _surface.close();
    } else if (_text.text.isEmpty) {
      return KeyEventResult.ignored;
    } else if (event is KeyDownEvent) {
      _setText('');
    }
    return KeyEventResult.handled;
  }

  /// The keys of the field on a phone. A key that types opens the search with its character.
  KeyEventResult _onButtonKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !isEnabled) return KeyEventResult.ignored;
    final key = event.logicalKey;
    // The key closed the search or removed a value, and the user holds it. It does not open the search.
    if (event is KeyRepeatEvent && pressKeys.contains(key)) return KeyEventResult.handled;
    if (!_surface.isOpen && (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.arrowUp)) {
      _open('');
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.backspace && _values.isNotEmpty && !_surface.isOpen) {
      if (event is KeyDownEvent) _remove(_values.last);
      return KeyEventResult.handled;
    }
    final character = typedCharacter(event);
    if (character == null) return KeyEventResult.ignored;
    // The next key can come before the search has the focus.
    _surface.isOpen ? _setText(_screenText.text + character) : _open(character);
    return KeyEventResult.handled;
  }

  // The look.

  Widget _panel(BuildContext context, {bool fills = false}) {
    final formats = MonoFormats.of(context);
    final words = MonoLocalizations.of(context);
    final values = _values.toSet();
    final count = formats.number(values.length);
    // A server does not tell how many options it has. A value that is not in the options has no part in their number.
    final hasTotal =
        widget.onSearch == null &&
        widget.options.where((option) => values.contains(option.value)).length == values.length;
    return SearchPanel<T>(
      search: _search,
      source: 'multi-combobox',
      // The field above the list has the same name.
      label: shownBefore(widget.label),
      isSelected: values.contains,
      onChosen: _toggle,
      markOf: (option) => CheckMark(value: values.contains(option.value), enabled: option.enabled),
      heading: hasTotal
          ? words.multiComboboxSelectedOf(count, formats.number(widget.options.length))
          : words.multiComboboxSelected(count, values.length),
      messages: widget.messages,
      fills: fills,
    );
  }

  bool _hasDifferentValues() {
    final options = {for (final option in widget.options) option.value};
    return options.length == widget.options.length && _values.toSet().length == _values.length;
  }

  @override
  Widget build(BuildContext context) {
    assert(_hasDifferentValues(), 'The multi-combobox "${widget.label}" has two equal options or two equal values.');
    final geometry = ComboboxGeometry(context.mono);
    if (!_surface.isOpen) _usesScreen = MonoWindow.of(context).opensSheets;
    return FieldFrame(
      label: widget.label,
      optional: widget.optional,
      optionalLabel: widget.optionalLabel,
      help: widget.help,
      error: shownError,
      disabledReason: widget.disabledReason,
      enabled: isEnabled,
      onLabelPressed: () => _usesScreen ? fieldFocusNode.requestFocus() : _entry.currentState?.requestKeyboard(),
      child: FieldSurface(
        field: this,
        controller: _surface,
        source: 'multi-combobox',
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
        surface: (context) => ConstrainedBox(constraints: const BoxConstraints(maxWidth: 0), child: _panel(context)),
        screen: _screen,
        builder: (context, focused) {
          final words = MonoLocalizations.of(context);
          final selected = _selected;
          final names = _namesOf(selected);
          final chips = [
            for (final (index, option) in selected.take(widget.maxChips).indexed)
              (value: option.value, name: names[index], locale: option.locale),
          ];
          final summary = names.isEmpty
              ? words.multiComboboxNone
              : words.multiComboboxSummary(
                  MonoFormats.of(context).number(names.length),
                  names.length,
                  // A name of a different direction does not change the sequence of the others.
                  names.join(', '),
                );
          final spoken = spokenField(
            context,
            label: widget.label,
            optional: widget.optional,
            optionalLabel: widget.optionalLabel,
            isRequired: widget.isRequired,
            enabled: isEnabled,
            error: shownError,
            help: widget.help,
            disabledReason: widget.disabledReason,
          );
          return MouseRegion(
            onEnter: (_) => setState(() => _isHovered = true),
            onExit: (_) => setState(() => _isHovered = false),
            child: _usesScreen
                ? _button(context, spoken, summary, chips, focused: focused)
                : _input(context, spoken, summary, chips, focused: focused),
          );
        },
      ),
    );
  }

  Widget _screen(BuildContext context) {
    _exit = ModalRoute.of(context)?.completed;
    final done = MonoLocalizations.of(context).multiComboboxDone;
    return SearchScreen(
      bar: SearchBar(
        label: widget.label,
        placeholder: widget.placeholder,
        controller: _screenText,
        focusNode: _screenNode,
        onChanged: _search.type,
        onKeyEvent: _onKey,
        onAction: _enter,
        closeLabel: done,
        end: MonoButton(variant: MonoButtonVariant.ghost, onPressed: _surface.close, child: Text(done)),
      ),
      panel: _panel(context, fills: true),
    );
  }

  /// The box: the chips, then [entry], and [end] on the first line.
  Widget _box(
    BuildContext context,
    List<_Chip<T>> chips, {
    required bool focused,
    required Widget entry,
    required Widget end,
  }) {
    final mono = context.mono;
    final geometry = MultiComboboxGeometry(mono);
    final scaler = MediaQuery.textScalerOf(context);
    double lineOf(MonoTextSize size) {
      final style = textStyleOf(context, size);
      return scaler.scale(style.fontSize!) * (style.height ?? 1);
    }

    final line = math.max(mono.size.controlMd - 2 * geometry.fieldBorder, lineOf(MonoTextSize.body));
    final space = geometry.fieldBorder + (line - math.max(geometry.chipHeight, lineOf(MonoTextSize.small))) / 2;
    final rest = _values.length - widget.maxChips;
    return FieldBox(
      focused: focused,
      hovered: _isHovered,
      invalid: shownError != null,
      enabled: isEnabled,
      alignment: CrossAxisAlignment.start,
      padding: EdgeInsetsDirectional.only(start: geometry.fieldBorder, end: geometry.fieldBorder + geometry.fieldEnd),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ChipFlow(
              gap: geometry.chipGap,
              // On a phone, the box has no input. Then only the chips make a new line.
              minWidth: _usesScreen && _values.isNotEmpty ? 0 : geometry.inputMinWidth,
              lineHeight: line,
              edge: geometry.fieldBorder,
              chips: [
                for (final chip in chips) _chip(chip, space),
                if (rest > 0)
                  // A screen reader gets the names of all the values with the field.
                  ExcludeSemantics(
                    child: ValueChip(
                      space: space,
                      label: MonoLocalizations.of(context)
                          .multiComboboxMore(MonoFormats.of(context).number(rest), rest),
                    ),
                  ),
              ],
              entry: Padding(
                padding: EdgeInsets.symmetric(horizontal: geometry.fieldPadding),
                child: entry,
              ),
            ),
          ),
          SizedBox(
            height: line + 2 * geometry.fieldBorder,
            child: Center(widthFactor: 1, child: end),
          ),
        ],
      ),
    );
  }

  Widget _chip(_Chip<T> chip, double space) {
    final (:value, :name, :locale) = chip;
    return ValueChip(
      key: ValueKey(value),
      label: name,
      space: space,
      locale: locale,
      focusNode: isEnabled && !_usesScreen ? _nodeOf(_chips, value) : null,
      removeNode: isEnabled && _usesScreen ? _nodeOf(_removes, value) : null,
      onKeyEvent: (_, event) => _onChipKey(value, event),
      onRemove: isEnabled ? () => _onRemovePressed(value) : null,
    );
  }

  Widget _input(
    BuildContext context,
    ({String label, String? hint}) spoken,
    String summary,
    List<_Chip<T>> chips, {
    required bool focused,
  }) {
    void press() {
      if (!_surface.isOpen) _open();
    }

    return SpokenEntry(
      label: spoken.label,
      hint: joinSpoken(context, [summary, spoken.hint]),
      enabled: isEnabled,
      isRequired: widget.isRequired,
      isInvalid: shownError != null,
      expanded: _surface.isOpen,
      onTap: () {
        _entry.currentState?.requestKeyboard();
        press();
      },
      onFocus: fieldFocusNode.requestFocus,
      child: TabSteps(
        onStep: _onStep,
        child: SearchEntry(
          entryKey: _entry,
          controller: _text,
          focusNode: fieldFocusNode,
          autofocus: _takesFocus,
          placeholder: _values.isEmpty ? widget.placeholder : null,
          enabled: isEnabled,
          onChanged: _onText,
          onKeyEvent: _onKey,
          onAction: _enter,
          onTap: press,
          frame: (context, entry) => _box(
            context,
            chips,
            focused: focused,
            entry: entry,
            end: SearchBoxButton(
              icon: MonoIcons.chevron,
              name: widget.messages.open ?? MonoLocalizations.of(context).comboboxOpen,
              expanded: _surface.isOpen,
              onPressed: isEnabled
                  ? () {
                      fieldFocusNode.requestFocus();
                      _surface.isOpen ? _surface.close() : _open();
                    }
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  /// The field on a phone. A press opens the search.
  Widget _button(
    BuildContext context,
    ({String label, String? hint}) spoken,
    String summary,
    List<_Chip<T>> chips, {
    required bool focused,
  }) {
    final example = _values.isEmpty ? widget.placeholder ?? '' : '';
    return SearchFieldButton(
      label: spoken.label,
      value: joinSpoken(context, [example, summary])!,
      hint: spoken.hint,
      isOpen: _surface.isOpen,
      focused: focused,
      focusNode: fieldFocusNode,
      autofocus: _takesFocus,
      onKeyEvent: _onButtonKey,
      onPressed: isEnabled ? () => _open('') : null,
      text: example,
      textColor: context.mono.color.fgMuted,
      frame: (context, text, {required focused}) =>
          _box(context, chips, focused: focused, entry: text, end: const SearchFieldChevron()),
    );
  }
}

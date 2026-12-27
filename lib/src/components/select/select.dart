import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/anchored_surface.dart';
import '../../base/directed_text.dart';
import '../../base/field_frame.dart';
import '../../base/field_surface.dart';
import '../../base/field_value.dart';
import '../../base/last_input.dart';
import '../../base/list_navigator.dart';
import '../../base/option_autofill.dart';
import '../../base/pressable.dart';
import '../../base/spoken.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../bottom_sheet/sheet_header.dart';
import '../bottom_sheet/sheet_route.dart';
import '../form/form_controller.dart';
import 'select_list.dart';

/// The height of a [MonoSelect].
enum MonoSelectSize {
  /// 28 px for pointer, 36 px for touch.
  sm,

  /// 32 px for pointer, 44 px for touch.
  md,

  /// 40 px for pointer, 52 px for touch.
  lg,
}

/// One option of a [MonoSelect].
@immutable
final class MonoSelectOption<T extends Object> {
  /// Makes an option.
  const MonoSelectOption({
    required this.value,
    required this.label,
    this.locale,
    this.description,
    this.enabled = true,
    this.disabledReason,
  });

  /// The value of the field when the user selects the option.
  final T value;

  /// The name.
  final String label;

  /// The language of [label], if it is not the language of the app. The name then has the voice, the font, and the direction
  /// of its language.
  final Locale? locale;

  /// One line below the name.
  final String? description;

  /// False: the user cannot select the option. Give the cause in [disabledReason].
  final bool enabled;

  /// The cause of the disabled state. It replaces [description].
  final String? disabledReason;
}

/// A field for one option from a short list. For a list of more than approximately 100 options, use a `MonoCombobox`: it has a
/// search, and it builds only the rows on the screen.
///
/// - The list opens next to the field. On a phone, it is a bottom sheet, or the picker of [systemPicker].
/// - The value comes from [value] and [onChanged], or the field keeps it from [initialValue] on.
/// - In a form, [name] is the key of the value, and [validator] examines it.
class MonoSelect<T extends Object> extends StatefulWidget {
  /// Makes a select.
  const MonoSelect({
    super.key,
    required this.label,
    required this.options,
    this.placeholder,
    this.size = MonoSelectSize.md,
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
    this.systemPicker,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
    this.onOpenChanged,
  });

  /// The label above the field.
  final String label;

  /// The options, in the sequence of the list. The values are different. The select builds a row for each option at the
  /// open, thus give approximately 100 options or less.
  final List<MonoSelectOption<T>> options;

  /// The text while no option is selected, for example "Select a category".
  final String? placeholder;

  /// The height of the field.
  final MonoSelectSize size;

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

  /// The value of the app. Null: the field keeps its own value. A change from a value to null empties the field.
  ///
  /// The first value must be in [options], if there are options. Later, the options can change: the field shows the
  /// [placeholder] for a value with no option, and the form sends no value for it.
  final T? value;

  /// The value at the start and after a reset of the form.
  final T? initialValue;

  /// Called one time for each change.
  final ValueChanged<T?>? onChanged;

  /// False disables the field. It stays in the focus order.
  final bool enabled;

  /// Examines the value when the form sends its data. A text is the error.
  final String? Function(T? value)? validator;

  /// The name in the data of the form.
  final String? name;

  /// The form of a select that is not below its form.
  final MonoFormController? form;

  /// The data of the field for the autofill of the system, for example `AutofillHints.countryName`. The autofill selects the
  /// option with the same value or the same name. The field and a text field must be in the same `AutofillGroup`.
  final Iterable<String> autofillHints;

  /// Opens the picker of the system on a phone, for example with a plugin of the app. It gets the value of now, and it gives
  /// the new value, or null for no change. Null: a bottom sheet opens.
  final Future<T?> Function(BuildContext context, T? value)? systemPicker;

  /// The focus of the field.
  final FocusNode? focusNode;

  /// True gives the focus to the field at the start. The list stays closed.
  final bool autofocus;

  /// Called when the focus comes into the field or its list, and when it goes out of the two.
  final ValueChanged<bool>? onFocusChange;

  /// Called when the list opens and when it closes.
  ///
  /// It also tells the close when the app removes the field while the list is open, for example together with its page.
  final ValueChanged<bool>? onOpenChanged;

  @override
  State<MonoSelect<T>> createState() => _MonoSelectState<T>();
}

class _MonoSelectState<T extends Object> extends State<MonoSelect<T>> with FieldValue<T?, MonoSelect<T>> {
  final MonoOverlayController _surface = MonoOverlayController();
  final ListNavigator _list = ListNavigator();
  final FocusNode _listNode = FocusNode(debugLabel: 'select list');
  FocusNode? _ownNode;
  bool _isPicking = false;

  @override
  FocusNode get fieldFocusNode => widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'select'));

  @override
  FieldConfig<T?> configOf(MonoSelect<T> widget) => FieldConfig(
    source: 'select',
    label: widget.label,
    empty: null,
    value: widget.value,
    initialValue: widget.initialValue,
    onChanged: widget.onChanged,
    name: widget.name,
    enabled: widget.enabled,
    error: widget.error,
    validator: widget.validator,
    isUnchecked: widget.isRequired && widget.validator == null,
    form: engineOf(widget.form),
  );

  MonoSelectOption<T>? get _selected => widget.options.where((option) => option.value == value).firstOrNull;

  // An option that went away or that is not available gives no value. The form and the validator get the same one.
  @override
  T? get formValue => (_selected?.enabled ?? false) ? value : null;

  @override
  String? errorOf(T? value) => super.errorOf(formValue);

  @override
  void initState() {
    super.initState();
    assert(_isCorrect(widget.value ?? widget.initialValue), 'The check tells the cause.');
    assert(_tellsLength(), 'It is always true.');
    LastInput.instance.hold();
    _surface.addListener(_onSurface);
  }

  @override
  void didUpdateWidget(MonoSelect<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!isEnabled && _surface.isOpen) WidgetsBinding.instance.addPostFrameCallback((_) => _surface.close());
  }

  @override
  void dispose() {
    LastInput.instance.release();
    _surface.dispose();
    _list.dispose();
    _listNode.dispose();
    _ownNode?.dispose();
    super.dispose();
  }

  // The list.

  bool _isCorrect(T? given) {
    // The options can come later than the value.
    assert(
      widget.options.isEmpty || given == null || widget.options.any((option) => option.value == given),
      'The select "${widget.label}" has no option with the value $given.',
    );
    return true;
  }

  bool _hasDifferentValues() {
    final values = {for (final option in widget.options) option.value};
    return values.length == widget.options.length;
  }

  static bool _didTellLength = false;

  bool _tellsLength() {
    if (_didTellLength || widget.options.length <= 200) return true;
    _didTellLength = true;
    debugPrint(
      'The select "${widget.label}" has ${widget.options.length} options, and it builds a row for each one. '
      'Use a MonoCombobox for more than approximately 100 options.',
    );
    return true;
  }

  void _setItems() => _list.setItems(
    widget.options.length,
    labelOf: (index) => widget.options[index].label,
    idOf: (index) => widget.options[index].value,
  );

  void _toggle() {
    if (_surface.isOpen) return _surface.close();
    // A finger does not move the focus. The list gives it back to the control that had it.
    fieldFocusNode.requestFocus();
    _open();
  }

  void _open() {
    final pick = widget.systemPicker;
    pick != null && MonoWindow.of(context).isPhone ? unawaited(_pick(pick)) : _surface.open();
  }

  Future<void> _pick(Future<T?> Function(BuildContext context, T? value) pick) async {
    if (_isPicking) return;
    _isPicking = true;
    await showSystemPicker(
      this,
      source: 'select',
      onOpenChanged: () => widget.onOpenChanged,
      pick: () async {
        final next = await pick(context, value);
        final index = next == null ? -1 : widget.options.indexWhere((option) => option.value == next);
        if (mounted && index >= 0) _choose(index, inSheet: false);
      },
    ).whenComplete(() => _isPicking = false);
  }

  void _onSurface() {
    if (!_surface.isOpen) return setState(() {});
    _setItems();
    final selected = widget.options.indexWhere((option) => option.value == value);
    // After a press, an option with the selected fill looks like the value. Thus the first option is active only for a key
    // and for a screen reader.
    final needsActive = LastInput.isKey || MediaQuery.accessibleNavigationOf(context);
    _list.active = selected >= 0 ? selected : (needsActive ? 0 : null);
    setState(() {});
  }

  KeyEventResult _onTriggerKey(FocusNode node, KeyEvent event) {
    if (!isEnabled || _surface.isOpen || event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final keyboard = HardwareKeyboard.instance;
    final opens = key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.arrowUp;
    if (opens && !keyboard.isControlPressed && !keyboard.isMetaPressed && !keyboard.isShiftPressed) {
      _open();
      return KeyEventResult.handled;
    }
    // The keys that move in a list do not type. They have no text.
    if (event.character == null || event is! KeyDownEvent) return KeyEventResult.ignored;
    _setItems();
    _list.active = widget.options.indexWhere((option) => option.value == value);
    if (_list.onKey(event, typeahead: true) == KeyEventResult.ignored) return KeyEventResult.ignored;
    final found = _list.active;
    _open();
    _list.active = found ?? _list.active;
    return KeyEventResult.handled;
  }

  void _choose(int index, {required bool inSheet}) {
    final MonoSelectOption(value: next, :enabled) = widget.options[index];
    if (!isEnabled || !enabled) return;
    final isNew = next != value;
    if (isNew) emitMoment(context, MonoMoment.select, source: 'select');
    if (isNew && !inSheet) change(next);
    _surface.close();
    // The app can open a dialog for the new value. The field must have the focus before that, thus it gets it back at the end.
    if (isNew && inSheet) {
      afterFocusMoves(() {
        if (mounted) change(next);
      });
    }
  }

  void _onAutofill(String text) {
    if (!isEnabled) return;
    final option = optionForAutofill(
      widget.options.where((option) => option.enabled),
      text,
      valueOf: (option) => option.value,
      namesOf: (option) => [option.label],
    );
    if (option == null || option.value == value) return;
    emitMoment(context, MonoMoment.select, source: 'select');
    change(option.value);
  }

  // The look.

  Widget _options(BuildContext context, {bool inSheet = false}) => SelectList(
    label: widget.label,
    options: [
      for (final MonoSelectOption(:value, :label, :locale, :description, :enabled, :disabledReason) in widget.options)
        SelectItem(
          id: value,
          name: label,
          locale: locale,
          detail: enabled ? description : disabledReason ?? description,
          enabled: enabled,
          isSelected: value == this.value,
        ),
    ],
    list: _list,
    focusNode: _listNode,
    onChosen: (index) => _choose(index, inSheet: inSheet),
    // In a sheet, Tab goes to the close button.
    onTab: inSheet ? null : ({required forward}) => leaveByTab(_surface, fieldFocusNode, forward: forward),
  );

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = SelectGeometry(mono);
    final side = mono.space.x4 - geometry.optionPadding;
    assert(_hasDifferentValues(), 'Two options of the select "${widget.label}" have equal values.');
    _setItems();
    return FieldFrame(
      label: widget.label,
      optional: widget.optional,
      optionalLabel: widget.optionalLabel,
      help: widget.help,
      error: shownError,
      disabledReason: widget.disabledReason,
      enabled: isEnabled,
      onLabelPressed: fieldFocusNode.requestFocus,
      controlHeight: _lookOf(context).height,
      child: FieldSurface(
        field: this,
        controller: _surface,
        source: 'select',
        label: widget.label,
        fieldNode: fieldFocusNode,
        initialFocusNode: _listNode,
        matchesWidth: true,
        gap: geometry.listGap,
        onOpenChanged: widget.onOpenChanged,
        onFocusChange: widget.onFocusChange,
        surface: (context) => ConstrainedBox(
          constraints: BoxConstraints(maxHeight: geometry.listMaxHeight + 2 * geometry.listPadding),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(geometry.listPadding),
            child: IntrinsicWidth(child: _options(context)),
          ),
        ),
        sheet: (context) => SheetParts(
          header: SheetHeader(
            title: widget.label,
            closeLabel: MonoLocalizations.of(context).selectClose,
            onClose: _surface.close,
          ),
          // The names are at the same edge as the title.
          padding: EdgeInsets.fromLTRB(side, 0, side, mono.space.x2),
          content: _options(context, inSheet: true),
        ),
        builder: (context, focused) => OptionAutofill(
          hints: widget.autofillHints,
          text: _selected?.label ?? '',
          enabled: isEnabled,
          onAutofill: _onAutofill,
          child: _trigger(context, focused),
        ),
      ),
    );
  }

  /// The minimum height of the trigger, the space above and below its text, and its height with one line.
  ({double minHeight, double inset, double height}) _lookOf(BuildContext context) {
    final mono = context.mono;
    final border = SelectGeometry(mono).triggerBorder;
    final style = textStyleOf(context, MonoTextSize.body, locale: _selected?.locale);
    final minHeight = switch (widget.size) {
      MonoSelectSize.sm => mono.size.controlSm,
      MonoSelectSize.md => mono.size.controlMd,
      MonoSelectSize.lg => mono.size.controlLg,
    };
    // A long name goes to a second line, and it keeps its distance to the border. A larger text also keeps it, thus
    // this line has the usual text size.
    final line = lineHeightOf(context, style, textScaler: TextScaler.noScaling);
    final inset = math.max(border, (minHeight - line) / 2 - border);
    return (minHeight: minHeight, inset: inset, height: math.max(minHeight, lineHeightOf(context, style) + 2 * inset));
  }

  Widget _trigger(BuildContext context, bool focused) {
    final mono = context.mono;
    final selected = _selected;
    final text = selected?.label ?? widget.placeholder ?? '';
    final locale = selected?.locale;
    final (:label, :hint) = spokenField(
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
    final style = textStyleOf(
      context,
      MonoTextSize.body,
      color: selected == null ? mono.color.fgMuted : null,
      locale: locale,
    );
    final (:minHeight, :inset, height: _) = _lookOf(context);
    return ListenableBuilder(
      listenable: fieldFocusNode,
      builder: (context, child) => SpokenButton(
        label: voiced(label),
        value: voiced(
          joinSpoken(context, [text, spokenOpen(context, open: _surface.isOpen)])!,
          part: selected?.label,
          locale: locale,
        ),
        hint: hint,
        expanded: _surface.isOpen,
        focused: fieldFocusNode.hasPrimaryFocus,
        onPressed: isEnabled ? _toggle : null,
        onFocus: fieldFocusNode.requestFocus,
        child: child!,
      ),
      child: Pressable(
        source: 'select',
        focusNode: fieldFocusNode,
        autofocus: widget.autofocus,
        enabled: isEnabled,
        moment: null,
        onPressed: _toggle,
        onKeyEvent: _onTriggerKey,
        builder: (context, state) => FieldBox(
          focused: focused || state.focused,
          hovered: state.hovered,
          invalid: shownError != null,
          enabled: isEnabled,
          minHeight: minHeight,
          end: MonoIcon(MonoIcons.chevron, color: mono.color.fgMuted),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: inset),
            child: DirectedText(text, style: style, locale: locale),
          ),
        ),
      ),
    );
  }
}

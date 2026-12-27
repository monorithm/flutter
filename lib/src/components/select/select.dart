import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/anchored_surface.dart';
import '../../base/directed_text.dart';
import '../../base/field_frame.dart';
import '../../base/field_surface.dart';
import '../../base/field_value.dart';
import '../../base/last_input.dart';
import '../../base/list_navigator.dart';
import '../../base/pressable.dart';
import '../../base/spoken.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/localizations.dart';
import '../../l10n/text_match.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../bottom_sheet/sheet_header.dart';
import '../bottom_sheet/sheet_route.dart';
import 'select_list.dart';

/// The height of a [MonoSelect].
enum MonoSelectSize {
  /// 28 px for pointer, 36 px for touch.
  small,

  /// 32 px for pointer, 44 px for touch.
  medium,

  /// 40 px for pointer, 52 px for touch.
  large,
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

/// A field for one option from a short list. For a long list, use a combobox.
///
/// - The list opens next to the field. On a phone, it is a bottom sheet.
/// - The value comes from [value] and [onChanged], or the field keeps it from [initialValue] on.
/// - In a form, [name] is the key of the value, and [validator] examines it.
class MonoSelect<T extends Object> extends StatefulWidget {
  /// Makes a select.
  const MonoSelect({
    super.key,
    required this.label,
    required this.options,
    this.placeholder,
    this.size = MonoSelectSize.medium,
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
    this.autofillHints = const [],
    this.focusNode,
    this.onFocusChange,
    this.onOpenChanged,
  });

  /// The label above the field.
  final String label;

  /// The options, in the sequence of the list. The values are different.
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

  /// True tells a screen reader that the field is necessary. The form does not examine it: use [validator].
  final bool isRequired;

  /// The value of the app. Null: the field keeps its own value.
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

  /// The data of the field for the autofill of the system, for example `AutofillHints.countryName`. The autofill selects the
  /// option with the same value or the same name. The field and a text field must be in the same `AutofillGroup`.
  final Iterable<String> autofillHints;

  /// The focus of the field.
  final FocusNode? focusNode;

  /// Called when the focus comes into the field or its list, and when it goes out of the two.
  final ValueChanged<bool>? onFocusChange;

  /// Called when the list opens and when it closes.
  final ValueChanged<bool>? onOpenChanged;

  @override
  State<MonoSelect<T>> createState() => _MonoSelectState<T>();
}

class _MonoSelectState<T extends Object> extends State<MonoSelect<T>>
    with FieldValue<T?, MonoSelect<T>>
    implements AutofillClient {
  final MonoOverlayController _surface = MonoOverlayController();
  final ListNavigator _list = ListNavigator();
  final FocusNode _listNode = FocusNode(debugLabel: 'select list');
  FocusNode? _ownNode;
  AutofillGroupState? _group;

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
  );

  MonoSelectOption<T>? get _selected => widget.options.where((option) => option.value == value).firstOrNull;

  // An option that is not available sends no value.
  @override
  Object? get formValue => (_selected?.enabled ?? false) ? value : null;

  @override
  void initState() {
    super.initState();
    LastInput.instance.hold();
    _surface.addListener(_onSurface);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _joinAutofill();
  }

  @override
  void didUpdateWidget(MonoSelect<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.autofillHints.isEmpty != widget.autofillHints.isEmpty) _joinAutofill();
    if (!isEnabled && _surface.isOpen) WidgetsBinding.instance.addPostFrameCallback((_) => _surface.close());
  }

  @override
  void dispose() {
    _group?.unregister(autofillId);
    LastInput.instance.release();
    _surface.dispose();
    _list.dispose();
    _listNode.dispose();
    _ownNode?.dispose();
    super.dispose();
  }

  // The list.

  void _setItems() => _list.setItems(
    widget.options.length,
    labelOf: (index) => widget.options[index].label,
    idOf: (index) => widget.options[index].value,
  );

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
      _surface.open();
      return KeyEventResult.handled;
    }
    // The keys that move in a list do not type. They have no text.
    if (event.character == null || event is! KeyDownEvent) return KeyEventResult.ignored;
    _setItems();
    _list.active = widget.options.indexWhere((option) => option.value == value);
    if (_list.onKey(event, typeahead: true) == KeyEventResult.ignored) return KeyEventResult.ignored;
    final found = _list.active;
    _surface.open();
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

  void _leaveByTab({required bool forward}) {
    _surface.close();
    fieldFocusNode.requestFocus();
    // The list is in the focus order until the next build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !fieldFocusNode.hasPrimaryFocus) return;
      forward ? fieldFocusNode.nextFocus() : fieldFocusNode.previousFocus();
    });
  }

  // The autofill of the system.

  void _joinAutofill() {
    final group = widget.autofillHints.isEmpty ? null : AutofillGroup.maybeOf(context);
    if (group == _group) return;
    _group?.unregister(autofillId);
    _group = group?..register(this);
  }

  @override
  String get autofillId => 'MonoSelect-$hashCode';

  @override
  TextInputConfiguration get textInputConfiguration => TextInputConfiguration(
    autofillConfiguration: isEnabled
        ? AutofillConfiguration(
            uniqueIdentifier: autofillId,
            autofillHints: widget.autofillHints.toList(),
            currentEditingValue: TextEditingValue(text: _selected?.label ?? ''),
          )
        : AutofillConfiguration.disabled,
  );

  @override
  void autofill(TextEditingValue newEditingValue) {
    final text = foldText(newEditingValue.text.trim());
    if (text.isEmpty) return;
    bool fits(MonoSelectOption<T> option) => switch (option.value) {
      final Enum value => foldText(value.name) == text,
      final value => foldText('$value') == text,
    };
    final able = widget.options.where((option) => option.enabled);
    final option = able.where(fits).firstOrNull ?? able.where((option) => foldText(option.label) == text).firstOrNull;
    if (option == null || option.value == value || !isEnabled) return;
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
    onTab: inSheet ? null : _leaveByTab,
  );

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = SelectGeometry(mono);
    final side = mono.space.x4 - geometry.optionPadding;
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
      child: FieldSurface(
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
        builder: _trigger,
      ),
    );
  }

  Widget _trigger(BuildContext context, bool focused) {
    final mono = context.mono;
    final geometry = SelectGeometry(mono);
    final selected = _selected;
    final text = selected?.label ?? widget.placeholder ?? '';
    final locale = selected?.locale;
    final (:label, :hint) = spokenField(
      context,
      label: widget.label,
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
    final height = switch (widget.size) {
      MonoSelectSize.small => mono.size.controlSm,
      MonoSelectSize.medium => mono.size.controlMd,
      MonoSelectSize.large => mono.size.controlLg,
    };
    // A long name goes to a second line, and it keeps its distance to the border.
    final line = style.fontSize! * style.height!;
    final inset = math.max(geometry.triggerBorder, (height - line) / 2 - geometry.triggerBorder);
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
        onPressed: isEnabled ? _surface.toggle : null,
        onFocus: fieldFocusNode.requestFocus,
        child: child!,
      ),
      child: Pressable(
        source: 'select',
        focusNode: fieldFocusNode,
        enabled: isEnabled,
        moment: null,
        onPressed: _surface.toggle,
        onKeyEvent: _onTriggerKey,
        builder: (context, state) => FieldBox(
          focused: focused || state.focused,
          hovered: state.hovered,
          invalid: shownError != null,
          enabled: isEnabled,
          minHeight: height,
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

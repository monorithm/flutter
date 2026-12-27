import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/field_group.dart';
import '../../base/focus_ring.dart';
import '../../base/in_view.dart';
import '../../base/pressable.dart';
import '../../base/text_style.dart';
import '../../l10n/text_script.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../combobox/combobox.dart';
import '../phone_field/phone_field.dart';
import '../select/select.dart';
import '../text_field/text_field.dart';
import 'address_format.dart';
import 'address_state.dart';

/// A longer list is a combobox with a search. A shorter list is a select.
const int _shortList = 12;

/// A list of the address: the countries, or for example the regions of a country.
class AddressChoice extends StatefulWidget {
  /// Shows [options]. An empty [value] is no selection.
  const AddressChoice({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    required this.onFocusChange,
    this.locale,
    this.placeholder,
    this.help,
    this.error,
    this.optional = false,
    this.isRequired = false,
    this.autofillHints = const [],
    this.enabled = true,
    this.disabledReason,
    required this.name,
    this.autofocus = false,
  });

  /// The label.
  final String label;

  /// The options.
  final List<MonoComboboxOption<String>> options;

  /// The value.
  final String value;

  /// Called with the new value.
  final ValueChanged<String> onChanged;

  /// Called when the focus comes into the field or its list, and when it goes out of the two.
  final ValueChanged<bool> onFocusChange;

  /// The language of the format, for the names of the options.
  final Locale? locale;

  /// The text of the empty field.
  final String? placeholder;

  /// The help text.
  final String? help;

  /// The error.
  final String? error;

  /// True shows the mark of a field that is not necessary.
  final bool optional;

  /// True tells a screen reader that the field is necessary.
  final bool isRequired;

  /// The data for the autofill of the system.
  final Iterable<String> autofillHints;

  /// False disables the field.
  final bool enabled;

  /// The cause of the disabled state.
  final String? disabledReason;

  /// The key of the part.
  final String name;

  /// True gives the focus to the field at the start.
  final bool autofocus;

  @override
  State<AddressChoice> createState() => _AddressChoiceState();
}

class _AddressChoiceState extends State<AddressChoice> {
  // The options can change while the list is open. The type of the control stays until the focus goes out.
  bool _isInside = false;
  late bool _isLong = widget.options.length > _shortList;

  /// True only in the first build. A control of the other type does not take the focus back.
  late bool _takesFocus = widget.autofocus;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _takesFocus = false);
  }

  void _onFocus(bool focused) {
    _isInside = focused;
    if (!focused && _isLong != widget.options.length > _shortList) setState(() {});
    widget.onFocusChange(focused);
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInside) _isLong = widget.options.length > _shortList;
    final value = widget.value;
    // A saved value that the list does not have stays, and the list shows it.
    final has = value.isEmpty || widget.options.any((option) => option.value == value);
    final options = [...widget.options, if (!has) MonoComboboxOption(value: value, label: value)];
    void change(String? next) => widget.onChanged(next ?? '');
    if (_isLong) {
      return MonoCombobox<String>(
        label: widget.label,
        options: [
          for (final option in options)
            MonoComboboxOption(
              value: option.value,
              label: option.label,
              locale: localeOfText(widget.locale, option.label),
              keywords: option.keywords,
            ),
        ],
        value: value.isEmpty ? null : value,
        onChanged: change,
        onFocusChange: _onFocus,
        placeholder: widget.placeholder,
        help: widget.help,
        error: widget.error,
        optional: widget.optional,
        isRequired: widget.isRequired,
        autofillHints: widget.autofillHints,
        enabled: widget.enabled,
        disabledReason: widget.disabledReason,
        name: widget.name,
        autofocus: _takesFocus,
      );
    }
    return MonoSelect<String>(
      label: widget.label,
      options: [
        for (final option in options)
          MonoSelectOption(value: option.value, label: option.label, locale: localeOfText(widget.locale, option.label)),
      ],
      value: value.isEmpty ? null : value,
      onChanged: change,
      onFocusChange: _onFocus,
      placeholder: widget.placeholder,
      help: widget.help,
      error: widget.error,
      optional: widget.optional,
      isRequired: widget.isRequired,
      autofillHints: widget.autofillHints,
      enabled: widget.enabled,
      disabledReason: widget.disabledReason,
      name: widget.name,
      autofocus: _takesFocus,
    );
  }
}

/// One part of an address: a text field, a phone field, or a list, with its suggestions.
class AddressPartField extends StatelessWidget {
  /// Shows [part] of [address].
  const AddressPartField({super.key, required this.address, required this.part});

  /// The address.
  final AddressState address;

  /// The part.
  final MonoAddressFieldPart part;

  @override
  Widget build(BuildContext context) {
    final id = part.part;
    final field = address.widget;
    final values = address.value.values;
    final text = address.value.textOf(id);
    final usual = usualPartOf(id);
    final error = address.errorOf(id);
    // An empty list turns the autofill off. With null, the system finds the meaning by itself.
    final hints = !field.autofill ? const <String>[] : part.autofillHints ?? (usual.hints.isEmpty ? null : usual.hints);
    void change(String next) => address.changePart(id, next);
    void focus(bool focused) => address.onPartFocus(id, focused);

    if (id == phonePart) {
      return MonoPhoneField(
        // A new field starts with the country of the address. The number has its own country.
        key: ValueKey(address.phoneRound),
        label: part.label,
        value: text,
        defaultCountry: address.value.country,
        locale: field.locale,
        onChanged: (next) => change(next ?? ''),
        onIncompleteChanged: address.setPhonePartial,
        onFocusChange: focus,
        placeholder: part.placeholder,
        help: part.help,
        error: error,
        optional: part.optional,
        isRequired: !part.optional,
        autofillHints: field.autofill ? part.autofillHints : const [],
        textInputAction: TextInputAction.next,
        enabled: field.enabled,
        name: id,
      );
    }
    final format = address.format;
    if (part.options case final options?) {
      return AddressChoice(
        label: part.label,
        options: [for (final option in options(values)) MonoComboboxOption(value: option.value, label: option.label)],
        value: text,
        onChanged: change,
        onFocusChange: focus,
        locale: format?.locale,
        placeholder: part.placeholder,
        help: part.help,
        error: error,
        optional: part.optional,
        isRequired: !part.optional,
        autofillHints: hints ?? const [],
        enabled: field.enabled,
        name: id,
      );
    }
    // Only the text has the language of the format. The label, the help, and the error have the one of the page.
    final locale = localeOfText(format?.locale, text);
    final capitals = part.textCapitalization ?? usual.capitals;
    final entry = part.isMultiline ?? id == 'address'
        ? MonoTextField.multiline(
            label: part.label,
            value: text,
            onChanged: change,
            placeholder: part.placeholder,
            help: part.help,
            error: error,
            optional: part.optional,
            isRequired: !part.optional,
            valueLocale: locale,
            autofillHints: hints,
            textCapitalization: capitals,
            enabled: field.enabled,
            name: id,
          )
        : MonoTextField(
            label: part.label,
            value: text,
            onChanged: change,
            placeholder: part.placeholder,
            help: part.help,
            error: error,
            optional: part.optional,
            isRequired: !part.optional,
            valueLocale: locale,
            autofillHints: hints,
            keyboardType: part.keyboardType ?? usual.keyboard,
            textCapitalization: capitals,
            textInputAction: TextInputAction.next,
            enabled: field.enabled,
            name: id,
          );
    // The text and its suggestions are one part.
    return FieldPart(
      onFocusChange: focus,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          entry,
          _Suggestions(
            label: part.label,
            suggestions: part.suggestions?.call(values) ?? const [],
            locale: format?.locale,
            enabled: field.enabled,
            onPressed: (suggestion) {
              change(suggestion);
              address.search(id);
            },
            onLost: () => address.parts.fieldOf(id)?.takeFocus(),
            part: id,
            address: address,
          ),
        ],
      ),
    );
  }
}

/// The texts that fill a part.
class _Suggestions extends StatefulWidget {
  const _Suggestions({
    required this.label,
    required this.suggestions,
    required this.locale,
    required this.enabled,
    required this.onPressed,
    required this.onLost,
    required this.part,
    required this.address,
  });

  final String part;
  final AddressState address;
  final String label;
  final List<String> suggestions;
  final Locale? locale;
  final bool enabled;
  final ValueChanged<String> onPressed;

  /// The suggestion with the focus went away.
  final VoidCallback onLost;

  @override
  State<_Suggestions> createState() => _SuggestionsState();
}

class _SuggestionsState extends State<_Suggestions> with WidgetsBindingObserver, KeptInView {
  String? _focused;
  Set<String> _errors = const {};

  @override
  void initState() {
    super.initState();
    _errors = widget.address.partsWithError;
    WidgetsBinding.instance.addObserver(this);
    widget.address.inside.addListener(_show);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.address.inside.removeListener(_show);
    super.dispose();
  }

  @override
  void keepInView() => _show();

  /// Brings the suggestions above the on-screen keyboard. The text stays in view when the two are too high.
  void _show() {
    if (widget.address.inside.value != widget.part) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.address.inside.value != widget.part || _visible.isEmpty) return;
      if (View.of(context).viewInsets.bottom == 0) return;
      unawaited(bringIntoView(context, animate: false));
      final text = widget.address.parts.fieldOf(widget.part)?.context;
      if (text != null) unawaited(bringIntoView(text, animate: false));
    });
  }

  // In a disabled address, the suggestions go away, but not while one of them has the focus.
  List<String> get _visible => widget.enabled || _focused != null ? widget.suggestions : const [];

  @override
  void didUpdateWidget(_Suggestions oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The error of a part above moves the suggestions down.
    final errors = widget.address.partsWithError;
    if (!listEquals(oldWidget.suggestions, widget.suggestions) || !setEquals(errors, _errors)) _show();
    _errors = errors;
    if (_focused == null || widget.suggestions.contains(_focused)) return;
    _focused = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onLost();
    });
  }

  void _onFocus(String suggestion, bool focused) {
    final before = _visible.isEmpty;
    if (focused) {
      _focused = suggestion;
    } else if (_focused == suggestion) {
      _focused = null;
    }
    if (_visible.isEmpty != before) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final geometry = AddressFieldGeometry(context.mono);
    final suggestions = _visible;
    if (suggestions.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: geometry.suggestionGap),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: widget.label,
        // During a press, the focus stays in the text. Thus the part is not examined before it has the suggestion.
        child: TextFieldTapRegion(
          child: Wrap(
            spacing: geometry.suggestionGap,
            runSpacing: geometry.suggestionGap,
            children: [
              for (final suggestion in suggestions)
                _Suggestion(
                  key: ValueKey(suggestion),
                  text: suggestion,
                  locale: localeOfText(widget.locale, suggestion),
                  enabled: widget.enabled,
                  onPressed: () => widget.onPressed(suggestion),
                  onFocusChange: (focused) => _onFocus(suggestion, focused),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Suggestion extends StatelessWidget {
  const _Suggestion({
    super.key,
    required this.text,
    required this.locale,
    required this.enabled,
    required this.onPressed,
    required this.onFocusChange,
  });

  final String text;
  final Locale? locale;
  final bool enabled;
  final VoidCallback onPressed;
  final ValueChanged<bool> onFocusChange;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = AddressFieldGeometry(mono);
    final button = Pressable(
      source: 'address-field',
      moment: null,
      enabled: enabled,
      focusOnPress: false,
      onPressed: onPressed,
      onFocusChange: onFocusChange,
      builder: (context, state) => Opacity(
        opacity: enabled ? 1 : mono.opacity.disabled,
        child: FocusRing(
          show: state.ring,
          radius: mono.radius.full,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: state.pressed || state.hovered ? mono.color.pressed : mono.color.selected,
              borderRadius: BorderRadius.circular(mono.radius.full),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: geometry.suggestionHeight, minWidth: mono.size.targetMin),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: geometry.suggestionPadding),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: DirectedText(
                    text,
                    locale: locale,
                    align: TextAlign.center,
                    style: textStyleOf(context, MonoTextSize.small),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return locale == null ? button : Semantics(localeForSubtree: locale, container: true, child: button);
  }
}

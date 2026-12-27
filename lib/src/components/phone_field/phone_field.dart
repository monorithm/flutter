import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/anchored_surface.dart';
import '../../base/field_surface.dart';
import '../../base/focus_ring.dart';
import '../../base/last_input.dart';
import '../../base/press_keys.dart';
import '../../base/pressable.dart';
import '../../base/tab_steps.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../form/form_controller.dart';
import '../../l10n/direction.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../l10n/text_match.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../combobox/combobox_option.dart';
import '../combobox/option_search.dart';
import '../combobox/search_box.dart';
import '../combobox/search_panel.dart';
import '../text_field/entry_field.dart';
import '../text_field/entry_format.dart';
import 'phone_numbers.dart';

/// A field for a phone number: a button for the country, and the number in the format of that country.
///
/// The value is a text in E.164, for example `+4930123456`. An empty field and a number that is not complete have no value.
/// The user can type a number with spaces, hyphens, and brackets, in the format of the country or with a plus sign.
///
/// ```dart
/// MonoPhoneField(
///   label: 'Phone number',
///   onChanged: (number) => save(number),
/// )
/// ```
class MonoPhoneField extends StatefulWidget {
  /// Makes a field.
  const MonoPhoneField({
    super.key,
    required this.label,
    this.value,
    this.initialValue,
    this.onChanged,
    this.defaultCountry,
    this.onCountryChanged,
    this.onIncompleteChanged,
    this.countries,
    this.locale,
    this.placeholder,
    this.help,
    this.error,
    this.disabledReason,
    this.optional = false,
    this.optionalLabel,
    this.isRequired = false,
    this.enabled = true,
    this.validator,
    this.name,
    this.form,
    this.autofillHints,
    this.textInputAction,
    this.onSubmitted,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
    this.onOpenChanged,
  });

  /// The label above the field.
  final String label;

  /// The value of the app, in E.164. An empty text is no number. Null: the field keeps its own value. When the app changes a
  /// number to null, the field becomes empty.
  ///
  /// The field has no controller. To set or to empty it, keep the number of [onChanged] in the state of the app, give it here,
  /// and change it to a new number or to null.
  ///
  /// The app does not get a number that is not complete, thus it cannot remove one with null. A reset of the form removes it.
  final String? value;

  /// The value at the start and after a reset of the form.
  final String? initialValue;

  /// Called one time for each change of the value. A number that is not complete gives null.
  final ValueChanged<String?>? onChanged;

  /// The region code of the country at the start, for example "DE", and "GB" for the United Kingdom. The default is the region of
  /// the locale. The field never reads the location of the user.
  final String? defaultCountry;

  /// Called with the region code when the country changes: the user selects one, or types a number of a different country. It is
  /// also called when a new list of [countries] does not have the country of the field.
  final ValueChanged<String>? onCountryChanged;

  /// Called when the field gets a number that is not complete, and when it has no such number again. It comes before
  /// [onChanged]. Thus the app knows the difference to an empty field.
  final ValueChanged<bool>? onIncompleteChanged;

  /// The region codes that the field accepts. The default is each country with a country code.
  ///
  /// The list has the alphabetical sequence of the names without their accents. This sequence is the same for each language, also
  /// for a language that has its letters with an accent after Z.
  final List<String>? countries;

  /// The locale that gives the country at the start. The default is the locale of the app.
  final Locale? locale;

  /// The text of the empty field. The default is a sample number of the country.
  final String? placeholder;

  /// One line below the field. The default is an example for the country. An empty text shows no line.
  final String? help;

  /// The problem and its correction. It replaces [help]. It does not show with a number that is not complete, because it is
  /// about the last value.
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

  /// False disables the field. It keeps the focus that it has.
  final bool enabled;

  /// Examines the value at the end of the edit and when the form sends its data. A text is the error. The field examines the
  /// number of digits by itself.
  final String? Function(String? value)? validator;

  /// The name in the data of the form.
  final String? name;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// The data for the autofill of the system. The default is a phone number.
  final Iterable<String>? autofillHints;

  /// The action key of the keyboard. The keys for a phone number of an iPhone have no action key, thus a bar above them has it.
  /// With no action, it shows Next when a text comes after this field in the form, and else Done.
  final TextInputAction? textInputAction;

  /// Called for Enter and for the action key of the keyboard.
  final ValueChanged<String?>? onSubmitted;

  /// The focus of the number.
  final FocusNode? focusNode;

  /// True: the number gets the focus when the field shows for the first time.
  final bool autofocus;

  /// Called when the focus comes into the field or its list, and when it goes out of the two.
  final ValueChanged<bool>? onFocusChange;

  /// Called when the list of the countries opens and when it closes.
  ///
  /// It also tells the close when the app removes the field while the list is open, for example together with its page.
  final ValueChanged<bool>? onOpenChanged;

  /// An E.164 number for a reader: "030 123456" in its own country, and "+49 30 123456" in a different one.
  ///
  /// The region of [locale] is the country of the reader. A text that is not a phone number comes back with no change. In a
  /// text from right to left, put the number in a `Text` with a direction from left to right. The spaces do not break, thus the
  /// number stays on one line.
  static String format(String value, {Locale? locale}) => formatPhone(value, home: localeCountry(locale));

  @override
  State<MonoPhoneField> createState() => _MonoPhoneFieldState();
}

/// The text of the number and its country.
typedef _Content = ({String country, String text});

class _MonoPhoneFieldState extends State<MonoPhoneField> {
  final GlobalKey<EntryFieldState<String>> _entry = GlobalKey<EntryFieldState<String>>();
  final MonoOverlayController _surface = MonoOverlayController();
  final OptionSearch<String> _search = OptionSearch<String>();
  final TextEditingController _query = TextEditingController();
  final FocusNode _searchNode = FocusNode(debugLabel: 'search of the countries');

  /// The end of the last full-screen search.
  Future<void>? _exit;

  final FocusNode _buttonNode = FocusNode(debugLabel: 'country');
  final ValueNotifier<bool> _focus = ValueNotifier(false);
  late final _PhoneFormat _format = _PhoneFormat(this);
  FocusNode? _ownNode;

  /// The options, and the countries and the language that they come from.
  List<MonoComboboxOption<String>> _options = const [];
  (MonoLocalizations, List<String>?)? _source;

  /// The regions of the options. A new list applies to the number after the frame.
  Set<String> _accepted = const {};

  String _country = '';

  /// The country and the number at the start.
  String _firstCountry = '';
  String _firstNumber = '';
  bool _hasCountry = false;

  /// The text of a value of the app that is not a complete number.
  String _appText = '';

  /// The text of the user, and the last answer to the app.
  String _text = '';
  bool _isPartial = false;

  /// The characters that open the list.
  String _start = '';

  FocusNode get _numberNode => widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'phone number'));

  @override
  void initState() {
    super.initState();
    LastInput.instance.hold();
    _surface.addListener(_onSurface);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setOptions();
    if (_hasCountry) return;
    _hasCountry = true;
    _acceptOptions();
    _firstNumber = widget.value ?? widget.initialValue ?? '';
    _take(_firstNumber);
    if (_isPartial) _afterFrame(() => _isPartial ? widget.onIncompleteChanged?.call(true) : null);
  }

  @override
  void didUpdateWidget(MonoPhoneField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final hasNewList = _setOptions();
    if (widget.value != oldWidget.value && !_isAnswer(widget.value ?? '')) {
      final wasPartial = _isPartial;
      if (hasNewList) _acceptOptions();
      _take(widget.value ?? '');
      _entry.currentState?.rewrite();
      if (_isPartial != wasPartial) _afterFrame(() => widget.onIncompleteChanged?.call(_isPartial));
    } else if (hasNewList) {
      _afterFrame(_readWithNewList);
    }
    if (!widget.enabled && _surface.isOpen) _afterFrame(_surface.close);
  }

  /// True: the app gives the number of the text back, or no number for a text that is not complete. The text of the user stays.
  bool _isAnswer(String number) => _appText.isEmpty && number == _valueOf(_country, _text);

  void _afterFrame(VoidCallback work) => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) work();
  });

  @override
  void dispose() {
    LastInput.instance.release();
    _surface.dispose();
    _search.dispose();
    endSearch(_exit, _query, _searchNode);
    _buttonNode.dispose();
    _focus.dispose();
    _ownNode?.dispose();
    super.dispose();
  }

  // The countries.

  /// Makes the options again when the countries or the language are new. True: the countries are new.
  bool _setOptions() {
    final words = MonoLocalizations.of(context);
    final countries = widget.countries;
    final hasNewList = !listEquals(_source?.$2, countries);
    if (_source?.$1 != words || hasNewList) {
      assert(_areKnown(countries), 'The check tells the cause.');
      _source = (words, countries == null ? null : [...countries]);
      final options = [
        for (final region in countries?.map((region) => region.toUpperCase()).toSet() ?? allPhoneCountries.toSet())
          if (isPhoneCountry(region))
            MonoComboboxOption(
              value: region,
              label: words.phoneFieldCountryName(region),
              detail: '+${callingCodeOf(region)}',
              keywords: [region, ...words.phoneFieldCountryOtherNames(region)],
            ),
      ];
      final keys = {for (final option in options) option.value: foldText(option.label)};
      _options = options..sort((a, b) => keys[a.value]!.compareTo(keys[b.value]!));
    }
    _search.setSource(options: _options, find: _findCountries, times: context.mono.duration);
    return hasNewList;
  }

  /// Takes the regions of the options. If the country is not one of them, the country at the start comes back.
  void _acceptOptions() {
    _accepted = {for (final option in _options) option.value};
    assert(_areKnown([?widget.defaultCountry]), 'The check tells the cause.');
    final locale = localeCountry(widget.locale ?? Localizations.maybeLocaleOf(context));
    final start = [?widget.defaultCountry?.toUpperCase(), locale];
    _firstCountry = start.where(_accepts).firstOrNull ?? _accepted.firstOrNull ?? locale;
    if (!_accepts(_country)) _country = _firstCountry;
  }

  /// The check of the region codes of the app.
  bool _areKnown(List<String>? regions) {
    final unknown = regions?.where((region) => !isPhoneCountry(region.toUpperCase())).firstOrNull;
    assert(
      unknown == null,
      'The phone field "${widget.label}" does not know the country "$unknown". Give the code of ISO 3166-1 with two letters, for '
      'example "GB" and not "UK".',
    );
    return true;
  }

  static List<FoundOption<String>> _findCountries(List<MonoComboboxOption<String>> options, String query) {
    final digits = RegExp(r'^\+?\s*(\d+)$').firstMatch(latinPhone(query))?[1];
    if (digits == null) return findOptions(options, query);
    // The full code comes first, and the main country of the code comes before the other countries: +1 gives the US first.
    int rank(MonoComboboxOption<String> option) => option.detail != '+$digits'
        ? 2
        : mainCountryOf(digits) == option.value
        ? 0
        : 1;
    return [
      for (var step = 0; step < 3; step++)
        for (final option in options)
          if (option.detail!.startsWith('+$digits') && rank(option) == step) (option: option, marks: const []),
    ];
  }

  bool _accepts(String? region) => _accepted.contains(region);

  /// The country for a country code. Some countries have the same code: the selected one comes first, then the main one.
  String? _countryOf(String code, String selected) {
    final main = mainCountryOf(code);
    return [
          selected,
          ?main,
          ..._accepted,
        ].where((region) => _accepts(region) && callingCodeOf(region) == code).firstOrNull ??
        main;
  }

  /// The country of a number. If more than one country has such a number, the selected one stays.
  String? _regionOf(PhoneDigits number, String selected) =>
      regionOf(number, selected: _accepts(selected) ? selected : null, accepts: _accepts) ??
      _countryOf(number.code, selected);

  // The number.

  /// The value of a text, or an empty text. A number of a country that is not in the list has no value. A number of no country
  /// has a value if the field accepts each country.
  String _valueOf(String country, String text) {
    final number = parsePhone(text, country);
    if (number == null) return '';
    final region = _regionOf(number, country);
    return _accepts(region) || (region == null && widget.countries == null) ? e164Of(number) : '';
  }

  /// The country and the text of a value of the app. If the two do not give the same value, the text has the country code.
  _Content _contentOf(String number, String country) {
    final parsed = parsePhone(number, country);
    if (parsed == null) return (country: country, text: number);
    final region = _regionOf(parsed, country) ?? country;
    final text = nationalGroups(parsed);
    return _accepts(region) && _valueOf(region, text) == e164Of(parsed)
        ? (country: region, text: text)
        : (country: country, text: internationalGroups(parsed));
  }

  /// A text with a plus sign selects its country, and the field keeps the national number.
  _Content _split(String text, String country) {
    final start = readInternational(text, country, accepts: _accepts);
    final region = start == null ? null : start.region ?? _countryOf(start.code, country);
    return _accepts(region) ? (country: region!, text: start!.national) : (country: country, text: text);
  }

  /// Takes a value of the app, or an empty text.
  void _take(String number) {
    final content = _contentOf(number, _country);
    _country = content.country;
    _text = content.text;
    _isPartial = _text.trim().isNotEmpty && _valueOf(_country, _text).isEmpty;
    _appText = _isPartial ? _text : '';
  }

  /// The value of the app without a number that is not complete.
  String? _complete(String? number) {
    if (number == null || number.isEmpty) return number;
    final parsed = parsePhone(number, _country);
    return parsed == null ? '' : _valueOf(_country, number);
  }

  /// Takes a new content, and tells the app the country and if the number is complete. The value comes after that.
  void _update(_Content next) {
    final (:country, :text) = next;
    final isPartial = text.trim().isNotEmpty && _valueOf(country, text).isEmpty;
    final isNewCountry = country != _country;
    final isNewAnswer = isPartial != _isPartial;
    _appText = '';
    if (isNewCountry || isNewAnswer) {
      setState(() {
        _country = country;
        _isPartial = isPartial;
      });
    }
    _text = text;
    if (isNewCountry) widget.onCountryChanged?.call(country);
    if (isNewAnswer) widget.onIncompleteChanged?.call(isPartial);
  }

  TextEditingValue _edit(String before, TextEditingValue now) {
    if (now.composing.isValid && !now.composing.isCollapsed) {
      _update((country: _country, text: now.text));
      return now;
    }
    // A number with its country code that comes in one step, from the clipboard or from the system, replaces the text. A part of
    // such a number replaces only a text that cannot be a number with it.
    final added = _addedPart(before, now);
    final start = added.length > 1 ? readInternational(added, _country) : null;
    final isNumber =
        start != null &&
        (parsePhone(added, _country) != null ||
            (start.national.isNotEmpty && readInternational(now.text, _country) == null));
    // In front of a number, the first digits look like a part of the country code. The code then stays in the text until the
    // focus goes away.
    final isAtEnd = now.selection.isCollapsed && now.selection.end == now.text.length;
    if (!isNumber && !isAtEnd) {
      _update((country: _country, text: now.text));
      return now;
    }
    final next = _split(isNumber ? added : now.text, _country);
    _update(next);
    if (next.text == now.text) return now;
    return TextEditingValue(
      text: next.text,
      selection: TextSelection.collapsed(offset: next.text.length),
    );
  }

  /// The text that the last change put in front of the caret, without the characters that were there before. The text after
  /// the caret did not change. If it did, the full text is new.
  static String _addedPart(String before, TextEditingValue now) {
    final text = now.text;
    final caret = now.selection.isValid ? now.selection.end : text.length;
    final end = before.length - (text.length - caret);
    if (end < 0 || before.substring(end) != text.substring(caret)) return text;
    var start = 0;
    while (start < end && start < caret && before[start] == text[start]) {
      start++;
    }
    return text.substring(start, caret);
  }

  /// Reads the number again with a new list of the countries. It stays the same number: if the list does not have its country, the
  /// text gets the country code.
  void _readWithNewList() {
    final before = _country;
    final start = readInternational(_text, before);
    _acceptOptions();
    final isOther = _country != before;
    final text = start != null
        ? '+${start.code} ${start.national}'
        : isOther && _text.trim().isNotEmpty
        ? '+${callingCodeOf(before)} $_text'
        : _text;
    final next = start == null && !isOther ? (country: _country, text: _text) : _split(text, _country);
    _country = before;
    _update(next);
    _entry.currentState?.readAgain(next.text);
  }

  /// The end of the edit: a complete number has its country on the button, and the groups of the country.
  String _leave(String text) {
    // The text of the app stays.
    if (text == _appText && text.isNotEmpty) return text;
    final value = _valueOf(_country, text);
    final next = value.isEmpty ? _split(text, _country) : _contentOf(value, _country);
    _update(next);
    return next.text;
  }

  /// Brings the first country and the first number back. A first number that is not complete is no value.
  void _reset() {
    final before = (_country, _isPartial);
    final first = _entry.currentState?.firstValue ?? '';
    final number = widget.initialValue ?? _firstNumber;
    _country = _firstCountry;
    _take(first.isEmpty && _valueOf(_country, number).isEmpty ? number : first);
    if (before.$1 != _country) widget.onCountryChanged?.call(_country);
    if (before.$2 != _isPartial) widget.onIncompleteChanged?.call(_isPartial);
    setState(() {});
  }

  // The list of the countries.

  void _open([String start = '']) {
    if (!widget.enabled) return;
    _buttonNode.requestFocus();
    _start = start;
    _surface.open();
  }

  void _onSurface() {
    if (_surface.isOpen) {
      _write(_start);
      final needsActive = LastInput.isKey || MediaQuery.accessibleNavigationOf(context);
      _search.open(query: _start, selected: _country, firstIsActive: needsActive);
      _start = '';
    } else {
      _search.close();
    }
    setState(() {});
  }

  void _write(String text) => _query.value = TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: text.length),
  );

  void _onFocus(bool focused) {
    // A press on a different control takes the focus out of an open list.
    if (!focused) _surface.close();
    _focus.value = focused;
    widget.onFocusChange?.call(focused);
  }

  void _choose(MonoComboboxOption<String> option) {
    if (!widget.enabled || !_surface.isOpen) return;
    final isNew = option.value != _country;
    if (isNew) emitMoment(context, MonoMoment.select, source: 'phone-field');
    _surface.close();
    // The user types the number after that.
    _numberNode.requestFocus();
    if (isNew) {
      _update((country: option.value, text: _text));
      _entry.currentState?.readAgain();
    }
    afterFocusMoves(() {
      if (mounted) _numberNode.requestFocus();
    });
  }

  void _enter() {
    final active = _search.active;
    if (_surface.isOpen && active != null) _choose(active);
  }

  /// The list is next to the button, thus Tab goes to the number.
  bool _onSearchStep({required bool isForward, required bool Function() goOn}) {
    if (!_surface.isOpen || !_searchNode.hasPrimaryFocus || MonoWindow.of(context).opensSheets) return goOn();
    if (isForward) {
      leaveByTab(_surface, _buttonNode, forward: true);
    } else {
      _surface.close();
      _buttonNode.requestFocus();
    }
    return true;
  }

  KeyEventResult _onSearchKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isAltPressed) return KeyEventResult.ignored;
    if (pressKeysInText.contains(key)) {
      if (event is KeyDownEvent) _enter();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      _surface.close();
      return KeyEventResult.handled;
    }
    final isArrow = key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.arrowUp;
    if (keyboard.isShiftPressed || !_surface.isOpen) return KeyEventResult.ignored;
    final result = _search.onKey(event);
    return isArrow ? KeyEventResult.handled : result;
  }

  /// A key that types opens the list with its character in the search.
  KeyEventResult _onButtonKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !widget.enabled) return KeyEventResult.ignored;
    final key = event.logicalKey;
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
      _write(_query.text + character);
      _search.type(_query.text);
    }
    return KeyEventResult.handled;
  }

  // The look.

  @override
  Widget build(BuildContext context) {
    final words = MonoLocalizations.of(context);
    final example = exampleNumber(_country);
    return EntryField<String>(
      key: _entry,
      source: 'phone-field',
      label: widget.label,
      format: _format,
      empty: '',
      value: _complete(widget.value),
      initialValue: _complete(widget.initialValue),
      onChanged: (value) => widget.onChanged?.call(value.isEmpty ? null : value),
      focusNode: _numberNode,
      autofocus: widget.autofocus,
      focusSource: _focus,
      optional: widget.optional,
      optionalLabel: widget.optionalLabel,
      help: widget.help == null
          ? _withNumber((number) => words.phoneFieldExample(words.phoneFieldCountryName(_country), number(example)))
          : widget.help!.isEmpty
          ? null
          : widget.help,
      error: _isPartial ? null : widget.error,
      disabledReason: widget.disabledReason,
      enabled: widget.enabled,
      isRequired: widget.isRequired,
      name: widget.name,
      form: widget.form,
      validator: widget.validator == null ? null : (value) => widget.validator!(value.isEmpty ? null : value),
      onSubmitted: widget.onSubmitted == null ? null : (value) => widget.onSubmitted!(value.isEmpty ? null : value),
      placeholder: widget.placeholder ?? example,
      isLeftToRight: true,
      isTabular: true,
      keyboardType: TextInputType.phone,
      textInputAction: widget.textInputAction,
      autocorrect: false,
      autofillHints: widget.autofillHints ?? _phoneHints,
      leading: _button,
      sample: example,
      boxBuilder: (context, box) => FieldSurface(
        field: this,
        controller: _surface,
        source: 'phone-field',
        label: words.phoneFieldCountries,
        fieldNode: _buttonNode,
        initialFocusNode: _searchNode,
        maxWidth: PhoneFieldGeometry(context.mono).listWidth,
        maxHeight: ComboboxGeometry(context.mono).listMaxHeight,
        gap: ComboboxGeometry(context.mono).listGap,
        onOpenChanged: widget.onOpenChanged,
        onFocusChange: _onFocus,
        surface: _list,
        screen: (context) => _list(context, isScreen: true),
        builder: (context, _) => box,
      ),
    );
  }

  /// The system fills the national number when it can. The iOS keyboard reads only the first item, and it knows only the full
  /// number.
  static List<String> get _phoneHints => defaultTargetPlatform == TargetPlatform.iOS
      ? const [AutofillHints.telephoneNumber]
      : const [AutofillHints.telephoneNumberNational, AutofillHints.telephoneNumber];

  /// The button of the country, before the number or above it.
  Widget _button(BuildContext context, {required bool isAbove}) {
    final mono = context.mono;
    final geometry = PhoneFieldGeometry(mono);
    final code = '+${callingCodeOf(_country)}';
    final border = geometry.fieldBorder;
    final corner = Radius.circular(mono.radius.md - border);
    final corners =
        (isAbove ? BorderRadiusDirectional.vertical(top: corner) : BorderRadiusDirectional.horizontal(start: corner))
            .resolve(Directionality.of(context));
    final style = textStyleOf(context, MonoTextSize.body, tabular: true);
    return Pressable(
      source: 'phone-field',
      focusNode: _buttonNode,
      enabled: widget.enabled,
      moment: null,
      label: MonoLocalizations.of(context)
          .phoneFieldCountry(MonoLocalizations.of(context).phoneFieldCountryName(_country), code),
      expanded: _surface.isOpen,
      onPressed: _surface.isOpen ? _surface.close : _open,
      onKeyEvent: _onButtonKey,
      // The button has the height of the box.
      target: false,
      builder: (context, state) => Padding(
        // The fill and the ring are inside the border of the box.
        padding: EdgeInsetsDirectional.fromSTEB(border, border, isAbove ? border : 0, isAbove ? 0 : border),
        child: FocusRing(
          show: state.ring,
          form: FocusRingForm.inside,
          corners: corners,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: widget.enabled && (state.hovered || state.pressed || _surface.isOpen) ? mono.color.hover : null,
              borderRadius: corners,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: mono.size.targetMin),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: geometry.countryPadding),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: geometry.countryGap,
                  children: [
                    Flexible(
                      child: Text('$_country $code', style: style, textDirection: TextDirection.ltr),
                    ),
                    MonoIcon(MonoIcons.chevron, size: geometry.countryChevron, color: mono.color.fgMuted),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _list(BuildContext context, {bool isScreen = false}) {
    if (isScreen) _exit = ModalRoute.of(context)?.completed;
    final words = MonoLocalizations.of(context);
    return SizedBox(
      width: isScreen ? null : PhoneFieldGeometry(context.mono).listWidth,
      child: SearchScreen(
        fills: isScreen,
        bar: TabSteps(
          onStep: _onSearchStep,
          child: SearchBar(
            label: words.phoneFieldSearch,
            placeholder: words.phoneFieldSearch,
            controller: _query,
            focusNode: _searchNode,
            onChanged: _search.type,
            onKeyEvent: _onSearchKey,
            onAction: _enter,
            closeLabel: words.comboboxClose,
            onClose: isScreen ? _surface.close : null,
          ),
        ),
        panel: SearchPanel<String>(
          search: _search,
          source: 'phone-field',
          label: words.phoneFieldCountries,
          isSelected: (region) => region == _country,
          onChosen: _choose,
          countText: words.phoneFieldCount,
          emptyText: (_) => words.phoneFieldEmpty,
          fills: isScreen,
        ),
      ),
    );
  }

  /// A text with a code or a number. In a text from right to left, the number gets the signs that keep its own sequence.
  static String _withNumber(String Function(String Function(String number) number) write) {
    // A line does not break in a number.
    String whole(String number) => number.replaceAll(' ', '\u00a0');
    final text = write(whole);
    if (directionOf(text, TextDirection.ltr) == TextDirection.ltr) return text;
    return write((number) => '\u2066${whole(number)}\u2069');
  }

  String _wrongText(BuildContext context) {
    final words = MonoLocalizations.of(context);
    // The code can be in the text, and not on the button. A number with the correct number of digits has no value only if its
    // country is not in the list.
    final read = _split(_text, _country);
    if (parsePhone(_text, _country) != null || readInternational(read.text, read.country) != null) {
      return words.phoneFieldOtherCountry;
    }
    final formats = MonoFormats.of(context);
    final counts = digitCounts(read.country);
    return _withNumber(
      (number) => words.phoneFieldIncomplete(
        formats.list([for (final count in counts) formats.number(count)], or: true),
        counts.last,
        code: number('+${callingCodeOf(read.country)}'),
        example: number(exampleNumber(read.country)),
      ),
    );
  }
}

/// The rule between the text and the value. The country is in the state of the field.
class _PhoneFormat extends EntryFormat<String> {
  const _PhoneFormat(this._field);

  final _MonoPhoneFieldState _field;

  @override
  String write(String value) => value.isEmpty ? _field._appText : _field._contentOf(value, _field._country).text;

  @override
  String read(String text, String from) => _field._valueOf(_field._country, text);

  @override
  bool isWrong(String text, String value) => text.trim().isNotEmpty && _field._valueOf(_field._country, text).isEmpty;

  @override
  String wrongText(BuildContext context) => _field._wrongText(context);

  @override
  TextEditingValue edit(String before, TextEditingValue now) => _field._edit(before, now);

  @override
  String leave(String text) => _field._leave(text);

  @override
  void reset() => _field._reset();

  @override
  Object? formValue(String value) => value.isEmpty ? null : value;
}

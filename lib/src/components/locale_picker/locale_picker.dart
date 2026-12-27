import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/field_frame.dart';
import '../../base/field_group.dart';
import '../../base/field_value.dart';
import '../../base/spoken.dart';
import '../../base/text_entry.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../l10n/formats.dart';
import '../../l10n/language_data.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../combobox/combobox_option.dart';
import '../combobox/option_search.dart';
import '../combobox/search_box.dart';
import '../combobox/search_panel.dart';
import '../form/form_controller.dart';
import '../key_value_list/key_value_list.dart';
import '../select/select.dart';
import 'locale_picker_messages.dart';
import 'locale_tags.dart';

export 'locale_picker_messages.dart';

/// The language of the texts and the region of the formats, as two choices, with a preview of the formats.
///
/// - The value is one [Locale], for example en-DE. A new language does not change the region, and a new region does not change the
///   language. The locale has a script where the region needs it, for example zh-Hans-HK for zh in Hong Kong.
/// - With no [value] and no [initialValue], the two choices come from the languages of the device.
///
/// On a phone, open the language page of the system, and not this picker: it changes the language of one app from iOS 13 and from
/// Android 13 on. Use a plugin of the app for it. Show this picker only on a platform with no such page.
///
/// ```dart
/// MonoLocalePicker(
///   languages: MyLocalizations.supportedLocales,
///   regions: const ['DE', 'GH', 'US'],
///   value: _locale,
///   onChanged: (locale) => setState(() => _locale = locale),
///   currency: 'EUR',
/// )
/// ```
class MonoLocalePicker extends StatefulWidget {
  /// Makes a picker for [languages] and [regions].
  const MonoLocalePicker({
    super.key,
    required this.languages,
    required this.regions,
    this.languageNames = const {},
    this.label,
    this.value,
    this.initialValue,
    this.onChanged,
    this.systemLocales,
    this.currency,
    this.preview = true,
    this.messages = const MonoLocalePickerMessages(),
    this.error,
    this.enabled = true,
    this.disabledReason,
    this.validator,
    this.name,
    this.form,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
  });

  /// The languages of the app, for example its `supportedLocales`. The region of a language has no effect: two locales with the same
  /// language in the same script are one language, for example en-US and en-GB, or zh and zh-Hans.
  final List<Locale> languages;

  /// The region codes that the user can select, for example "DE" or "419". They have capital letters.
  final List<String> regions;

  /// The own names of the languages that the package does not know, by the tag of the language: `{'tlh': 'tlhIngan Hol'}`.
  final Map<String, String> languageNames;

  /// The label above the languages. The default is "Language".
  final String? label;

  /// The locale of the app. Null: the field keeps its own value. A change from a locale to null gives the languages of the device.
  ///
  /// A locale with no script selects the language with the same script: zh-TW selects zh-Hant. A region that is not in [regions]
  /// stays, and the picker shows it. With no region, the picker takes the usual one of the language, or else the one of the device.
  ///
  /// A language that is not in [languages] also stays in the value, but the list then shows no selected language. Examine a saved
  /// locale before you give it, for example after you removed a language from the app.
  final Locale? value;

  /// The locale at the start and after a reset of the form.
  final Locale? initialValue;

  /// Called when the user changes one of the two choices.
  final ValueChanged<Locale>? onChanged;

  /// The languages of the device, the most important one first. The default comes from the platform.
  final List<Locale>? systemLocales;

  /// The code of the currency of the prices, for the preview. The region does not change it.
  final String? currency;

  /// False shows no preview.
  final bool preview;

  /// Different texts for this picker.
  final MonoLocalePickerMessages messages;

  /// The problem and its correction, below the languages.
  final String? error;

  /// False disables the picker. It keeps the focus that it has.
  final bool enabled;

  /// The cause of the disabled state. It shows below the languages.
  final String? disabledReason;

  /// Examines the two choices when the form sends its data. A text is the error.
  final String? Function(Locale value)? validator;

  /// The name in the data of the form. The form sends the tag, for example "en-DE".
  final String? name;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// The focus of the search.
  final FocusNode? focusNode;

  /// True: the search gets the focus when the picker shows for the first time. On a phone, this opens the keyboard.
  final bool autofocus;

  /// Called when the focus comes into the picker and when it goes out. A move between the languages and the region is no change.
  final ValueChanged<bool>? onFocusChange;

  /// The locale of a saved tag in BCP 47, for example "zh-Hant-TW". Null: the text is not a tag, for example "hello".
  ///
  /// It also reads a locale of a system, for example "en_US.UTF-8". It never throws.
  static Locale? localeOf(String tag) => parseLocale(tag);

  @override
  State<MonoLocalePicker> createState() => _MonoLocalePickerState();
}

class _MonoLocalePickerState extends State<MonoLocalePicker>
    with FieldValue<Locale?, MonoLocalePicker>, WidgetsBindingObserver {
  final TextEditingController _text = TextEditingController();
  final OptionSearch<Locale> _search = OptionSearch();
  final GlobalKey<TextEntryState> _entry = GlobalKey();
  final GlobalKey<SearchPanelState<Locale>> _panel = GlobalKey();
  FocusNode? _ownNode;
  bool _isHovered = false;
  String _word = '';

  List<Locale> _languages = const [];

  /// The last choice that the app knows.
  late Locale _told;

  List<MonoSelectOption<String>> _regions = const [];
  Object? _regionsKey;

  @override
  FocusNode get fieldFocusNode => widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'languages'));

  @override
  FieldConfig<Locale?> configOf(MonoLocalePicker widget) => FieldConfig(
    source: 'locale-picker',
    label: widget.label ?? _word,
    empty: null,
    value: widget.value,
    initialValue: widget.initialValue,
    // A different value can give the same two choices, for example after a reset.
    onChanged: (value) {
      final choice = _choiceOf(value);
      if (choice == _told) return;
      _told = choice;
      widget.onChanged?.call(choice);
    },
    name: widget.name,
    form: engineOf(widget.form),
    enabled: widget.enabled,
    error: widget.error,
    validator: widget.validator == null ? null : (value) => widget.validator!(_choiceOf(value)),
  );

  @override
  Object? get formValue => _choiceOf(value).toLanguageTag();

  @override
  void initState() {
    super.initState();
    // A state that cannot start is never disposed. Thus this comes before the observer.
    _examineLists();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    _word = MonoLocalizations.of(context).localePickerLanguage;
    _readLanguages();
    super.didChangeDependencies();
    _setSource();
  }

  @override
  void didUpdateWidget(MonoLocalePicker oldWidget) {
    _examineLists();
    _readLanguages();
    super.didUpdateWidget(oldWidget);
    _setSource();
  }

  @override
  void didChangeLocales(List<Locale>? locales) => setState(_setSource);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _search.dispose();
    _text.dispose();
    _ownNode?.dispose();
    super.dispose();
  }

  // The two choices.

  List<Locale> get _system => widget.systemLocales ?? WidgetsBinding.instance.platformDispatcher.locales;

  /// The first language of the device that the app has.
  Locale? get _systemLanguage {
    for (final locale in _system) {
      final language = findLanguage(_languages, locale);
      if (language != null) return language;
    }
    return null;
  }

  /// The first region of the device that the app has, or else the first region of the device.
  String? get _systemRegion {
    final regions = _system.map((locale) => regionOf(locale) ?? usualRegionOf(locale)).nonNulls;
    return regions.where(widget.regions.contains).firstOrNull ?? regions.firstOrNull;
  }

  Locale _choiceOf(Locale? value) {
    final own = value == null ? null : regionOf(value) ?? usualRegionOf(value);
    return withRegion(
      value ?? _systemLanguage ?? _languages.first,
      own ?? _systemRegion ?? widget.regions.firstOrNull ?? 'US',
    );
  }

  /// The language in the list. Null: the app does not have it.
  Locale? _selectedOf(Locale choice) => findLanguage(_languages, choice);

  void _choose(MonoComboboxOption<Locale> option) {
    final choice = _choiceOf(value);
    if (!isEnabled || option.value == _selectedOf(choice)) return;
    emitMoment(context, MonoMoment.select, source: 'locale-picker');
    change(withRegion(option.value, regionOf(choice)!));
  }

  // The script of a language can come from its region, thus the value now has the language of the list.
  void _chooseRegion(String region) {
    final choice = _choiceOf(value);
    change(withRegion(_selectedOf(choice) ?? choice, region));
  }

  @override
  void reset() {
    super.reset();
    _clear();
    // Also with no change of the language: the user can have scrolled the list.
    _panel.currentState?.showSelected();
  }

  // The languages.

  /// Tells the developer about a list that the picker cannot use.
  void _examineLists() {
    assert(widget.languages.isNotEmpty, 'A locale picker has one language or more.');
    assert(
      widget.regions.every(isRegionCode),
      'A region has two capital letters or three digits, for example DE or 419: ${widget.regions}',
    );
  }

  /// The form reads the value when the field goes into it. Thus the languages are ready before this.
  void _readLanguages() => _languages = languagesOf(widget.languages);

  void _setSource() {
    final system = _systemLanguage;
    // The app can write the tag of a name as the one of its language, with the region: tlh-US.
    final names = {
      for (final MapEntry(:key, :value) in widget.languageNames.entries)
        switch (parseLocale(key)) {
          final locale? => languageOf(locale).toLanguageTag(),
          null => key,
        }: value,
    };
    final options = [for (final language in _languages) _optionOf(language, names, isSystem: language == system)];
    final isFirst = _search.found.isEmpty && _search.query.isEmpty;
    _search.setSource(
      options: [
        ...options.where((option) => option.value == system),
        ...options.where((option) => option.value != system),
      ],
      find: findLanguages,
      times: context.mono.duration,
    );
    if (isFirst) _search.open(query: _text.text);
    _told = _choiceOf(value);
  }

  /// [names] are the names of the app, by the tag of a language with no region.
  MonoComboboxOption<Locale> _optionOf(Locale language, Map<String, String> names, {required bool isSystem}) {
    final words = MonoLocalizations.of(context);
    final tag = language.toLanguageTag();
    final own =
        languageNameOf(language, (tag) => names[tag]) ??
        languageNameOf(language, (tag) => languageData[tag]?.own) ??
        tag;
    return MonoComboboxOption(
      value: language,
      label: own,
      locale: language,
      path: languageNameOf(language, words.localePickerLanguageName) ?? own,
      detail: isSystem ? widget.messages.system ?? words.localePickerSystem : tag,
    );
  }

  /// The regions, with the names and the sequence of the language of the app. A region of the value that the app does not have is one
  /// of them.
  List<MonoSelectOption<String>> _regionOptions(BuildContext context, String region) {
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context);
    final codes = {...widget.regions, region};
    final key = (codes.join(' '), words, formats);
    if (key == _regionsKey) return _regions;
    _regionsKey = key;
    return _regions = [
      for (final code in codes) MonoSelectOption(value: code, label: words.phoneFieldCountryName(code)),
    ]..sort((a, b) => formats.compare(a.label, b.label));
  }

  void _clear() {
    _text.clear();
    _search
      ..type('')
      ..list.active = null;
  }

  void _enter() {
    final active = _search.active;
    if (active == null || !isEnabled) return;
    _choose(active);
    _panel.currentState?.tellSelected(active);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !isEnabled) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isAltPressed) return KeyEventResult.ignored;
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      if (event is KeyDownEvent) _enter();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      // With no query, the key is for the container, for example a dialog. The key that removed the query can still be down.
      if (_text.text.isEmpty) return event is KeyRepeatEvent ? KeyEventResult.handled : KeyEventResult.ignored;
      _clear();
      return KeyEventResult.handled;
    }
    if (keyboard.isShiftPressed) return KeyEventResult.ignored;
    final selected = _selectedOf(_choiceOf(value));
    final result = _search.onKey(event, start: _search.found.indexWhere((one) => one.option.value == selected));
    // The arrow keys never move the caret.
    final isArrow = key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.arrowUp;
    return isArrow ? KeyEventResult.handled : result;
  }

  // The look.

  @override
  Widget build(BuildContext context) {
    final geometry = LocalePickerGeometry(context.mono);
    final choice = _told = _choiceOf(value);
    return FieldGroup(
      onFocusChange: widget.onFocusChange,
      builder: (context, tell) {
        final languages = FieldPart(
          onFocusChange: (focused) => tell('languages', focused),
          child: _languageField(context, _selectedOf(choice)),
        );
        final formats = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: geometry.sectionGap,
          children: [
            _regionField(context, regionOf(choice)!, (focused) => tell('region', focused)),
            if (widget.preview) _Preview(choice: choice, currency: widget.currency, messages: widget.messages),
          ],
        );
        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 2 * geometry.columnMinWidth + geometry.columnGap;
            Widget part(Widget child) =>
                Flexible(flex: isWide ? 1 : 0, fit: isWide ? FlexFit.tight : FlexFit.loose, child: child);
            // One type of widget for the two layouts: the text and the focus stay when the window changes.
            return Flex(
              direction: isWide ? Axis.horizontal : Axis.vertical,
              mainAxisSize: isWide ? MainAxisSize.max : MainAxisSize.min,
              crossAxisAlignment: isWide ? CrossAxisAlignment.start : CrossAxisAlignment.stretch,
              spacing: isWide ? geometry.columnGap : geometry.sectionGap,
              children: [part(languages), part(formats)],
            );
          },
        );
      },
    );
  }

  Widget _regionField(BuildContext context, String region, ValueChanged<bool> onFocusChange) {
    final words = MonoLocalizations.of(context);
    return MonoSelect<String>(
      label: widget.messages.region ?? words.localePickerRegion,
      help: widget.messages.regionHelp ?? words.localePickerRegionHelp,
      options: _regionOptions(context, region),
      value: region,
      onChanged: (next) => _chooseRegion(next!),
      enabled: isEnabled,
      onFocusChange: onFocusChange,
    );
  }

  Widget _languageField(BuildContext context, Locale? selected) {
    final mono = context.mono;
    final geometry = LocalePickerGeometry(mono);
    final words = MonoLocalizations.of(context);
    final spoken = spokenField(
      context,
      label: label,
      enabled: isEnabled,
      error: shownError,
      disabledReason: widget.disabledReason,
    );
    return FieldFrame(
      label: label,
      enabled: isEnabled,
      error: shownError,
      disabledReason: widget.disabledReason,
      onLabelPressed: () => _entry.currentState?.requestKeyboard(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: geometry.listGap,
        children: [
          MouseRegion(
            onEnter: (_) => setState(() => _isHovered = true),
            onExit: (_) => setState(() => _isHovered = false),
            child: SpokenEntry(
              label: spoken.label,
              hint: spoken.hint,
              enabled: isEnabled,
              isInvalid: shownError != null,
              onTap: () => _entry.currentState?.requestKeyboard(),
              onFocus: fieldFocusNode.requestFocus,
              child: ListenableBuilder(
                listenable: fieldFocusNode,
                builder: (context, _) => SearchEntry(
                  entryKey: _entry,
                  controller: _text,
                  focusNode: fieldFocusNode,
                  autofocus: widget.autofocus,
                  placeholder: widget.messages.search ?? words.localePickerSearch,
                  enabled: isEnabled,
                  onChanged: _search.type,
                  onKeyEvent: _onKey,
                  onAction: _enter,
                  frame: (context, entry) => SearchBox(
                    focused: fieldFocusNode.hasFocus,
                    hovered: _isHovered,
                    invalid: shownError != null,
                    enabled: isEnabled,
                    child: entry,
                  ),
                ),
              ),
            ),
          ),
          Opacity(
            opacity: isEnabled ? 1 : mono.opacity.disabled,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: Border.all(color: mono.color.line, width: geometry.listLine),
                borderRadius: BorderRadius.circular(mono.radius.lg),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(mono.radius.lg),
                child: ColoredBox(
                  color: mono.color.surface,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: geometry.listHeight),
                    child: Padding(
                      padding: EdgeInsets.all(geometry.listLine),
                      child: SearchPanel<Locale>(
                        key: _panel,
                        search: _search,
                        source: 'locale-picker',
                        label: label,
                        isSelected: (language) => language == selected,
                        onChosen: _choose,
                        countText: widget.messages.count ?? words.localePickerCount,
                        emptyText: (_) => widget.messages.empty ?? words.localePickerEmpty,
                        isInPage: true,
                        enabled: isEnabled,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The formats of the two choices. The values are in the selected language.
class _Preview extends StatelessWidget {
  const _Preview({required this.choice, required this.currency, required this.messages});

  final Locale choice;
  final String? currency;
  final MonoLocalePickerMessages messages;

  static final DateTime _date = DateTime(2026, 11, 15, 18, 30);
  static const double _number = 1234567.5;
  static const double _amount = 1234.5;

  @override
  Widget build(BuildContext context) {
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context, locale: choice);
    final currency = this.currency;
    final day = formats.weekdays.where((weekday) => weekday.day == formats.firstDayOfWeek).first;
    MonoKeyValueItem sample(String label, String text) => MonoKeyValueItem.widget(
      label,
      DirectedText(
        text,
        locale: choice,
        align: isLargeText(context) ? TextAlign.start : TextAlign.end,
        style: textStyleOf(context, MonoTextSize.small, tabular: true, locale: choice),
      ),
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: messages.preview ?? words.localePickerPreview,
      child: MonoKeyValueList(
        items: [
          MonoKeyValueItem(messages.tag ?? words.localePickerTag, choice.toLanguageTag(), strong: true),
          sample(messages.date ?? words.localePickerDate, formats.date(_date, style: MonoDateStyle.long)),
          sample(messages.time ?? words.localePickerTime, formats.time(_date)),
          sample(messages.number ?? words.localePickerNumber, formats.number(_number)),
          if (currency != null)
            sample((messages.amount ?? words.localePickerAmount)(currency), formats.money(_amount, currency)),
          sample(messages.week ?? words.localePickerWeek, day.name),
        ],
      ),
    );
  }
}

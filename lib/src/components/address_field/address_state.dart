import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../base/field_group.dart';
import '../../base/field_value.dart';
import '../../base/in_view.dart';
import '../../l10n/localizations.dart';
import '../form/form_controller.dart';
import '../phone_field/phone_numbers.dart';
import 'address_field.dart';
import 'address_form.dart';
import 'address_format.dart';

/// Examines an address that is not in a `MonoForm`, and gives it its first value.
class MonoAddressFieldController {
  AddressState? _state;

  /// True when each necessary part has a value and each part is correct. An address that is not in the tree is not complete.
  bool get isComplete {
    final state = _state;
    return state != null && state.wrongOf(state.value).isEmpty;
  }

  /// Examines all parts. With an error, each part shows its error, a summary tells the names of the parts, and the focus goes to the
  /// first of them. It returns true when the address is correct or disabled.
  bool check() => _state?.check() ?? true;

  /// Brings the first address back and removes the errors.
  void reset() => _state?.reset();

  void _attach(AddressState state) {
    final before = _state;
    _state = state;
    assert(() {
      if (before == null || before == state) return true;
      // An address with a different key starts before the old one ends.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        assert(
          !before.mounted || before.widget.controller != this,
          'A MonoAddressFieldController can control only one address field.',
        );
      });
      return true;
    }());
  }

  void _detach(AddressState state) {
    if (_state == state) _state = null;
  }
}

/// The search for the address of a postal code. It is lost when it stops, when it fails, or when its answer is late.
class _Search {
  _Search(this.text);

  final String text;
  bool isRunning = true;
  bool isLost = false;

  /// Writes the answer into the parts. It can wait for the end of a press.
  VoidCallback? write;

  void stop() {
    if (!isRunning) return;
    isRunning = false;
    isLost = true;
  }
}

/// The logic of an address: the value, the values that each country keeps, the errors that show, the search for the address of a
/// postal code, the focus, and the reset.
abstract class AddressState extends State<MonoAddressField> with AutomaticKeepAliveClientMixin {
  /// The form of the parts.
  late final AddressParts parts = AddressParts(this);

  FormRegistry? _far;
  bool _hasStarted = false;
  String _home = '';

  // The value.

  late MonoAddressFieldValue _own;
  late MonoAddressFieldValue _first;

  /// The address that the app gave in the last reset. It is the first address from then on.
  MonoAddressFieldValue? _resetTo;
  bool _isResetting = false;

  /// The address that the app got in this frame.
  MonoAddressFieldValue? _given;

  /// The address of the last build, and the last one that the user made, with the corrections of the app.
  late MonoAddressFieldValue _shown;
  String? _told;

  /// True until the end of the frame in which the user changed the address: the app can correct it in its own function.
  bool _isAsked = false;
  bool _isComplete = true;

  /// The values and the location that each country keeps while the page is open.
  final Map<String, (MonoAddressFieldTexts, MonoAddressFieldLocation?)> _kept = {};

  /// The last name, phone number, and instructions. Each country that shows them has them.
  final Map<String, String> _personal = {};

  /// The number of the resets. A part that waits for the end of a press does nothing after a reset.
  int round = 0;

  /// The number of the phone fields. A new field starts with the country of the address.
  int phoneRound = 0;

  /// The number of the different addresses of the app. The location of the device is for one of them only.
  int source = 0;

  /// The phone field has a text that is not a complete number.
  bool get isPhonePartial => _isPhonePartial;
  bool _isPhonePartial = false;

  /// The address now, with its country.
  MonoAddressFieldValue get value => _full(_given ?? widget.value ?? _own);

  /// The format of the country. Null: the app has no format for the country of a saved address.
  MonoAddressFieldFormat? get format => _formatOf(value.country);

  MonoAddressFieldFormat? _formatOf(String country) =>
      widget.formats.where((format) => format.country == country).firstOrNull;

  /// True after a change of the user, until a reset.
  bool _isTouched = false;

  /// A lazy list keeps the row of an address that the user changed, also when the full form is this row.
  @override
  bool get wantKeepAlive => _isTouched && widget.value == null;

  /// An address with no country gets the region of the locale, or the first format. A country with no format stays: an address
  /// never gets a different country without the user.
  MonoAddressFieldValue _full(MonoAddressFieldValue address) => address.country.isNotEmpty
      ? address
      : MonoAddressFieldValue(
          country: (_formatOf(_home) ?? widget.formats.firstOrNull)?.country ?? _home,
          values: address.values,
          location: address.location,
        );

  static String _plain(MonoAddressFieldValue address) {
    final texts = [
      for (final MapEntry(:key, :value) in address.values.entries)
        if (value.isNotEmpty) '$key=$value',
    ]..sort();
    return [
      address.country,
      ...texts,
      address.location?.toMap(),
    ].join('|').toLowerCase().replaceAll(RegExp(r'\s+'), '');
  }

  @override
  void initState() {
    super.initState();
    PressWatch.hold();
    _own = widget.value ?? widget.initialValue ?? const MonoAddressFieldValue();
    _first = widget.initialValue ?? _own;
    widget.controller?._attach(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setHome();
    _join();
    if (_hasStarted) return _follow();
    _hasStarted = true;
    _shown = value;
    _isComplete = wrongOf(value).isEmpty;
  }

  @override
  void didUpdateWidget(MonoAddressField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach(this);
      widget.controller?._attach(this);
    }
    _given = null;
    _setHome();
    _join();
    if (oldWidget.initialValue != widget.initialValue) _resetTo = null;
    if (oldWidget.value != widget.value) {
      _own = widget.value ?? const MonoAddressFieldValue();
      if (_isResetting && _full(_own) != _full(_firstValue)) _resetTo = _own;
    }
    if (oldWidget.enabled && !widget.enabled) _stopSearches();
    _follow();
  }

  @override
  void dispose() {
    PressWatch.release();
    _far?.removeListener(_onFarForm);
    parts
      ..leave()
      ..dispose();
    widget.controller?._detach(this);
    _stopSearches();
    inside.dispose();
    super.dispose();
  }

  void _setHome() {
    assert(
      {for (final format in widget.formats) format.country}.length == widget.formats.length,
      'Two formats have the same country.',
    );
    assert(
      widget.formats.every(
        (format) => format.parts.every((one) => one.part != countryPart && one.part != locationPart),
      ),
      'A part cannot have the key "$countryPart" or "$locationPart": these are the names of the address field itself.',
    );
    assert(
      widget.formats.every((format) => {for (final one in format.parts) one.part}.length == format.parts.length),
      'Two parts of a format have the same key.',
    );
    _home = localeCountry(widget.locale ?? Localizations.maybeLocaleOf(context));
  }

  void _join() {
    final far = engineOf(widget.form);
    if (far != _far) {
      _far?.removeListener(_onFarForm);
      _far = far?..addListener(_onFarForm);
    }
    parts.form = far ?? FormScope.maybeOf(context);
  }

  void _onFarForm() {
    if (mounted) setState(() {});
  }

  /// Compares the address with the one of the last build. A different address of the app gets no value of the old one.
  void _follow() {
    final now = value;
    if (now != _shown) {
      _shown = now;
      final plain = _plain(now);
      if (_isAsked || plain == _told) {
        _told = plain;
      } else {
        _told = null;
        _forget();
        source++;
        // An answer for the old address is late.
        _stopSearches();
        _searches.clear();
        _entered.clear();
        if (_inside case final part?) _entered[part] = now.textOf(part);
        // The phone field follows a number of the app. With no number, a new field takes the place of the old one.
        _isPhonePartial = false;
        if (now.textOf(phonePart).isEmpty) phoneRound++;
        _isComplete = wrongOf(now).isEmpty;
      }
    }
    // The app can give a different format or a different location for the address of the user, or it can correct the text.
    if (_told != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _told != null) _tellComplete();
      });
    }
  }

  void _forget() {
    _kept.clear();
    _personal.clear();
  }

  /// The parts that are different in two addresses.
  static Set<String> _changes(MonoAddressFieldValue before, MonoAddressFieldValue next) => {
    if (next.country != before.country) countryPart,
    if (next.location != before.location) locationPart,
    for (final part in {...before.values.keys, ...next.values.keys})
      if (next.textOf(part) != before.textOf(part)) part,
  };

  /// Tells the app a change of the user.
  void _tell(MonoAddressFieldValue next, {bool isReset = false}) {
    final before = value;
    final changes = isReset ? const <String>{} : _changes(before, next);
    parts.tellStart(changes);
    _isTouched = !isReset;
    updateKeepAlive();
    setState(() {
      _given = next;
      _own = next;
      _told = _plain(next);
      _isAsked = true;
      if (widget.value == null) _shown = next;
    });
    WidgetsBinding.instance
      ..scheduleFrameCallback((_) => _given = null)
      ..addPostFrameCallback((_) => _isAsked = false);
    if (next != before) widget.onChanged?.call(next);
    if (!mounted) return;
    _tellComplete();
    parts.tellChange(changes);
  }

  void _tellComplete() {
    final now = wrongOf(value).isEmpty;
    if (now == _isComplete) return;
    _isComplete = now;
    widget.onCompleteChanged?.call(now);
  }

  // The changes.

  /// The user selected a country.
  void changeCountry(String country) {
    final before = value;
    if (!widget.enabled || country == before.country) return;
    // An autofill gives more than one text in a frame, and the country can be the last one. Its texts are for the new country.
    final MonoAddressFieldValue(values: old, location: place) = _together.isEmpty ? before : _frameStart;
    _kept[before.country] = (old, place);
    if (before.textOf(phonePart).isEmpty && !_isPhonePartial) phoneRound++;
    // An empty text also counts: the user removed the name.
    for (final part in {
      ...before.values.keys,
      for (final one in _formatOf(before.country)?.parts ?? const <MonoAddressFieldPart>[]) one.part,
    }.where(isPersonal)) {
      _personal[part] = before.textOf(part);
    }
    _stopSearches();
    final format = _formatOf(country);
    final (values, location) = _kept[country] ?? (const <String, String>{}, null);
    final news = {..._personal, for (final part in _together) part: before.textOf(part)}
      ..removeWhere((part, text) => text.isEmpty || format?.partOf(part) == null);
    _tell(
      MonoAddressFieldValue(
        country: country,
        values: {
          for (final MapEntry(:key, :value) in values.entries)
            if (!isPersonal(key)) key: value,
          ...news,
        },
        location: location,
      ),
    );
  }

  /// The user changed the location.
  void changeLocation(MonoAddressFieldLocation? location) {
    if (!widget.enabled || location == value.location) return;
    final MonoAddressFieldValue(:country, :values) = value;
    _tell(MonoAddressFieldValue(country: country, values: values, location: location));
  }

  /// The parts that changed in this frame. A person changes one part in a frame. An autofill changes more: its city is of its
  /// region.
  final Set<String> _together = {};

  /// The address before the first of these changes.
  MonoAddressFieldValue _frameStart = const MonoAddressFieldValue();

  /// The part that the user edits now: from a change with the focus in it, until the focus goes out of it.
  String? _edited;

  /// The user changed the text of a part.
  void changePart(String part, String text) {
    final before = value;
    if (!widget.enabled || text == before.textOf(part)) return;
    // An answer for the old text is late.
    _searches[_searchKey(part)]?.stop();
    // A press on a suggestion, or an autofill, can change a part that does not have the focus.
    if (_inside == part) {
      _edited = part;
    } else {
      _entered[part] = before.textOf(part);
    }
    if (_together.isEmpty) {
      _frameStart = before;
      _afterFrame(_endFrame);
    }
    _together.add(part);
    _tell(_withTexts(before, {part: text}, _together.contains));
  }

  /// A postal code of an autofill has no end of an edit, thus its search starts now.
  void _endFrame() {
    final came = {..._together};
    _together.clear();
    if (!mounted) return;
    for (final part in came) {
      if (part != _inside) search(part, came: came);
    }
  }

  /// The address with new texts: a new region removes the city, the parts that the city clears, and the area of the old region. A
  /// text that [came] with the region stays.
  MonoAddressFieldValue _withTexts(
    MonoAddressFieldValue address,
    MonoAddressFieldTexts news,
    bool Function(String part) came,
  ) {
    final format = _formatOf(address.country);
    final gone = <String>{};
    void clear(String part) {
      for (final other in format?.partOf(part)?.clears ?? const <String>[]) {
        if (!came(other) && gone.add(other)) clear(other);
      }
    }

    news.keys.forEach(clear);
    final values = {...address.values, ...news}..removeWhere((part, _) => gone.contains(part));
    // The error of a removed text goes away. When the form was sent with it, it stays: the part has no value now.
    _visible.removeWhere((part) => gone.contains(part) && address.textOf(part).isNotEmpty && !_sent.contains(part));
    final next = MonoAddressFieldValue(country: address.country, values: values);
    bool has(String area, MonoAddressFieldTexts of) => _areasOf(of).any((one) => one.value == area);
    final isOld = switch (address.location) {
      // The app can load its areas later: then the list is empty, and the area stays.
      MonoAddressFieldArea(:final area) =>
        next.textOf(regionPart) != address.textOf(regionPart) || (has(area, address.values) && !has(area, values)),
      _ => false,
    };
    return isOld ? next : MonoAddressFieldValue(country: address.country, values: values, location: address.location);
  }

  /// The phone field tells it before its value.
  void setPhonePartial(bool isPartial) {
    if (isPartial == _isPhonePartial) return;
    setState(() => _isPhonePartial = isPartial);
    scheduleMicrotask(() {
      if (!mounted) return;
      // A saved number that is not complete is from the app: it gets no message about its own address.
      value.textOf(phonePart).isEmpty ? _tellComplete() : _isComplete = wrongOf(value).isEmpty;
    });
  }

  // The search for the address of a postal code.

  /// The text of each part when the focus came into it.
  final Map<String, String> _entered = {};
  final Map<String, _Search> _searches = {};

  String _searchKey(String part) => '${value.country} $part';

  void _stopSearches() {
    for (final search in _searches.values) {
      search.stop();
    }
  }

  /// Finds the texts of the other parts from the text of [part]. The texts that [came] together with it stay.
  void search(String part, {Set<String> came = const {}}) {
    final MonoAddressFieldValue(:country, :values) = value;
    final spec = _formatOf(country)?.partOf(part);
    final fill = spec?.fill;
    final text = value.textOf(part).trim();
    if (fill == null || !widget.enabled || text.isEmpty || _isWrong(spec!, value)) return;
    // A text that the user did not change starts no search: the other parts can have the texts of the user. A search that was
    // lost starts again.
    final before = _searches[_searchKey(part)];
    final isAgain = before != null && before.isLost && before.text == text;
    if (text == _entered[part]?.trim() && !isAgain) return;
    _entered[part] = text;
    before?.stop();
    final run = _searches[_searchKey(part)] = _Search(text);
    Future.sync(() => fill(text)).then<void>((answer) {
      run.write = () {
        if (!run.isRunning || !mounted) return;
        run.isRunning = false;
        final now = value;
        final found = answer ?? const <String, String>{};
        // The text that the user typed during the search stays.
        bool isTyped(String other) =>
            now.textOf(other) != (values[other] ?? '') || (came.contains(other) && now.textOf(other).isNotEmpty);
        final news = {
          for (final MapEntry(:key, :value) in found.entries)
            if (!isTyped(key) && value != now.textOf(key)) key: value,
        };
        if (news.isEmpty) return;
        _tell(_withTexts(now, news, (other) => found.containsKey(other) || isTyped(other)));
      };
      // The errors of the found parts go away, and the parts below them move. During a press, the pressed button must not move.
      afterPress(run.write!);
    }, onError: (Object _) => run.stop()); // The user types the texts: a search that fails is not an error of the user.
  }

  /// An answer that waits for the end of a press comes before a check.
  void _writeAnswers() {
    for (final search in _searches.values) {
      search.write?.call();
    }
  }

  // The errors.

  String _errorsCountry = '';

  /// The parts that show their own error.
  final Set<String> _visible = {};

  /// The parts that show an error now.
  Set<String> get partsWithError => {..._visible};

  /// The form was sent with the error of these parts.
  final Set<String> _sent = {};

  /// The address shows its own summary.
  bool _hasSummary = false;

  /// The parts with an error of the app that the user corrects now.
  final Set<String> _corrects = {};

  /// The parts in the summary.
  List<String> summary = const [];
  bool _summaryWaits = false;

  List<MonoAddressFieldOption> _areasOf(MonoAddressFieldTexts values) =>
      widget.location?.areas?.call(values) ?? const [];

  /// True: the address can have a location. With no pin, a region with no areas has none.
  bool hasLocation(MonoAddressFieldValue address) {
    final spec = widget.location;
    if (spec == null) return false;
    return spec.pin != false || address.location != null || _areasOf(address.values).isNotEmpty;
  }

  String? _textError(MonoAddressFieldPart part, MonoAddressFieldValue address) {
    final text = address.textOf(part.part).trim();
    if (text.isNotEmpty) return part.validator?.call(text, address.values);
    if (part.optional) return null;
    final words = MonoLocalizations.of(context);
    return part.missing ?? (part.options == null ? words.addressFieldMissingText : words.addressFieldMissingOption);
  }

  bool _isWrong(MonoAddressFieldPart part, MonoAddressFieldValue address) {
    if (_textError(part, address) != null) return true;
    if (part.part != phonePart) return false;
    final number = address.textOf(phonePart);
    return _isPhonePartial || (number.isNotEmpty && parsePhone(number, address.country) == null);
  }

  /// The parts of [address] with an error, in the sequence of the country.
  List<String> wrongOf(MonoAddressFieldValue address) {
    final format = _formatOf(address.country);
    final needsLocation = (widget.location?.isRequired ?? false) && address.location == null && hasLocation(address);
    return [
      if (format == null) countryPart,
      for (final part in format?.parts ?? const <MonoAddressFieldPart>[])
        if (_isWrong(part, address)) part.part,
      if (needsLocation) locationPart,
    ];
  }

  String? _ownErrorOf(String part) {
    if (!_visible.contains(part)) return null;
    final words = MonoLocalizations.of(context);
    if (part == countryPart) return format == null ? words.addressFieldMissingOption : null;
    if (part == locationPart) return wrongOf(value).contains(part) ? words.addressFieldMissingLocation : null;
    // The phone field tells by itself that its number is not complete.
    if (part == phonePart && _isPhonePartial) return null;
    final spec = format?.partOf(part);
    return spec == null ? null : _textError(spec, value);
  }

  /// The error that the part shows: its own one, then the one of the app, then the one of the server.
  String? errorOf(String part) {
    if (!widget.enabled) return null;
    final own = _ownErrorOf(part);
    if (own != null) return own;
    // The user corrected the error of the part. No new error shows at a key.
    if (_corrects.contains(part) && _edited == part) return null;
    final name = nameOf(part);
    return widget.errors[part] ?? (name == null ? null : parts.form?.serverErrorOf(name));
  }

  /// The name of a part in the data of the form, for example `delivery.city`.
  String? nameOf(String part) => widget.name == null ? null : '${widget.name}.$part';

  /// The label of a part.
  String labelOf(String part) => switch (part) {
    countryPart => MonoLocalizations.of(context).addressFieldCountry,
    locationPart => widget.location?.label ?? part,
    _ => format?.partOf(part)?.label ?? part,
  };

  /// The value of a part in the data of the form.
  Object? formValueOf(String part) => switch (part) {
    countryPart => value.country,
    locationPart => value.location?.toMap(),
    _ => value.textOf(part),
  };

  /// Removes the errors that are correct now. The parts of a different country are new, thus they show no error. The build calls it.
  void reviewErrors() {
    final now = value;
    // The app has no field for an address of a country with no format. A form still gets its texts.
    parts.keep(format == null ? now.values.keys : const []);
    if (_errorsCountry != now.country) {
      _errorsCountry = now.country;
      _visible.clear();
      _sent.clear();
    }
    final wrong = wrongOf(now);
    _visible.retainAll(wrong);
    _sent.retainAll(wrong);
    for (final part in [countryPart, for (final one in format?.parts ?? const <MonoAddressFieldPart>[]) one.part]) {
      final own = _ownErrorOf(part) != null;
      final waits = !own && _corrects.contains(part) && _edited == part;
      own || waits ? _corrects.add(part) : _corrects.remove(part);
    }
    if (_sent.isEmpty) _hasSummary = false;
    final next = _hasSummary && widget.enabled ? wrong.where(_sent.contains).toList() : const <String>[];
    if (!PressWatch.isDown) {
      summary = next;
    } else if (next.length != summary.length && !_summaryWaits) {
      // The summary moves the parts, thus its change also waits for the end of a press.
      _summaryWaits = true;
      afterPress(() {
        _summaryWaits = false;
        if (mounted) setState(() {});
      });
    }
  }

  /// Examines one part. The form calls it when the focus goes out of the part, and when it sends its data.
  bool checkPart(String part) {
    if (!widget.enabled) return true;
    _writeAnswers();
    final isWrong = wrongOf(value).contains(part);
    if (isWrong) {
      setState(() {
        _edited = null;
        _visible.add(part);
        if (parts.form?.isQuiet ?? false) _sent.add(part);
      });
      if (part == phonePart) parts.fieldOf(part)?.check();
    }
    return !isWrong && errorOf(part) == null;
  }

  /// Examines the full address, shows the summary, and moves the focus to the first part with an error.
  bool check() {
    if (!widget.enabled) return true;
    _writeAnswers();
    final names = wrongOf(value);
    if (names.isEmpty) return true;
    parts.isChecking = true;
    setState(() {
      _edited = null;
      _errorsCountry = value.country;
      _visible.addAll(names);
      _sent.addAll(names);
      _hasSummary = parts.form == null;
    });
    if (names.contains(phonePart)) parts.fieldOf(phonePart)?.check();
    // The summary moves the parts down, thus it shows before the focus moves.
    _afterFrame(() {
      parts.isChecking = false;
      if (!mounted) return;
      final first = parts.fieldOf(names.first);
      if (first == null) return;
      first.takeFocus();
      scheduleMicrotask(() {
        if (first.context.mounted) unawaited(bringIntoView(first.context, animate: false));
      });
    });
    return false;
  }

  // The focus.

  /// The part with the focus, also while the focus is in its list.
  final ValueNotifier<String?> inside = ValueNotifier(null);
  String? get _inside => inside.value;
  set _inside(String? part) => inside.value = part;

  /// The function of the group. The build gives it.
  FieldPartFocus? tellGroup;

  /// The focus came into [part], or it went out of it.
  void onPartFocus(String part, bool focused) {
    tellGroup?.call(part, focused);
    if (focused) {
      _entered[part] = value.textOf(part);
      _inside = part;
      return;
    }
    // A part with a list tells its end after the list is closed. The focus can already be in a different part.
    if (_inside == part) _inside = null;
    search(part);
    final before = round;
    // The press can be on the button that resets the form, thus the check comes after the frame. A press on an action that sends
    // the form with no check, for example for a draft, shows no new error.
    afterPress(() {
      if (!parts.skipsCheck) _afterFrame(() => _examine(part, before));
    });
  }

  /// The error of one part shows after the focus goes out of it.
  void _examine(String part, int before) {
    // The press was on the label of the part, and the focus is in the part again.
    if (!mounted || before != round || _inside == part) return;
    if (_edited == part) setState(() => _edited = null);
    if (!widget.enabled || _visible.contains(part) || !wrongOf(value).contains(part)) return;
    setState(() => _visible.add(part));
  }

  /// A part with the focus went away, for example because the app gave a different country. The focus goes to the same part of the
  /// new country, or to the country.
  void onPartGone(String part) {
    // A number that is not complete goes away with its field.
    if (part == phonePart && _isPhonePartial && parts.fieldOf(phonePart) == null) {
      _isPhonePartial = false;
      _afterFrame(() {
        if (mounted) _tellComplete();
      });
    }
    if (_inside != part || !mounted) return;
    _afterFrame(() {
      if (!mounted) return;
      final focused = FocusManager.instance.primaryFocus;
      if (focused == null || focused is FocusScopeNode || focused.context == null) {
        (parts.fieldOf(part) ?? parts.fieldOf(countryPart))?.takeFocus();
      }
      if (parts.fieldOf(part) != null) return;
      if (_inside == part) _inside = null;
      // The message of the new part comes first: the focus did not go out of the address.
      _afterFrame(() => tellGroup?.call(part, false));
    });
  }

  // The reset.

  MonoAddressFieldValue get _firstValue => _resetTo ?? widget.initialValue ?? _first;

  /// Brings the first address back, with no error, no moment, and no value that a country kept. Each part calls it for the reset of the
  /// form, and only the first call counts.
  void reset() {
    if (_isResetting) return;
    _isResetting = true;
    _afterFrame(() => _isResetting = false);
    _stopSearches();
    _searches.clear();
    _entered.clear();
    _forget();
    _visible.clear();
    _sent.clear();
    _corrects.clear();
    _hasSummary = false;
    _edited = null;
    _isPhonePartial = false;
    round++;
    phoneRound++;
    _tell(_full(_firstValue), isReset: true);
  }

  static void _afterFrame(VoidCallback work) => WidgetsBinding.instance
    ..addPostFrameCallback((_) => work())
    ..ensureVisualUpdate();
}

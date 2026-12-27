import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/anchored_surface.dart';
import '../../base/clock.dart';
import '../../base/directed_part.dart';
import '../../base/field_surface.dart';
import '../../base/last_input.dart';
import '../../base/spoken.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../form/form_controller.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../l10n/scripts.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../bottom_sheet/sheet_header.dart';
import '../bottom_sheet/sheet_route.dart';
import '../combobox/search_box.dart';
import '../text_field/entry_field.dart';
import '../text_field/entry_format.dart';
import 'calendar.dart';
import 'date_texts.dart';
import 'mono_calendar.dart';
import 'mono_date.dart';
import 'surface_way.dart';

export 'mono_calendar.dart';
export 'mono_date.dart' show MonoDate;

/// A field for one date. The user types it, or selects it in a calendar.
///
/// The value is a [MonoDate], which has no time and no time zone. The form gets this value, and in JSON it is a text in ISO 8601, for
/// example 2026-10-27. The field shows it in the language of the app: 27 Oct 2026.
///
/// On a phone, the calendar opens in a bottom sheet, or the app opens the picker of the system with [systemPicker]. The user can also
/// type the date. This is the short way to a date that is many years away, for example a date of birth. In the calendar, the keys
/// Page Up and Page Down go to the previous and the next month, and together with Shift to the previous and the next year.
///
/// ```dart
/// MonoDatePicker(
///   label: 'Delivery date',
///   help: 'Monday to Friday',
///   min: MonoDate.today(),
///   isDateUnavailable: (date) => date.weekday > DateTime.friday,
///   value: _date,
///   onChanged: (date) => setState(() => _date = date),
/// )
/// ```
///
/// A text that is not a date, or a date that is not permitted, gives null. The text then stays, and the error tells the correction.
class MonoDatePicker extends StatefulWidget {
  /// Makes a field for one date.
  const MonoDatePicker({
    super.key,
    required this.label,
    this.value,
    this.initialValue,
    this.onChanged,
    this.min,
    this.max,
    this.isDateUnavailable,
    this.today,
    this.locale,
    this.firstDay,
    this.calendar = MonoCalendar.gregorian,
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
    this.systemPicker,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
    this.onOpenChanged,
  }) : assert(
         firstDay == null || (firstDay >= DateTime.monday && firstDay <= DateTime.sunday),
         'firstDay is from DateTime.monday to DateTime.sunday',
       );

  /// The label above the field.
  final String label;

  /// The date of the app. Null: the field keeps its own date. A change from a date to null empties the field.
  final MonoDate? value;

  /// The date at the start and after a reset of the form.
  final MonoDate? initialValue;

  /// Called one time for each change of the date. A text that is not a permitted date gives null.
  final ValueChanged<MonoDate?>? onChanged;

  /// The first permitted day.
  ///
  /// A date of the app before this day stays, and the form sends it. But when the app moves the limit past the date, or when the user
  /// selected the date, the form does not send, and the field shows an error.
  final MonoDate? min;

  /// The last permitted day. The rule of [min] is also the rule here.
  final MonoDate? max;

  /// Tells that a day between the limits is not available, for example a public holiday.
  final bool Function(MonoDate date)? isDateUnavailable;

  /// The current day. The default is the day on the clock of the device.
  final MonoDate? today;

  /// The locale of the names, of the digits, of the week, and of the direction of the calendar. The default is the locale of the app.
  final Locale? locale;

  /// The first day of the week, from [DateTime.monday] to [DateTime.sunday]. The default comes from the locale.
  final int? firstDay;

  /// The calendar of the months and of the years. The value stays the same.
  final MonoCalendar calendar;

  /// The text of the empty field. The default is the sequence of a date in the locale: DD/MM/YYYY.
  final String? placeholder;

  /// One line below the field.
  final String? help;

  /// The problem and its correction. It replaces [help]. It does not show with a text that is not a date, because it is about the last
  /// date.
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

  /// Examines the date at the end of the edit and when the form sends its data. A text is the error. The field examines its limits by
  /// itself.
  final String? Function(MonoDate? value)? validator;

  /// The name in the data of the form.
  final String? name;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// The data for the autofill of the system, for example [AutofillHints.birthday].
  final Iterable<String>? autofillHints;

  /// The action key of the keyboard.
  final TextInputAction? textInputAction;

  /// Called for Enter and for the action key of the keyboard.
  final ValueChanged<MonoDate?>? onSubmitted;

  /// Opens the date picker of the system on a phone and on a tablet. Null: the calendar of the package opens.
  ///
  /// It gets the date of now and the two limits, and it gives the new date, or null for no change. The field examines the new date: a
  /// date that is not permitted stays as a text, with its error.
  ///
  /// The app connects the picker, for example with a channel. Its code for Android opens a `DatePickerDialog`, its code for iOS shows a
  /// `UIDatePicker`, and each one answers with a date in ISO 8601:
  ///
  /// ```dart
  /// systemPicker: (context, value, min, max) async {
  ///   final text = await const MethodChannel('shop/dates').invokeMethod<String>('pick', {
  ///     'value': '${value ?? MonoDate.today()}',
  ///     'min': min?.toString(),
  ///     'max': max?.toString(),
  ///   });
  ///   return text == null ? null : MonoDate.tryParse(text);
  /// }
  /// ```
  final Future<MonoDate?> Function(BuildContext context, MonoDate? value, MonoDate? min, MonoDate? max)? systemPicker;

  /// The focus of the text.
  final FocusNode? focusNode;

  /// True gives the focus to the text at the start. The calendar stays closed.
  final bool autofocus;

  /// Called when the focus comes into the field or its calendar, and when it goes out of the two.
  final ValueChanged<bool>? onFocusChange;

  /// Called when the calendar or the picker of the system opens and when it closes.
  ///
  /// It also tells the close when the app removes the field while the calendar is open, for example together with its page.
  final ValueChanged<bool>? onOpenChanged;

  @override
  State<MonoDatePicker> createState() => _MonoDatePickerState();
}

class _MonoDatePickerState extends State<MonoDatePicker> {
  final GlobalKey<EntryFieldState<MonoDate?>> _entry = GlobalKey<EntryFieldState<MonoDate?>>();
  final MonoOverlayController _surface = MonoOverlayController();
  final FocusNode _buttonNode = FocusNode(debugLabel: 'open the calendar');
  final FocusNode _daysNode = FocusNode(debugLabel: 'days');
  final ValueNotifier<bool> _focus = ValueNotifier(false);
  FocusNode? _ownNode;
  late DateTexts _texts;
  late _DateFormat _format;

  /// The text of the user, until the field writes a date.
  String _text = '';

  /// The edit of the text did not end.
  bool _isTyping = false;

  /// The text is not a permitted date, thus the error of the app is not about it.
  bool _isWrong = false;

  /// The last date that the user gave to the app, also with a text. The app can take it or keep its own date.
  MonoDate? _last;

  /// True: the date comes from the user, and not from the app.
  bool _isOfUser = false;

  /// True: the app moved a limit past the date.
  bool _isPassed = false;
  final LimitMemory _memory = LimitMemory();

  /// The first day of the month in the calendar.
  late MonoDate _view;

  /// True: the focus goes back to the button. With a finger, a focus in the text opens the keyboard.
  bool _returnsToButton = false;

  /// The picker of the system is open.
  bool _isPicking = false;

  FocusNode get _textNode => widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: widget.label));

  /// The date of the field. Null: the field is empty, or its text is not a permitted date.
  MonoDate? get _date {
    final entry = _entry.currentState;
    return entry == null ? widget.value ?? widget.initialValue : entry.value;
  }

  static DateLimits _limitsOf(MonoDatePicker widget) => DateLimits(
    min: widget.min,
    max: widget.max,
    isAvailable: switch (widget.isDateUnavailable) {
      final isUnavailable? => (date) => !isUnavailable(date),
      null => null,
    },
  );
  DateLimits get _limits => _limitsOf(widget);

  @override
  void initState() {
    super.initState();
    LastInput.instance.hold();
    _surface.addListener(_onSurface);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setTexts();
  }

  @override
  void didUpdateWidget(MonoDatePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    _setTexts();
    // The app gives the date of the user back. After the user left a wrong text, null is a change of the app: it empties the field.
    final isAnswer = _isOfUser && widget.value == _last && !(_isWrong && !_isTyping);
    if (widget.value != oldWidget.value && !isAnswer) {
      _takeDateOfApp();
      _show(widget.value);
    } else {
      // A disabled field shows no error, thus it shows the date of the app and not a wrong text.
      if (!widget.enabled && _isWrong && _date != null) _takeDateOfApp();
      _followLimits(oldWidget);
    }
    if (!widget.enabled && _surface.isOpen) WidgetsBinding.instance.addPostFrameCallback((_) => _surface.close());
  }

  @override
  void dispose() {
    LastInput.instance.release();
    _surface.dispose();
    _buttonNode.dispose();
    _daysNode.dispose();
    _focus.dispose();
    _ownNode?.dispose();
    super.dispose();
  }

  bool _hasTexts = false;

  void _setTexts() {
    final next = DateTexts(
      MonoFormats.of(context, locale: widget.locale),
      calendar: widget.calendar,
      firstDay: widget.firstDay,
    );
    if (_hasTexts && next == _texts) return;
    _hasTexts = true;
    _texts = next;
    _format = _DateFormat(this, next);
  }

  // The date and its limits.

  void _takeDateOfApp() {
    _isOfUser = false;
    _isPassed = false;
    _memory.forget();
    _text = '';
    _isWrong = false;
  }

  /// The date of a text. A date that is not permitted is no value.
  MonoDate? _read(String text) => switch (_texts.parse(text)) {
    final date? when _limits.permits(date) => date,
    _ => null,
  };

  /// New limits can permit the text of the user, or refuse it. A date at rest stays: the form then examines it.
  void _followLimits(MonoDatePicker old) {
    if (_text.trim().isNotEmpty) {
      // The app knows the date of the text already, and it can keep its own date.
      if (_read(_text) == _last || !widget.enabled) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _text.trim().isEmpty || !widget.enabled) return;
        _setWrong();
        _last = _read(_text);
        _entry.currentState?.readAgain();
        // At rest, the field writes the date in the place of the text.
        if (!_isTyping && !_isWrong) _text = '';
      });
      return;
    }
    final date = _date;
    if (date == null) return;
    final before = _limitsOf(old);
    _isPassed = _memory.follow(date, before, _limits);
    final isSame = old.min == widget.min && old.max == widget.max && _limits.permits(date) == before.permits(date);
    if (isSame && old.enabled == widget.enabled) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final entry = _entry.currentState;
      // An error on the screen tells the day of the new limit. A new error waits for the form.
      entry?.shownError == null ? entry?.examineAgain() : entry?.check();
    });
  }

  void _setWrong() {
    final isWrong = _text.trim().isNotEmpty && _read(_text) == null;
    if (isWrong != _isWrong) setState(() => _isWrong = isWrong);
  }

  /// The text of the user changed.
  void _onText(String text) {
    _text = text;
    _isTyping = true;
    _last = _read(text);
    _isOfUser = true;
    _isPassed = false;
    _setWrong();
  }

  /// The end of the edit. A text that is not a permitted date stays, because the user must correct it.
  void _onLeave() {
    _isTyping = false;
    if (!_isWrong) _text = '';
  }

  void _onChanged(MonoDate? date) {
    _last = date;
    _show(date);
    widget.onChanged?.call(date);
  }

  String? _validate(MonoDate? date) {
    final isOfUser = _isOfUser && date == _last;
    if (date != null && (isOfUser || _isPassed) && !_limits.permits(date)) return _wrongText(context, date);
    return widget.validator?.call(date);
  }

  String _wrongText(BuildContext context, MonoDate? date) {
    final words = MonoLocalizations.of(context);
    return switch (date) {
      null => words.datePickerNotDate(_sequence(words)),
      final date when widget.min != null && date < widget.min! => words.datePickerTooEarly(_texts.date(widget.min!)),
      final date when widget.max != null && date > widget.max! => words.datePickerTooLate(_texts.date(widget.max!)),
      _ => words.datePickerNotAvailable,
    };
  }

  String _sequence(MonoLocalizations words) => _texts.pattern((
    day: words.datePickerDayLetters,
    month: words.datePickerMonthLetters,
    year: words.datePickerYearLetters,
  ));

  // The calendar.

  void _open() {
    if (!widget.enabled || _surface.isOpen) return;
    _returnsToButton = LastInput.instance.value == InputKind.touch;
    // The text gives the focus away, thus the keyboard closes.
    if (_returnsToButton) _buttonNode.requestFocus();
    // A narrow window of a computer has a sheet, but a computer has no picker of the system.
    if (widget.systemPicker != null && context.mono.density == MonoDensity.touch) return unawaited(_pick());
    _view = _texts.startOfMonth(_date ?? _limits.clamp(widget.today ?? MonoDate.today()));
    _surface.open();
  }

  /// The open calendar shows the month of a new date. The date can come from the text, from the app, or from a reset of the form.
  void _show(MonoDate? date) {
    if (date != null && _surface.isOpen) _view = _texts.startOfMonth(date);
  }

  Future<void> _pick() async {
    if (_isPicking) return;
    _isPicking = true;
    await showSystemPicker(
      this,
      source: 'date-picker',
      onOpenChanged: () => widget.onOpenChanged,
      pick: () async {
        final date = await widget.systemPicker!(context, _date, widget.min, widget.max);
        if (date != null && mounted && widget.enabled) _limits.permits(date) ? _takeDateOfUser(date) : _refuse(date);
      },
    ).whenComplete(() => _isPicking = false);
  }

  /// The picker of the system gave a date that is not permitted. It stays as a typed text, and the error tells the correction.
  void _refuse(MonoDate date) {
    final text = _texts.date(date);
    _onText(text);
    _entry.currentState?.readAgain(text);
    // The app gives its answer in this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => _entry.currentState?.check());
  }

  void _onSurface() => setState(() {});

  void _onFocus(bool focused) {
    // A press on a different control takes the focus out of an open calendar.
    if (!focused) _surface.close();
    _focus.value = focused;
    widget.onFocusChange?.call(focused);
  }

  void _select(MonoDate date) {
    if (!widget.enabled || !_surface.isOpen) return;
    _takeDateOfUser(date);
    _surface.close();
  }

  void _takeDateOfUser(MonoDate date) {
    emitMoment(context, MonoMoment.select, source: 'date-picker');
    setState(() {
      _text = '';
      _isWrong = false;
    });
    _isOfUser = true;
    _isPassed = false;
    _last = date;
    void give() => _entry.currentState?.choose(date);
    // The app can open a dialog for the new date. The field must have the focus before that, thus it gets it back at the end.
    _surface.isOpen && MonoWindow.of(context).opensSheets ? afterFocusMoves(give) : give();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is KeyUpEvent || event.logicalKey != LogicalKeyboardKey.arrowDown || !widget.enabled) {
      return KeyEventResult.ignored;
    }
    if (keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isShiftPressed) return KeyEventResult.ignored;
    _open();
    return KeyEventResult.handled;
  }

  /// The user can type the month as a word. The keyboard for a date has letters only on iOS.
  TextInputType get _keyboard => widget.calendar.hasMonthNumbers && defaultTargetPlatform == TargetPlatform.iOS
      ? TextInputType.datetime
      : TextInputType.text;

  @override
  Widget build(BuildContext context) {
    _limits.examine(widget.label);
    final mono = context.mono;
    final geometry = DatePickerGeometry(mono);
    final words = MonoLocalizations.of(context);
    return EntryField<MonoDate?>(
      key: _entry,
      source: 'date-picker',
      label: widget.label,
      format: _format,
      empty: null,
      value: widget.value,
      initialValue: widget.initialValue,
      onChanged: _onChanged,
      focusNode: _textNode,
      autofocus: widget.autofocus,
      focusSource: _focus,
      optional: widget.optional,
      optionalLabel: widget.optionalLabel,
      help: widget.help,
      error: _isWrong ? null : widget.error,
      disabledReason: widget.disabledReason,
      enabled: widget.enabled,
      isRequired: widget.isRequired,
      name: widget.name,
      form: widget.form,
      validator: _validate,
      isUnchecked: widget.isRequired && widget.validator == null,
      onSubmitted: widget.onSubmitted,
      placeholder: widget.placeholder ?? _sequence(words),
      valueLocale: _texts.locale,
      staysAtStart: true,
      isTabular: true,
      wraps: true,
      keyboardType: _keyboard,
      textInputAction: widget.textInputAction,
      autocorrect: false,
      autofillHints: widget.autofillHints,
      start: MonoIcon(MonoIcons.calendar, color: mono.color.fg2),
      end: SearchBoxButton(
        source: 'date-picker',
        icon: MonoIcons.chevron,
        // A page can have two fields with a calendar.
        name: joinSpoken(context, [words.datePickerOpen, widget.label])!,
        tip: words.datePickerOpen,
        takesFocus: true,
        focusNode: _buttonNode,
        expanded: _surface.isOpen,
        onPressed: !widget.enabled
            ? null
            : _surface.isOpen
            ? _surface.close
            : _open,
      ),
      insets: (start: geometry.fieldPadding, gap: geometry.fieldIconGap, end: geometry.fieldEnd),
      boxBuilder: (context, box) => FieldSurface(
        field: this,
        controller: _surface,
        source: 'date-picker',
        label: widget.label,
        fieldNode: _returnsToButton ? _buttonNode : _textNode,
        initialFocusNode: _daysNode,
        gap: geometry.popupGap,
        onOpenChanged: widget.onOpenChanged,
        onFocusChange: _onFocus,
        surface: (context) => Semantics(
          container: true,
          explicitChildNodes: true,
          scopesRoute: true,
          namesRoute: true,
          role: SemanticsRole.dialog,
          label: widget.label,
          child: SurfaceWay(
            onLeave: _leaveCalendar,
            child: SingleChildScrollView(
              primary: false,
              padding: EdgeInsets.fromLTRB(
                geometry.calendarPaddingInline,
                geometry.calendarPaddingTop,
                geometry.calendarPaddingInline,
                geometry.calendarPaddingBottom,
              ),
              child: _calendar(context),
            ),
          ),
        ),
        sheet: (context) => SheetParts(
          header: SheetHeader(title: widget.label, closeLabel: words.commonClose, onClose: _surface.close),
          content: Center(heightFactor: 1, child: _calendar(context)),
        ),
        builder: (context, _) =>
            Focus(canRequestFocus: false, skipTraversal: true, includeSemantics: false, onKeyEvent: _onKey, child: box),
      ),
    );
  }

  void _leaveCalendar({required bool forward}) =>
      forward ? leaveByTab(_surface, _buttonNode, forward: true) : _surface.close();

  Widget _calendar(BuildContext context) => DirectedPart(
    textDirection: widget.locale == null ? Directionality.of(context) : localeDirection(_texts.locale),
    // The calendar can be open at midnight.
    child: NowBuilder(
      now: widget.today?.toDateTime(),
      builder: (context, now) => StatefulBuilder(
        builder: (context, setState) => Calendar(
          texts: _texts,
          today: MonoDate.of(now),
          limits: _limits,
          start: _date,
          end: _date,
          view: _view,
          onViewChanged: (view) => setState(() => _view = view),
          onSelected: _select,
          focusNode: _daysNode,
        ),
      ),
    ),
  );
}

/// The rule between the text and the date. The limits and the text of the user are in the state of the field.
class _DateFormat extends EntryFormat<MonoDate?> {
  const _DateFormat(this._field, this._texts);

  final _MonoDatePickerState _field;
  final DateTexts _texts;

  // With no date, a text that is not a permitted date stays.
  @override
  String write(MonoDate? value) => switch (value) {
    final date? => _texts.date(date),
    null => _field._isWrong ? _field._text : '',
  };

  @override
  MonoDate? read(String text, MonoDate? from) => _field._read(text);

  @override
  bool get keepsWrongText => true;

  // A text that was wrong stays until the field reads it again.
  @override
  bool isWrong(String text, MonoDate? value) =>
      text.trim().isNotEmpty && (_field._isWrong || _field._read(text) == null);

  @override
  String wrongText(BuildContext context) => _field._wrongText(context, _texts.parse(_field._text));

  @override
  bool readsAgain(EntryFormat<MonoDate?> old) => _field._read(_field._text) != _field._last;

  @override
  TextEditingValue edit(String before, TextEditingValue now) {
    _field._onText(now.text);
    return now;
  }

  @override
  String leave(String text) {
    _field._onLeave();
    return text;
  }

  @override
  void reset() => _field
    .._takeDateOfApp()
    .._last = null;

  @override
  bool operator ==(Object other) => other is _DateFormat && other._field == _field && other._texts == _texts;

  @override
  int get hashCode => Object.hash(_field, _texts);
}

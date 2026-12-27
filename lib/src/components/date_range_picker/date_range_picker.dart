import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/anchored_surface.dart';
import '../../base/announcer.dart';
import '../../base/clock.dart';
import '../../base/directed_text.dart';
import '../../base/directed_part.dart';
import '../../base/field_frame.dart';
import '../../base/field_surface.dart';
import '../../base/field_value.dart';
import '../../base/fit_row.dart';
import '../../base/focus_ring.dart';
import '../../base/last_input.dart';
import '../../base/pressable.dart';
import '../../base/spoken.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../form/form_controller.dart';
import '../../l10n/direction.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../l10n/scripts.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../bottom_sheet/sheet_header.dart';
import '../bottom_sheet/sheet_route.dart';
import '../button/button.dart';
import '../chip/chip.dart';
import '../date_picker/calendar.dart';
import '../date_picker/date_texts.dart';
import '../date_picker/mono_calendar.dart';
import '../date_picker/mono_date.dart';
import '../date_picker/surface_way.dart';
import 'date_range.dart';

export 'date_range.dart' show MonoDateRange, MonoDateRangePreset;

/// A field for a first day and a last day, for example a filter for the past.
///
/// The picker shows the presets first, and then a calendar. The range of the field changes only at a press on Apply. On a phone, the
/// picker is a bottom sheet.
///
/// ```dart
/// MonoDateRangePicker(
///   label: 'Period',
///   max: MonoDate.today(),
///   startName: 'from',
///   endName: 'to',
///   value: _period,
///   onChanged: (range) => setState(() => _period = range),
/// )
/// ```
///
/// It has no property for a day that is not available, because the design has no rule for a range across such a day. Use [min], [max],
/// and [validator].
class MonoDateRangePicker extends StatefulWidget {
  /// Makes a field for a range of days.
  const MonoDateRangePicker({
    super.key,
    required this.label,
    this.value,
    this.initialValue,
    this.onChanged,
    this.startName,
    this.endName,
    this.form,
    this.min,
    this.max,
    this.presets,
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

  /// The range of the app. Null: the field keeps its own range. A change from a range to null empties the field.
  final MonoDateRange? value;

  /// The range at the start and after a reset of the form.
  final MonoDateRange? initialValue;

  /// Called at a press on Apply, when the range changes.
  final ValueChanged<MonoDateRange?>? onChanged;

  /// The name of the first day in the data of the form. The form gets the day as a [MonoDate].
  final String? startName;

  /// The name of the last day in the data of the form.
  final String? endName;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// The first permitted day.
  ///
  /// A range of the app that starts before this day stays, and the form sends it. But when the app moves the limit past a day of the
  /// range, or when the user selected the range, the form does not send, and the field shows an error.
  final MonoDate? min;

  /// The last permitted day. A filter for the past has the current day here. The rule of [min] is also the rule here.
  final MonoDate? max;

  /// The presets. The default is Today to Last month. An empty list shows only the calendar.
  final List<MonoDateRangePreset>? presets;

  /// The current day. The default is the day on the clock of the device.
  final MonoDate? today;

  /// The locale of the names, of the digits, of the week, and of the direction of the calendar. The default is the locale of the app.
  final Locale? locale;

  /// The first day of the week, from [DateTime.monday] to [DateTime.sunday]. The default comes from the locale.
  final int? firstDay;

  /// The calendar of the months and of the years. The value stays the same.
  final MonoCalendar calendar;

  /// The text of the empty field.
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

  /// True: a screen reader tells that the range is necessary, and the user cannot remove it. It adds no check. Use it together
  /// with a [validator], for example `MonoValidators.notEmpty`.
  final bool isRequired;

  /// False disables the field. It keeps the focus that it has.
  final bool enabled;

  /// Examines the range when the form sends its data. A text is the error.
  final String? Function(MonoDateRange? value)? validator;

  /// The focus of the field.
  final FocusNode? focusNode;

  /// True gives the focus to the field at the start. The picker stays closed.
  final bool autofocus;

  /// Called when the focus comes into the field or its picker, and when it goes out of the two.
  final ValueChanged<bool>? onFocusChange;

  /// Called when the picker opens and when it closes.
  ///
  /// It also tells the close when the app removes the field while the picker is open, for example together with its page.
  final ValueChanged<bool>? onOpenChanged;

  @override
  State<MonoDateRangePicker> createState() => _MonoDateRangePickerState();
}

/// The id of the preset for the days that are not from a preset.
const String _custom = 'custom';

typedef _Preset = ({String id, String label, MonoDateRange? days});

class _MonoDateRangePickerState extends State<MonoDateRangePicker>
    with FieldValue<MonoDateRange?, MonoDateRangePicker> {
  final MonoOverlayController _surface = MonoOverlayController();
  final FocusNode _daysNode = FocusNode(debugLabel: 'days');

  /// Tells the open picker that its days or its month changed. It is not below the field in the tree.
  final ValueNotifier<int> _changes = ValueNotifier(0);
  late final _EndDay _end = _EndDay(this);
  FocusNode? _ownNode;
  FormRegistry? _formOfEnd;
  late DateTexts _texts;
  bool _hasTexts = false;

  // The open picker. It stays the same while it fades out.
  RangeDraft _draft = const RangeDraft();
  MonoDate _view = MonoDate.first;

  /// The preset of the last press. Two presets can have the same days.
  String? _chosen;

  /// The field had a range when the picker opened.
  bool _hadRange = false;

  /// The range that the user applied. The app can give the same range back.
  MonoDateRange? _applied;

  /// The range with a day that a limit of the app moved past.
  MonoDateRange? _passed;
  final LimitMemory _startMemory = LimitMemory();
  final LimitMemory _endMemory = LimitMemory();

  @override
  FocusNode get fieldFocusNode => widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: widget.label));

  @override
  FieldConfig<MonoDateRange?> configOf(MonoDateRangePicker widget) => FieldConfig(
    source: 'date-range-picker',
    label: widget.label,
    empty: null,
    value: widget.value,
    initialValue: widget.initialValue,
    onChanged: widget.onChanged,
    name: widget.startName,
    form: engineOf(widget.form),
    enabled: widget.enabled,
    error: widget.error,
    validator: widget.validator,
    isUnchecked: widget.isRequired && widget.validator == null,
  );

  @override
  Object? get formValue => value?.start;

  @override
  String? get shownError {
    final name = widget.endName;
    return super.shownError ?? (isEnabled && name != null ? form?.serverErrorOf(name) : null);
  }

  static DateLimits _limitsOf(MonoDateRangePicker widget) => DateLimits(min: widget.min, max: widget.max);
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
    _joinEnd();
  }

  @override
  void didUpdateWidget(MonoDateRangePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    _setTexts();
    _joinEnd();
    if (widget.value != oldWidget.value && widget.value != _applied) {
      _takeRangeOfApp();
    } else {
      _followLimits(oldWidget);
    }
    if (!isEnabled && _surface.isOpen) WidgetsBinding.instance.addPostFrameCallback((_) => _surface.close());
  }

  @override
  void dispose() {
    LastInput.instance.release();
    _formOfEnd?.remove(_end);
    _surface.dispose();
    _daysNode.dispose();
    _changes.dispose();
    _ownNode?.dispose();
    super.dispose();
  }

  void _setTexts() {
    final next = DateTexts(
      MonoFormats.of(context, locale: widget.locale),
      calendar: widget.calendar,
      firstDay: widget.firstDay,
    );
    if (_hasTexts && next == _texts) return;
    _hasTexts = true;
    _texts = next;
  }

  /// The last day has its own name in the data of the form.
  void _joinEnd() {
    final next = widget.endName == null ? null : form;
    if (next == _formOfEnd) return;
    _formOfEnd?.remove(_end);
    _formOfEnd = next?..add(_end);
  }

  // The limits.

  void _takeRangeOfApp() {
    _applied = _passed = null;
    _startMemory.forget();
    _endMemory.forget();
  }

  /// The error of a range with a day that is not permitted.
  String? _limitError(MonoDateRange range) {
    final words = MonoLocalizations.of(context);
    return switch (_limits) {
      DateLimits(:final min?) when range.start < min => words.datePickerTooEarly(_texts.date(min)),
      DateLimits(:final max?) when range.end > max => words.datePickerTooLate(_texts.date(max)),
      _ => null,
    };
  }

  /// New limits can refuse the range, or permit it. The form examines a range at rest, but an error that shows follows the limits.
  void _followLimits(MonoDateRangePicker old) {
    final before = _limitsOf(old);
    if (value case final range?) {
      final isStartPassed = _startMemory.follow(range.start, before, _limits);
      final isEndPassed = _endMemory.follow(range.end, before, _limits);
      _passed = isStartPassed || isEndPassed ? range : null;
    }
    if (old.min == widget.min && old.max == widget.max && old.enabled == widget.enabled) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && checkError != null) check();
    });
  }

  @override
  String? errorOf(MonoDateRange? range) {
    final mustObey = range != null && (range == _applied || range == _passed);
    return (mustObey ? _limitError(range) : null) ?? super.errorOf(range);
  }

  @override
  void reset() {
    _takeRangeOfApp();
    super.reset();
  }

  // The picker.

  void _onSurface() => setState(() {});

  void _open() {
    if (!isEnabled || _surface.isOpen) return;
    _draft = RangeDraft.of(value);
    _hadRange = value != null;
    _chosen = null;
    _show(value?.end ?? _limits.clamp(widget.today ?? MonoDate.today()));
    // A finger does not move the focus. The picker gives it back to the control that had it.
    fieldFocusNode.requestFocus();
    _surface.open();
  }

  int get _months {
    final window = MonoWindow.of(context);
    return !window.opensSheets && window.layout == MonoLayout.desktop ? 2 : 1;
  }

  /// Shows [day] in the last month. A first month with no permitted day does not show.
  void _show(MonoDate day) {
    final from = Calendar.viewOf(_texts, day, months: _months);
    final least = widget.min == null ? from : _texts.startOfMonth(widget.min!);
    _view = from < least ? least : from;
  }

  void _change(VoidCallback change) {
    final before = _summaryText(context);
    change();
    _changes.value++;
    final now = _summaryText(context);
    if (now != before) announce(context, now);
  }

  void _pick(MonoDate day) {
    emitMoment(context, MonoMoment.select, source: 'date-range-picker');
    _change(() {
      _chosen = null;
      _draft = _draft.pick(day);
    });
  }

  List<_Preset> _presets(MonoLocalizations words, MonoDate today) {
    MonoDateRange last(MonoDate today, int days) => MonoDateRange(today.addDays(1 - days), today);
    final presets =
        widget.presets ??
        [
          MonoDateRangePreset(id: 'today', label: words.dateRangePickerToday, range: (today) => last(today, 1)),
          MonoDateRangePreset(
            id: 'yesterday',
            label: words.dateRangePickerYesterday,
            range: (today) => last(today.addDays(-1), 1),
          ),
          MonoDateRangePreset(
            id: 'last-7-days',
            label: words.dateRangePickerLast7Days,
            range: (today) => last(today, 7),
          ),
          MonoDateRangePreset(
            id: 'last-30-days',
            label: words.dateRangePickerLast30Days,
            range: (today) => last(today, 30),
          ),
          MonoDateRangePreset(
            id: 'this-month',
            label: words.dateRangePickerThisMonth,
            range: (today) => MonoDateRange(_texts.startOfMonth(today), today),
          ),
          MonoDateRangePreset(
            id: 'last-month',
            label: words.dateRangePickerLastMonth,
            range: (today) {
              final end = _texts.startOfMonth(today).addDays(-1);
              return MonoDateRange(_texts.startOfMonth(end), end);
            },
          ),
        ];
    assert(
      {for (final preset in presets) preset.id}.length == presets.length,
      'Two presets of the date range picker "${widget.label}" have the same id.',
    );
    if (presets.isEmpty) return const [];
    return [
      for (final MonoDateRangePreset(:id, :label, :range) in presets)
        (id: id, label: label, days: limitRange(range(today), _limits)),
      (id: _custom, label: words.dateRangePickerCustom, days: null),
    ];
  }

  /// The selected preset. With no days, there is none.
  String? _selectedOf(List<_Preset> presets) {
    final range = _draft.range;
    if (range == null) return null;
    final matches = _draft.end == null ? const <_Preset>[] : presets.where((preset) => preset.days == range).toList();
    if (_chosen == _custom || matches.isEmpty) return _custom;
    return (matches.where((preset) => preset.id == _chosen).firstOrNull ?? matches.first).id;
  }

  /// Custom keeps the days, and moves the focus to the calendar.
  void _press(_Preset preset) {
    _change(() {
      _chosen = preset.id;
      if (preset.days case final days?) {
        _draft = RangeDraft.of(days);
        _show(days.end);
      }
    });
    if (preset.id == _custom) _daysNode.requestFocus();
  }

  /// An empty calendar removes the range of the field, but not a necessary range.
  bool get _canApply => _draft.range != null || (_hadRange && !widget.isRequired);

  void _apply() {
    if (!isEnabled || !_surface.isOpen) return;
    final range = _draft.range;
    void give() {
      if (!mounted) return;
      final isSame = range == value;
      // A range that is not permitted and that the user did not change is still the range of the app.
      if (!isSame || (range != null && _limitError(range) == null)) _applied = range;
      if (isSame) return;
      _formOfEnd?.willChange(_end);
      change(range);
      _formOfEnd?.changed(_end);
    }

    // The app can open a dialog for the new range. The field must have the focus before that, thus it gets it back at the end.
    MonoWindow.of(context).opensSheets ? afterFocusMoves(give) : give();
    _surface.close();
  }

  // The look.

  String _summaryText(BuildContext context) {
    final words = MonoLocalizations.of(context);
    final range = _draft.range;
    if (range == null) return words.dateRangePickerSelectStart;
    final layout = Directionality.of(context);
    // A text with a different direction keeps its sequence.
    String part(String text) => directionOf(text, layout) == layout ? text : '\u2068$text\u2069';
    final dates = part(_texts.range(range.start, range.end));
    final days = part(words.dateRangePickerDays(_texts.number(range.days), range.days));
    return '$dates \u00b7 $days${_draft.end == null ? '. ${words.dateRangePickerSelectEnd}' : ''}';
  }

  Widget _summary(BuildContext context) => Text(
    _summaryText(context),
    style: textStyleOf(context, MonoTextSize.caption, color: context.mono.color.fg2, tabular: true),
  );

  Widget _clearButton(BuildContext context) => MonoButton(
    variant: MonoButtonVariant.ghost,
    onPressed: _draft.range == null ? null : () => _change(() => _draft = const RangeDraft()),
    child: Text(MonoLocalizations.of(context).dateRangePickerClear),
  );

  Widget _applyButton(BuildContext context, {bool block = false}) => MonoButton(
    variant: MonoButtonVariant.primary,
    block: block,
    onPressed: _canApply ? _apply : null,
    child: Text(MonoLocalizations.of(context).dateRangePickerApply),
  );

  Widget _calendar(BuildContext context, MonoDate today, {required int months}) => DirectedPart(
    textDirection: widget.locale == null ? Directionality.of(context) : localeDirection(_texts.locale),
    child: Calendar(
      texts: _texts,
      today: today,
      limits: _limits,
      start: _draft.start,
      end: _draft.end,
      months: months,
      view: _view,
      onViewChanged: (view) {
        _view = view;
        _changes.value++;
      },
      onSelected: _pick,
      focusNode: _daysNode,
    ),
  );

  Widget _popup(BuildContext context, MonoDate today) {
    final mono = context.mono;
    final geometry = DateRangePickerGeometry(mono);
    final inner = DatePickerGeometry(mono);
    final words = MonoLocalizations.of(context);
    final months = _months;
    final presets = _presets(words, today);
    final width = Calendar.widthOf(mono, months: months) + inner.calendarPaddingInline * 2;
    final divider = BorderSide(color: mono.color.lineSubtle, width: geometry.dividerWidth);
    // Each line has its own space, and the padding of the content starts after it.
    Widget lined(BoxBorder line, Widget content) => DecoratedBox(
      decoration: BoxDecoration(border: line),
      child: Padding(padding: line.dimensions, child: content),
    );
    final main = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: LayoutBuilder(
        builder: (context, space) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // In a low window, the calendar scrolls and the footer stays in view.
            Flexible(
              child: SingleChildScrollView(
                primary: false,
                padding: EdgeInsets.fromLTRB(
                  inner.calendarPaddingInline,
                  inner.calendarPaddingTop,
                  inner.calendarPaddingInline,
                  inner.calendarPaddingBottom,
                ),
                child: _calendar(context, today, months: months),
              ),
            ),
            // With a large text in a low window, the footer scrolls also, and the calendar keeps half of the height.
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: space.maxHeight / 2),
              child: lined(
                Border(top: divider),
                SingleChildScrollView(
                  primary: false,
                  // The end of the footer is in view first, because Apply is there.
                  reverse: true,
                  padding: EdgeInsets.symmetric(
                    horizontal: geometry.footerPaddingInline,
                    vertical: geometry.footerPaddingBlock,
                  ),
                  child: FitRow(
                    text: _summary(context),
                    gap: geometry.footerGap,
                    runGap: geometry.footerGap,
                    // With one month, there is no space next to the text.
                    endBelow: months == 1,
                    endAlignment: AlignmentDirectional.centerEnd,
                    end: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: geometry.actionsGap,
                      runSpacing: geometry.actionsGap,
                      children: [_clearButton(context), _applyButton(context)],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (presets.isEmpty) return main;
    final selected = _selectedOf(presets);
    // The calendar gives the height. The presets scroll when they are higher.
    return Stack(
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(start: geometry.presetsWidth),
          child: main,
        ),
        PositionedDirectional(
          start: 0,
          top: 0,
          bottom: 0,
          width: geometry.presetsWidth,
          child: lined(
            BorderDirectional(end: divider),
            SingleChildScrollView(
              primary: false,
              padding: EdgeInsets.all(geometry.presetsPadding),
              child: _group(
                words,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: geometry.presetsGap,
                  children: [
                    for (final preset in presets)
                      _InView(
                        key: ValueKey(preset.id),
                        isOn: preset.id == selected,
                        margin: geometry.presetsPadding,
                        child: _PresetButton(
                          label: preset.label,
                          isOn: preset.id == selected,
                          onPressed: _canPress(preset) ? () => _press(preset) : null,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static bool _canPress(_Preset preset) => preset.days != null || preset.id == _custom;

  Widget _group(MonoLocalizations words, Widget child) =>
      Semantics(container: true, explicitChildNodes: true, label: words.dateRangePickerPresets, child: child);

  /// The content of the sheet: the presets as chips, one month, and the summary.
  Widget _sheet(BuildContext context, MonoDate today) {
    final mono = context.mono;
    final geometry = DateRangePickerGeometry(mono);
    final words = MonoLocalizations.of(context);
    final side = EdgeInsets.symmetric(horizontal: mono.space.x4);
    final presets = _presets(words, today);
    final selected = _selectedOf(presets);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: geometry.sheetGap,
      children: [
        if (presets.isNotEmpty)
          _group(
            words,
            // The chips go to the two edges of the sheet, and the focus ring stays in view.
            SingleChildScrollView(
              primary: false,
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: side,
              child: Row(
                spacing: geometry.actionsGap,
                children: [
                  for (final preset in presets)
                    _InView(
                      key: ValueKey(preset.id),
                      isOn: preset.id == selected,
                      margin: mono.space.x4,
                      child: MonoChip(
                        label: preset.label,
                        pressed: preset.id == selected,
                        enabled: _canPress(preset),
                        onChanged: (_) => _press(preset),
                      ),
                    ),
                ],
              ),
            ),
          ),
        Padding(
          padding: side,
          child: Center(heightFactor: 1, child: _calendar(context, today, months: 1)),
        ),
        Padding(
          padding: side,
          child: FitRow(
            text: _summary(context),
            end: _clearButton(context),
            gap: geometry.footerGap,
            endAlignment: AlignmentDirectional.centerEnd,
          ),
        ),
      ],
    );
  }

  /// The content of the open picker. It follows the days of the user and the clock, because the picker can be open at midnight.
  Widget _live(Widget Function(BuildContext context, MonoDate today) builder) => NowBuilder(
    now: widget.today?.toDateTime(),
    builder: (context, now) =>
        ListenableBuilder(listenable: _changes, builder: (context, _) => builder(context, MonoDate.of(now))),
  );

  @override
  Widget build(BuildContext context) {
    _limits.examine(widget.label);
    final mono = context.mono;
    final words = MonoLocalizations.of(context);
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
        field: this,
        controller: _surface,
        source: 'date-range-picker',
        label: widget.label,
        fieldNode: fieldFocusNode,
        initialFocusNode: _daysNode,
        gap: DateRangePickerGeometry(mono).popupGap,
        onOpenChanged: widget.onOpenChanged,
        onFocusChange: widget.onFocusChange,
        surface: (context) => Semantics(
          container: true,
          explicitChildNodes: true,
          scopesRoute: true,
          namesRoute: true,
          role: SemanticsRole.dialog,
          label: widget.label,
          child: SurfaceWay(
            onLeave: ({required forward}) =>
                forward ? leaveByTab(_surface, fieldFocusNode, forward: true) : _surface.close(),
            child: _live(_popup),
          ),
        ),
        sheet: (context) => SheetParts(
          header: SheetHeader(title: widget.label, closeLabel: words.dateRangePickerClose, onClose: _surface.close),
          padding: EdgeInsets.symmetric(vertical: mono.space.x1),
          content: _live(_sheet),
          footer: ListenableBuilder(listenable: _changes, builder: (context, _) => _applyButton(context, block: true)),
        ),
        builder: _trigger,
      ),
    );
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    final opens = event.logicalKey == LogicalKeyboardKey.arrowDown || event.logicalKey == LogicalKeyboardKey.arrowUp;
    if (!opens || event is KeyUpEvent || !isEnabled || _surface.isOpen) return KeyEventResult.ignored;
    if (keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isShiftPressed) return KeyEventResult.ignored;
    _open();
    return KeyEventResult.handled;
  }

  void _toggle() => _surface.isOpen ? _surface.close() : _open();

  Widget _trigger(BuildContext context, bool focused) {
    final mono = context.mono;
    final geometry = DateRangePickerGeometry(mono);
    final range = value;
    final dates = range == null ? null : _texts.range(range.start, range.end);
    final text = dates ?? widget.placeholder ?? MonoLocalizations.of(context).dateRangePickerPlaceholder;
    final locale = dates == null ? null : _texts.locale;
    final (:label, :hint) = spokenField(
      context,
      label: widget.label,
      isRequired: widget.isRequired,
      optional: widget.optional,
      optionalLabel: widget.optionalLabel,
      enabled: isEnabled,
      error: shownError,
      help: widget.help,
      disabledReason: widget.disabledReason,
    );
    final style = textStyleOf(
      context,
      MonoTextSize.body,
      color: dates == null ? mono.color.fgMuted : null,
      tabular: true,
      locale: locale,
    );
    // Two lines of a large text keep their distance to the border, thus this line has the usual text size.
    final line = lineHeightOf(context, style, textScaler: TextScaler.noScaling);
    final inset = math.max(geometry.fieldBorder, (mono.size.controlMd - line) / 2 - geometry.fieldBorder);
    return ListenableBuilder(
      listenable: fieldFocusNode,
      builder: (context, child) => SpokenButton(
        label: voiced(label),
        value: voiced(
          joinSpoken(context, [text, spokenOpen(context, open: _surface.isOpen)])!,
          part: dates,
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
        source: 'date-range-picker',
        focusNode: fieldFocusNode,
        autofocus: widget.autofocus,
        enabled: isEnabled,
        moment: null,
        onPressed: _toggle,
        onKeyEvent: _onKey,
        builder: (context, state) => FieldBox(
          focused: focused || state.focused,
          hovered: state.hovered,
          invalid: shownError != null,
          enabled: isEnabled,
          padding: EdgeInsets.symmetric(horizontal: geometry.fieldBorder + geometry.fieldPadding),
          gap: geometry.fieldIconGap,
          start: MonoIcon(MonoIcons.calendar, color: mono.color.fg2),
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

/// The last day, for the data of the form. The field itself gives the first day.
class _EndDay implements FormPart {
  const _EndDay(this._field);

  final _MonoDateRangePickerState _field;

  @override
  FormEntry get owner => _field;

  @override
  String? get name => _field.widget.endName;

  @override
  String get label => _field.label;

  @override
  bool get isEnabled => _field.isEnabled;

  @override
  Object? get formValue => _field.value?.end;

  // The field shows the errors of the two days.
  @override
  String? get shownError => null;

  @override
  BuildContext get context => _field.context;

  @override
  bool check() => true;

  @override
  void reset() {}

  @override
  void takeFocus() => _field.takeFocus();
}

/// A preset next to the calendar.
class _PresetButton extends StatelessWidget {
  const _PresetButton({required this.label, required this.isOn, required this.onPressed});

  final String label;
  final bool isOn;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return Pressable(
      source: 'date-range-picker',
      label: label,
      selected: isOn,
      moment: MonoMoment.select,
      onPressed: onPressed,
      builder: (context, state) => Opacity(
        opacity: onPressed == null ? mono.opacity.disabled : 1,
        child: FocusRing(
          show: state.ring,
          radius: mono.radius.sm,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: isOn
                  ? mono.color.selected
                  : state.pressed
                  ? mono.color.pressed
                  : state.hovered
                  ? mono.color.hover
                  : null,
              borderRadius: BorderRadius.circular(mono.radius.sm),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: mono.size.controlMd),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: DateRangePickerGeometry(mono).presetPaddingInline,
                  vertical: mono.space.x1,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  heightFactor: 1,
                  child: DirectedText(
                    label,
                    style: textStyleOf(
                      context,
                      MonoTextSize.small,
                      color: isOn ? mono.color.fgStrong : null,
                      weight: isOn ? mono.fontWeight.strong : null,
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

/// Keeps the selected preset in view.
class _InView extends StatefulWidget {
  const _InView({super.key, required this.isOn, required this.margin, required this.child});

  final bool isOn;

  /// The space between the preset and the edge of the list.
  final double margin;
  final Widget child;

  @override
  State<_InView> createState() => _InViewState();
}

class _InViewState extends State<_InView> {
  /// At the start, and when the window or the text gets a different size: the preset then has a different place.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.sizeOf(context);
    MediaQuery.textScalerOf(context);
    if (widget.isOn) _show();
  }

  @override
  void didUpdateWidget(_InView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOn && !oldWidget.isOn) _show();
  }

  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final box = mounted ? context.findRenderObject() : null;
    final position = mounted ? Scrollable.maybeOf(context)?.position : null;
    if (box == null || position == null) return;
    final viewport = RenderAbstractViewport.of(box);
    final before = viewport.getOffsetToReveal(box, 0).offset - widget.margin;
    final after = viewport.getOffsetToReveal(box, 1).offset + widget.margin;
    final now = position.pixels;
    final to = now > before ? before : math.max(now, after);
    if (to != now) position.jumpTo(to.clamp(position.minScrollExtent, position.maxScrollExtent));
  });

  @override
  Widget build(BuildContext context) => widget.child;
}

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/focus_ring.dart';
import '../../base/last_input.dart';
import '../../base/pressable.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../icon_button/icon_button.dart';
import 'date_texts.dart';
import 'mono_date.dart';

/// The calendar of the date picker and of the date range picker: one month or two months.
///
/// The grid of the days is one stop in the focus order. The arrow keys move the active day. The owner keeps the month in view, because
/// a preset can change it.
class Calendar extends StatefulWidget {
  /// Makes the calendar. For one date, [start] and [end] are the same.
  const Calendar({
    super.key,
    required this.texts,
    required this.today,
    this.limits = const DateLimits(),
    this.start,
    this.end,
    this.months = 1,
    required this.view,
    required this.onViewChanged,
    required this.onSelected,
    required this.focusNode,
    this.fills = false,
  });

  /// The names, the numbers, and the months.
  final DateTexts texts;

  /// The current day.
  final MonoDate today;

  /// The days that the user can select.
  final DateLimits limits;

  /// The first selected day.
  final MonoDate? start;

  /// The last selected day.
  final MonoDate? end;

  /// The number of the months next to each other: 1 or 2.
  final int months;

  /// A day of the first month in view.
  final MonoDate view;

  /// Called with the first day of a different month.
  final ValueChanged<MonoDate> onViewChanged;

  /// Called for a press on a permitted day.
  final ValueChanged<MonoDate> onSelected;

  /// The focus of the days.
  final FocusNode focusNode;

  /// True: the calendar is as wide as its parent.
  final bool fills;

  /// The width of [months] months, when there is space for them.
  static double widthOf(MonoTokens mono, {int months = 1}) {
    final geometry = DatePickerGeometry(mono);
    final month = (_dayOf(mono) + geometry.dayGap) * 7;
    return month * months + geometry.calendarGap * (months - 1);
  }

  static double _dayOf(MonoTokens mono) => math.max(DatePickerGeometry(mono).daySize, mono.size.targetMin);

  /// The first month in view, with [day] in the last month in view.
  static MonoDate viewOf(DateTexts texts, MonoDate day, {int months = 1}) =>
      texts.addMonths(texts.startOfMonth(day), 1 - months);

  @override
  State<Calendar> createState() => _CalendarState();
}

/// The names that fit in the calendar.
typedef _Names = ({bool shortTitle, bool narrowDays, double titleHeight});

class _CalendarState extends State<Calendar> with FocusRingState {
  /// The day of the last key or press. A new selection of the owner, for example a preset, removes it.
  MonoDate? _active;

  double _swipe = 0;

  (Object, _Names)? _names;

  @override
  void didUpdateWidget(Calendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.start != widget.start && _active != widget.start && _active != widget.end) _active = null;
  }

  // The months in view.

  MonoDate get _first {
    final last = Calendar.viewOf(widget.texts, MonoDate.last, months: widget.months);
    final start = widget.texts.startOfMonth(widget.view);
    return start > last ? last : start;
  }

  List<MonoDate> get _starts => [for (var i = 0; i < widget.months; i++) widget.texts.addMonths(_first, i)];
  MonoDate get _last => widget.texts.endOfMonth(_starts.last);

  /// The day that gets the keys: the selected day, or today. If they are not in view, it is the first permitted day.
  MonoDate get _activeDay {
    final (first, last) = (_first, _last);
    final Calendar(:limits, :start, :end, :today) = widget;
    return [
          _active,
          start,
          end,
          limits.clamp(today),
          limits.clamp(first),
        ].whereType<MonoDate>().where((day) => day >= first && day <= last).firstOrNull ??
        first;
  }

  bool get _hasPrevious => _first > (widget.limits.min ?? MonoDate.first);
  bool get _hasNext => _last < (widget.limits.max ?? MonoDate.last);

  void _turn(int step) {
    if (step > 0 ? _hasNext : _hasPrevious) widget.onViewChanged(widget.texts.addMonths(_first, step));
  }

  void _move(MonoDate to) {
    final day = widget.limits.clamp(to);
    if (day < _first) {
      widget.onViewChanged(widget.texts.startOfMonth(day));
    } else if (day > _last) {
      widget.onViewChanged(Calendar.viewOf(widget.texts, day, months: widget.months));
    }
    if (day != _activeDay) announce(context, _nameOf(day));
    setState(() => _active = day);
  }

  void _select(MonoDate day) {
    if (!widget.limits.permits(day)) return;
    setState(() => _active = day);
    widget.onSelected(day);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isAltPressed) return KeyEventResult.ignored;
    final texts = widget.texts;
    final day = _activeDay;
    // In a layout from right to left, the next day is at the left.
    final ahead = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    MonoDate turn(int step) => keyboard.isShiftPressed ? texts.addYears(day, step) : texts.addMonths(day, step);
    final to = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => day.addDays(-ahead),
      LogicalKeyboardKey.arrowRight => day.addDays(ahead),
      LogicalKeyboardKey.arrowUp => day.addDays(-7),
      LogicalKeyboardKey.arrowDown => day.addDays(7),
      LogicalKeyboardKey.home => day.addDays(-texts.placeInWeek(day)),
      LogicalKeyboardKey.end => day.addDays(6 - texts.placeInWeek(day)),
      LogicalKeyboardKey.pageUp => turn(-1),
      LogicalKeyboardKey.pageDown => turn(1),
      _ => null,
    };
    if (to != null) {
      _move(to);
      return KeyEventResult.handled;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter || LogicalKeyboardKey.space:
        // A key that the user holds down selects one time.
        if (event is KeyDownEvent) _select(day);
        return KeyEventResult.handled;
      case _:
        return KeyEventResult.ignored;
    }
  }

  void _onSwipeEnd() {
    final isAhead = _swipe < 0 == (Directionality.of(context) == TextDirection.ltr);
    if (_swipe.abs() >= DatePickerGeometry(context.mono).swipeDistance) _turn(isAhead ? 1 : -1);
    _swipe = 0;
  }

  String _nameOf(MonoDate day) {
    final name = widget.texts.fullDate(day);
    return day == widget.today ? MonoLocalizations.of(context).datePickerToday(name) : name;
  }

  // The look.

  TextStyle _titleStyle(BuildContext context) => textStyleOf(
    context,
    MonoTextSize.body,
    color: context.mono.color.fgStrong,
    weight: context.mono.fontWeight.strong,
    locale: widget.texts.locale,
  );
  TextStyle _weekdayStyle(BuildContext context) =>
      textStyleOf(context, MonoTextSize.caption, color: context.mono.color.fgMuted, locale: widget.texts.locale);

  /// The names that fit. At a large text size, the names of the days and the titles can be wider than their places. No text is cut: the
  /// days then have their narrow names, and the titles have the short names of the months. The titles of a full year decide, thus the
  /// height does not change between two months.
  _Names _fit(BuildContext context, double width) {
    final mono = context.mono;
    final texts = widget.texts;
    final (title, weekday) = (_titleStyle(context), _weekdayStyle(context));
    final scaler = MediaQuery.textScalerOf(context);
    final key = (texts, width, title, weekday, scaler);
    if (_names case (final last, final names) when last == key) return names;
    final painter = TextPainter(textDirection: Directionality.of(context), textScaler: scaler, locale: texts.locale);
    Size sizeOf(String text, TextStyle style, [double maxWidth = double.infinity]) {
      painter
        ..text = TextSpan(text: text, style: style)
        ..layout(maxWidth: maxWidth);
      return painter.size;
    }

    final place = width - mono.size.controlMd * 2;
    var month = texts.startOfMonth(widget.today);
    final titles = <MonoDate>[];
    // In some calendars, a year has 13 months.
    for (var i = 0; i < 13; i++, month = texts.addMonths(month, 1)) {
      titles.add(month);
    }
    bool fits({required bool short}) =>
        titles.every((month) => sizeOf(texts.month(month, short: short), title).width <= place);
    final isLong = fits(short: false);
    final names = (
      shortTitle: !isLong,
      narrowDays: texts.weekdays.any((day) => sizeOf(day.short, weekday).width > width / 7),
      titleHeight: isLong || fits(short: true)
          ? 0.0
          : titles.map((month) => sizeOf(texts.month(month, short: true), title, place).height).reduce(math.max),
    );
    painter.dispose();
    _names = (key, names);
    return names;
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = DatePickerGeometry(mono);
    return SizedBox(
      width: widget.fills ? double.infinity : Calendar.widthOf(mono, months: widget.months),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = (constraints.maxWidth - geometry.calendarGap * (widget.months - 1)) / widget.months;
          final names = _fit(context, width);
          final starts = _starts;
          return RawGestureDetector(
            gestures: {
              HorizontalDragGestureRecognizer: GestureRecognizerFactoryWithHandlers<HorizontalDragGestureRecognizer>(
                () => HorizontalDragGestureRecognizer(supportedDevices: {PointerDeviceKind.touch}),
                (recognizer) => recognizer
                  ..onStart = ((_) => _swipe = 0)
                  ..onUpdate = ((details) => _swipe += details.delta.dx)
                  ..onEnd = ((_) => _onSwipeEnd())
                  ..onCancel = (() => _swipe = 0),
              ),
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: geometry.monthGap,
              children: [
                Row(
                  spacing: geometry.calendarGap,
                  children: [
                    for (final (index, month) in starts.indexed)
                      Expanded(
                        child: _header(context, month, names, isFirst: index == 0, isLast: index == starts.length - 1),
                      ),
                  ],
                ),
                Focus(
                  focusNode: widget.focusNode,
                  includeSemantics: false,
                  onFocusChange: focusChanged,
                  onKeyEvent: _onKey,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: geometry.calendarGap,
                    children: [for (final month in starts) Expanded(child: _grid(context, month, names))],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _header(BuildContext context, MonoDate month, _Names names, {required bool isFirst, required bool isLast}) {
    final mono = context.mono;
    final words = MonoLocalizations.of(context);
    final color = mono.color.fg2;
    final empty = SizedBox(width: mono.size.controlMd);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: math.max(mono.size.controlMd, names.titleHeight)),
      child: Row(
        children: [
          if (isFirst)
            MonoIconButton(
              label: words.datePickerPreviousMonth,
              icon: RotatedBox(quarterTurns: 2, child: MonoIcon(MonoIcons.chevronRight, color: color)),
              onPressed: _hasPrevious ? () => _turn(-1) : null,
            )
          else
            empty,
          Expanded(
            child: Semantics(
              container: true,
              header: true,
              liveRegion: true,
              label: widget.texts.month(month),
              excludeSemantics: true,
              child: Text(
                widget.texts.month(month, short: names.shortTitle),
                style: _titleStyle(context),
                textAlign: TextAlign.center,
                softWrap: names.titleHeight > 0,
              ),
            ),
          ),
          if (isLast)
            MonoIconButton(
              label: words.datePickerNextMonth,
              icon: MonoIcon(MonoIcons.chevronRight, color: color),
              onPressed: _hasNext ? () => _turn(1) : null,
            )
          else
            empty,
        ],
      ),
    );
  }

  Widget _grid(BuildContext context, MonoDate month, _Names names) {
    final mono = context.mono;
    final geometry = DatePickerGeometry(mono);
    final texts = widget.texts;
    final height = Calendar._dayOf(mono);
    final before = texts.placeInWeek(month);
    final days = month.daysTo(texts.endOfMonth(month)) + 1;
    final weeks = ((before + days) / 7).ceil();
    final active = _activeDay;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: texts.month(month),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: geometry.dayGap,
        children: [
          _weekdays(context, names),
          // Each month has the height of six weeks.
          for (var week = 0; week < 6; week++)
            SizedBox(
              height: height,
              child: week >= weeks
                  ? null
                  : Row(
                      children: [
                        for (var place = 0; place < 7; place++)
                          Expanded(
                            child: switch (week * 7 + place - before) {
                              final day when day < 0 || day >= days => const SizedBox.expand(),
                              final day => _day(context, month.addDays(day), active: active),
                            },
                          ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }

  Widget _weekdays(BuildContext context, _Names names) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: DatePickerGeometry(context.mono).weekdayHeight),
    child: Row(
      children: [
        for (final MonoWeekday(:name, :short, :narrow) in widget.texts.weekdays)
          Expanded(
            child: Text(
              names.narrowDays ? narrow : short,
              semanticsLabel: name,
              style: _weekdayStyle(context),
              textAlign: TextAlign.center,
              softWrap: false,
              overflow: TextOverflow.visible,
            ),
          ),
      ],
    ),
  );

  Widget _day(BuildContext context, MonoDate day, {required MonoDate active}) {
    final mono = context.mono;
    final Calendar(:texts, :limits, :start, :end, :today) = widget;
    final isSelected = day == start || day == end;
    final isInRange = start != null && end != null && start != end && day >= start && day <= end;
    final isPermitted = limits.permits(day);
    final radius = mono.radius.md;
    final style = textStyleOf(
      context,
      MonoTextSize.small,
      tabular: true,
      color: isSelected
          ? mono.color.accentFg
          : isPermitted
          ? mono.color.fg
          : mono.color.fgFaint,
      weight: isSelected ? mono.fontWeight.strong : null,
      locale: texts.locale,
    );
    final button = Semantics(
      container: true,
      button: true,
      enabled: isPermitted,
      selected: isSelected || isInRange,
      focused: day == active ? isFocused : null,
      label: _nameOf(day),
      onTap: isPermitted ? () => _select(day) : null,
      excludeSemantics: true,
      child: Pressable(
        source: 'date-picker',
        role: PressRole.none,
        moment: null,
        canRequestFocus: false,
        target: false,
        enabled: isPermitted,
        onPressed: () {
          // A finger does not move the focus.
          if (LastInput.instance.value != InputKind.touch) widget.focusNode.requestFocus();
          _select(day);
        },
        builder: (context, state) => Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: Calendar._dayOf(mono)),
            child: FocusRing(
              show: showsRing && day == active,
              radius: radius,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: isSelected
                      ? mono.color.accent
                      : !isPermitted
                      ? null
                      : state.pressed
                      ? mono.color.pressed
                      : state.hovered
                      ? mono.color.hover
                      : null,
                  borderRadius: BorderRadius.circular(radius),
                  border: day == today
                      ? Border.all(color: mono.color.fgMuted, width: DatePickerGeometry(mono).dayLine)
                      : null,
                ),
                child: SizedBox.expand(
                  child: Center(
                    child: Text(
                      texts.number(texts.dayOfMonth(day)),
                      style: style,
                      softWrap: false,
                      overflow: TextOverflow.visible,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (!isInRange) return button;
    // The band of a range fills the cell, or its half on the side of the range.
    return LayoutBuilder(
      builder: (context, constraints) {
        final half = constraints.maxWidth / 2;
        return Stack(
          fit: StackFit.expand,
          children: [
            PositionedDirectional(
              top: 0,
              bottom: 0,
              start: day == start ? half : 0,
              end: day == end ? half : 0,
              child: ColoredBox(color: mono.color.accentSoft),
            ),
            button,
          ],
        );
      },
    );
  }
}

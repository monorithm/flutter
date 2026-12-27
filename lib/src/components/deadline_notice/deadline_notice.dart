import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../app/page_shown.dart';
import '../../base/announcer.dart';
import '../../base/clock.dart';
import '../../base/directed_text.dart';
import '../../base/fit_row.dart';
import '../../base/focus_after.dart';
import '../../base/kept_focus.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/direction.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import 'deadline_time.dart';

export 'deadline_time.dart' show MonoDeadlineNoticeTone, MonoDeadlineNoticeZone;

/// The action that has the time limit of a [MonoDeadlineNotice].
@immutable
final class MonoDeadlineNoticeAction {
  /// Makes an action.
  const MonoDeadlineNoticeAction({required this.label, required this.onPressed});

  /// A verb, for example "Send evidence".
  final String label;

  /// Called at the press. After the end of the time, the button is disabled and this is not called.
  final VoidCallback onPressed;
}

/// The time limit of an action: the end date and the time that remains.
///
/// The notice reads the clock of the device, and it updates itself. It is neutral, then in the warning colors for the last
/// 2 days, and then in the danger colors after the end. A screen reader tells each of these changes one time, while the user
/// sees the page.
///
/// A user can have an incorrect clock. Give the time of your server with [clock] when the end must be exact.
///
/// A date in this year shows no year. With formats of your own, the text of `MonoFormats.dateTime` must contain the text of
/// `MonoFormats.date`, because the notice replaces this part.
///
/// ```dart
/// MonoDeadlineNotice(
///   deadline: order.evidenceEnd,
///   title: (date) => 'Send the evidence before $date',
///   reference: 'Order 10433',
///   action: MonoDeadlineNoticeAction(label: 'Send evidence', onPressed: _send),
/// )
/// ```
class MonoDeadlineNotice extends StatefulWidget {
  /// Makes the notice for [deadline].
  const MonoDeadlineNotice({
    super.key,
    required this.deadline,
    required this.title,
    this.endedTitle,
    this.reference,
    this.action,
    this.showTime = true,
    this.timeZone,
    this.clock,
    this.onToneChanged,
  });

  /// The end of the time.
  final DateTime deadline;

  /// The title before the end, from the end date in the format of the locale.
  final String Function(String date) title;

  /// The title after the end. The default tells "The time ended on 26 Oct" in the language of the app.
  final String Function(String date)? endedTitle;

  /// The record of the time limit, for example "Order 10421". It shows after the time that remains.
  final String? reference;

  /// The action. After the end, it is disabled, and its description tells that the time ended.
  final MonoDeadlineNoticeAction? action;

  /// True shows the hour and the minute of the end.
  final bool showTime;

  /// The time zone of the limit. Its name shows when its time is not the time of the user. Null is the time zone of the user.
  final MonoDeadlineNoticeZone? timeZone;

  /// The current time. The notice uses it for the state, for the press of the action, and for the year of the date. The default
  /// is the clock of the device.
  ///
  /// Give the time of your server, for example `() => DateTime.now().add(difference)`, with the difference from the last answer
  /// of the server. A test gives a time that does not change: `() => DateTime.utc(2026, 10, 24, 12)`.
  final DateTime Function()? clock;

  /// Tells that the state changed while the screen is open, for example at the end of the time.
  final ValueChanged<MonoDeadlineNoticeTone>? onToneChanged;

  @override
  State<MonoDeadlineNotice> createState() => _MonoDeadlineNoticeState();
}

class _MonoDeadlineNoticeState extends State<MonoDeadlineNotice> {
  /// The clock of a device can go back when the network corrects it. Thus the notice reads it for one hour after the end.
  static const int _readsAfterEnd = 60;

  late final AppLifecycleListener _app;
  Timer? _timer;
  int _reads = 0;
  late DateTime _now;
  late MonoDeadlineNoticeTone _tone;

  @override
  void initState() {
    super.initState();
    // A timer stops while the device sleeps.
    _app = AppLifecycleListener(onShow: _read, onResume: _read);
    _start();
    _tone = toneOf(widget.deadline.difference(_now));
  }

  @override
  void didUpdateWidget(MonoDeadlineNotice oldWidget) {
    super.didUpdateWidget(oldWidget);
    final isNew = !oldWidget.deadline.isAtSameMomentAs(widget.deadline);
    if (isNew) _reads = 0;
    // The time of the last timer can be old when the app gives a new end.
    if (isNew || oldWidget.clock != widget.clock) _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _app.dispose();
    super.dispose();
  }

  /// Reads the clock, and again after each full minute before the end. After the end, it reads the clock each minute for one
  /// hour.
  void _start() {
    _timer?.cancel();
    _now = (widget.clock ?? deviceNow)();
    final left = widget.deadline.difference(_now);
    if (left > Duration.zero) {
      _reads = 0;
      _timer = Timer(untilNextMinute(left), _read);
    } else if (_reads < _readsAfterEnd) {
      _timer = Timer(const Duration(minutes: 1), () {
        _reads++;
        _read();
      });
    }
  }

  void _read() => setState(_start);

  void _press() {
    _read();
    // The clock can be after the end before the notice knows it.
    if (_now.isBefore(widget.deadline)) widget.action?.onPressed();
  }

  void _toneChanged(MonoDeadlineNoticeTone tone, String message) {
    if (tone == _tone) return;
    _tone = tone;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (isPageShown(context)) announce(context, message);
      widget.onToneChanged?.call(tone);
    });
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = DeadlineNoticeGeometry(mono);
    final textSize = mono.fontSize.small;
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context);
    final left = widget.deadline.difference(_now);
    final tone = toneOf(left);
    final ended = tone == MonoDeadlineNoticeTone.danger;
    final date = deadlineText(
      widget.deadline,
      now: _now,
      formats: formats,
      showTime: widget.showTime,
      zone: widget.timeZone,
    );
    final title = ended ? (widget.endedTitle ?? words.deadlineNoticeEndedTitle)(date) : widget.title(date);
    final remaining = remainingText(left, words, formats);
    _toneChanged(tone, '$title. $remaining');

    final (fill, iconColor, remainingColor) = switch (tone) {
      MonoDeadlineNoticeTone.neutral => (color.surface, color.fg2, color.fgMuted),
      MonoDeadlineNoticeTone.warning => (color.warningSoft, color.warningText, color.warningText),
      MonoDeadlineNoticeTone.danger => (color.dangerSoft, color.dangerText, color.dangerText),
    };
    final small = textStyleOf(context, MonoTextSize.caption, color: remainingColor, tabular: true);
    final texts = MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: geometry.textGap,
        children: [
          DirectedText(title, style: textStyleOf(context, MonoTextSize.small, color: color.fgStrong)),
          if (widget.reference case final reference? when reference.trim().isNotEmpty)
            // Each part keeps the direction of its script.
            Text(
              '${isolate(remaining)} \u00b7 ${isolate(reference)}',
              semanticsLabel: '$remaining \u00b7 $reference',
              style: small,
            )
          else
            DirectedText(remaining, style: small),
        ],
      ),
    );
    final action = widget.action;
    // When the action goes away with the focus, the notice gets the focus. When the notice goes away, a place near it gets it.
    return FocusAfter(
      child: FocusHome(
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(geometry.radius),
              border: tone == MonoDeadlineNoticeTone.neutral
                  ? Border.all(color: color.line, width: geometry.border)
                  : null,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: geometry.paddingInline, vertical: geometry.paddingBlock),
              child: Row(
                spacing: geometry.gap,
                children: [
                  MonoIcon(MonoIcons.clock, size: geometry.iconSize, color: iconColor),
                  Expanded(
                    child: FitRow(
                      gap: geometry.gap,
                      runGap: geometry.gap,
                      // Android scales a large number less than a text, thus only the text size goes to the scaler.
                      minTextWidth: geometry.textMinWidth * MediaQuery.textScalerOf(context).scale(textSize) / textSize,
                      text: texts,
                      end: action == null
                          ? null
                          : FocusAfter(
                              accepts: (_) => false,
                              child: MonoButton(
                                variant: MonoButtonVariant.outline,
                                size: MonoButtonSize.sm,
                                onPressed: ended ? null : _press,
                                disabledReason: ended ? title : null,
                                child: Text(action.label),
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

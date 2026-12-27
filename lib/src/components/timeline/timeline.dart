import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/motion.dart';
import '../../base/state_mark.dart';
import '../../base/text_style.dart';
import '../../l10n/direction.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// One step of a [MonoTimeline].
@immutable
class MonoTimelineStep {
  /// Makes a step.
  const MonoTimelineStep({required this.label, required this.date, this.note});

  /// The name of the step, for example "Shipped".
  final String label;

  /// The date in the format of the locale. For a step that is not completed, the expected date, for example "Expected 28
  /// Oct", or a text that tells that the date is not known.
  final String date;

  /// A short text after the date, for example "with the courier".
  final String? note;
}

/// The steps of a status with their dates. It is a list and not a control.
///
/// [current] is the index of the current step. The steps before it are completed. When all the steps are completed, give
/// the number of the steps. Change it only when the system confirms the step.
///
/// ```dart
/// MonoTimeline(
///   label: 'Status of the order',
///   current: 1,
///   steps: const [
///     MonoTimelineStep(label: 'Paid', date: '26 Oct, 09:14'),
///     MonoTimelineStep(label: 'Shipped', date: '27 Oct, 08:30', note: 'with the courier'),
///     MonoTimelineStep(label: 'Delivered', date: 'Expected 28 Oct'),
///   ],
/// )
/// ```
class MonoTimeline extends StatelessWidget {
  /// Makes the timeline.
  const MonoTimeline({super.key, required this.label, required this.steps, required this.current});

  /// The name of the list, for example "Status of the order".
  final String label;

  /// The steps, from the first to the last.
  final List<MonoTimelineStep> steps;

  /// The index of the current step, or the number of the steps when all of them are completed.
  final int current;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    role: SemanticsRole.list,
    label: label,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, step) in steps.indexed)
          _Step(
            step: step,
            state: index < current
                ? MarkState.done
                : index == current
                ? MarkState.current
                : MarkState.upcoming,
            isLast: index == steps.length - 1,
          ),
      ],
    ),
  );
}

class _Step extends StatelessWidget {
  const _Step({required this.step, required this.state, required this.isLast});

  final MonoTimelineStep step;
  final MarkState state;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = TimelineGeometry(mono);
    final words = MonoLocalizations.of(context);
    final note = step.note;
    final hasNote = note != null && note.trim().isNotEmpty;
    // The date and the note can have different directions.
    final date = hasNote ? '${isolate(step.date)} \u00b7 ${isolate(note)}' : step.date;
    final style = textStyleOf(
      context,
      MonoTextSize.small,
      color: color.fg,
      weight: state == MarkState.current ? mono.fontWeight.strong : mono.fontWeight.regular,
    );
    final small = textStyleOf(context, MonoTextSize.caption, color: color.fgMuted);
    // The center of the mark is at the center of the first line. A line can be higher than the mark, for example with a
    // larger text of the user. Then the mark goes down.
    final line = MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    final markTop = math.max(0.0, (line - geometry.markSize) / 2);
    final textTop = math.max(0.0, (geometry.markSize - line) / 2);
    return Semantics(
      container: true,
      role: SemanticsRole.listItem,
      label: '${step.label}\n${hasNote ? '${step.date} \u00b7 $note' : step.date}',
      value: switch (state) {
        MarkState.done => words.timelineCompleted,
        MarkState.current => words.timelineCurrent,
        MarkState.upcoming => words.timelineUpcoming,
      },
      // In a browser, this is `aria-current`. A phone would say "selected", which is wrong for a step.
      selected: kIsWeb && state == MarkState.current ? true : null,
      child: ExcludeSemantics(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (!isLast)
              PositionedDirectional(
                start: (geometry.markSize - geometry.lineWidth) / 2,
                top: markTop + geometry.markSize,
                bottom: -markTop,
                width: geometry.lineWidth,
                child: SmoothBox(decoration: BoxDecoration(color: state == MarkState.done ? color.accent : color.line)),
              ),
            Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : geometry.stepGap),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: geometry.gap,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: markTop),
                    child: StateMark(
                      state: state,
                      size: geometry.markSize,
                      iconSize: geometry.checkSize,
                      ground: color.surface,
                      child: state == MarkState.current
                          ? DecoratedBox(
                              decoration: BoxDecoration(color: color.accent, shape: BoxShape.circle),
                              child: SizedBox.square(dimension: geometry.dotSize),
                            )
                          : null,
                    ),
                  ),
                  Flexible(
                    child: Padding(
                      padding: EdgeInsets.only(top: textTop),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: geometry.textGap,
                        children: [
                          Smooth<Color>(
                            value: switch (state) {
                              MarkState.done => color.fg,
                              MarkState.current => color.fgStrong,
                              MarkState.upcoming => color.fg2,
                            },
                            lerp: Color.lerp,
                            builder: (context, color, _) =>
                                DirectedText(step.label, style: style.copyWith(color: color)),
                          ),
                          // The layout gives the sequence of the date and the note. A date alone has its own direction.
                          hasNote ? signedText(date, style: small) : DirectedText(date, style: small),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

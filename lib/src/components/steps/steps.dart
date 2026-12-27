import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/held_size.dart';
import '../../base/motion.dart';
import '../../base/spoken.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'steps_row.dart';

/// The position in a flow of two to five steps, for example a checkout.
///
/// It is a list and not a control: the buttons of the flow move between the steps. In a narrow place, only the current step
/// shows its label, and a screen reader reads all of them.
///
/// ```dart
/// MonoSteps(label: 'Checkout steps', steps: const ['Delivery', 'Payment', 'Confirm'], current: 1)
/// ```
class MonoSteps extends StatelessWidget {
  /// Makes the list of the steps.
  const MonoSteps({super.key, required this.label, required this.steps, required this.current})
    : assert(current >= 0, 'The first step has the index 0.');

  /// The name of the list for a screen reader, for example "Checkout steps".
  final String label;

  /// The names of the steps, in one or two words.
  final List<String> steps;

  /// The index of the current step. The steps before it are completed. When the flow is completed, give the number of the steps.
  final int current;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = StepsGeometry(mono);
    assert(current <= steps.length, 'When all the steps are completed, give the number of the steps.');
    return Semantics(
      role: SemanticsRole.list,
      container: true,
      explicitChildNodes: true,
      label: label,
      child: StepsRow(
        current: current,
        gap: geometry.gap,
        labelGap: geometry.labelGap,
        markSize: geometry.markSize,
        lineLength: geometry.lineMinLength,
        lineLengthNarrow: geometry.lineMinLengthNarrow,
        // Four or five steps need a wider place for all their labels.
        wideFrom: (steps.length > 3 ? 608 : 448) * textFactorOf(context),
        steps: [
          for (final (index, name) in steps.indexed)
            _Step(name: name, number: index + 1, state: _StepState.values[(index - current).sign + 1]),
        ],
        lines: [
          for (var index = 1; index < steps.length; index++)
            SmoothBox(
              decoration: BoxDecoration(color: index <= current ? mono.color.accent : mono.color.line),
              child: SizedBox(height: geometry.lineWidth),
            ),
        ],
      ),
    );
  }
}

enum _StepState { completed, current, upcoming }

class _Step extends StatelessWidget {
  const _Step({required this.name, required this.number, required this.state});

  final String name;
  final int number;
  final _StepState state;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = StepsGeometry(mono);
    final words = MonoLocalizations.of(context);
    final count = MonoFormats.of(context).number(number);
    final (ring, color, spoken) = switch (state) {
      _StepState.completed => (
        BorderSide(color: mono.color.accent, width: geometry.currentRing),
        mono.color.fg2,
        words.stepsCompleted,
      ),
      _StepState.current => (
        BorderSide(color: mono.color.accent, width: geometry.currentRing),
        mono.color.fgStrong,
        words.stepsCurrent,
      ),
      _StepState.upcoming => (
        BorderSide(color: mono.color.lineStrong, width: geometry.upcomingRing),
        mono.color.fgMuted,
        words.stepsUpcoming,
      ),
    };
    // The number grows with the text of the user only while it stays in the mark.
    final size = MediaQuery.textScalerOf(context).scale(mono.fontSize.caption);
    final weight = state == _StepState.current ? mono.fontWeight.strong : mono.fontWeight.regular;
    Widget text(FontWeight weight, Color color, {int? maxLines}) => DirectedText(
      name,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      style: textStyleOf(context, MonoTextSize.small, color: color, weight: weight),
    );
    return Semantics(
      role: SemanticsRole.listItem,
      container: true,
      label: joinSpoken(context, [count, name, spoken]),
      child: ExcludeSemantics(
        child: Smooth<Color>(
          value: color,
          lerp: mixColor,
          builder: (context, color, _) => StepBody(
            gap: geometry.labelGap,
            leastScale: math.min(1, 1 / textFactorOf(context)),
            mark: SmoothBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: state == _StepState.completed ? mono.color.accent : mono.color.accent.withValues(alpha: 0),
                border: Border.fromBorderSide(ring),
              ),
              child: SizedBox.square(
                dimension: geometry.markSize,
                // The line of the number can be higher than the mark, with the line height of the user.
                child: OverflowBox(
                  minWidth: 0,
                  minHeight: 0,
                  maxWidth: double.infinity,
                  maxHeight: double.infinity,
                  child: state == _StepState.completed
                      ? CustomPaint(size: Size.square(geometry.checkSize), painter: _CheckPainter(mono.color.accentFg))
                      : Smooth<Color>(
                          value: state == _StepState.current ? mono.color.accentText : mono.color.fgMuted,
                          lerp: mixColor,
                          builder: (context, color, _) => Text(
                            count,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.visible,
                            textScaler: TextScaler.noScaling,
                            style: textStyleOf(context, MonoTextSize.caption, color: color).copyWith(
                              fontSize: size.clamp(0, geometry.numberMaxSize),
                              height: 1,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                ),
              ),
            ),
            // The space of the strong weight stays, thus nothing moves when the step becomes the current one.
            label: HeldSize(
              alignment: AlignmentDirectional.centerStart,
              others: [text(mono.fontWeight.strong, color)],
              child: text(weight, color),
            ),
            cutLabel: text(weight, color, maxLines: 1),
          ),
        ),
      ),
    );
  }
}

/// The check with a stronger line, because it is small. It does not mirror.
class _CheckPainter extends CustomPainter {
  const _CheckPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / MonoIconGrid.size);
    canvas.drawPath(
      MonoIcons.check.toPath(),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter oldDelegate) => color != oldDelegate.color;
}
